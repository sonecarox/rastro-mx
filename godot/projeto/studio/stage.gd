extends TextureRect
## Cada bancada tem o próprio mundo 3D, livre da neblina da pista. Os dois
## enquadramentos usam a mesma distância, altura, lente e curva de exposição.

const Bike := preload("res://bike/bike.gd")
const SOFTBOXES := preload("res://studio/softboxes.gdshader")
const MESH_SHADER := preload("res://studio/mesh.gdshader")
const FLOOR_SHADER := preload("res://studio/floor.gdshader")
const AIM := 0.646
const LENS := 20.0

var viewport := SubViewport.new()
var camera := Camera3D.new()
var model: Node3D
var stats: Dictionary = {}
var guide: Dictionary = {}
var _wire_model: MeshInstance3D
var _originals: Array[MeshInstance3D] = []

func setup(is_tripo: bool) -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_DRAG
	expand_mode = EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stretch_mode = STRETCH_SCALE
	viewport.name = "Bancada"
	viewport.own_world_3d = true
	viewport.size = Vector2i(1160,800)
	viewport.transparent_bg = false
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	texture = viewport.get_texture()
	_lighting()
	camera.name = "Objetiva"
	camera.near = 0.05
	camera.far = 80.0
	camera.current = true
	viewport.add_child(camera)
	model = Bike.studio_bike(is_tripo)
	viewport.add_child(model)
	_measure()
	pose(0.34,0.047,1.0,4.8)

func _lighting() -> void:
	var lamp := ShaderMaterial.new()
	lamp.shader = SOFTBOXES
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.sky_material = lamp
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env := Environment.new()
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c6c2ba")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.84
	env.ambient_light_color = Color("e5e1db")
	env.ambient_light_energy = 0.68
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86
	env.tonemap_white = 5.0
	env.ssao_enabled = true
	env.ssao_radius = 0.27
	env.ssao_intensity = 1.65
	env.ssao_power = 1.7
	env.ssao_light_affect = 0.75
	var studio := WorldEnvironment.new()
	studio.environment = env
	viewport.add_child(studio)
	_lamp(Vector3(-1.65,6,-1.36),Color("fff6eb"),0.92,true)
	_lamp(Vector3(3.2,2.8,-1),Color("e6f0ff"),0.38,false)
	_lamp(Vector3(0.3,2.1,4),Color("fff9e9"),0.56,false)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = FLOOR_SHADER
	floor_mat.set_shader_parameter("paper",env.background_color)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(150,150)
	floor_mesh.material = floor_mat
	var base := MeshInstance3D.new()
	base.mesh = floor_mesh
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.position.y = -0.003
	viewport.add_child(base)

func _lamp(pos: Vector3, tint: Color, power: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = power
	light.light_specular = 0.6
	light.shadow_enabled = shadows
	light.shadow_blur = 2.75
	light.shadow_opacity = 0.84
	light.shadow_normal_bias = 0.35
	light.shadow_bias = 0.04
	light.directional_shadow_max_distance = 12.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	viewport.add_child(light)
	light.look_at_from_position(pos, Vector3.ZERO, Vector3.UP)

func _measure() -> void:
	var materials := {}
	var maps := {}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var triangles := 0
	for child in model.find_children("*","MeshInstance3D",true,false):
		var part := child as MeshInstance3D
		if not part.is_visible_in_tree() or part.mesh == null:
			continue
		_originals.append(part)
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i)
			if mat is BaseMaterial3D:
				materials[mat.get_instance_id()] = true
				if mat.albedo_texture: maps["cor"] = true
				if mat.normal_texture: maps["normal"] = true
				if mat.roughness_texture: maps["rugosidade"] = true
				if mat.metallic_texture: maps["metal"] = true
			var arr := part.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var total: int = arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else verts.size()
			triangles += total / 3
			var tr := part.global_transform
			for vert: Vector3 in verts:
				var p := tr * vert
				lo = lo.min(p)
				hi = hi.max(p)
				var r := ceili(100.0 * sqrt(p.x*p.x+p.z*p.z))
				var h := p.y - AIM
				var extent: Vector2 = guide.get(r,Vector2(h,h))
				guide[r] = Vector2(minf(extent.x,h),maxf(extent.y,h))
	stats = {"size":hi-lo, "parts":_originals.size(), "materials":materials.size(),
		"maps":", ".join(maps.keys()), "triangles":triangles}

func fit(pitch: float) -> float:
	var ty := 1.0 / (tan(deg_to_rad(LENS * 0.5)) * 0.949)
	var tx := ty / (float(viewport.size.x)/viewport.size.y)
	var c := cos(pitch)
	var s := sin(pitch)
	var wide := sqrt(c*c+tx*tx)
	var dist := 1.5
	for key: int in guide:
		var r := key * 0.01
		var p: Vector2 = guide[key]
		dist = maxf(dist,wide*r + (p.x if s < 0.0 else p.y)*s)
		dist = maxf(dist,absf(c-s*ty)*r + p.y*(s+c*ty))
		dist = maxf(dist,absf(c+s*ty)*r + p.x*(s-c*ty))
	return dist

func pose(angle: float, pitch: float, zoom: float, distance: float) -> void:
	var radius := cos(pitch) * distance
	var eye := Vector3(radius*cos(angle), AIM+sin(pitch)*distance, -radius*sin(angle))
	camera.fov = rad_to_deg(2.0*atan(tan(deg_to_rad(LENS*0.5))/zoom))
	camera.look_at_from_position(eye, Vector3.UP * AIM, Vector3.UP)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func set_wire(enabled: bool) -> void:
	if enabled and not _wire_model:
		_create_wire_mesh()
	model.visible = not enabled
	if _wire_model != null:
		_wire_model.visible = enabled

func _create_wire_mesh() -> void:
	# Desindexa só uma vez, usando os vértices reais para coordenadas baricêntricas.
	var count: int = stats.triangles * 3
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var weights := PackedColorArray()
	positions.resize(count)
	normals.resize(count)
	weights.resize(count)
	var bary := [Color.RED,Color.GREEN,Color.BLUE]
	var cursor := 0
	for part: MeshInstance3D in _originals:
		var tr := part.global_transform
		var nt := tr.basis.inverse().transposed()
		for i in part.mesh.get_surface_count():
			var arr := part.mesh.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var faces: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for j in (faces.size() if not faces.is_empty() else verts.size()):
				var ix := faces[j] if not faces.is_empty() else j
				positions[cursor] = tr * verts[ix]
				normals[cursor] = (nt * norms[ix]).normalized()
				weights[cursor] = bary[j % 3]
				cursor += 1
	var attributes: Array = []
	attributes.resize(Mesh.ARRAY_MAX)
	attributes[Mesh.ARRAY_VERTEX] = positions
	attributes[Mesh.ARRAY_NORMAL] = normals
	attributes[Mesh.ARRAY_COLOR] = weights
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attributes)
	var wire_material := ShaderMaterial.new()
	wire_material.shader = MESH_SHADER
	_wire_model = MeshInstance3D.new()
	_wire_model.mesh = shape
	_wire_model.material_override = wire_material
	viewport.add_child(_wire_model)
