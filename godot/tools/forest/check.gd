extends SceneTree
## Auditoria local. Depois da importação, execute a partir de godot
## godot --headless --path projeto --script ../tools/forest/check.gd
##
## As alturas vêm das malhas do terreno e dos modelos que o jogo carrega.
## Sondagens discretas por vértice e por raio não são testes de colisão contínua.

const Track = preload("res://track/circuit.gd")
const Forest = preload("res://forest/forest.gd")
const HEIGHT := Vector3.UP * 64.0
const EXPECTED := {"tripo_pine": 300, "tripo_fern": 776, "tripo_rock": 298, "tripo_log": 148, "tripo_gate": 12}

var track := Track.new()
var forest := Forest.new()
var floor_mesh := TriangleMesh.new()
var vertices := PackedVector3Array()
var road := PackedVector3Array()
var indices := PackedInt32Array()
var thresholds := PackedFloat32Array()
var stats := {}
var readings: Array[Dictionary] = []
var supplemental := {}
var errors := 0

func _initialize() -> void:
	await process_frame
	root.add_child(forest)
	forest.setup(track)
	var passes := verify()
	forest.free()
	if passes:
		print("OK · ", supplemental, " · ", readings)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--output="):
				var out := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
				if out == null:
					push_error("Arquivo de auditoria indisponível")
					quit(1)
					return
				var report := {
					"method": "Static vertices of each placed GLB projected onto the Godot terrain triangles. Negative highest base means the lowest vertex is beneath the surface. Both arch supports tested independently. Road clearance sampled from 0.19 m to 2.25 m above the road, increased to 6.5 m near jumps. Overhead clearance tested with 29 lateral columns of 21 vertical rays, every 15 cm over 3 m. Discrete checks only, not continuous collision detection.",
					"engine": Engine.get_version_info().string, "assets": stats, "gates": readings,
					"supplemental": supplemental
				}
				out.store_string(JSON.stringify(report, "  ") + "\n")
	quit(0 if passes else 1)

func require(test: bool, label: String) -> void:
	if test:
		return
	errors += 1
	push_error(label)

func build_ground() -> bool:
	var faces := PackedVector3Array()
	for start in range(0, track.length, 50):
		var surface := load("res://track/sectors/sector_%04d.res" % start) as ArrayMesh
		var a := surface.surface_get_arrays(0)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var mask: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var offset := vertices.size()
		faces.append_array(surface.get_faces())
		vertices.append_array(p)
		for i in uv.size():
			road.append(Vector3(uv[i].x, uv[i].y, mask[i].x))
		for idx in ids:
			indices.append(idx + offset)
	thresholds.resize(track.length)
	thresholds.fill(2.25)
	for jump in track.jumps:
		for i in range(int(jump[0]) - 10, int(jump[0]) + 34):
			thresholds[posmod(i,track.length)] = 6.5
	return floor_mesh.create_from_faces(faces)

func road_coords(hit: Dictionary) -> Vector3:
	var k: int = hit.face_index * 3
	var i := indices[k]
	var j := indices[k+1]
	var l := indices[k+2]
	var weights := Geometry3D.get_triangle_barycentric_coords(hit.position, vertices[i], vertices[j], vertices[l])
	return weights.x * road[i] + weights.y * road[j] + weights.z * road[l]

# O renderizador fictício de --headless não devolve o buffer de MultiMesh.
# Reconstitui a transformação a partir dos doze números enviados à GPU.
func pose(buffer: PackedFloat32Array, i: int) -> Transform3D:
	var x := Vector3(buffer[i],buffer[i+4],buffer[i+8])
	var y := Vector3(buffer[i+1],buffer[i+5],buffer[i+9])
	var z := Vector3(buffer[i+2],buffer[i+6],buffer[i+10])
	var origin := Vector3(buffer[i+3],buffer[i+7],buffer[i+11])
	return Transform3D(x,y,z,origin)

