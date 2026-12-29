@tool
extends RefCounted
## Composição determinística das duas pistas abertas do campeonato.
## As bases usam a interseção com os triângulos do mesmo terreno do jogo.

const Circuit = preload("res://track/circuit.gd")
const Nature = preload("res://forest/landscape_data.gd")
const Ocean = preload("res://forest/ocean.gd")
const Kit = preload("res://forest/crafts.gd")
const Buildings = preload("res://forest/buildings.gd")
const Ridges = preload("res://forest/ridges.gd")
const Canopy = preload("res://forest/canopy.gd")
const TREE := preload("res://forest/canopy.gdshader")
const GREEN := preload("res://forest/foliage.gdshader")
const FLORA := preload("res://forest/flora.webp")
const GROVE := preload("res://forest/grove.res")
const PALM := preload("res://textures/copa/palm_tree_bark_Diffuse.jpg")
const MODELS := ["tripo_fern","tripo_log","tripo_rock"]
const WALLS := preload("res://forest/masonry.gdshader")
const RANGES := preload("res://forest/ridges.gdshader")
const PINE := preload("res://textures/pine_bark_Diffuse.jpg")
const STRAW := preload("res://textures/copa/withered_grass_Diffuse.jpg")
const WALL := preload("res://textures/copa/quarry_wall_Diffuse.jpg")
const WALL_N := preload("res://textures/copa/quarry_wall_nor_gl.jpg")
const LATERITE := preload("res://textures/copa/red_laterite_soil_stones_Diffuse.jpg")
const BEACH := preload("res://textures/copa/coast_sand_02_Diffuse.jpg")
const BEACH_N := preload("res://textures/copa/coast_sand_02_nor_gl.jpg")
const SAND := preload("res://textures/copa/sand_02_Diffuse.jpg")
const TILE := 40.0
const UP := Vector3.UP
var data := Nature.new()
var counts := {}
var track: Circuit
var rng := RandomNumberGenerator.new()
var terrain := TriangleMesh.new()
var reservations := PackedVector3Array()
var masonry := ShaderMaterial.new()
var rocks := ShaderMaterial.new()
var dunes := ShaderMaterial.new()
var relief := {}
var plains: bool

func build(circuit: Circuit) -> bool:
	track = circuit
	plains = track.stage == 1
	rng.seed = 748112 + track.stage * 224
	var faces := PackedVector3Array()
	for start in range(0, track.length, 50):
		var tile := load("res://track/stage%d/sector_%04d.res" % [track.stage,start]) as ArrayMesh
		faces.append_array(tile.get_faces())
	if not terrain.create_from_faces(faces):
		push_error("Falha ao preparar a altitude dos cenários")
		return false
	for i in ceili(track.length / TILE):
		data.tiles.append({})
	_materials()
	if plains:
		_valley()
	else:
		_coast()
		data.ocean_grid = Ocean.grid(Ocean.coastline(track))
		data.waves = Ocean.ripple_map()
	_catalogue()
	_landmarks()
	_plant()
	_understory()
	return true

func _materials() -> void:
	masonry.resource_name = "Cal, madeira, telha, aço e vidro"
	masonry.shader = WALLS
	masonry.set_shader_parameter("stone",WALL)
	masonry.set_shader_parameter("grain",PINE)
	masonry.set_shader_parameter("straw",STRAW)
	masonry.set_shader_parameter("yard",LATERITE if plains else BEACH)
	rocks.resource_name = "Laterita da chapada" if plains else "Granito molhado"
	rocks.shader = RANGES
	rocks.set_shader_parameter("wall",WALL)
	rocks.set_shader_parameter("wall_n",WALL_N)
	rocks.set_shader_parameter("strata",LATERITE if plains else BEACH)
	rocks.set_shader_parameter("surface_type",0 if plains else 1)
	if not plains:
		dunes.resource_name = "Areia eólica"
		dunes.shader = RANGES
		dunes.set_shader_parameter("wall",BEACH)
		dunes.set_shader_parameter("wall_n",BEACH_N)
		dunes.set_shader_parameter("strata",SAND)
		dunes.set_shader_parameter("surface_type",2)

