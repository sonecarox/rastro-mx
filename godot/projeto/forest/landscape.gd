@tool
extends Node3D

const Ocean = preload("res://forest/ocean.gd")
const Nature = preload("res://forest/landscape_data.gd")
var _sea: MeshInstance3D
var _world: Nature
var _animated: Array[ShaderMaterial] = []
var _windmills: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _boats: Array[Node3D] = []
var _scales: Array[GeometryInstance3D] = []
var _basic: Array[Node3D] = []
var _full: Array[Node3D] = []
var _last_mode := -1
var _quality := -1

func setup(track,models: Dictionary) -> void:
	var path := "res://forest/landscape_%d.res" % track.stage
	if ResourceLoader.exists(path):
		_world = load(path) as Nature
		for i in _world.tiles.size():
			var tile := Node3D.new()
			tile.name = "Setor_%04d" % (i * 40)
			add_child(tile)
			for key: String in _world.tiles[i]:
				var spec: Dictionary = _world.families[key]
				var buffer: PackedFloat32Array = _world.tiles[i][key]
				if buffer.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = spec.colors
				mm.mesh = spec.mesh if spec.mesh else models[key]
				mm.instance_count = buffer.size() / (16 if mm.use_colors else 12)
				mm.buffer = buffer
				var batch := MultiMeshInstance3D.new()
				batch.name = key
				batch.multimesh = mm
				_install(tile, batch, spec)
				if spec.get("lod") != null:
					var compact := MultiMesh.new()
					compact.transform_format = MultiMesh.TRANSFORM_3D
					compact.use_colors = mm.use_colors
					compact.mesh = spec.lod
					compact.instance_count = mm.instance_count
					compact.buffer = buffer
					var distant := MultiMeshInstance3D.new()
					distant.name = key+"_longe"
					distant.multimesh = compact
					_install(tile,distant,spec)
					distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					batch.set_meta("range_m",89.0)
					batch.visibility_range_end_margin = 4.0
					distant.set_meta("begin",89.0)
					distant.visibility_range_begin_margin = 4.0
		for spec in _world.landmarks:
			var item := MeshInstance3D.new()
			item.mesh = spec.mesh
			item.name = spec.name
			item.transform = spec.transform
			_install(self, item, spec)
			if spec.get("movement") == "windmill":
				_windmills.append(item)
			elif spec.get("movement") == "beacon":
				_lamps.append(item)
			elif spec.get("movement") == "anchor":
				_boats.append(item)
	if track.stage == 2:
		_sea = Ocean.new()
		add_child(_sea)
		if _world and _world.ocean_grid:
			_sea.setup(_world.ocean_grid,_world.waves)
		else:
			_sea.setup(Ocean.grid(Ocean.coastline(track)),Ocean.ripple_map())

func _install(container: Node, node: GeometryInstance3D, spec: Dictionary) -> void:
	var material := spec.material as Material
	if material:
		node.material_override = material
		if material is ShaderMaterial and material.has_meta("animated") and material not in _animated:
			_animated.append(material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if spec.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.extra_cull_margin = 0.65
	if spec.range_m > 0.0:
		node.set_meta("range_m",spec.range_m)
		node.visibility_range_end_margin = minf(16.0, spec.range_m * 0.125)
		_scales.append(node)
	if spec.mode == "basic":
		_basic.append(node)
	elif spec.mode == "detail":
		_full.append(node)
	container.add_child(node)

func update_view(v: Dictionary, t: float, dt: float) -> void:
	if _sea:
		_sea.update_view(v,t,dt)
	for mat in _animated:
		mat.set_shader_parameter("seconds",t)
	for rotor in _windmills:
		rotor.rotation.z = -0.95 * t
	for lamp in _lamps:
		lamp.rotation.y = 0.73 * t
	for boat in _boats:
		if not boat.visible:
			continue
		var p := Vector2(boat.position.x,boat.position.z)
		var height := _tide(p,t)
		var dx := _tide(p+Vector2(2,0),t)-_tide(p-Vector2(2,0),t)
		var dz := _tide(p+Vector2(0,2),t)-_tide(p-Vector2(0,2),t)
		boat.position.y = 0.71*height
		var heading := boat.rotation.y
		boat.rotation.x = -0.092*(dx*sin(heading)+dz*cos(heading))
		boat.rotation.z = 0.069*(dx*cos(heading)-dz*sin(heading))
	var mode := 1 if v.detailed else 0
	if mode != _last_mode:
		_last_mode = mode
		for node in _basic:
			node.visible = mode == 0
		for node in _full:
			node.visible = mode == 1
	var level := 2 if v.quality == "high" else (1 if v.quality == "medium" else 0)
	if _quality != level:
		_quality = level
		var factor := 1.0 if level == 2 else (0.81 if level == 1 else 0.61)
		for node in _scales:
			var distance: float = node.get_meta("range_m")
			node.visibility_range_end = distance * factor
			if node.has_meta("begin"):
				node.visibility_range_begin = float(node.get_meta("begin"))*factor

# Mesmas quatro ondas do mar aberto em ocean.gdshader. O casco amortece
# a ondulação curta e a diferença de altura entre os pontos de apoio.
func _tide(p: Vector2,t: float) -> float:
	var a := sin((p.x*0.997+0.997*sin(p.y*0.18)+p.y*0.071-t*3.75)*TAU/11.7)
	var b := sin((p.x*0.94-p.y*0.34-t*2.3)*TAU/7.8)
	var c := sin((p.x*0.668+p.y*0.744-t*1.65)*TAU/5.4)
	var d := sin((p.x*0.835-p.y*0.55-t*5.4)*TAU/25.1)
	return 0.39*a*(1.0+0.155*a)+0.21*b*(1.0+0.155*b)+0.09*c*(1.0+0.155*c)+0.32*d*(1.0+0.155*d)
