extends RefCounted
## Live block view with the same steering and suspension controls.

const P := preload("res://bike/parts.gd")
const Assembly := preload("res://bike/assembly.gd")

static func _wheel(parent: Node3D, radius: float, tire: Material, metal: Material) -> void:
	var shape := TorusMesh.new()
	shape.outer_radius = radius
	shape.inner_radius = radius - 0.102
	shape.rings = 20
	shape.ring_segments = 6
	P.piece(parent, shape, tire).rotation.z = PI / 2.0
	for j in 6:
		var angle := PI * j / 6.0
		var handle := Vector3(0, sin(angle), cos(angle)) * (radius - 0.04)
		P.tube(parent, metal, -handle, handle, 0.004)
	P.tube(parent, metal, Vector3(-0.074, 0, 0), Vector3(0.074, 0, 0), 0.055)

static func build() -> Node3D:
	var bike := Assembly.group(null, &"MotoBlocos")
	var orange := P.paint("fc5010", 0.36)
	var white := P.paint("f7e8ce")
	var metal := P.paint("b0a99f", 0.47, 0.75)
	var black := P.paint("1b1c22", 0.66)
	P.block(bike, black, Vector3(0, 0.848, 0.166), Vector3(0.182, 0.112, 0.785), 0.046)
	P.block(bike, orange, Vector3(0, 0.756, -0.089), Vector3(0.272, 0.23, 0.464), -0.16)
	P.block(bike, white, Vector3(0, 0.731, 0.458), Vector3(0.21, 0.174, 0.342), -0.18)
	P.block(bike, orange, Vector3(0, 0.912, 0.701), Vector3(0.188, 0.047, 0.576), -0.198)
	P.block(bike, metal, Vector3(0, 0.529, 0.02), Vector3(0.215, 0.302, 0.304))
	P.tube(bike, metal, Vector3(0.14, 0.658, 0.448), Vector3(0.14, 0.87, 0.865), 0.054)
	var arm := Assembly.group(bike, &"swingarm", Vector3(0, 0.49, 0.165))
	var rear := Assembly.group(arm, &"rearWheel", Vector3(0, -0.155, 0.575))
	var steering := Assembly.group(bike, &"steering", Vector3(0, 1.045, -0.415))
	var fender := Assembly.group(steering, &"fender", Vector3(0, -0.145, -0.04))
	var fork := Assembly.group(steering, &"fork")
	var front := Assembly.group(fork, &"frontWheel", Vector3(0, -0.69, -0.325))
	_wheel(rear, 0.335, black, metal)
	_wheel(front, 0.355, black, metal)
	P.block(fender, orange, Vector3(0, 0.01, -0.223), Vector3(0.185, 0.033, 0.719), 0.007)
	P.block(steering, white, Vector3(0, 0.001, -0.115), Vector3(0.22, 0.227, 0.038), -0.36)
	P.tube(steering, orange, Vector3(-0.124, 0.168, 0.038), Vector3(0.124, 0.168, 0.038), 0.033)
	for s in [-1.0, 1.0]:
		P.tube(arm, metal, Vector3(s * 0.08, 0, 0), Vector3(s * 0.08, -0.155, 0.575), 0.036)
		P.tube(bike, metal, Vector3(s * 0.1, 0.49, 0.165), Vector3(s * 0.1, 1.045, -0.415), 0.037)
		# The lower tube slides inside a fixed upper. Moving the entire strut
		# upward on big landings would let it pierce the speedometer.
		P.tube(fork, metal, Vector3(s * 0.08, -0.69, -0.325), Vector3(s * 0.08, -0.182, -0.086), 0.024)
		P.tube(steering, metal, Vector3(s * 0.08, -0.29, -0.137), Vector3(s * 0.08, 0.068, 0.033), 0.03)
		P.tube(steering, black, Vector3(s * 0.037, 0.093, 0.039), Vector3(s * 0.2, 0.178, 0.05), 0.017)
		P.tube(steering, black, Vector3(s * 0.2, 0.178, 0.05), Vector3(s * 0.405, 0.178, 0.087), 0.019)
	return bike

static func hands(steering: Node3D) -> Node3D:
	var rider := Assembly.group(steering, &"PilotoBlocos")
	var glove := P.paint("2b3032", 0.77)
	var cloth := P.paint("a9381a", 0.64)
	var shape := P.bevel(Vector3(0.112, 0.092, 0.129), 0.022)
	for s in [-1.0, 1.0]:
		P.piece(rider, shape, glove, Vector3(0.347 * s, 0.184, 0.094))
		P.tube(rider, cloth, Vector3(0.46 * s, 0.035, 0.52), Vector3(0.347 * s, 0.17, 0.114), 0.089, 0.049)
	return rider