func _point(s: float, d: float) -> Vector3:
	var p := track.terrain_sample(s,d)
	return Vector3(p.x,_altitude(p.x,p.z),p.z)

func _altitude(x: float,z: float) -> float:
	var hit := terrain.intersect_ray(Vector3(x,128,z),Vector3.DOWN)
	return -INF if hit.is_empty() else hit.position.y

func _reserve(p: Vector3, radius: float) -> void:
	reservations.append(Vector3(p.x,radius,p.z))

func _occupied(p: Vector3,extra := 0.0) -> bool:
	for item in reservations:
		if (item.x-p.x)*(item.x-p.x)+(item.z-p.z)*(item.z-p.z) < (item.y+extra)*(item.y+extra):
			return true
	return false

func _feature(label: String,mesh: Mesh,material: Material,transform: Transform3D,
		range_m := 0.0, shadow := true, movement := "none",mode := "both") -> void:
	data.landmarks.append({"name":label+"_%03d" % data.landmarks.size(),"mesh":mesh,
		"material":material,"transform":transform,"range_m":range_m,"shadow":shadow,"movement":movement,"mode":mode})

func _range(shape: int, x: float,z: float,base: float,w: float,h: float,d: float,yaw := 0.0, nearby := false) -> void:
	var variant := rng.randi_range(1,4)
	var id := shape * 10 + variant
	if not relief.has(id):
		var count: int = [56,30,32,40,12][shape]
		relief[id] = Ridges.create(shape,variant,count)
	var mesh: ArrayMesh = relief[id]
	var tr := Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(w,h,d)),Vector3(x,base,z))
	var is_sand := shape == Ridges.Form.DUNE
	_feature("Duna" if is_sand else "Rocha",mesh,dunes if is_sand else rocks,tr,0.0,nearby)
	if nearby:
		_reserve(tr.origin,maxf(w,d)*0.77)

func _hill(shape: int,x: float,z: float,w: float,summit: float,d: float,yaw := 0.0) -> void:
	# A forma completa fica fora da margem do percurso, inclusive em
	# pontos que se aproximam do outro ramo de um cotovelo.
	var dist := absf(track.nearest(x,z).d)
	var factor := minf(1.0,(dist-10.5)/(maxf(w,d)*1.24))
	if factor < 0.25:
		return
	var base := -14.0 if plains else -7.0
	if shape == Ridges.Form.DUNE:
		summit = minf(summit, maxf(9.0,0.42*w*factor+3.0))
	_range(shape,x,z,base,w*factor,summit-base,d*factor,yaw,dist < 82.0)

func _lot(p: Vector3,basis: Basis,w: float,d: float) -> Vector2:
	var low := INF
	var high := -INF
	for a in range(-2,3):
		for b in range(-2,3):
			var q := p+basis*Vector3(w*a*0.5,0,d*b*0.5)
			var y := _altitude(q.x,q.z)
			low = minf(low,y)
			high = maxf(high,y)
	return Vector2(low,high)

func _terrace(tf: Transform3D,w: float,d: float) -> void:
	var g := Kit.new()
	var a := w+1.1
	var b := d+1.4
	var v := [Vector3(-a,0.12,b),Vector3(a,0.12,b),Vector3(a,0.12,-b),Vector3(-a,0.12,-b)]
	g.quad(v[0],v[1],v[2],v[3],Color.WHITE,10)
	for i in 4:
		var p: Vector3 = v[i]
		var q: Vector3 = v[(i+1)%4]
		var count := ceili(p.distance_to(q)/1.14)
		var last := Vector3.ZERO
		var boundary := Vector3.ZERO
		for j in count+1:
			var u := p.lerp(q,float(j)/count)
			var distance := 5.4+0.75*sin(u.x+u.z)
			var direction := Vector3(u.x/a,0,u.z/b).normalized()
			var edge := u + direction*distance
			var point := tf*edge
			while absf(track.nearest(point.x,point.z).d) < 9.45 and distance > 0.6:
				distance -= 0.45
				edge = u+direction*distance
				point = tf*edge
			edge.y = minf(-0.4,_altitude(point.x,point.z)-tf.origin.y-0.81)
			if j > 0:
				g.quad(u,last,boundary,edge,Color.WHITE,10)
			last = u
			boundary = edge
	_feature("Terreiro",g.finish("Terreiro"),masonry,tf,0.0,false)

