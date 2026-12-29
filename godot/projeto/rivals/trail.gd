extends Node3D
## A contact patch bends over crests and is independent of the bike's roll.
## Gravel and spray are left behind in world space.
const CONTACT := preload("res://rivals/contact.gdshader")
const COLORS := {"soil":Color("825536"), "gravel":Color("9c8973"), "mud":Color("503727"), "water":Color("c5d8d9")}
var _shadow: MeshInstance3D
var _spray: CPUParticles3D
var _surface := ""

static func resources() -> Array[Mesh]:
	var patch := PlaneMesh.new()
	patch.size = Vector2(1.34, 2.68)
	patch.subdivide_depth = 7
	var contact := ShaderMaterial.new()
	contact.shader = CONTACT
	patch.material = contact
	var grit := SphereMesh.new()
	grit.radial_segments = 5
	grit.rings = 2
	grit.radius = 0.020
	grit.height = 0.061
	var earth := StandardMaterial3D.new()
	earth.vertex_color_use_as_albedo = true
	earth.vertex_color_is_srgb = true
	earth.roughness = 1.0
	grit.material = earth
	return [patch, grit]

func setup(shapes: Array[Mesh]) -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "Contact"
	_shadow.mesh = shapes[0]
	_shadow.extra_cull_margin = 0.68
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_spray = CPUParticles3D.new()
	_spray.name = "Roost"
	_spray.emitting = false
	_spray.mesh = shapes[1]
	_spray.amount = 23
	_spray.lifetime = 0.37
	_spray.randomness = 0.78
	_spray.fixed_fps = 35
	_spray.local_coords = false
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray.direction = Vector3(0.0, 0.62, 0.78)
	_spray.spread = 24.0
	_spray.gravity = Vector3(0.0, -12.0, 0.0)
	_spray.angle_min = -170.0
	_spray.angle_max = 170.0
	_spray.angular_velocity_min = -970.0
	_spray.angular_velocity_max = 970.0
	_spray.scale_amount_min = 0.20
	_spray.scale_amount_max = 0.76
	add_child(_spray)

func stop() -> void:
	_spray.emitting = false
	_spray.visible = false

func pose(track, r: Dictionary, p: Dictionary, distance: float, paused: bool) -> void:
	var altitude := maxf(0.0, r.y - p.y)
	position = Vector3(p.x, p.y, p.z)
	rotation.y = -r.yaw
	var delta: float = r.yaw - p.yaw
	var across := sin(delta)
	var along := cos(delta)
	var forward: float = -p.pitch * along - p.bank * across
	var rear := forward
	if distance < 29.0:
		var ds := 0.749 * along / maxf(0.76, 1.0 - p.curve * r.d)
		var dd := 0.749 * across
		var a: Dictionary = track.sample(r.s + ds, r.d + dd)
		var b: Dictionary = track.sample(r.s - ds, r.d - dd)
		forward = (p.y - a.y) / 0.749
		rear = (b.y - p.y) / 0.749
	var bank: float = p.bank * along - p.pitch * across
	_shadow.position.y = 0.022 + minf(0.051, distance * 0.001)
	_shadow.visible = altitude < 2.0
	var opacity := 1.0 - smoothstep(0.0, 2.0, altitude)
	_shadow.set_instance_shader_parameter(&"terrain", Vector4(forward, rear, bank, opacity))
	_spray.speed_scale = 0.0 if paused else 1.0
	_spray.visible = distance < 31.0
	var emit: bool = _spray.visible and not r.air and r.speed > 3.4 and altitude < 0.083
	_spray.emitting = emit
	if not emit:
		return
	if _surface != p.surface:
		_surface = p.surface
		_spray.color = COLORS.get(_surface, COLORS.soil)
		_spray.scale_amount_max = 1.18 if _surface == "water" else 0.76
	_spray.position = Vector3(0.0, 0.06 + rear * 0.85, 0.85)
	var kick := 1.8 + smoothstep(3.4, 24.0, r.speed) * (4.4 if _surface == "water" else 3.1)
	_spray.initial_velocity_min = kick * 0.41
	_spray.initial_velocity_max = kick
