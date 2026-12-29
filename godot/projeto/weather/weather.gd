extends Node3D

# Setup runs after this node and the game camera have entered the scene tree.
# All motion follows the race clock, including pausing and checkpoint resets.
const SKY_SHADER := preload("res://weather/overcast.gdshader")
const DRY_SHADER := preload("res://weather/championship.gdshader")
const MIST_SHADER := preload("res://weather/mist.gdshader")
const RAIN_SHADER := preload("res://weather/rain.gdshader")
const DRIFT_SHADER := preload("res://weather/drift.gdshader")
const SPRAY_SHADER := preload("res://weather/spray.gdshader")
const VISOR_SHADER := preload("res://weather/visor.gdshader")
const VIGNETTE_SHADER := preload("res://weather/vignette.gdshader")
const CLOUD_DOME := preload("res://textures/kloofendal_overcast_puresky_hdri.hdr")
const CANOPY := preload("res://textures/misty_pines_hdri.hdr")
const CAPACITY := 768
const CLOUDS := [null, preload("res://weather/clouds_vale.res"),
	preload("res://weather/clouds_dunas.res"), preload("res://weather/clouds_arena.res")]
const SUNLIGHT := [Vector3(-21,42,-17), Vector3(0.63,0.669,-0.393),
	Vector3(-0.727,0.188,-0.661), Vector3(0.523,0.310,-0.794)]
const SUN_TINT := ["fff1df","ffebce","ffb263","a8c3ff"]
const SUN_ENERGY := [0.86,2.32,3.13,0.50]
const AMBIENT_TINT := ["a0adc2","b1c4dc","bed1eb","96b9ec"]
const AMBIENT_POWER := [1.02,0.91,0.98,0.71]
const SKY_WEIGHT := [0.70,0.71,0.72,0.61]
const HORIZON := ["abbfc3","c9e4ff","ffbf8b","273961"]
const FAR_HAZE := [118.0,373.0,422.0,380.0]
const HAZE_START := [4.0,30.0,41.0,15.0]
const HAZE_CURVE := [2.05,1.92,2.04,1.86]
const ARENA := 3
const COAST := 2
const FOREST := 0

var _camera: Camera3D
var _stage := -1
var _skies: Array[Sky] = []
var _environment := Environment.new()
var _lens := CameraAttributesPractical.new()
var _sun: DirectionalLight3D
var _fog_bank: FogVolume
var _mist := ShaderMaterial.new()
var _rain: MultiMeshInstance3D
var _drift: MultiMeshInstance3D
var _drift_material := ShaderMaterial.new()
var _spray: MultiMeshInstance3D
var _rain_material := ShaderMaterial.new()
var _spray_material := ShaderMaterial.new()
var _visor := ShaderMaterial.new()
var _overlay: CanvasLayer
var _droplets: MultiMeshInstance2D
var _rng := RandomNumberGenerator.new()
var _quality: String
var _in_game := true
var _ground_height := 0.0
var _old_position := Vector3.INF
var _previous_clock := -1.0
var _old_impact := 0.0
var _last_spray := -1.0
var _cursor := 0
var _fraction := 0.0
var _water := 0.0
var _mud := 0.0
var _last_size := Vector2.ZERO

func setup(camera: Camera3D) -> void:
	_camera = camera
	_sun = DirectionalLight3D.new()
	_fog_bank = FogVolume.new()
	_rain = MultiMeshInstance3D.new()
	_drift = MultiMeshInstance3D.new()
	_spray = MultiMeshInstance3D.new()
	_overlay = CanvasLayer.new()
	_droplets = MultiMeshInstance2D.new()
	_rng.seed = 27892
	var samples := PackedByteArray()
	samples.resize(64 * 64)
	for i in samples.size():
		samples[i] = _rng.randi() & 255
	var noise_map := ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, samples))
	_setup_environment(noise_map)
	_setup_particles(noise_map)
	_setup_overlay(noise_map)
	_setup_drift(noise_map)
	_apply_stage(FOREST)
	_apply_quality("high")