func _house(label: String,mesh: Mesh,x: float,z: float,yaw: float,w: float,d: float) -> Transform3D:
	var basis := Basis(UP,yaw)
	var p := Vector3(x,_altitude(x,z),z)
	var bounds := _lot(p,basis,w,d)
	var score := bounds.y-bounds.x
	if score > 2.9 and w>5.0:
		for a in range(-4,5):
			for b in range(-4,5):
				var q := Vector3(x+2.0*a,0,z+2.0*b)
				if _occupied(q,sqrt(w*w+d*d)) or absf(track.nearest(q.x,q.z).d) < sqrt(w*w+d*d)+12.0:
					continue
				var lot := _lot(q,basis,w,d)
				var cost := lot.y-lot.x+0.12*(absf(a)+absf(b))
				if cost < score:
					p = q
					bounds = lot
					score = cost
	# O alicerce do prédio compensa pequenas diferenças na altura do lote.
	p.y = minf(bounds.x+2.99,bounds.y-0.19)
	print(label," ",p," desnível %.2f m, margem %.1f m" % [bounds.y-bounds.x,absf(track.nearest(p.x,p.z).d)])
	var tf := Transform3D(basis,p)
	_feature(label,mesh,masonry,tf)
	if w > 5.0:
		_terrace(tf,w,d)
	_reserve(p,sqrt(w*w+d*d)+1.3)
	return tf

func _mill(x: float,z: float,yaw: float) -> void:
	var frame := _house("CataVento",Buildings.mill(),x,z,yaw,1.84,1.84)
	var rotor := frame.translated_local(Vector3(0,13.2,1.18))
	_feature("Pas",Buildings.rotor(),masonry,rotor,0.0,true,"windmill")

func _valley() -> void:
	var barn := Buildings.barn()
	var silo := Buildings.silo()
	var house := Buildings.house(false)
	_house("Celeiro",barn,26,-63,-0.9,8.26,5.24)
	_house("Silo",silo,39,-69,-0.88,3.62,3.62)
	_mill(-17,-88,0.34)
	_house("Celeiro",barn,149,-232,-1.91,8.26,5.24)
	_house("Silo",silo,167,-232,-2.05,3.62,3.62)
	_house("Silo",silo,174,-227,-2.05,3.62,3.62)
	_house("Fazenda",house,122,-216,-2.9,5.63,5.88)
	_mill(144,-276,-0.77)
	_house("Fazenda",house,408,-42,1.34,5.63,5.88)
	_house("Celeiro",barn,455,-25,-1.28,8.26,5.24)
	_mill(397,-61,1.39)
	_house("Fazenda",house,168,-105,0.2,5.63,5.88)
	_house("Silo",silo,140,-103,0.28,3.62,3.62)
	_house("Celeiro",barn,85,96,-2.87,8.26,5.24)
	_mill(53,129,2.12)
	for pair in [
		[-106,-92,72,47,96],[-76,-223,96,67,71],[19,-296,117,54,67],[87,-355,64,79,88],
		[183,-398,119,64,86],[288,-417,106,81,73],[376,-393,84,84,67],[481,-342,74,89,103],
		[525,-211,89,59,117],[471,-138,63,46,49],[545,-33,81,57,96],[487,91,61,36,81],
		[381,177,98,56,103],[229,144,84,47,82],[171,251,107,61,93],[23,213,76,48,61],
		[-91,124,89,62,111],[-143,8,79,56,119],[216,-154,59,42,54],[293,-74,62,45,68]
	]:
		_hill(Ridges.Form.MESA,pair[0],pair[1],pair[2],pair[3],pair[4],rng.randf_range(-0.7,0.7))
	for s: float in [78.0,123.0,162.0,193.0,233.0,435.0,489.0,531.0,553.0,578.0,595.0,629.0,678.0,705.0,769.0,878.0,1129.0,1201.0,1402.0,1460.0,1509.0,1533.0,1666.0,1731.0]:
		var side := 1.0 if s in [123.0,489.0,769.0,878.0,1201.0,1402.0,1666.0] else -1.0
		var p := _point(s,side*rng.randf_range(29,47))
		if not p.is_finite() or _occupied(p,15.0):
			continue
		var size := rng.randf_range(14.0,31.0)
		_hill(Ridges.Form.SPLINTER,p.x,p.z,size,p.y+rng.randf_range(9.0,32.0),size*0.81,rng.randf()*TAU)
		for j in 3:
			var q := p+Vector3(rng.randf_range(-14,14),0,rng.randf_range(-14,14))
			_hill(Ridges.Form.SPLINTER,q.x,q.z,size*0.57,p.y+rng.randf_range(4.0,12.0),size*0.4,rng.randf()*TAU)

