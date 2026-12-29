@tool
extends Node3D
## Vegetação e sinalização da Serra da Neblina. Os dados de cada setor são
## estáticos. Só há troca de malha, sombras e visibilidade durante a corrida.
## O solo lê a oclusão das raízes e pedras em res://forest/contacts.res.

const GROVE := preload("res://forest/grove.res")
const COURSE := preload("res://forest/course.res")
const FLORA := preload("res://forest/flora.webp")
const GRAPHICS := preload("res://forest/course.webp")
const BARK := preload("res://textures/pine_bark_Diffuse.jpg")
const ROCK := preload("res://textures/mossy_rock_Diffuse.jpg")
const FOLIAGE := preload("res://forest/foliage.gdshader")
const VINYL := preload("res://forest/course.gdshader")
const SURFACE := preload("res://forest/surface.gdshader")
const Needles = preload("res://forest/needles.gd")
const Landscape = preload("res://forest/landscape.gd")
const Arena = preload("res://arena/arena.gd")
const MODELS := {
	"tripo_pine": preload("res://assets/tripo/pine.glb"),
	"tripo_fern": preload("res://assets/tripo/fern.glb"),
	"tripo_log": preload("res://assets/tripo/log.glb"),
	"tripo_rock": preload("res://assets/tripo/rock.glb"),
	"tripo_gate": preload("res://assets/tripo/gate.glb")
}

enum View { BOTH, DETAILED, BASIC }

const STEP := 40.0
const GATE_LAYER := 1 << 18
# Distância à borda mais próxima do setor para baixa, média e alta.
const ALWAYS := Vector3.ZERO
const TREES := Vector3(34, 54, 81)
const HILLS := Vector3(0, 28, 49)
const BACKDROP := Vector3(104, 129, 151)
const OPEN_VIEW := Vector3(174, 235, 293)
const SMALL := Vector3(28, 44, 62)
const THICKETS := Vector3(55, 75, 88)
const GRASS := Vector3(0, 24, 44)
const LITTER := Vector3(0, 14, 28)
const NEAR := Vector3(4, 13, 26)
const NEAR_HILLS := Vector3(0, 0, 8)

class Layer:
	var node: GeometryInstance3D
	var display: int
	var begin: Vector3
	var end: Vector3
	var swap_at: Vector3
	var casts: bool
	var cutout: bool
	var full: Mesh
	var compact: Mesh

	func apply(gap: float, level: int, mode: int) -> void:
		var enabled := (display == View.BOTH or display == mode) and gap >= begin[level] and gap < end[level]
		if node.visible != enabled:
			node.visible = enabled
		if not enabled:
			return
		if compact != null:
			var mm := (node as MultiMeshInstance3D).multimesh
			var target := full if gap < swap_at[level] else compact
			if mm.mesh != target:
				mm.mesh = target
		var shadow := casts and gap < 50.0 and (level > 0 or not cutout)
		var flag := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if node.cast_shadow != flag:
			node.cast_shadow = flag

class Sector:
	var center: float
	var point: Vector2
	var root: Node3D
	var layers: Array[Layer] = []

	func add(node: GeometryInstance3D, display: int, end: Vector3, casts: bool, begin := Vector3.ZERO) -> Layer:
		var layer := Layer.new()
		layer.node = node
		layer.display = display
		layer.begin = begin
		layer.end = end
		layer.casts = casts
		layer.cutout = node.material_override is ShaderMaterial and node.material_override.shader == FOLIAGE
		node.visible = false
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.extra_cull_margin = 0.18
		root.add_child(node)
		layers.append(layer)
		return layer

var _sectors: Array[Sector] = []
var _models := {}
var _mats := {}
var _animated: Array[ShaderMaterial] = []
var _lap := 0.0
var _last_s := -INF
var _last_detail := -1
var _last_level := -1
var _stage := 0
var _land: Node3D
var _position := Vector2.INF

