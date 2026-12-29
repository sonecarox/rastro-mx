extends "res://rivals/figure.gd"
## The riders retain their race kit. The winner holds both handles of the
## same moving cup. The other two use independent shoulder and wrist arcs.

const HANDLE := 0.213
var _rank := 0
var _cup: Node3D

func setup(rank: int, gear: Dictionary, material: ShaderMaterial, cup: Node3D) -> void:
	_rank = rank
	_cup = cup
	material.set_shader_parameter(&"ceremony", true)
	_dress(self, gear, material)
	if _cup:
		add_child(_cup)
	for i in 2:
		_limbs[i].glove.mesh = gear.wave if (i == 1 and rank == 1) or (i == 0 and rank == 2) else gear.fist

func celebrate(t: float) -> void:
	var outer := 1.0 if _rank == 1 else -1.0
	var breath := sin(t * 2.77 + _rank * 2.42)
	var sway := sin(t * 1.83 + _rank * 1.52)
	var lift := smoothstep(0.17, 1.62, t)
	var standing := 0.881 + breath * 0.005
	if _rank == 0:
		standing += 0.017 * lift - 0.036 * sin(lift * PI)
	var hip := Vector3(sway * 0.024, standing, 0.025)
	var angle := Vector3(-0.032 + 0.012 * breath, 0.031 * sway, -0.034 * sway)
	if _rank == 0:
		angle.x += 0.072 * lift
	else:
		angle.z += outer * 0.046
	_torso.transform = Transform3D(Basis.from_euler(angle), hip)
	_helmet.position = _torso.transform * Vector3(0.0, 0.632, -0.033)
	var glance := 0.14 * sin(1.34 * t + 1.45 * _rank)
	if _rank == 0:
		_helmet.rotation = Vector3(-0.12 + 0.135 * sin(PI * lift) + 0.036 * breath, glance, angle.z)
		_raise_cup(t, lift, sway)
	else:
		_helmet.rotation = Vector3(-0.052 + 0.049 * breath, glance + 0.037 * outer, angle.z - outer * 0.062)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var limb := _limbs[i]
		var ankle := Vector3(side * (0.212 if _rank == 0 else 0.186), 0.088, side * 0.047 * outer)
		var leg := hip + Vector3(0.104 * side, 0, 0)
		var knee := _solve(leg, ankle, Vector3(0.37 * side, 0, -1), 0.42, 0.415)
		_span(limb.thigh, knee, leg, 0.42)
		_span(limb.shin, ankle, knee, 0.415)
		limb.boot.transform = Transform3D(Basis(Vector3.UP, -side * 0.17), ankle)
		var shoulder := _torso.transform * Vector3(0.193 * side, 0.427, 0.0)
		if _rank == 0:
			_hold(limb, side, shoulder)
		elif outer == side:
			_wave(limb, side, shoulder, t)
		else:
			_rest(limb, side, shoulder, hip)

func _raise_cup(t: float, lift: float, sway: float) -> void:
	var angle := lerpf(-0.38, 1.46, lift) + 0.037 * sin(2.65 * t)
	var origin := _torso.transform * Vector3(0.0, 0.427, 0.0)
	# Extend the elbows as the base passes in front of the helmet's peak.
	var reach := 0.557 + 0.012 * sin(4.05 * t) + 0.064 * smoothstep(0.38, 0.0, absf(lift - 0.64))
	_cup.position = origin + Vector3(0.027 * sway, reach * sin(angle), -reach * cos(angle))
	_cup.rotation = Vector3(-0.043 + 0.016 * sin(2.5 * t), 0.072 * sway, 0.041 * sin(2.45 * t))

func _hold(limb: Dictionary, side: float, shoulder: Vector3) -> void:
	var hand := _cup.transform * Transform3D(Basis.from_scale(Vector3(side, 1, 1)), Vector3(HANDLE * side, 0, 0))
	limb.glove.transform = hand
	var wrist := hand * Vector3(0.035, -0.046, 0.021)
	var elbow := _solve(shoulder, wrist, Vector3(side * 0.86, -0.44, 0.46), 0.302, 0.290)
	_span(limb.arm, elbow, shoulder, 0.302)
	_span(limb.forearm, wrist, elbow, 0.290)

func _wave(limb: Dictionary, side: float, shoulder: Vector3, t: float) -> void:
	var phase := t * (4.59 if _rank == 1 else 5.63) + _rank * 1.42
	var tilt := 0.09 + sin(phase) * 0.51 + sin(phase * 0.53) * 0.083
	var reach := Vector3(side * 0.274, 0.137 + 0.042 * sin(phase * 0.53), -0.081)
	var elbow := shoulder + reach.normalized() * 0.302
	var wrist := elbow + Vector3(side * sin(tilt), cos(tilt), -0.087).normalized() * 0.290
	var hand := Basis.from_euler(Vector3(-0.048, 0.15 * side, -side * (tilt + 0.16 * sin(phase - 1.08))))
	limb.glove.transform = Transform3D(hand * Basis.from_scale(Vector3(side,1,1)), wrist)
	_span(limb.arm, elbow, shoulder, 0.302)
	_span(limb.forearm, wrist, elbow, 0.290)

func _rest(limb: Dictionary, side: float, shoulder: Vector3, hip: Vector3) -> void:
	var wrist := hip + Vector3(side * 0.218, 0.064, -0.055)
	var elbow := _solve(shoulder, wrist, Vector3(side, 0.04, 0.45), 0.302, 0.290)
	_span(limb.arm, elbow, shoulder, 0.302)
	_span(limb.forearm, wrist, elbow, 0.290)
	var hand := Basis.from_euler(Vector3(0.09, -0.32 * side, side * 0.57))
	limb.glove.transform = Transform3D(hand * Basis.from_scale(Vector3(side,1,1)),
			wrist + Vector3(-0.039 * side, -0.014, -0.043))
