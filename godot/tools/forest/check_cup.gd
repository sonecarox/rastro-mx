extends "check.gd"
## Auditoria de sinalização e cenário das três novas pistas. Usa a mesma
## projeção do teste de Serra da Neblina, sem alterar recursos ou cenas.
## godot --headless --path projeto --script ../tools/forest/check_cup.gd

const Trail = preload("res://forest/trail.gd")
const Markers = preload("res://forest/course_data.gd")
const World = preload("res://forest/landscape_data.gd")
var markers: Markers
var world: World
var stages: Array[Dictionary] = []

func _initialize() -> void:
	await process_frame
	forest.free()
	for stage in [1,2,3]:
		if not _stage(stage):
			quit(1)
			return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="),FileAccess.WRITE)
			if file == null:
				push_error("Falha ao abrir relatório")
				quit(1)
				return
			var report := {"engine":Engine.get_version_info().string,"stages":stages,
				"method":"Sondagem vertical contra triângulos reais do terreno. Vãos com 29 colunas e 21 raios por coluna. Fitas com 7 amostras por segmento. Verificação estática, sem animação de vento ou colisão contínua."}
			file.store_string(JSON.stringify(report,"  ")+"\n")
	print("OK · Etapas adicionais verificadas")
	quit(0)

func _stage(stage: int) -> bool:
	errors = 0
	track = Track.new(stage)
	forest = Forest.new()
	root.add_child(forest)
	forest.setup(track)
	markers = load("res://forest/course_%d.res" % stage) as Markers
	world = load("res://forest/landscape_%d.res" % stage) as World if stage < 3 else null
	supplemental = {}
	stats = {}
	readings = []
	vertices = PackedVector3Array()
	indices = PackedInt32Array()
	road = PackedVector3Array()
	floor_mesh = TriangleMesh.new()
	print("Etapa ",stage)
	var ok := build_ground() and inspect_signs() and inspect_models() and inspect_detail()
	if ok and world and not OS.get_cmdline_user_args().has("--fast"):
		ok = _inspect_ground_objects() and _inspect_tree_margins()
	print("Etapa ",stage," · ",supplemental," · ",stats)
	stages.append({"stage":stage,"length":track.length,"assets":stats,"openings":readings,"measurements":supplemental})
	forest.free()
	return ok and errors == 0

func build_ground() -> bool:
	var faces := PackedVector3Array()
	for start in range(0,track.length,50):
		var mesh := load("res://track/stage%d/sector_%04d.res" % [track.stage,start]) as Mesh
		var a := mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var mask: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var offset := vertices.size()
		faces.append_array(mesh.get_faces())
		vertices.append_array(a[Mesh.ARRAY_VERTEX])
		for i in uv.size():
			road.append(Vector3(uv[i].x,uv[i].y,mask[i].x))
		for id in ids:
			indices.append(id+offset)
	thresholds.resize(track.length)
	thresholds.fill(2.25)
	for jump: Array in track.jumps:
		for i in range(int(jump[0])-4,int(jump[0])+int(maxf(31.0,jump[3]+11.0))+1):
			thresholds[posmod(i,track.length)] = 6.5
	return floor_mesh.create_from_faces(faces)

