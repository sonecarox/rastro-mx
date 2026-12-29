extends Node
## Fixed-step motorcycle dynamics. The race owns the clock and calls step at
## 120 Hz. Wheel contacts and rails use the same metric surface as the renderer.

const GRAVITY := 9.81
const MASS := 184.0
const AXLE := 0.74 # Half the wheelbase, measured from the body pivot.
const SAG := 0.09
const STROKE := 0.29
const IDLE := 2050.0
const REDLINE := 13200.0
const SPEEDS := [0.0, 11.8, 16.9, 22.8, 28.5, 35.1]
const BAR_HEIGHT := 1.213
const BAR_FORWARD := 0.377
const RAIL_INSET := 1.22 - 0.32 * 0.5
const RAIL_TOP := 0.41 + 1.55 * 0.5
# Grip, rolling resistance, lateral damping and surface vibration.
const CONTACT := {
	"soil": Vector4(1.0, 0.36, 16.0, 0.65),
	"gravel": Vector4(0.84, 0.56, 12.0, 1.0),
	"mud": Vector4(0.73, 1.1, 9.0, 0.8),
	"water": Vector4(0.63, 1.7, 7.0, 0.45),
}

# Height, local Z and downward pitch of the rider in the neutral position.
@export_group("Posição do capacete")
@export_range(1.60,2.00,0.01,"suffix:m") var eye_height := 1.79
@export_range(0.05,0.30,0.01,"suffix:m") var eye_back := 0.13
@export_range(-0.55,-0.16,0.01,"radians_as_degrees") var eye_pitch := -0.37
var state: Dictionary = {
	"s": 0.0, "d": 0.0, "x": 0.0, "y": 0.0, "z": 0.0,
	"speed": 0.0, "rpm": IDLE, "gear": 1, "spin": 0.0, "slip": 0.0,
	"yaw": 0.0, "pitch": 0.0, "lean": 0.0, "steer": 0.0,
	"front": SAG, "rear": SAG, "airborne": false, "impact": 0.0,
	"surface": "soil", "crash": false,
	"camera": {"x": 0.0, "y": 0.0, "z": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0},
}

class Suspension:
	var offset: float
	var ground := NAN
	var ground_speed := 0.0
	var travel := SAG
	var force := 0.0
	var strike := 0.0
	var touching := true

	func _init(arm: float) -> void:
		offset = arm

	func reset() -> void:
		ground = NAN
		ground_speed = 0.0
		travel = SAG
		force = 0.0
		strike = 0.0
		touching = true

	func solve(track, r: Dictionary, vy: float, pitch_rate: float, dt: float) -> void:
		# Project each axle independently. Their contact points separate through a
		# turn, and the tire may be on a berm while the bike center is on the flat.
		var arm := offset * cos(r.pitch)
		var near: Dictionary = track.nearest(r.x + arm * sin(r.yaw), r.z - arm * cos(r.yaw), r.s)
		var p: Dictionary = track.sample(near.s, near.d)
		ground_speed = clampf((p.y - ground) / dt, -12.0, 12.0) if is_finite(ground) else 0.0
		ground = p.y
		var stroke: float = SAG + ground - r.y - offset * sin(r.pitch)
		var closing := ground_speed - (vy + pitch_rate * arm)
		var was_touching := touching
		touching = stroke > 0.0
		travel = clampf(stroke, 0.0, STROKE)
		strike = maxf(0.0, closing) if touching and not was_touching else 0.0
		# Forces are expressed per kg of sprung mass. Each wheel carries half
		# the weight at sag. A progressive bump stop acts in the last 105 mm.
		var bump := maxf(0.0, stroke - 0.185)
		var spring := travel * GRAVITY / (2.0 * SAG) + 2200.0 * bump * bump
		var damping := closing * (9.1 if closing > 0.0 else 8.25)
		force = clampf(spring + damping, 0.0, 88.0) if touching else 0.0


var _track
var _front := Suspension.new(AXLE)
var _rear := Suspension.new(-AXLE)
var _vx := 0.0
var _vy := 0.0
var _vz := 0.0
var _pitch_rate := 0.0
var _yaw_rate := 0.0
var _lean_rate := 0.0
var _shift_time := 0.0
var _airtime := 0.0
var _motor_phase := 0.0
var _head_pitch := 0.0
var _head_bank := 0.0
var _head_yaw := 0.0
var _head_lift := 0.0
var _head_speed := 0.0
var _previous_vy := 0.0