func _setup_environment(noise_map: Texture2D) -> void:
	for i in CLOUDS.size():
		var sky_material := ShaderMaterial.new()
		if i == FOREST:
			sky_material.shader = SKY_SHADER
			sky_material.set_shader_parameter("cloud_dome", CLOUD_DOME)
			sky_material.set_shader_parameter("canopy", CANOPY)
		else:
			var horizon := Color(HORIZON[i]).srgb_to_linear()
			sky_material.shader = DRY_SHADER
			sky_material.set_shader_parameter("stage", i)
			sky_material.set_shader_parameter("noise_map", noise_map)
			sky_material.set_shader_parameter("cloud_field", CLOUDS[i])
			sky_material.set_shader_parameter("horizon", Vector3(horizon.r, horizon.g, horizon.b))
			sky_material.set_shader_parameter("sun", SUNLIGHT[i].normalized())
		var sky := Sky.new()
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		sky.radiance_size = Sky.RADIANCE_SIZE_256
		sky.sky_material = sky_material
		_skies.append(sky)
	_environment.background_mode = Environment.BG_SKY
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.tonemap_exposure = 1.0
	_environment.tonemap_white = 5.0
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_density = 1.0
	_environment.fog_sky_affect = 0.0
	_environment.volumetric_fog_albedo = Color("d1e4eb")
	_environment.volumetric_fog_length = 62.0
	_environment.volumetric_fog_anisotropy = 0.27
	_environment.volumetric_fog_ambient_inject = 0.68
	_environment.volumetric_fog_gi_inject = 0.0
	_environment.volumetric_fog_detail_spread = 1.43
	_environment.volumetric_fog_sky_affect = 0.52
	_environment.volumetric_fog_temporal_reprojection_amount = 0.48
	_environment.ssao_radius = 0.56
	_environment.ssao_intensity = 1.65
	_environment.ssao_power = 1.18
	_environment.ssao_detail = 0.66
	_environment.ssao_light_affect = 0.54
	_environment.ssr_max_steps = 64
	_environment.ssr_depth_tolerance = 0.18
	var world := WorldEnvironment.new()
	world.name = "Ambiente"
	world.environment = _environment
	add_child(world)

	_sun.name = "LuzDirecional"
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_sun.light_specular = 0.86
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.055
	_sun.shadow_normal_bias = 1.15
	_sun.directional_shadow_split_1 = 0.21
	_sun.directional_shadow_fade_start = 0.71
	add_child(_sun)
	_mist.shader = MIST_SHADER
	_mist.set_shader_parameter("noise_map", noise_map)
	_fog_bank.name = "LowMist"
	_fog_bank.material = _mist
	_fog_bank.size = Vector3(125.0, 18.0, 125.0)
	add_child(_fog_bank)
	_lens.dof_blur_far_transition = 5.6
	_camera.attributes = _lens

func _apply_stage(index: int) -> void:
	_stage = index
	_old_position = Vector3.INF
	_environment.sky = _skies[index]
	_environment.ambient_light_sky_contribution = SKY_WEIGHT[index]
	_environment.ambient_light_color = Color(AMBIENT_TINT[index])
	_environment.ambient_light_energy = AMBIENT_POWER[index]
	_environment.fog_light_color = Color(HORIZON[index])
	_environment.fog_density = 1.0 if index == FOREST else 0.87
	_environment.fog_depth_begin = HAZE_START[index]
	_environment.fog_depth_curve = HAZE_CURVE[index]
	_environment.fog_depth_end = FAR_HAZE[index]
	_environment.fog_sun_scatter = 0.04 if index == FOREST else 0.0
	_environment.volumetric_fog_density = 0.00085 if index == FOREST else 0.0014
	_environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_environment.glow_intensity = 0.34 if index == ARENA else (0.16 if index == COAST else 0.08)
	_environment.glow_hdr_threshold = 1.12 if index == ARENA else 1.65
	_environment.glow_hdr_scale = 1.74
	_sun.look_at_from_position(SUNLIGHT[index], Vector3.ZERO, Vector3.UP)
	_sun.light_color = Color(SUN_TINT[index])
	_sun.light_energy = SUN_ENERGY[index]
	_sun.shadow_blur = 1.45 if index == FOREST else 1.07
	_sun.shadow_opacity = 0.90 if index == FOREST else (0.67 if index == ARENA else 0.96)
	_lens.dof_blur_amount = 0.10 if index == FOREST else 0.048
	_rain.visible = index == FOREST
	_droplets.visible = index == FOREST
	_drift.visible = index != FOREST
	_drift_material.set_shader_parameter("stage", index)
	_spray_material.set_shader_parameter("stage", index)

func _quads(count: int, flat: bool, spray: bool = false) -> MultiMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D if flat else MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.use_colors = spray
	batch.mesh = mesh
	batch.instance_count = count
	for i in count:
		if flat:
			batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
		else:
			batch.set_instance_transform(i, Transform3D.IDENTITY)
		if spray:
			batch.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
		else:
			batch.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	return batch