func _surface(map: Texture2D, tint: Color, rough: float, bump: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	if map:
		mat.set_shader_parameter("surface_map", map)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("wet_roughness", rough)
	mat.set_shader_parameter("bump", bump)
	return mat

func _foliage(amount: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("atlas", FLORA)
	mat.set_shader_parameter("breeze", amount)
	_animated.append(mat)
	return mat

func _catalogue() -> void:
	for kind: String in MODELS:
		# The packed Tripo props each contain one mesh in its source axes.
		# Their ground offsets and metric scales are in the instance buffers.
		var scene: Node3D = MODELS[kind].instantiate()
		var part := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_models[kind] = part.mesh
		scene.free()
	var course := ShaderMaterial.new()
	course.shader = VINYL
	course.set_shader_parameter("atlas", GRAPHICS)
	course.set_shader_parameter("reflective", 0.31 if _stage == 3 else 0.0)
	_animated.append(course)
	_mats = {
		"course": course,
		"trees": _foliage(0.091),
		"grass": _foliage(0.024),
		"wood": _surface(BARK, Color("c7b9ac"), 0.62, 0.044),
		"moss": _surface(ROCK, Color.WHITE, 0.54, 0.037),
		"litter": _surface(null, Color.WHITE, 0.46, 0.0),
		"base_bark": _surface(null, Color("644e3f"), 0.83, 0.0),
		"base_leaves": _surface(null, Color("415740"), 0.92, 0.0)
	}
	for kind: String in GROVE.prototypes:
		_models[kind] = GROVE.prototypes[kind]
	_models.needles = Needles.new().build(_models.tripo_pine)
	_models["base_bark"] = _proxy(0.126, 0.32, 16.0, 7.52, 5)
	_models["base_leaves"] = _proxy(0.61, 3.42, 12.1, 11.2, 6)

func _proxy(top: float, base: float, height: float, center: float, sides: int) -> Mesh:
	var shape := CylinderMesh.new()
	shape.radial_segments = sides
	shape.rings = 0
	shape.height = height
	shape.top_radius = top
	shape.bottom_radius = base
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(points.size())
	for i in points.size():
		var k := 0.42 + 0.16 * (points[i].y / height + 0.5)
		colors[i] = Color(k, k, k)
		points[i].y += center
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _batch(sector: Sector, label: String, data: PackedFloat32Array, geometry: String, mat: String,
			end: Vector3, shadow: bool, begin := ALWAYS, mode := View.DETAILED, lod := "") -> void:
	if data.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not mat.is_empty() and geometry != "needles"
	mm.mesh = _models[geometry]
	mm.instance_count = data.size() / (16 if mm.use_colors else 12)
	mm.buffer = data
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mm
	if not mat.is_empty():
		node.material_override = _mats[mat]
	var layer := sector.add(node, mode, end, shadow, begin)
	if not lod.is_empty():
		layer.full = mm.mesh
		layer.compact = _models[lod]
		layer.swap_at = NEAR_HILLS if end == HILLS else NEAR

func _print_gate(node: MeshInstance3D, finish: bool) -> void:
	# Projetar na lona mantém as rugas e evita duas superfícies coplanares.
	# A camada adicional reserva a tinta ao arco, mesmo perto dos galhos.
	node.layers |= GATE_LAYER
	var print_mark := Decal.new()
	print_mark.name = "Quadriculado" if finish else "Setas"
	print_mark.cull_mask = GATE_LAYER
	print_mark.texture_albedo = COURSE.prints[0 if finish else 1]
	print_mark.size = Vector3(0.655, 0.129, 0.079)
	print_mark.position = Vector3(0.070, 0.700, 0.0)
	print_mark.basis = Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
	print_mark.normal_fade = 0.34
	print_mark.upper_fade = 0.25
	print_mark.lower_fade = 0.25
	print_mark.distance_fade_enabled = true
	print_mark.distance_fade_begin = 62.0
	print_mark.distance_fade_length = 20.0
	node.add_child(print_mark)

func _signs(sector: Sector, label: String, mesh: Mesh, mode: int, gate := Transform3D.IDENTITY) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	if gate == Transform3D.IDENTITY:
		node.material_override = _mats.course
	else:
		node.transform = gate
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			_print_gate(node, sector.center < STEP)
	sector.add(node, mode, BACKDROP if _stage == 0 else OPEN_VIEW, true)

func _populate(sector: Sector, data: Dictionary) -> void:
	for kind: String in ["tripo_pine", "tripo_fern", "tripo_rock", "tripo_log"]:
		if data.has(kind):
			_batch(sector, kind, data[kind], kind, "", TREES if kind == "tripo_pine" else SMALL, true)
	_batch(sector, "agulhas", data.tripo_pine, "needles", "trees", TREES, false)
	# Packed arrays read through Dictionary still reference the resource.
	# Append only to our private copy, including when re-entering a scene.
	var row: PackedFloat32Array = data.crown.duplicate()
	row.append_array(data.get("fir", PackedFloat32Array()))
	_batch(sector, "troncos", row, "stem", "wood", TREES, true, ALWAYS, View.DETAILED, "stem_lod")
	_batch(sector, "pinheiros", data.crown, "crown", "trees", TREES, true, ALWAYS, View.DETAILED, "crown_lod")
	if data.has("fir"):
		_batch(sector, "abetos", data.fir, "fir", "trees", TREES, true, ALWAYS, View.DETAILED, "fir_lod")
	_batch(sector, "troncos_encosta", data.hills, "stem", "wood", HILLS, true, ALWAYS, View.DETAILED, "stem_lod")
	_batch(sector, "copas_encosta", data.hills, "fir", "trees", HILLS, true, ALWAYS, View.DETAILED, "fir_lod")

	# The same trees continue into the mist as three crossed, textured panels.
	row.append_array(data.sky_pine)
	_batch(sector, "copa_distante", row, "skyline", "trees", BACKDROP, false, TREES)
	_batch(sector, "encosta_distante", data.hills, "skyline", "trees", BACKDROP, false, HILLS)
	_batch(sector, "serra", data.distant, "skyline", "trees", BACKDROP, false)
	_batch(sector, "pedras", data.rock, "rock", "moss", SMALL, true)
	if data.has("log"):
		_batch(sector, "madeira", data.log, "log", "wood", SMALL, true)
	_batch(sector, "samambaias", data.fern, "fern", "grass", SMALL, false)
	_batch(sector, "arbustos", data.bush, "bush", "grass", THICKETS, true)
	_batch(sector, "capim", data.grass, "grass", "grass", SMALL, false)
	_batch(sector, "junco", data.sedge, "grass", "grass", GRASS, false)
	_batch(sector, "folhas", data.leaf, "leaf", "litter", LITTER, false)

	row.append_array(data.hills)
	row.append_array(data.distant)
	_batch(sector, "base_troncos", row, "base_bark", "base_bark", BACKDROP, true, ALWAYS, View.BASIC)
	_batch(sector, "base_copas", row, "base_leaves", "base_leaves", BACKDROP, true, ALWAYS, View.BASIC)

func setup(track) -> void:
	_lap = float(track.length)
	_stage = track.stage
	_catalogue()
	var course: Resource = COURSE if _stage == 0 else load("res://forest/course_%d.res" % _stage)
	for i in course.signs.size():
		var sector := Sector.new()
		sector.center = STEP * (i + 0.5)
		var p: Dictionary = track.sample(sector.center)
		sector.point = Vector2(p.x,p.z)
		sector.root = Node3D.new()
		sector.root.name = "Bosque_%04d" % int(STEP * i)
		sector.root.visible = false
		add_child(sector.root)
		_sectors.append(sector)
		_signs(sector, "balizamento", course.signs[i], View.BOTH)
		for j in track.checkpoints.size():
			if floori(track.checkpoints[j] / STEP) != i:
				continue
			_signs(sector, "placas", course.plates[j], View.DETAILED)
			_signs(sector, "tripo_gate", _models.tripo_gate, View.DETAILED, course.gates[j])
			_signs(sector, "base_arco", course.basics[j], View.BASIC)
		if _stage == 0:
			_populate(sector, GROVE.sectors[i])
	if _stage > 0:
		_land = Arena.new() if _stage == 3 else Landscape.new()
		_land.name = ["Serra", "Fazendas", "Praia", "Pedreira"][_stage]
		add_child(_land)
		if _stage == 3:
			_land.setup(track)
		else:
			_land.setup(track,_models)
	_refresh(0.0, 2, View.DETAILED)

func _refresh(s: float, level: int, mode: int) -> void:
	if absf(s - _last_s) < 1.0 and _last_level == level and mode == _last_detail:
		return
	_last_s = s
	_last_level = level
	_last_detail = mode
	for sector in _sectors:
		var span := absf(sector.center - s)
		var gap := maxf(0.0, minf(span, _lap - span) - STEP * 0.5)
		if _stage > 0 and _position.is_finite():
			gap = minf(gap, maxf(0.0, _position.distance_to(sector.point) - STEP * 0.5))
		var active := gap < (BACKDROP[level] if _stage == 0 else OPEN_VIEW[level])
		if sector.root.visible != active:
			sector.root.visible = active
		if active:
			for layer in sector.layers:
				layer.apply(gap, level, mode)

func update_view(v: Dictionary, t: float, _dt: float) -> void:
	if _land:
		if v.ride.has("x") and v.ride.has("z"):
			_position = Vector2(v.ride.x,v.ride.z)
		_land.update_view(v,t,_dt)
	for mat in _animated:
		mat.set_shader_parameter("seconds", t)
	var level := 2 if v.quality == "high" else (1 if v.quality == "medium" else 0)
	var mode := View.DETAILED if v.detailed else View.BASIC
	_refresh(fposmod(v.ride.s, _lap), level, mode)