func _coast() -> void:
	var tower := Vector3(-16.5,6.91,-363.0)
	_range(Ridges.Form.HEADLAND,tower.x,tower.z,-5.1,17.8,12.08,19.2,-0.025,true)
	_feature("Farol",Buildings.tower(),masonry,Transform3D(Basis(UP,0.71),tower))
	_feature("Lente",Buildings.beacon(),masonry,Transform3D(Basis.IDENTITY,tower+UP*33.71),0.0,false,"beacon")
	var home := Buildings.house(true)
	_house("CasaDoFaroleiro",home,29,-400,0.42,5.63,5.88)
	_house("Vila",home,456, -390,-3.02,5.63,5.88)
	_house("Vila",home,440,-385,-3.04,5.63,5.88)
	_house("Vila",home,421,-389,2.78,5.63,5.88)
	_house("Rancho",home,366,69,1.4,5.63,5.88)
	_house("Rancho",home,373,48,1.38,5.63,5.88)
	for i in 32:
		var z := rng.randf_range(-436,-329)
		var x := rng.randf_range(-55,-24.4)
		var r := rng.randf_range(2.1,7.38)
		_range(Ridges.Form.BOULDER,x,z,-2.95,r,3.1+r*0.54,r*1.27,rng.randf()*TAU,true)
	for pair in [[-153,-494,76,28,81],[-105,-478,59,18,39],[-161,169,77,36,73],[-194,256,68,28,46],[-98,140,47,17,41]]:
		_hill(Ridges.Form.SPLINTER,pair[0],pair[1],pair[2],pair[3],pair[4],rng.randf_range(-1.0,1.0))
	for i in range(0,track.length,29):
		for side: float in [-1.0,1.0]:
			if side < 0.0 and (i < 423 or i > 2091):
				continue
			var s := i + rng.randf_range(-7.0,7.0)
			var point := _point(s,side*rng.randf_range(52.0,71.0))
			if not point.is_finite() or point.x < 16.0 or _occupied(point,22.0):
				continue
			var r := rng.randf_range(41,77)
			var summit := maxf(14.0,point.y+rng.randf_range(4.2,17.9))
			_hill(Ridges.Form.DUNE,point.x,point.z,r,summit,r*0.76,rng.randf_range(-0.45,0.82))
	for pair in [
		[92,-518,91,21,102],[217,-544,124,35,115],[327,-523,114,27,91],
		[447,-547,102,41,117],[582,-439,89,36,116],[623,-299,96,29,108],
		[557,-147,103,24,131],[511,-41,104,34,109],[475,99,87,26,77],
		[380,218,111,24,139],[249,201,101,31,92],[145,164,72,23,85],
		[107,-47,97,31,92],[112,-185,109,29,118],[179,-317,100,33,99],[374,-305,116,30,117]
	]:
		_hill(Ridges.Form.DUNE,pair[0],pair[1],pair[2],pair[3],pair[4],rng.randf_range(-0.62,0.62))