func _setup_particles(noise_map: Texture2D) -> void:
	_rain.name = "WindDrivenRain"
	_rain.multimesh = _quads(8200, false)
	_rain_material.shader = RAIN_SHADER
	_rain_material.render_priority = 6
	_rain.material_override = _rain_material
	_rain.custom_aabb = AABB(Vector3(-20.0, -10.0, -20.0), Vector3(40.0, 20.0, 40.0))
	_spray.name = "TyreSpray"
	_spray.multimesh = _quads(CAPACITY, false, true)
	_spray_material.shader = SPRAY_SHADER
	_spray_material.render_priority = 5
	_spray_material.set_shader_parameter("noise_map", noise_map)
	_spray.material_override = _spray_material
	_spray.visible = false
	for layer in [_rain, _spray]:
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(layer)

func _setup_overlay(noise_map: Texture2D) -> void:
	_overlay.name = "HelmetVisor"
	_overlay.layer = 3
	add_child(_overlay)
	var vignette := ColorRect.new()
	vignette.name = "EdgeFalloff"
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := ShaderMaterial.new()
	edge.shader = VIGNETTE_SHADER
	vignette.material = edge
	_overlay.add_child(vignette)
	_visor.shader = VISOR_SHADER
	_visor.set_shader_parameter("noise_map", noise_map)
	_droplets.name = "WaterOnGlass"
	_droplets.multimesh = _quads(464, true)
	_droplets.material = _visor
	_overlay.add_child(_droplets)
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _setup_drift(noise_map: Texture2D) -> void:
	# Seed the dry weather after the existing rain and visor distributions.
	_drift.name = "Vento"
	_drift.multimesh = _quads(1080, false)
	_drift_material.shader = DRIFT_SHADER
	_drift_material.set_shader_parameter("noise_map", noise_map)
	_drift_material.render_priority = 4
	_drift.material_override = _drift_material
	_drift.custom_aabb = AABB(-Vector3.ONE * 39.0, Vector3.ONE * 78.0)
	_drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drift.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_drift)

func _sync_visibility() -> void:
	_overlay.visible = _in_game and is_visible_in_tree()

func _apply_quality(quality: String) -> void:
	_quality = quality
	var high := quality == "high"
	var low := quality == "low"
	_environment.ssr_enabled = high and _stage in [FOREST, COAST]
	_environment.ssao_enabled = not low
	_environment.glow_enabled = not low and _stage != FOREST
	_environment.volumetric_fog_enabled = high and _stage in [FOREST, ARENA]
	_fog_bank.visible = high and _stage == FOREST
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_blend_splits = not low
	_sun.directional_shadow_max_distance = 24.0 if low else (58.0 if high else 39.0)
	_rain.multimesh.visible_instance_count = 3100 if low else (8200 if high else 5400)
	_droplets.multimesh.visible_instance_count = 168 if low else (464 if high else 326)
	_drift.multimesh.visible_instance_count = 435 if low else (1080 if high else 760)

func update_view(v: Dictionary, t: float, dt: float) -> void:
	if _in_game != (v.phase != "compare"):
		_in_game = v.phase != "compare"
		_sync_visibility()
	if not _in_game:
		return
	var stage := clampi(int(v.get("stage", FOREST)), FOREST, ARENA)
	if stage != _stage:
		_apply_stage(stage)
		_apply_quality(v.quality)
	elif _quality != v.quality:
		_apply_quality(v.quality)
	var b: Dictionary = v.ride
	var pos := Vector3(b.x, b.y, b.z)
	var speed := maxf(0.0, b.speed)
	var f := Vector3(sin(b.yaw), 0.0, -cos(b.yaw))
	var velocity := (f + Vector3.UP * sin(b.pitch)) * speed
	var near_bike: bool = v.phase != "menu"
	var focus: bool = not near_bike and _quality != "low"
	if _lens.dof_blur_far_enabled != focus:
		_lens.dof_blur_far_enabled = focus
	if focus:
		_lens.dof_blur_far_distance = _camera.global_position.distance_to(pos + Vector3.UP * 0.65) + 1.08
	if pos.distance_squared_to(_old_position) > 64.0 or t < _previous_clock or (not near_bike and _spray.visible):
		_ground_height = b.y
		_last_spray = t - 1.0
		_cursor = 0
		_spray.multimesh.visible_instance_count = 0
		_old_impact = 0.0
		_fraction = 0.0
		_water = 0.0
		_mud = 0.0
		_spray_material.set_shader_parameter("reset_at", t)
	_old_position = pos
	_previous_clock = t
	_ground_height = lerpf(_ground_height, b.y, 1.0 - exp(-dt * 1.45))
	if _stage == FOREST:
		_environment.fog_depth_end = 118.0 - 4.8 * sin(0.19 * t) - 4.4 * sin(0.011 * b.s)
	if _fog_bank.visible:
		_fog_bank.global_position = Vector3(pos.x, _ground_height + 1.15, pos.z)
		_mist.set_shader_parameter("ground_height", _ground_height)
		_mist.set_shader_parameter("seconds", t)
	var rolling: bool = near_bike and not b.airborne and speed > 1.1
	if _stage != FOREST:
		_drift.global_position = _camera.global_position
		_drift_material.set_shader_parameter("seconds", t)
		_drift_material.set_shader_parameter("ground_height", _ground_height)
		_update_spray(b, t, dt, pos, f, velocity, rolling, false, false)
		return
	_rain.global_position = _camera.global_position
	_rain_material.set_shader_parameter("seconds", t)
	_rain_material.set_shader_parameter("bike_velocity", velocity if near_bike else Vector3.ZERO)
	var splash: bool = rolling and b.surface == "water"
	var dirty: bool = rolling and b.surface == "mud"
	_water = lerpf(_water, 1.0 if splash else 0.0, 1.0 - exp(-dt * (19.0 if splash else 0.97)))
	_mud = lerpf(_mud, 1.0 if dirty else 0.0, 1.0 - exp(-dt * (5.0 if dirty else 0.57)))
	_update_spray(b, t, dt, pos, f, velocity, rolling, splash, dirty)
	var size := get_viewport().get_visible_rect().size
	if size != _last_size:
		_last_size = size
		_visor.set_shader_parameter("view_size", size)
		_droplets.multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3(size.x, size.y, 1.0))
	_visor.set_shader_parameter("seconds", t)
	_visor.set_shader_parameter("strength", 1.0 if near_bike else 0.49)
	_visor.set_shader_parameter("rider", Vector4(b.lean, minf(1.0, speed / 32.0), _water, _mud))