func setup(track) -> void:
	_track = track
	reset(0.0)


func reset(s: float) -> void:
	var p: Dictionary = _track.sample(s)
	var front: Dictionary = _track.sample(s + AXLE)
	var rear: Dictionary = _track.sample(s - AXLE)
	var pitch := atan((front.y - rear.y) / (2.0 * AXLE))
	# Preserve references retained by the HUD, race and visual model.
	state.merge({
		"s": p.s, "d": 0.0, "x": p.x, "y": (front.y + rear.y) * 0.5, "z": p.z,
		"speed": 0.0, "rpm": IDLE, "gear": 1, "spin": 0.0, "slip": 0.0,
		"yaw": p.yaw, "pitch": pitch, "lean": 0.0, "steer": 0.0,
		"front": SAG, "rear": SAG, "airborne": false, "impact": 0.0,
		"surface": p.surface, "crash": false,
	}, true)
	_front.reset()
	_rear.reset()
	_vx = 0.0
	_vy = 0.0
	_vz = 0.0
	_pitch_rate = 0.0
	_yaw_rate = 0.0
	_lean_rate = 0.0
	_shift_time = 0.0
	_airtime = 0.0
	_motor_phase = 0.0
	_head_pitch = pitch * 0.78
	_head_bank = 0.0
	_head_yaw = p.yaw
	_head_lift = 0.0
	_head_speed = 0.0
	_previous_vy = 0.0
	_position_eyes(0.0)


static func _approach(a: float, b: float, rate: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-rate * dt))


func _drive(dt: float, speed: float, gas: float) -> float:
	var r := state
	_shift_time = maxf(0.0, _shift_time - dt)
	var old: int = r.gear
	if _shift_time == 0.0 and not r.airborne:
		if old < 5 and speed > SPEEDS[old] * 0.914:
			r.gear += 1
		elif old > 1 and speed < SPEEDS[old - 1] * 0.706:
			r.gear -= 1
		if r.gear != old:
			_shift_time = 0.165
	var clutch := IDLE + gas * 3300.0
	var top: float = SPEEDS[r.gear]
	var target := maxf(clutch, REDLINE * speed / top)
	if r.airborne:
		target = lerpf(target, REDLINE, gas * 0.62)
	r.rpm = _approach(r.rpm, minf(REDLINE, target), 17.0, dt)
	# Four-stroke torque in N.m, tall ratios lose wheel torque. Ignition is
	# cut briefly during the shift and the limiter tapers off near redline.
	var rpm: float = r.rpm / REDLINE
	var torque := 19.0 + 9.0 * sin(clampf((rpm - 0.16) / 0.96, 0.0, 1.0) * PI)
	torque -= 6.0 * smoothstep(0.85, 1.0, rpm)
	var reduction := REDLINE * PI / 30.0 * 0.337 / top
	var shift := 0.18 if _shift_time > 0.065 else 1.0
	var cutoff := 1.0 - smoothstep(0.965, 1.005, speed / top)
	return gas * torque * reduction * 0.88 * shift * cutoff / (MASS * 0.337)