func _family(key: String,mesh: Mesh,material: Material,range_m: float,shadows: bool,
		mode := "detail",lod: Mesh = null) -> void:
	data.families[key] = {"mesh":mesh,"material":material,"range_m":range_m,"shadow":shadows,
			"colors":material != null,"mode":mode,"lod":lod}
	counts[key] = 0

func _catalogue() -> void:
	var shader := ShaderMaterial.new()
	shader.resource_name = "Folhas do cerrado" if plains else "Folhas de coqueiro"
	shader.shader = TREE
	shader.set_shader_parameter("bark",PINE if plains else PALM)
	shader.set_shader_parameter("leaves",FLORA)
	shader.set_shader_parameter("palm",not plains)
	shader.set_meta("animated",true)
	for i in (2 if plains else 3):
		var key := _tree_key(i)
		var tree := Canopy.new()
		var simplified := Canopy.new()
		var mesh := tree.canopy(i,false) if plains else tree.palm(i,false)
		var lod := simplified.canopy(i,true) if plains else simplified.palm(i,true)
		_family(key,mesh,shader,274.0,true,"detail",lod)
		_family("base_"+key,lod,shader,235.0,true,"basic")
		var radius := 0.0
		for geometry: Mesh in [mesh,lod]:
			for point: Vector3 in geometry.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				radius = maxf(radius,Vector2(point.x,point.z).length())
		data.families[key]["radius"] = radius
	var sprigs := ShaderMaterial.new()
	sprigs.shader = GREEN
	sprigs.resource_name = "Capim" if plains else "Restinga"
	sprigs.set_shader_parameter("atlas",FLORA)
	sprigs.set_shader_parameter("breeze",0.034)
	sprigs.set_meta("animated",true)
	_family("capim",GROVE.prototypes.grass,sprigs,68.0,false)
	_family("arbusto",GROVE.prototypes.bush,sprigs,121.0,true)
	_family("samambaia",GROVE.prototypes.fern,sprigs,74.0,false)
	_family("lajedo",Ridges.create(Ridges.Form.BOULDER,8,10),rocks,116.0,true)
	for key: String in MODELS:
		# O catálogo de Forest fornece as malhas com materiais do próprio GLB.
		# A serialização de PackedScene em modo sem GPU perderia texturas.
		_family(key,null,null,80.0 if key != "tripo_log" else 68.0,true)

func _tree_key(i: int) -> String:
	return ("cerrado_" if plains else "coqueiro_")+str(i)

func _place(key: String,s: float,tf: Transform3D,tint := Color.WHITE) -> void:
	if not tf.origin.is_finite():
		return
	var group: Dictionary = data.tiles[floori(fposmod(s,track.length)/TILE)]
	if not group.has(key):
		group[key] = PackedFloat32Array()
	var buf: PackedFloat32Array = group[key]
	var b := tf.basis
	var p := tf.origin
	buf.append_array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z])
	if data.families[key].colors:
		buf.append_array([tint.r,tint.g,tint.b,1.0])
	counts[key] += 1

func _flat(p: Vector3,yaw: float,w: float,h: float,d: float) -> Transform3D:
	return Transform3D(Basis(UP,yaw).scaled_local(Vector3(w,h,d)),p)

func _tangent(p: Vector3,yaw: float,w: float,h: float,d: float) -> Transform3D:
	var hit := terrain.intersect_ray(p+UP*2.5,Vector3.DOWN)
	var normal: Vector3 = hit.normal if not hit.is_empty() else UP
	if normal.y < 0.0:
		normal = -normal
	if normal.y < 0.74:
		normal = normal.lerp(UP,0.58).normalized()
	var rot := Basis(Quaternion(UP,normal))*Basis(UP,yaw)
	return Transform3D(rot.scaled_local(Vector3(w,h,d)),p)