func placement(kind: String, points: PackedVector3Array, tf: Transform3D) -> void:
	var summary: Dictionary = stats[kind]
	summary.objects += 1
	var bottom := INF
	var top := -INF
	var left := INF
	var right := INF
	var gap := INF
	var count := 0
	var gate := kind == "tripo_gate"
	for p in tf * points:
		var hit := floor_mesh.intersect_ray(p + HEIGHT, Vector3.DOWN)
		if hit.is_empty():
			continue
		count += 1
		var h: float = p.y - hit.position.y
		top = maxf(top, h)
		bottom = minf(bottom, h)
		if not gate and (h < 0.19 or h > 6.5):
			continue
		var coord := road_coords(hit)
		if coord.x < 0:
			left = minf(left,h)
		else:
			right = minf(right,h)
		if h >= 0.19 and h < thresholds[posmod(floori(coord.y), track.length)]:
			gap = minf(gap,coord.z)
	var base := maxf(left,right) if gate else bottom
	summary.checked_vertices += count
	summary.total_vertices += points.size()
	summary.highest_base_m = maxf(summary.highest_base_m, base)
	summary.min_road_margin_m = minf(summary.min_road_margin_m, gap)
	if top <= 0.0:
		summary.hidden += 1
	if base > 0.002:
		summary.suspended += 1
	if gap < 0.0:
		summary.encroachments += 1
	if top <= 0.0 or base > 0.002 or gap < 0.0 or count < points.size():
		print("Verificar ",kind," ",tf.origin," base ",base," topo ",top," margem ",gap," amostras ",count,"/",points.size())

func opening(item: int, shape: TriangleMesh, tf: Transform3D) -> void:
	var s: float = track.checkpoints[item]
	var half: float = track.sample(s).halfWidth
	var inverse := tf.affine_inverse()
	var minimum := INF
	var middle := INF
	var columns := 0
	var rays := 0
	for j in range(-14, 15):
		var d := j * half / 14.0
		var at := INF
		for k in range(-10,11):
			var sample := track.sample(s + k * 0.15,d)
			var hit := floor_mesh.intersect_ray(Vector3(sample.x,64,sample.z), Vector3.DOWN)
			if hit.is_empty():
				continue
			var point: Vector3 = hit.position
			var start := inverse * point
			var target := inverse * (point + Vector3.UP * 20.0)
			var roof := shape.intersect_segment(start,target)
			rays += 1
			if not roof.is_empty():
				var crossbar: Vector3 = tf * roof.position
				at = minf(at,crossbar.y - point.y)
		if is_finite(at):
			columns += 1
		minimum = minf(minimum,at)
		if absf(d) <= 3.5:
			middle = minf(middle,at)
	readings.append({"checkpoint_m":s, "columns":columns, "rays":rays,
			"min_height_m":minimum, "center_7m_height_m":middle})
	var target_height := 6.5 if s == 0 or s == 655 else 4.5
	require(columns == 29 and rays == 609, "Amostragem incompleta no marco %d" % s)
	require(minimum >= target_height, "Altura insuficiente no marco %d (%f)" % [s, minimum])

func inspect_models() -> bool:
	for key: String in EXPECTED:
		stats[key] = {"objects":0,"checked_vertices":0,"total_vertices":0,"suspended":0,
				"hidden":0,"encroachments":0,"highest_base_m":-INF,"min_road_margin_m":INF}
		var mesh: Mesh = forest._models[key]
		var a := mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if key == "tripo_gate":
			var roof := mesh.generate_triangle_mesh()
			for i in track.checkpoints.size():
				var tf: Transform3D = Forest.COURSE.gates[i]
				placement(key,pts,tf)
				opening(i,roof,tf)
		else:
			for sector: Dictionary in Forest.GROVE.sectors:
				if not sector.has(key):
					continue
				var data: PackedFloat32Array = sector[key]
				for i in range(0,data.size(),12):
					placement(key,pts,pose(data,i))
		var row: Dictionary = stats[key]
		print("Medição ", key, " ", row)
		require(row.objects == EXPECTED[key], "Quantidade incorreta " + key)
		require(row.suspended == 0 and row.hidden == 0, "Base fora do solo " + key)
		require(row.encroachments == 0 and row.checked_vertices == row.total_vertices, "Margem " + key)
	return errors == 0