func inspect_signs() -> bool:
	var flags := 0
	var count := 0
	var finish := floori(track.sample(0).halfWidth*2.0)*4
	var low := INF
	var high := -INF
	var lowest := Vector3.ZERO
	var pole_base := -INF
	var poles := 0
	var covers := 0
	for mesh: ArrayMesh in markers.signs:
		var arrays := mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var shade: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in range(0,pos.size(),4):
			var row := uv[i].y*2048.0
			if shade[i+1].g > 0.9:
				flags += 1
			if row >= 1320.0 and row < 1620.0:
				count += 1
				for j in 7:
					var p := pos[i].lerp(pos[i+1],j/6.0)
					var hit := floor_mesh.intersect_ray(p+HEIGHT,Vector3.DOWN)
					if hit.is_empty():
						push_error("Fita fora da pista")
						return false
					var h: float = p.y-hit.position.y
					high = maxf(high,h)
					if h<low:
						low = h
						lowest = p
			elif mesh == markers.signs[0] and i < finish*4:
				covers += 1
				for j in 4:
					var p := pos[i+j]
					var hit := floor_mesh.intersect_ray(p+HEIGHT,Vector3.DOWN)
					if hit.is_empty() or absf(p.y-hit.position.y-0.009)>0.001:
						push_error("Faixa fora do chão")
						return false
			elif row > 1850 and absf(pos[i].distance_to(pos[i+1])-0.071)<0.00015 and pos[i+3].y-pos[i].y>1.0:
				if pos[i].distance_to(pos[i+5])>0.002 or absf(pos[i+16].y-pos[i+3].y)>0.0001:
					continue
				var p := (pos[i]+pos[i+8])*0.5
				var hit := floor_mesh.intersect_ray(p+HEIGHT,Vector3.DOWN)
				require(not hit.is_empty(),"Poste fora do chão")
				if hit.is_empty():
					return false
				pole_base = maxf(pole_base,p.y-hit.position.y)
				poles += 1
	supplemental.ribbon_pieces = count
	supplemental.ribbon_min_m = low
	supplemental.ribbon_max_m = high
	supplemental.flags = flags/8
	supplemental.finish = covers
	supplemental.posts = poles
	supplemental.highest_post_base_m = pole_base
	require(count == track.length/5*6 and low>0.018,"Fita baixa %.3f m em %s" % [low,str(track.nearest(lowest.x,lowest.z))])
	require(flags == 8*60 and covers == finish,"Bandeiras ou quadriculado")
	require(poles == track.length/5*2 and pole_base < -0.1,"Piquetes insuficientes ou suspensos")
	return errors == 0

func _inspect_ground_objects() -> bool:
	# Procura possíveis cruzamentos de rocha, dunas, cercas ou prédios com
	# o corredor do jogador, inclusive nos setores do lado oposto da volta.
	var faces := PackedVector3Array()
	for item: Dictionary in world.landmarks:
		if item.movement in ["anchor","beacon","windmill"]:
			continue
		var tf: Transform3D = item.transform
		faces.append_array(tf*item.mesh.get_faces())
	var objects := TriangleMesh.new()
	if not objects.create_from_faces(faces):
		push_error("Malha de auditoria vazia")
		return false
	var count := 0
	var contacts := 0
	for i in vertices.size():
		if road[i].z > 0.17:
			continue
		var p := vertices[i]
		if not objects.intersect_segment(p+Vector3.UP*0.02,p+Vector3.UP*8.0).is_empty():
			contacts += 1
			if contacts < 4:
				print("Obstáculo em ",p," · ",road[i])
		count += 1
	supplemental.road_samples = count
	supplemental.road_contacts = contacts
	require(count > 10000 and contacts == 0,"Cenário avança na pista")
	return errors == 0