func _tree(s: float,d: float,scale: float,kind: int,yaw: float,flower := false) -> void:
	var p := _point(s,d)
	if not p.is_finite() or (p.y < 0.84 and not plains) or _occupied(p,2.31*scale):
		return
	var gap := absf(track.nearest(p.x,p.z,s).d)
	if gap < 8.4 + 4.9*scale:
		return
	if not plains and p.x < -9.0 and (s > 16.0 and s < 346.0) and not flower:
		return
	var h := scale*rng.randf_range(0.89,1.26)
	var key := _tree_key(kind)
	# Reserva espaço para a folhagem inclusive na versão distante, em
	# que um cartão sozinho representa três pequenos tufos próximos.
	var w := minf(scale,(gap-7.52)/data.families[key].radius)
	var tf := _flat(p-UP*0.048,yaw,w,h,w)
	var tint := Color.WHITE
	if plains:
		var roll := rng.randf()
		if flower:
			tint = Color("ed981b").lerp(Color("ffcf24"),roll)
		else:
			tint = Color("283310").lerp(Color("626b1c"),roll)
	else:
		tint = Color("a9b692").lerp(Color("ffffd0"),rng.randf_range(0.18,0.98))
	_place(key,s,tf,tint)
	_place("base_"+key,s,tf,tint)
	_reserve(p,scale*(1.75 if plains else 1.28))

func _plant() -> void:
	rng.seed = 726+track.stage
	if plains:
		for item in [[35,-14,0.94,0],[49,17,0.85,1],[62,-22,1.19,1],[90,19,1.13,0],
				[122,14,0.89,1],[274,-18,1.12,0],[310,14,0.86,1],[344,-19,1.18,0],
				[402,15,1.13,1],[533,16,0.98,0],[555,18,1.16,1],[624,-13,0.81,0],
				[712,19,1.12,1],[942,14,0.97,1],[998,-18,1.12,0],[1306,-17,1.31,0],
				[1416,19,1.14,1],[1600,-19,1.14,1],[1712,-16,0.94,0],[1784,15,1.04,1]]:
			_tree(item[0],item[1],item[2],item[3],rng.randf()*TAU,item[0] in [35,90,344,555,942,1306,1600])
	else:
		for item in [[24,14,1.01,0],[28,18,0.78,2],[44,-15,0.89,0],[51,14,1.09,1],
				[76,16,0.88,2],[108,14,1.07,1],[129,18,0.97,0],[143,14,0.83,2],[159,21,1.22,1],
				[197,-15,1.13,2],[234,15,1.09,1],[260,13,0.91,0],[290,18,1.23,2],
				[306,15,1.02,0],[342,13,0.88,1],[374,-15,0.89,1],[406,13,0.94,0],
				[2160,-15,1.03,2],[2191,15,1.17,0]]:
			_tree(item[0],item[1],item[2],item[3],rng.randf_range(-0.93,0.75)+(PI if item[1] > 0 else 0.0),true)
	for i in range(0,track.length,7 if plains else 6):
		for side: float in [-1.0,1.0]:
			if not plains and side < 0.0 and (i<360 or i>2140):
				continue
			var density := 0.53 + 0.17*sin(i*0.046+side) + 0.19*cos(i*0.093-side*0.51)
			if rng.randf() > density:
				continue
			var center := rng.randf_range(13.8,51.0)
			var group := rng.randi_range(1,4)
			var yellow := plains and rng.randf() < 0.112
			for j in group:
				var s := i+rng.randf_range(-5.5,5.5)
				var d := side*clampf(center+rng.randf_range(-8.0,8.0),12.2,52.0)
				var size := rng.randf_range(0.66,1.34)
				var kind := rng.randi_range(0,1 if plains else 2)
				_tree(s,d,size,kind,rng.randf()*TAU,yellow)