func step(dt: float, controls: Dictionary) -> void:
	var r := state
	if r.crash or dt <= 0.0:
		return
	var p: Dictionary = _track.sample(r.s, r.d)
	var surface: Vector4 = CONTACT[p.surface]
	_front.solve(_track, r, _vy, _pitch_rate, dt)
	_rear.solve(_track, r, _vy, _pitch_rate, dt)
	r.front = _front.travel
	r.rear = _rear.travel
	var contacts := int(_front.touching) + int(_rear.touching)
	_airtime = _airtime + dt if contacts == 0 else 0.0
	r.airborne = _airtime > 0.038
	var landing := maxf(_front.strike, _rear.strike)
	r.impact = maxf(r.impact * exp(-10.0 * dt), clampf((landing - 1.2) / 6.2, 0.0, 1.0))

	var brake := clampf(controls.brake, 0.0, 1.0)
	var rear := clampf(controls.rear, 0.0, 1.0)
	var throttle := clampf(controls.gas, 0.0, 1.0) * (1.0 - brake)
	var steer := clampf(controls.steer, -1.0, 1.0)
	r.steer = _approach(r.steer, steer, 17.0 if absf(steer) < 0.05 else 11.0, dt)
	var speed := sqrt(_vx * _vx + _vz * _vz)
	var edge := smoothstep(p.halfWidth - 0.65, p.halfWidth + 0.65, absf(r.d))
	var grip := surface.x * (1.0 - 0.29 * edge)
	var bank := clampf(-signf(r.steer) * p.bank * GRAVITY, -1.6, 1.6)
	var max_lateral := 16.0 * grip + bank
	var rate := minf(minf(speed * 0.29, 1.29), max_lateral / maxf(1.0, speed))
	var turn: float = r.steer * rate * (1.0 + 0.28 * rear)
	var control := 0.14 if contacts == 0 else (0.68 if contacts == 1 else 1.0)
	# No course steering. Steering changes heading, then lateral tire force
	# redirects the world velocity, allowing understeer, skids and ballistic jumps.
	_yaw_rate = _approach(_yaw_rate, turn * control, 3.5 if contacts == 0 else 15.0, dt)
	r.yaw += _yaw_rate * dt
	var sn := sin(r.yaw)
	var cs := cos(r.yaw)
	var forward := _vx * sn - _vz * cs
	var side := _vx * cs + _vz * sn
	var torque := _drive(dt, maxf(0.0, forward), throttle)
	var traction := grip * 9.2
	var drive := minf(torque, traction) * (1.0 - 0.93 * rear) if _rear.touching else 0.0
	var braking := brake * 11.8 * grip if _front.touching else 0.0
	if _rear.touching:
		braking += maxf(rear * 5.9, brake * 2.8) * grip
	var drag := 0.0039 * speed * speed
	var grade := atan((_front.ground - _rear.ground) / (2.0 * AXLE))
	if contacts > 0:
		drag += surface.y + (1.0 - throttle) * 1.1 + absf(r.steer) * speed * 0.027
		# The clutch holds the bike on a slope until throttle is applied.
		drag += GRAVITY * sin(grade) * smoothstep(0.0, 1.3, speed + throttle)
	var acceleration := maxf(-forward / dt, drive - braking - drag)
	var grip_side := max_lateral * (1.0 - 0.60 * rear) * (1.0 if contacts == 2 else (0.71 if contacts == 1 else 0.0))
	var side_force := clampf(-side * surface.z * (1.0 - 0.76 * rear), -grip_side, grip_side)
	_vx += (sn * acceleration + cs * side_force) * dt
	_vz += (sn * side_force - cs * acceleration) * dt
	_vy += (_front.force + _rear.force - GRAVITY) * dt
	r.slip = _approach(r.slip, clampf(absf(side) / 4.6 + rear * smoothstep(1.0, 8.0, speed) * 0.7
			+ maxf(0.0, torque - traction) / 22.0, 0.0, 1.0), 12.0, dt)
	r.spin += dt * speed / 0.341 * (1.0 - rear * 0.9)

	_attitude(dt, speed, acceleration, contacts, grade)
	r.x += _vx * dt
	r.z += _vz * dt
	r.y += _vy * dt
	_resolve_contacts(dt, landing)
	_position_eyes(dt)


func _attitude(dt: float, speed: float, acceleration: float, contacts: int, grade: float) -> void:
	var r := state
	var moment := clampf((_front.force - _rear.force) * AXLE, -15.0, 15.0) + clampf(acceleration, -13.0, 13.0) * 0.34
	if contacts > 0:
		var balance: float = 35.0 * (grade - r.pitch) - 5.0 * _pitch_rate if contacts == 1 else 0.0
		_pitch_rate += (moment / 0.49 - 2.5 * _pitch_rate + balance) * dt
	else:
		_pitch_rate += (-0.38 - 3.1 * _pitch_rate) * dt
	_pitch_rate = clampf(_pitch_rate, -1.38, 1.38)
	r.pitch = clampf(r.pitch + _pitch_rate * dt, -0.59, 0.59)
	var lean := clampf(atan2(_yaw_rate * speed, GRAVITY) * 0.78, -0.73, 0.73)
	var target: float = lean if contacts > 0 else r.lean * 0.88
	_lean_rate += ((target - r.lean) * 88.0 - _lean_rate * 15.0) * dt
	r.lean += _lean_rate * dt


