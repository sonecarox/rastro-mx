extends Node3D
## Rastro MX. Visual state only, independent of the 120 Hz physics solver.

const Assembly := preload("res://bike/assembly.gd")
const Dashboard := preload("res://bike/dashboard.gd")
const Rider := preload("res://bike/rider.gd")
const Proxy := preload("res://bike/proxy.gd")

class Rig extends RefCounted:
	var model: Node3D
	var steering: Node3D
	var front: Node3D
	var rear: Node3D
	var fork: Node3D
	var arm: Node3D
	var fender: Node3D
	var pivot: Transform3D
	var dash_pose: Transform3D
	var _fork_rest: Vector3
	var _fender_rest: float
	var _axis := Assembly.FORK_AXIS.normalized()
	var _fork_travel := Vector2(-0.060, 0.123)
	var _arm_travel := Vector2(-0.090, 0.200)

	func _init(root: Node3D, tripo: bool) -> void:
		model = root
		steering = model.find_child("steering", true, false) as Node3D
		front = model.find_child("frontWheel", true, false) as Node3D
		rear = model.find_child("rearWheel", true, false) as Node3D
		fork = model.find_child("fork", true, false) as Node3D
		arm = model.find_child("swingarm", true, false) as Node3D
		fender = model.find_child("fender", true, false) as Node3D
		_fork_rest = fork.position
		_fender_rest = fender.position.y
		pivot = Assembly.relative(steering, model)
		if tripo:
			# The segmented chain shares a mesh with the frame tabs. Clamp
			# its display motion without constraining the simulation.
			_fork_travel = Vector2(-0.025, 0.086)
			_arm_travel = Vector2(-0.016, 0.023)

	func move(ride: Dictionary) -> void:
		var turn: float = -ride.steer * (0.1 + 0.2 / (1.0 + ride.speed * 0.4))
		steering.basis = Basis(_axis, turn)
		front.rotation.x = -ride.spin * 0.96
		rear.rotation.x = -ride.spin
		var compression: float = ride.front - 0.09
		fork.position = _fork_rest + _axis * clampf(compression, _fork_travel.x, _fork_travel.y)
		arm.rotation.x = -clampf(ride.rear - 0.09, _arm_travel.x, _arm_travel.y) / 0.575
		fender.position.y = _fender_rest + compression * 0.13

var _detailed: Rig
var _proxy: Rig
var _rider: Rider
var _blocks: Node3D
var _dashboard: Dashboard

## The same Tripo assembly is shared by the race and the workshop.
## Both returned roots are detached, facing -Z and standing on Y = 0.
static func studio_bike(tripo: bool) -> Node3D:
	return Assembly.tripo_bike() if tripo else Assembly.control_bike()

func setup() -> void:
	if _detailed != null:
		return
	_detailed = Rig.new(studio_bike(true), true)
	_proxy = Rig.new(Proxy.build(), false)
	add_child(_detailed.model)
	add_child(_proxy.model)
	_proxy.model.hide()
	_rider = Rider.new()
	_detailed.steering.add_child(_rider)
	_rider.hide()
	_blocks = Proxy.hands(_proxy.steering)
	_blocks.hide()

	# Share one LCD. Match the neutral screen pose across both stem positions.
	_dashboard = Dashboard.new()
	add_child(_dashboard)
	_dashboard.hide()
	_detailed.dash_pose = Transform3D(Basis(Vector3.RIGHT, -0.61), Vector3(0, 0.180, 0.083))
	_proxy.dash_pose = _proxy.pivot.affine_inverse() * _detailed.pivot * _detailed.dash_pose

func update_view(v: Dictionary, _t: float, dt: float) -> void:
	var ride: Dictionary = v.ride
	var angles := Vector3(ride.pitch, -ride.yaw, -ride.lean)
	transform = Transform3D(Basis.from_euler(angles, EULER_ORDER_YXZ), Vector3(ride.x, ride.y, ride.z))
	var detailed: bool = v.detailed
	var riding: bool = v.phase != "menu" and v.phase != "compare"
	_detailed.model.visible = detailed
	_proxy.model.visible = not detailed
	_rider.visible = riding and detailed
	_blocks.visible = riding and not detailed
	_dashboard.visible = riding
	var active: Rig = _detailed if detailed else _proxy
	active.move(ride)
	if not riding:
		return
	if detailed:
		_rider.update_hands(v.input, dt)
	_dashboard.transform = active.pivot * Transform3D(active.steering.basis, Vector3.ZERO) * active.dash_pose
	_dashboard.show_ride(ride)