func _understory() -> void:
	rng.seed = 731810 + track.stage
	for i in range(0,track.length,2):
		var half: float = track.sample(i).halfWidth
		for side: float in [-1.0,1.0]:
			var coast := not plains and side < 0.0 and (i<360 or i>2140)
			var hot := 0.48+0.26*sin(i*0.124+side*0.58)+0.27*cos(i*0.35-0.4*side)
			var grass := 9 if plains else (2 if coast else 6)
			for j in grass:
				var s := i+rng.randf_range(-2.31,2.31)
				var d := side*(half+2.07+pow(rng.randf(),1.67)*(8.2+hot*5.9))
				var p := _point(s,d)
				if not p.is_finite() or (coast and p.y<1.03):
					continue
				var size := rng.randf_range(0.51,1.26)*(0.64+0.68*hot)
				var tint := Color("b18d42").lerp(Color("ffa845"),rng.randf()) if plains else Color("748641").lerp(Color("a3af68"),rng.randf())
				var tf := _tangent(p-UP*0.021,rng.randf()*TAU,size,size*rng.randf_range(0.62,1.06),size)
				_place("capim",s,tf,tint)
			var bushes := rng.randi_range(0,4) if not coast else rng.randi_range(0,1)
			for j in bushes:
				var s := i+rng.randf_range(-3.4,3.4)
				var d := side*(half+rng.randf_range(3.6,12.5+hot*29.0))
				var p := _point(s,d)
				if not p.is_finite() or (coast and p.y<1.93):
					continue
				var w := rng.randf_range(0.61,2.17)
				var tint := Color("94774c").lerp(Color("657344"),rng.randf()) if plains else Color("537353").lerp(Color("899e6c"),rng.randf())
				_place("arbusto",s,_tangent(p-UP*0.066,rng.randf()*TAU,w,w*rng.randf_range(0.58,1.18),w),tint)
			if rng.randf() < (0.82 if plains else 0.5):
				var r := rng.randf_range(0.12,0.75)
				var d := side*(half+rng.randf_range(2.23,6.24))
				var p := _point(i,d)
				if p.is_finite():
					_place("lajedo",i,_tangent(p-UP*0.39*r,rng.randf()*TAU,r,r*rng.randf_range(0.54,1.33),r*1.12))
			_prop(i,side,half,coast)

func _prop(s: float,side: float,half: float,coast: bool) -> void:
	var roll := rng.randf()
	if roll > (0.39 if plains else (0.132 if coast else 0.47)):
		return
	var d := side*(half+rng.randf_range(3.85,9.9))
	var p := _point(s,d)
	if not p.is_finite() or (coast and p.y<1.2) or _occupied(p,0.25):
		return
	var size := rng.randf_range(1.1,2.44)
	var yaw := rng.randf()*TAU
	if roll < (0.177 if plains else 0.113):
		var r := size*rng.randf_range(0.82,1.21)
		_place("tripo_rock",s,_tangent(p-UP*0.135*r,yaw,r,r,r))
		if rng.randf()<0.53:
			var nearby := _point(s-1.65,d*1.012)
			if nearby.is_finite():
				_place("lajedo",s,_tangent(nearby-UP*0.37,yaw*1.8,0.66,0.85,0.78))
	elif roll < (0.239 if plains else 0.16):
		var r := size+1.56
		_place("tripo_log",s,_tangent(p-UP*0.111*r,yaw,r,r,r))
	else:
		var r := size*0.72
		_place("tripo_fern",s,_tangent(p-UP*0.073*r,yaw,r,r,r))
		for j in 3:
			var leaf := _point(s+rng.randf_range(-1.27,1.27),d+rng.randf_range(-1.0,1.0))
			if leaf.is_finite():
				_place("samambaia",s,_tangent(leaf-UP*0.078,yaw+j,r,r*0.82,r),Color("576334"))