func _resolve_contacts(dt: float, landing: float) -> void:
	var r := state
	# A wheel cannot extend through the frame after its bump stop bottoms.
	# Resolve only the inward velocity at the stop, preserving motion uphill.
	var arm := AXLE * sin(r.pitch)
	var front_floor := _front.ground + _front.ground_speed * dt - arm
	var rear_floor := _rear.ground + _rear.ground_speed * dt + arm
	var floor_y := maxf(front_floor, rear_floor) - (STROKE - SAG)
	if r.y < floor_y:
		r.y = floor_y
		var support: float = _front.ground_speed if front_floor > rear_floor else _rear.ground_speed
		_vy = maxf(_vy, support)
	var near: Dictionary = _track.nearest(r.x, r.z, r.s)
	r.s = near.s
	r.d = near.d
	var p: Dictionary = _track.sample(r.s, r.d)
	r.surface = p.surface
	# Project the chassis and two tire envelopes onto the border normal. The
	# test covers everything beyond the rail so a fast bike cannot skip it.
	var reach := maxf(0.27, 0.195 + AXLE * absf(sin(r.yaw - p.yaw)))
	var hit: bool = absf(r.d) + reach >= p.halfWidth + RAIL_INSET and r.y - p.y < RAIL_TOP
	if hit:
		var along := (_vx * sin(p.yaw) - _vz * cos(p.yaw)) * 0.65
		_vx = along * sin(p.yaw)
		_vz = -along * cos(p.yaw)
		r.impact = 1.0
	r.speed = sqrt(_vx * _vx + _vz * _vz)
	r.crash = hit or absf(r.d) > p.halfWidth + 1.38 or r.y < p.y - 0.48 or landing > 13.0 or not is_finite(r.x + r.y + r.z)


func _position_eyes(dt: float) -> void:
	var r := state
	var c: Dictionary = r.camera
	# Anchor at the handlebar and damp the helmet independently. Body and
	# camera both use Godot's YXZ order, with positive yaw turning right.
	_head_pitch = _approach(_head_pitch, r.pitch * 0.78, 10.0, dt)
	_head_bank = _approach(_head_bank, r.lean * 0.46, 12.0, dt)
	_head_yaw += angle_difference(_head_yaw, r.yaw) * (1.0 - exp(-26.0 * dt))
	var jolt := clampf(_vy - _previous_vy, -1.8, 1.8)
	_previous_vy = _vy
	_head_speed += (-_head_lift * 180.0 - _head_speed * 21.0) * dt - jolt * 0.18
	_head_lift = clampf(_head_lift + _head_speed * dt, -0.054, 0.054)
	_motor_phase += r.rpm * PI * dt / 120.0
	var surface: Vector4 = CONTACT[r.surface]
	var vibration := 0.0012 * sin(_motor_phase) + 0.001 * surface.w * sin(r.spin * 2.0)
	var y_body := BAR_HEIGHT * cos(r.lean)
	var x_bar := BAR_HEIGHT * sin(r.lean)
	var y_bar := y_body * cos(r.pitch) + BAR_FORWARD * sin(r.pitch)
	var z_bar := y_body * sin(r.pitch) - BAR_FORWARD * cos(r.pitch)
	var rise := eye_height - BAR_HEIGHT
	var back := eye_back + BAR_FORWARD
	var x_delta := rise * sin(_head_bank)
	var y_delta := rise * cos(_head_bank) + _head_lift + vibration
	var y_head := y_delta * cos(_head_pitch) - back * sin(_head_pitch)
	var z_head := y_delta * sin(_head_pitch) + back * cos(_head_pitch)
	c.x = r.x + cos(r.yaw) * x_bar - sin(r.yaw) * z_bar + cos(_head_yaw) * x_delta - sin(_head_yaw) * z_head
	c.y = r.y + y_bar + y_head
	c.z = r.z + sin(r.yaw) * x_bar + cos(r.yaw) * z_bar + sin(_head_yaw) * x_delta + cos(_head_yaw) * z_head
	c.pitch = _head_pitch + eye_pitch
	c.roll = _head_bank
	c.yaw = _head_yaw