func _inspect_tree_margins() -> bool:
	var plants := 0
	var probes := 0
	var low := INF
	var intrusions := 0
	for key: String in world.families:
		if not (key.begins_with("coqueiro_") or key.begins_with("cerrado_") or key=="fardo"):
			continue
		var spec: Dictionary = world.families[key]
		var variants := [spec.mesh]
		if spec.lod:
			variants.append(spec.lod)
		for mesh: Mesh in variants:
			var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var radius := 0.0
			for v in points:
				radius = maxf(radius,Vector2(v.x,v.z).length())
			for tile: Dictionary in world.tiles:
				if not tile.has(key):
					continue
				var buf: PackedFloat32Array = tile[key]
				for i in range(0,buf.size(),16):
					var tf := pose(buf,i)
					if mesh == spec.mesh:
						plants += 1
						var hit := floor_mesh.intersect_ray(tf.origin+HEIGHT,Vector3.DOWN)
						require(not hit.is_empty() and tf.origin.y-hit.position.y<0.004,"Base de árvore ou fardo")
					var base := track.nearest(tf.origin.x,tf.origin.z)
					# A largura máxima é inferior a 7 m. Teste refinado quando
					# a projeção horizontal do modelo puder se aproximar dela.
					var extent := radius*maxf(tf.basis.x.length(),tf.basis.z.length())
					if absf(base.d)>extent+9.0:
						continue
					for p in tf*points:
						var hit := floor_mesh.intersect_ray(p+HEIGHT,Vector3.DOWN)
						if hit.is_empty():
							continue
						var h: float = p.y-hit.position.y
						if h < 0.1 or h > 7.5:
							continue
						var coord := road_coords(hit)
						low = minf(low,coord.z)
						probes += 1
						if coord.z < 0.20:
							intrusions += 1
							if intrusions<4:
								print("Folha em ",p," · ",coord)
	supplemental.trees_and_bales = plants
	supplemental.tree_margin_samples = probes
	supplemental.tree_margin_m = low if is_finite(low) else null
	supplemental.tree_intrusions = intrusions
	require(plants>300 and intrusions==0,"Galho próximo ao corredor da pista")
	return errors == 0

func _stat() -> Dictionary:
	return {"objects":0,"checked_vertices":0,"total_vertices":0,"suspended":0,"hidden":0,
		"encroachments":0,"highest_base_m":-INF,"min_road_margin_m":INF}

func inspect_models() -> bool:
	var mesh: Mesh = forest._models.tripo_gate
	var positions: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var gate := mesh.generate_triangle_mesh()
	var low := INF
	stats.tripo_gate = _stat()
	for j in track.checkpoints.size():
		var tf: Transform3D = markers.gates[j]
		placement("tripo_gate",positions,tf)
		opening(j,gate,tf)
		var h: float = readings[-1].min_height_m
		low = minf(low,h)
		require(h >= maxf(4.5,thresholds[roundi(track.checkpoints[j])]),"Insuficiente após salto no marco %d" % j)
	supplemental.lowest_clearance_m = low
	require(readings.size() == 12,"Arcos ausentes")
	if world and not OS.get_cmdline_user_args().has("--fast"):
		for key in ["tripo_log","tripo_fern","tripo_rock"]:
			stats[key] = _stat()
			positions = forest._models[key].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for tile: Dictionary in world.tiles:
				if not tile.has(key):
					continue
				var buf: PackedFloat32Array = tile[key]
				for i in range(0,buf.size(),12):
					placement(key,positions,pose(buf,i))
	for key: String in stats:
		var stat: Dictionary = stats[key]
		require(stat.objects > 0 and stat.checked_vertices == stat.total_vertices,"Sondagem incompleta "+key)
		require(stat.suspended == 0 and stat.hidden == 0,"Base inválida "+key)
		require(stat.encroachments == 0,"Avanço sobre a pista "+key)
	return errors == 0

func inspect_detail() -> bool:
	var iterations := 0
	for mode: bool in [false,true]:
		for quality: String in ["low","medium","high"]:
			for i in range(0,track.length,2):
				var v := {"ride":track.sample(i),"quality":quality,"detailed":mode,"stage":track.stage}
				forest.update_view(v,i/26.0,1.0/60.0)
				iterations += 1
				var sector := forest.get_child(floori(i/40.0))
				require(sector.visible and sector.get_node("balizamento").visible,"Setor invisível")
				if sector.has_node("tripo_gate"):
					require(sector.get_node("tripo_gate").visible==mode and sector.get_node("base_arco").visible!=mode,"Modo de arco")
			if world:
				for part in forest._land._basic:
					require(part.visible!=mode,"Modo básico")
				for part in forest._land._full:
					require(part.visible==mode,"Modo detalhado")
	supplemental.view_samples = iterations
	return errors == 0