func _landmarks() -> void:
	rng.seed = 9659+track.stage
	if plains:
		for region in [[12,72,11.8],[42,111,-12.6],[151,202,16.2],[244,338,11.57],
				[335,403,-11.9],[675,728,11.8],[831,906,-16.2],[871,941,11.9],
				[934,998,-11.4],[1016,1062,11.24],[1157,1199,-12.61],[1248,1358,-11.42],
				[1411,1437,14.6],[1531,1590,-14.2],[1571,1645,11.8],[1648,1715,-13.71],
				[1715,1770,13.8]]:
			_fence(region[0],region[1],region[2])
		_family("fardo",Buildings.bale(),masonry,141.0,true)
		for lot in [[29,15,5],[56,-17,6],[135,-19,6],[267,14,4],[303,17,4],[360,-18,3],
				[858,-19,6],[905,19,7],[975,16,3],[1022,-16,5],[1121,13,6],[1280,-17,8],
				[1361,-18,5],[1566,16,6],[1634,-18,6],[1693,19,4],[1757,-17,5]]:
			var yaw: float = -track.sample(lot[0]).yaw-signf(lot[1])*0.5*PI
			for i in lot[2]:
				var s: float = lot[0]+i*3.94+rng.randf_range(-0.4,0.4)
				var d: float = lot[1]+signf(lot[1])*rng.randf_range(0.1,5.4)
				var p := _point(s,d)
				if not p.is_finite() or _occupied(p,0.85):
					continue
				var size := rng.randf_range(0.93,1.26)
				_place("fardo",s,_tangent(p,yaw+rng.randf_range(-0.46,0.46),size,size,size))
				_reserve(p,size*0.89)
	else:
		var amber := Buildings.sloop(Buildings.RED)
		var blue := Buildings.sloop(Buildings.TEAL)
		for vessel in [[-83,-124,0.88,0.92],[-134,-179,1.2,1.08],[-92,-261,0.71,0.98],[-181,-327,0.76,1.27],[-113,51,1.9,1.12]]:
			var ship := _flat(Vector3(vessel[0],0.0,vessel[1]),vessel[2],vessel[3],vessel[3],vessel[3])
			_feature("Veleiro",amber if vessel[0] in [-83,-92,-113] else blue,masonry,ship,0.0,false,"anchor","detail")
		# Mirante de madeira e cerca das casas de pescadores.
		for region in [[399,432,-10.77],[811,875,13.8],[1633,1698,14.3],[1791,1826,-13.8],[2063,2101,12.63]]:
			_fence(region[0],region[1],region[2],true)
		for j in 16:
			var a := (0.15+float(j)/16.0*1.88)*PI
			var x := -16.5+11.6*cos(a)
			var z := -363.0+12.6*sin(a)
			var p := Vector3(x,_altitude(x,z),z)
			if not p.is_finite() or absf(track.nearest(x,z).d)<13.0:
				continue
			var size := rng.randf_range(1.65,4.31)
			_range(Ridges.Form.BOULDER,x,z,p.y-1.86,size,1.86+rng.randf_range(1.6,4.13),size*1.31,a,true)

func _fence(start: int,end: int,d: float,coast := false) -> void:
	var g := Kit.new()
	var last := Vector3.INF
	var post_count := ceili((end-start)/3.25)
	var color := Color("cda47b") if not coast else Color("fff2cc")
	var rail := Color("c5854a") if not coast else Color("f6e9bd")
	var cap := Color("f0ce9d") if not coast else Color("15887d")
	for j in post_count+1:
		var s := lerpf(start,end,float(j)/post_count)
		var p := _point(s,d)
		var yaw: float = track.sample(s).yaw
		if not p.is_finite() or absf(track.nearest(p.x,p.z,s).d)<9.81:
			last = Vector3.INF
			continue
		var h := 1.48+0.045*sin(s*0.69)
		var basis := Basis(UP,-yaw)
		g.box(p+UP*(h*0.5-0.26),Vector3(0.176,h+0.52,0.16),color,Kit.TIMBER,basis)
		g.box(p+UP*(h-0.094),Vector3(0.186,0.192,0.17),cap,Kit.TIMBER,basis)
		if last.is_finite():
			for y in [0.52,1.16]:
				g.beam(last+UP*y,p+UP*y,0.117,0.152,rail,Kit.TIMBER)
			if j%9 == 3 or j%9 == 4:
				g.beam(last+UP*0.35,p+UP*1.26,0.087,0.096,color,Kit.TIMBER)
				g.beam(last+UP*1.26,p+UP*0.35,0.087,0.096,color,Kit.TIMBER)
		last = p
	var mesh := g.finish("Mourões e travessas")
	if mesh:
		_feature("Cerca",mesh,masonry,Transform3D.IDENTITY,174.0,true,"none","detail")
