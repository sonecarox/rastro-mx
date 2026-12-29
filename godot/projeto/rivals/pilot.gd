extends "res://rivals/figure.gd"
## One articulated bike and rider. All anchors are in the same suspension
## frame. Elbows and knees solve toward their two fixed contact points.
const MACHINE := preload("res://rivals/rival_450.scn")
const STEERING_AXIS := Vector3(0.0, 0.904, 0.426)
const SWING := 0.575
const STROKE := 0.448104

var _frame: Node3D
var _headstock: Node3D
var _fork: Node3D
var _arm: Node3D
var _shock: Node3D
var _front: Node3D
var _rear: Node3D
var _phase := 0.0
var _offset := 0.0
var _front_angle := 0.0
var _rear_angle := 0.0
var _jump := 0.0
var _landing := 0.0
var _was_air := false
var _last_s := -INF
var _speed := 0.0
var _accel := 0.0
var _elapsed := 0.0

func setup(index: int, gear: Dictionary, colors: Array[ShaderMaterial]) -> void:
	_offset = index * 2.362
	var rig := MACHINE.instantiate() as Node3D
	add_child(rig)
	_frame = rig.get_node("bike")
	_headstock = _frame.get_node("steering")
	_fork = _headstock.get_node("fork")
	_front = _fork.get_node("frontWheel")
	_arm = _frame.get_node("swingarm")
	_rear = _arm.get_node("rearWheel")
	_shock = _frame.get_node("rearShock")
	for part: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		part.material_override = colors[0]
		part.lod_bias = 0.72
	_torso = _piece("Torso", gear.torso, colors[1])
	_helmet = _piece("Helmet", gear.helmet, colors[1])
	for side in ["Left", "Right"]:
		var set_of_limbs := {}
		for key: StringName in PARTS:
			set_of_limbs[key] = _piece(side + String(key).capitalize(), gear[key], colors[1])
		_limbs.append(set_of_limbs)

func _piece(label: String, shape: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = shape
	part.material_override = material
	part.lod_bias = 0.84
	_frame.add_child(part)
	return part

func stop() -> void:
	_last_s = -INF

func pose(r: Dictionary, dt: float, distance: float, bank: float) -> void:
	var reset: bool = absf(r.s - _last_s) > maxf(5.0, dt * 64.0) or r.s < _last_s - 0.08
	var rolling := smoothstep(0.2, 16.0, r.speed)
	var flying := 1.0 if r.air else 0.0
	if reset:
		_speed = r.speed
		_accel = 0.0
		_phase = _offset
		_front_angle = 0.0
		_rear_angle = 0.0
		_jump = flying
		_was_air = r.air
		_landing = 0.0
	_elapsed += dt
	_last_s = r.s
	if dt > 0.0:
		var accel := clampf((r.speed - _speed) / dt * 0.1, -1.0, 1.0)
		_accel = lerpf(_accel, accel, 1.0 - exp(-dt * 5.6))
		_phase = fposmod(_phase + dt * (2.62 + rolling * 9.64), TAU * 4.0)
		_jump = lerpf(_jump, flying, 1.0 - exp(-dt * 12.0))
		_landing = 1.0 if not r.air and _was_air else _landing * exp(-dt * 8.2)
		_front_angle = fposmod(_front_angle - r.speed * dt / 0.355, TAU)
		_rear_angle = fposmod(_rear_angle - r.speed * dt / 0.335, TAU)
		_was_air = r.air
		_speed = r.speed
	# Wheel centers follow the track every frame. Only the skeleton is
	# decimated at long range, never the vehicle's trajectory.
	_front.rotation.x = _front_angle
	_rear.rotation.x = _rear_angle
	if not reset and distance > 28.0 and _elapsed < (0.1 if distance > 59.0 else 0.045):
		return
	_elapsed = 0.0
	var pulse := sin(_phase)
	var bounce := pulse * 0.005 + sin(_phase * 1.75) * 0.004
	var squeeze := 0.011 + rolling * bounce + _landing * 0.066 - _jump * 0.041
	# Inclination moves contact from the crown to the shoulder of each tire.
	_frame.position.y = -squeeze - 0.00012 + absf(sin(r.lean + bank)) * 0.052
	_fork.position = STEERING_AXIS * (squeeze / STEERING_AXIS.y)
	_arm.rotation.x = -squeeze / SWING
	var a := _arm.rotation.x
	var base := Vector2(-0.328 - 0.098 * cos(a) - 0.16 * sin(a), -0.021 - 0.098 * sin(a) + 0.16 * cos(a))
	_shock.rotation.x = -atan2(base.y, -base.x)
	_shock.scale.y = base.length() / STROKE
	var turn: float = -r.lean * 0.115 - clampf(r.get("lateral", 0.0) * 0.012, -0.043, 0.043)
	_headstock.basis = Basis(STEERING_AXIS.normalized(), turn * (1.0 - 0.62 * _jump))
	_posture(r, rolling, bounce)

func _posture(r: Dictionary, rolling: float, bounce: float) -> void:
	var lift := maxf(-0.012, -0.012 + rolling * (0.095 + bounce * 1.5) + _jump * 0.076 - _landing * 0.047)
	var pelvis := Vector3(-0.072 * r.lean, 1.038 + lift, 0.192 + lift * 0.24 - 0.017 * _accel)
	var chest := Vector3(-0.435 - rolling * 0.144 - 0.062 * _accel - _jump * 0.066 +
			0.018 * sin(_phase * 0.50) - _landing * 0.081, -r.lean * 0.104, r.lean * 0.224)
	_torso.transform = Transform3D(Basis.from_euler(chest), pelvis)
	_helmet.position = _torso.transform * Vector3(0.0, 0.631, -0.036)
	_helmet.rotation = Vector3(-0.072 - r.pitch * 0.56 + 0.013 * sin(_phase) - _landing * 0.086,
			-r.lean * 0.34, r.lean * 0.54)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var limb := _limbs[i]
		var handle := Transform3D(Basis(Vector3.UP, -side * 0.166), Vector3(side * 0.347, 0.178, 0.071))
		var grip := _headstock.transform * handle
		limb.glove.transform = grip * Transform3D(Basis.from_scale(Vector3(side,1,1)), Vector3.ZERO)
		var shoulder := _torso.transform * Vector3(side * 0.196, 0.427, -0.004)
		var wrist := grip * Vector3(0.0, 0.014, 0.055)
		var elbow := _solve(shoulder, wrist, Vector3(side * 0.97, 0.14, 0.45), 0.302, 0.290)
		_span(limb.arm, elbow, shoulder, 0.302)
		_span(limb.forearm, wrist, elbow, 0.290)
		var hip := pelvis + Vector3(side * 0.104, 0.0, 0.0)
		var ankle := Vector3(side * 0.186, 0.475, 0.234)
		limb.boot.transform = Transform3D(Basis(Vector3.UP, -side * 0.05), ankle)
		var knee := _solve(hip, ankle, Vector3(side * 0.34, 0.1, -1.0), 0.42, 0.415)
		_span(limb.thigh, knee, hip, 0.42)
		_span(limb.shin, ankle, knee, 0.415)