func _update_spray(b: Dictionary, t: float, dt: float, pos: Vector3, forward: Vector3,
		velocity: Vector3, rolling: bool, water: bool, mud: bool) -> void:
	# The GPU integrates existing drops. Only the new contacts update the
	# circular instance buffer. A teleport invalidates the preceding births.
	var impact: float = b.get("impact", 0.0)
	var dry := _stage != FOREST
	if rolling and dt > 0.0:
		var density := 0.47 if _quality == "low" else (1.0 if _quality == "high" else 0.76)
		var rate := 27.0 if water else (9.0 if mud else (2.1 if b.surface == "gravel" else 1.2))
		if dry:
			var slip := minf(1.0, absf(b.get("slip", 0.0)))
			rate = (13.4 if _stage == COAST else 10.2) + 6.0 * slip + 2.8 * absf(b.lean)
		var speed: float = b.speed
		_fraction += minf(0.06, dt) * speed * rate * density
		if impact > 0.22 and _old_impact <= 0.22:
			_fraction += 15.0
		var count := floori(_fraction)
		_fraction -= count
		var power := minf(1.0, speed / 18.0)
		var right := Vector3(-forward.z, 0.0, forward.x)
		for i in count:
			var front := _rng.randf() < (0.64 if dry else 0.77)
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var along := 0.81 if front else -0.78
			var before := dt * _rng.randf()
			var start := pos + forward * (along - speed * before) + right * side * _rng.randf_range(0.055, 0.15)
			start.y += 0.054 + sin(b.pitch) * along
			var av := speed * (_rng.randf_range(0.88, 1.36) if front else -_rng.randf() * 0.54)
			var dv := side * _rng.randf_range(0.9, 5.45) * power
			var launch := forward * av + right * dv
			var height := 4.8 if dry else (7.0 if water else (5.7 if mud else 2.8))
			launch.y = height * _rng.randf_range(0.24, 1.0) * power + sin(b.pitch) * av
			_spray.multimesh.set_instance_transform(_cursor, Transform3D(Basis.IDENTITY, start))
			_spray.multimesh.set_instance_custom_data(_cursor, Color(launch.x, launch.y, launch.z, t - before + 1.0))
			_spray.multimesh.set_instance_color(_cursor, Color(_rng.randf(), _rng.randf(), _rng.randf(), 1.0 if water else (0.5 if mud else 0.0)))
			_cursor = (_cursor + 1) % CAPACITY
		if count > 0:
			_last_spray = t
			var drawn := _spray.multimesh.visible_instance_count
			if drawn < CAPACITY:
				_spray.multimesh.visible_instance_count = mini(CAPACITY, drawn + count)
	_old_impact = impact
	_spray.visible = t - _last_spray < (0.97 if dry else 0.81)
	if _spray.visible:
		_spray.custom_aabb = AABB(pos - Vector3.ONE * 23.0, Vector3.ONE * 46.0)
		_spray_material.set_shader_parameter("seconds", t)
		_spray_material.set_shader_parameter("bike_velocity", velocity)