func inspect_detail() -> bool:
	require(forest.get_child_count() == 50, "Quantidade de setores")
	var pines := 0
	var firs := 0
	for i in forest.get_child_count():
		var sector := forest.get_child(i)
		var data: Dictionary = Forest.GROVE.sectors[i]
		pines += data.crown.size() / 16
		firs += data.fir.size() / 16 if data.has("fir") else 0
		var tree_count: int = sector.get_node("pinheiros").multimesh.instance_count
		require(tree_count * 16 == data.crown.size(),"Buffer de pinheiros divergente")
	require(pines == 1316 and firs == 506,"Mistura de copas entre espécies")
	supplemental.native_pines = pines
	supplemental.young_firs = firs
	for detailed in [true,false]:
		var last := 0
		for quality in ["low","medium","high"]:
			var total := 0
			for s in range(0,track.length,2):
				var state := {"ride":{"s":s},"quality":quality,"detailed":detailed}
				forest.update_view(state,s/30.0,1.0/60.0)
				var count := 0
				for sector in forest.get_children():
					if not sector.visible:
						continue
					for node in sector.get_children():
						if not node.visible:
							continue
						if (node.name.begins_with("base_") and detailed) or (node.name.begins_with("tripo_") and not detailed):
							push_error("Mistura dos dois modos no setor %s" % sector.name)
							return false
						if node is MultiMeshInstance3D:
							count += node.multimesh.instance_count
							total += (node.multimesh.mesh.surface_get_array_index_len(0)/3)*node.multimesh.instance_count
						else:
							total += node.mesh.surface_get_array_index_len(0)/3
				require(count > 100,"Trecho sem árvores")
			require(total > last,"Ordem dos níveis de detalhe")
			last = total
	return errors == 0

func inspect_signs() -> bool:
	require(Forest.COURSE.prints.size() == 2, "Impressões dos arcos ausentes")
	for paint: Texture2D in Forest.COURSE.prints:
		require(paint.get_width() == 2036 and paint.get_image().has_mipmaps(),"Textura do pórtico sem redução de detalhe")
	var ribbons := 0
	var flags := 0
	var finish := 0
	var worst := INF
	for mesh: ArrayMesh in Forest.COURSE.signs:
		var data := mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var pos: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
		for i in range(0,uv.size(),4):
			var row := uv[i].y * 2048
			if colors[i+1].g > 0.9:
				flags += 1
			if row >= 1320.0 and row < 1620.0:
				ribbons += 1
				for j in 7:
					var pt := pos[i].lerp(pos[i+1],j / 6.0)
					var hit := floor_mesh.intersect_ray(pt + HEIGHT, Vector3.DOWN)
					if hit.is_empty():
						return false
					worst = minf(worst,pt.y - hit.position.y)
			elif mesh == Forest.COURSE.signs[0] and i < 40 * 4:
				finish += 1
				for j in 4:
					var pt := pos[i+j]
					var hit := floor_mesh.intersect_ray(pt + HEIGHT,Vector3.DOWN)
					if hit.is_empty() or absf(pt.y - hit.position.y - 0.009) > 0.001:
						push_error("Desnível na faixa quadriculada")
						return false
	require(ribbons == 2400 and worst > 0.018,"Fitas soltas ou enterradas")
	require(flags == 60 * 8 and finish == 40,"Bandeiras e faixa de chegada incompletas")
	supplemental.ribbon_segments = ribbons
	supplemental.flags = int(flags / 8)
	supplemental.min_ribbon_height_m = worst
	supplemental.checkered_tiles = finish
	return errors == 0

func inspect_branches() -> bool:
	var distance := INF
	var intrusions := 0
	var samples := 0
	# The extra pine fronds use the same matrices as the Tripo pine. Native
	# canopies and young firs share the adjusted buffer with their trunks.
	for kind: String in ["crown","fir","needles"]:
		var points: PackedVector3Array = forest._models[kind].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var key := "tripo_pine" if kind == "needles" else kind
		var stride := 12 if kind == "needles" else 16
		for sector: Dictionary in Forest.GROVE.sectors:
			if not sector.has(key):
				continue
			var data: PackedFloat32Array = sector[key]
			for i in range(0,data.size(),stride):
				var tf := pose(data,i)
				for p in tf * points:
					var hit := floor_mesh.intersect_ray(p + HEIGHT,Vector3.DOWN)
					if hit.is_empty():
						continue
					var h: float = p.y - hit.position.y
					if h < 0.19 or h > 6.5:
						continue
					var coord := road_coords(hit)
					if h > thresholds[posmod(floori(coord.y),track.length)]:
						continue
					samples += 1
					distance = minf(distance,coord.z)
					if coord.z < 0.0:
						if intrusions < 4:
							print("Galho: ",kind," ",coord," H ",h," origem ",tf.origin)
						intrusions += 1
	require(samples > 0 and intrusions == 0,"Galhos atravessam a pista")
	supplemental.frond_margin_m = distance
	supplemental.frond_samples = samples
	supplemental.frond_encroachments = intrusions
	return errors == 0

func verify() -> bool:
	if not build_ground() or not inspect_detail() or not inspect_models():
		return false
	return inspect_signs() and inspect_branches() and errors == 0 and readings.size() == track.checkpoints.size()
