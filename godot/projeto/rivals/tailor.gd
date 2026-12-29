extends RefCounted
## Lofted equipment meshes, shared across the field. Each strip stores its
## fabric / paint region and roughness in UV2. Both LODs share all vertices.

const RUBBER := 0
const TEAM := 1
const SHELL := 2
const CARBON := 3
const LENS := 4
const TRIM := 5
const ALLOY := 6
const VENT := 7
const DARK_TEAM := 8
const HELMET := 10
const JERSEY := 11
const SLEEVE := 12
const CUFF := 13
const TROUSER := 14
const BOOT := 15
const GASKET := 16
const SHIN_GUARD := 17
const KNEE := 18
const TOE := 19

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _labels := PackedVector2Array()
var _faces := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]

func build() -> Dictionary:
	_jersey()
	var result := {&"torso": _commit()}
	_helmet()
	result[&"helmet"] = _commit()
	_upper()
	result[&"arm"] = _commit()
	_lower()
	result[&"forearm"] = _commit()
	_thigh()
	result[&"thigh"] = _commit()
	_shin()
	result[&"shin"] = _commit()
	_boot()
	result[&"boot"] = _commit()
	_glove()
	result[&"glove"] = _commit()
	return result

func ceremony() -> Dictionary:
	var gear := build()
	# The sleeve ends at the wrist. Individual fingers have different lengths
	# and a slight spread, so an open hand remains legible at podium distance.
	_loft([[-0.042,0.034,0.028,0],[-0.013,0.039,0.033,0],
		[0.022,0.044,0.033,0],[0.061,0.048,0.028,0],
		[0.083,0.045,0.020,0],[0.090,0.043,0,0]],RUBBER,0.63,16)
	_loft([[-0.021,0.039,0.034,0],[0.004,0.041,0.035,0]],TEAM,0.55)
	_oval(Vector3(0,0.045,0.018),Vector3(0.045,0.041,0.019),TEAM,0.46)
	_oval(Vector3(0,0.065,0.026),Vector3(0.047,0.020,0.012),CARBON,0.36)
	_oval(Vector3(0,0.035,-0.028),Vector3(0.032,0.025,0.006),CARBON,0.59)
	for i in 4:
		var x := (i-1.5)*0.023
		var length: float = [0.093,0.098,0.090,0.074][i]
		var r := 0.0125 if i < 3 else 0.011
		var finger := Transform3D(Basis.from_euler(Vector3(-0.14,0.0,-x*6.3)),Vector3(x,0.072,0))
		_loft([[0.0,r,r,0],[0.024,r,r,0],[0.044,r*0.92,r*0.92,0],
			[length-0.014,r*0.91,r*0.94,-0.005],[length-0.005,r*0.72,r*0.72,-0.006],
			[length,0,0,-0.007]],RUBBER,0.58,10,0,TAU,finger)
		_loft([[0.019,r*1.04,r*1.04,0],[0.03,r*1.04,r*1.04,0]],TEAM,0.59,10,0,TAU,finger)
		_oval(Vector3(x,0.065,0.033),Vector3(0.009,0.015,0.009),SHELL,0.41,true)
	var thumb := Transform3D(Basis.from_euler(Vector3(-0.29,0,0.82)),Vector3(-0.025,0.021,-0.007))
	_loft([[0,0.025,0.024,0],[0.036,0.019,0.018,0],[0.064,0.014,0.015,0],
		[0.073,0.011,0.012,0],[0.079,0,0,0]],RUBBER,0.55,12,0,TAU,thumb)
	gear[&"wave"] = _commit()
	# Closed vertical grip, with four knuckles wrapped around the cup handle.
	_oval(Vector3(0.027,-0.016,0.009),Vector3(0.045,0.061,0.046),RUBBER,0.60)
	_oval(Vector3(0.044,0.004,0.004),Vector3(0.033,0.048,0.041),TEAM,0.46)
	_oval(Vector3(0.039,-0.038,0.006),Vector3(0.047,0.036,0.043),CARBON,0.54)
	for i in 4:
		var y := 0.034-i*0.023
		_oval(Vector3(0.015,y,-0.025),Vector3(0.047,0.014,0.020),RUBBER,0.56)
		_oval(Vector3(0.048,y,-0.026),Vector3(0.018,0.012,0.018),TEAM,0.51)
		_oval(Vector3(-0.023,y,-0.008),Vector3(0.013,0.013,0.025),VENT,0.68)
	_oval(Vector3(-0.015,0.028,0.019),Vector3(0.021,0.028,0.024),CARBON,0.56)
	gear[&"fist"] = _commit()
	return gear

func _commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _p
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _labels
	arrays[Mesh.ARRAY_INDEX] = _faces[0]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.018:_faces[1], 0.065:_faces[2]})
	_p = PackedVector3Array()
	_n = PackedVector3Array()
	_uv = PackedVector2Array()
	_labels = PackedVector2Array()
	_faces = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	return mesh

# A row is [height, x radius, z radius, z center, optional x center].
# Angles run clockwise when viewed from above, starting at the rider's back.
func _loft(rows: Array, region: int, rough: float, sides := 20,
		from := 0.0, to := TAU, pose := Transform3D.IDENTITY, fine := false, wrinkles := 0.0) -> void:
	var first := _p.size()
	var row_count := rows.size()
	var stride := sides + 1
	for i in row_count:
		var r: Array = rows[i]
		var t := i / float(row_count - 1)
		for j in stride:
			var a := lerpf(from, to, j / float(sides))
			var fold := 1.0 + wrinkles * (sin(a * 6.0 + t * 19.0) + 0.57 * sin(a * 9.0 - t * 12.0))
			var dx: float = r[4] if r.size() > 4 else 0.0
			var pt := Vector3(dx + r[1] * sin(a) * fold, r[0], r[3] + r[2] * cos(a) * fold)
			if region == LENS or region == GASKET:
				# The lens and seal rise in a curve over the bridge of the nose.
				var side := absf(sin(a))
				pt.y += 0.032 * (1.0 - t) * (1.0 - smoothstep(0.018, 0.31, side))
				pt.y += (0.006 + 0.044 * pow(side, 8)) * (1.0 - 2.0 * t)
			_p.append(pose * pt)
			_uv.append(Vector2(a, t))
			_labels.append(Vector2(region, rough))
	var closed := absf(to - from - TAU) < 0.0001
	for i in row_count:
		for j in stride:
			var row := first + i * stride
			var left := j - 1 if j > 0 else (sides - 1 if closed else 0)
			var right := j + 1 if j < sides else (1 if closed else sides)
			var around := _p[row + right] - _p[row + left]
			var up := _p[first + mini(i + 1, row_count - 1)*stride + j] - _p[first + maxi(i - 1, 0)*stride + j]
			var normal := around.cross(up)
			if normal.length_squared() < 0.000000000001:
				normal = pose.basis.y * (-1.0 if i == 0 else 1.0)
			_n.append(normal.normalized())
	for level in 3:
		if fine and level > 0:
			continue
		var step := mini(1 << level, maxi(1, sides / (4 if closed else 2)))
		var rows_step := 2 if level == 2 and row_count > 6 else 1
		for i in range(0, row_count-1, rows_step):
			for j in range(0, sides, step):
				var a := first + i*stride + j
				var b := first + mini(i + rows_step, row_count-1)*stride + j
				var d := mini(j + step, sides) - j
				_faces[level].append_array(PackedInt32Array([a,b,a+d,a+d,b,b+d]))

func _oval(c: Vector3, r: Vector3, region: int, rough := 0.53, fine := false, pose := Basis.IDENTITY) -> void:
	var rings := []
	var steps := 6 if fine else 10
	for i in steps + 1:
		var a := PI * i / steps - PI * 0.5
		rings.append([r.y * sin(a), r.x * cos(a), r.z * cos(a), 0.0])
	_loft(rings, region, rough, 8 if fine else 16, 0.0, TAU, Transform3D(pose,c), fine)

func _pipe(a: Vector3, b: Vector3, radius: float, region: int, rough := 0.55, fine := true) -> void:
	var axis := a.direction_to(b)
	var pose := Transform3D(Basis(Quaternion(Vector3.UP,axis)),a)
	var h := a.distance_to(b)
	_loft([[0.0,0,0,0],[0.0,radius,radius,0],[h,radius,radius,0],[h,0,0,0]],region,rough,8,0.0,TAU,pose,fine)

func _jersey() -> void:
	# The lower torso rests against the saddle. Neck and seams overlap the
	# chest protector so the rider can stand up without exposing an opening.
	_loft([
		[-0.118,0,0,0.021],[-0.112,0.071,0.066,0.023],
		[-0.096,0.113,0.097,0.024],[-0.076,0.137,0.108,0.024],
		[-0.040,0.151,0.114,0.014],[0.025,0.157,0.118,0.009],
		[0.071,0.148,0.108,0],[0.102,0.144,0.109,0.004],
		[0.124,0.151,0.118,0.002],[0.141,0.153,0.115,0.004],
		[0.165,0.151,0.110,-0.002],[0.218,0.157,0.113,-0.005],
		[0.272,0.167,0.116,-0.007],[0.338,0.187,0.126,-0.007],
		[0.385,0.198,0.127,0.0],[0.431,0.215,0.114,0.001],
		[0.458,0.212,0.108,0.002],[0.484,0.169,0.094,0.003],
		[0.496,0.117,0.085,0],[0.493,0.072,0.068,0]
	], JERSEY,0.74,36,0,TAU,Transform3D.IDENTITY,false,0.014)
	_loft([[0.02,0.159,0.119,0.010],[0.045,0.16,0.123,0.008],[0.069,0.153,0.115,0.002]],RUBBER,0.49)
	_loft([[0.039,0.162,0.125,0.008],[0.051,0.161,0.123,0.008]],TRIM,0.42)
	_loft([[0.468,0.100,0.091,0.002],[0.501,0.091,0.079,0.0],[0.588,0.076,0.067,-0.009]],RUBBER,0.71)
	_loft([[0.480,0.143,0.104,0.0],[0.500,0.132,0.102,0.0],[0.519,0.108,0.094,0.0],[0.524,0.085,0.082,0.0]],CARBON,0.44)
	_loft([[0.498,0.134,0.103,0.0],[0.506,0.128,0.102,0.0]],TEAM,0.32)
	for s in [-1.0,1.0]:
		_oval(Vector3(s*0.190,0.431,-0.004),Vector3(0.086,0.078,0.087),TEAM,0.61)
		_oval(Vector3(s*0.185,0.463,-0.003),Vector3(0.089,0.051,0.086),RUBBER,0.45)
		_oval(Vector3(s*0.212,0.472,0.004),Vector3(0.060,0.044,0.072),SHELL,0.38)
		_pipe(Vector3(s*0.12,0.457,0.082),Vector3(s*0.20,0.440,0.082),0.005,TEAM,0.4) # seam

func _upper() -> void:
	# Joint-local +Y points from the elbow to the shoulder.
	_loft([
		[-0.039,0.016,0.018,0],[-0.024,0.048,0.048,0],[0.002,0.057,0.058,0],
		[0.041,0.062,0.064,-0.003],[0.056,0.058,0.057,0],[0.072,0.064,0.064,-0.006],
		[0.120,0.069,0.069,-0.011],[0.160,0.076,0.078,-0.009],[0.191,0.074,0.077,0],
		[0.257,0.072,0.081,0.001],[0.306,0.075,0.071,0],[0.34,0.040,0.045,0]
	],SLEEVE,0.71,20,0,TAU,Transform3D.IDENTITY,false,0.022)
	_oval(Vector3(0,0.003,0.032),Vector3(0.065,0.083,0.042),CARBON,0.43)
	_oval(Vector3(0,0.012,0.041),Vector3(0.058,0.062,0.041),RUBBER,0.41)

func _lower() -> void:
	_loft([
		[-0.008,0.033,0.029,0],[0.018,0.039,0.039,0],[0.052,0.043,0.045,0],
		[0.093,0.049,0.052,0],[0.152,0.055,0.060,0.004],[0.197,0.061,0.065,0.005],
		[0.242,0.063,0.062,0.005],[0.259,0.060,0.061,0.004],[0.290,0.057,0.055,0],
		[0.315,0.042,0.040,0]
	],CUFF,0.68,18,0,TAU,Transform3D.IDENTITY,false,0.02)
	_loft([[0.014,0.043,0.043,0],[0.047,0.047,0.048,0]],RUBBER,0.63)
	_loft([[0.023,0.045,0.045,0],[0.036,0.047,0.047,0]],TEAM,0.62)

func _thigh() -> void:
	_loft([
		[-0.049,0.034,0.036,0],[-0.025,0.068,0.074,0],[0.004,0.073,0.082,0],
		[0.061,0.073,0.078,0],[0.098,0.078,0.081,0],[0.127,0.085,0.086,-0.006],
		[0.209,0.092,0.098,-0.008],[0.285,0.097,0.103,-0.011],[0.336,0.096,0.105,-0.009],
		[0.391,0.089,0.098,-0.002],[0.428,0.080,0.083,0],[0.459,0.042,0.041,0]
	],TROUSER,0.75,22,0,TAU,Transform3D.IDENTITY,false,0.021)
	_oval(Vector3(0.0,0.011,-0.033),Vector3(0.082,0.088,0.071),RUBBER,0.46)
	_oval(Vector3(0.0,0.006,-0.067),Vector3(0.072,0.076,0.042),KNEE,0.36)
	_loft([[0.048,0.078,0.083,0],[0.074,0.077,0.085,0]],CARBON,0.61)

func _shin() -> void:
	_loft([
		[-0.014,0.046,0.043,0],[0.011,0.064,0.067,0],[0.048,0.062,0.068,0],
		[0.077,0.056,0.058,-0.005],[0.103,0.056,0.061,0.0],[0.175,0.066,0.073,0.009],
		[0.239,0.071,0.081,0.014],[0.285,0.071,0.076,0.009],[0.319,0.073,0.077,0.004],
		[0.342,0.072,0.078,0],[0.373,0.066,0.068,0.0],[0.415,0.067,0.070,0]
	],BOOT,0.50)
	_loft([[0.07,0.06,0.064,-0.004],[0.21,0.074,0.079,0.01],[0.296,0.078,0.083,0.008],[0.333,0.068,0.085,0.004]],SHIN_GUARD,0.37,14,2.06,4.22)
	for i in 3:
		var h := 0.109+i*0.080
		var w := 0.063+i*0.007
		_loft([[h,w,w+0.011,0.006],[h+0.021,w+0.002,w+0.013,0.006]],RUBBER,0.47,14)
		_oval(Vector3(w+0.002,h+0.011,0.001),Vector3(0.010,0.014,0.023),ALLOY,0.31,true)
		_oval(Vector3(-w-0.002,h+0.011,0.001),Vector3(0.010,0.014,0.023),ALLOY,0.31,true)

func _boot() -> void:
	_loft([
		[-0.088,0.0,0.0,-0.052],[-0.088,0.049,0.121,-0.052],[-0.085,0.062,0.146,-0.056],
		[-0.068,0.065,0.149,-0.056],[-0.060,0.063,0.145,-0.056]
	],RUBBER,0.64,20)
	_loft([
		[-0.063,0.064,0.146,-0.056],[-0.042,0.066,0.145,-0.059],
		[-0.021,0.066,0.139,-0.058],[-0.004,0.066,0.127,-0.049],
		[0.012,0.063,0.099,-0.025],[0.032,0.062,0.071,-0.004],[0.054,0.054,0.062,0.004]
	],TOE,0.45)
	_loft([[-0.063,0.066,0.149,-0.056],[-0.049,0.068,0.148,-0.056]],TEAM,0.47)
	_oval(Vector3(0,0.014,-0.065),Vector3(0.054,0.025,0.047),VENT,0.52)
	_oval(Vector3(0,0.002,-0.116),Vector3(0.057,0.016,0.051),RUBBER,0.50)

func _glove() -> void:
	_oval(Vector3(0,0.012,0.024),Vector3(0.055,0.046,0.061),RUBBER,0.63)
	_oval(Vector3(0,0.034,0.019),Vector3(0.054,0.028,0.057),TEAM,0.54)
	_oval(Vector3(0,0.052,0.002),Vector3(0.051,0.016,0.026),CARBON,0.38)
	for i in 4:
		var x := (i-1.5) * 0.024
		_oval(Vector3(x,0.019,-0.014),Vector3(0.013,0.027,0.022),VENT,0.64,true)
		_oval(Vector3(x,0.059,0.0),Vector3(0.009,0.011,0.017),SHELL,0.35,true)
		_oval(Vector3(x,-0.015,-0.018),Vector3(0.013,0.021,0.016),RUBBER,0.59,true)
	_oval(Vector3(-0.045,-0.012,0.016),Vector3(0.021,0.026,0.033),TEAM,0.48)
	_oval(Vector3(0,0.014,0.062),Vector3(0.047,0.043,0.036),VENT,0.54)

func _helmet() -> void:
	# A full crown, protruding chin bar and bent visor. The eye opening is
	# entirely covered by the tinted goggle lens and its foam gasket.
	_loft([
		[-0.145,0.071,0.107,-0.026],[-0.130,0.113,0.142,-0.028],
		[-0.101,0.133,0.154,-0.024],[-0.068,0.139,0.150,-0.008],
		[-0.030,0.144,0.152,0.004],[0.006,0.146,0.158,0.005],
		[0.047,0.144,0.160,0.007],[0.083,0.140,0.155,0.006],
		[0.113,0.125,0.139,0.008],[0.138,0.101,0.114,0.009],
		[0.159,0.066,0.079,0.008],[0.171,0.018,0.025,0.008],
		[0.172,0,0,0.008]
	],HELMET,0.28,36)
	_loft([[-0.150,0.092,0.115,-0.016],[-0.135,0.119,0.144,-0.020],[-0.117,0.129,0.151,-0.024]],RUBBER,0.52,24)
	_loft([[-0.013,0.147,0.163,0.005],[0.033,0.149,0.164,0.005]],RUBBER,0.61,30)
	_loft([[-0.006,0.150,0.166,0.005],[0.002,0.150,0.166,0.005]],SHELL,0.50,30)
	_loft([[0.017,0.150,0.166,0.005],[0.026,0.150,0.166,0.005]],TRIM,0.50,30)
	_loft([[-0.141,0.108,0.174,-0.029],[-0.120,0.128,0.193,-0.027],[-0.084,0.135,0.186,-0.026],[-0.045,0.130,0.150,-0.023]],TEAM,0.33,20,1.65,4.63)
	_loft([[-0.131,0.111,0.193,-0.025],[-0.114,0.130,0.199,-0.026],[-0.079,0.119,0.192,-0.023]],VENT,0.54,10,2.65,3.63)
	for j in range(-2,3):
		_pipe(Vector3(j*0.017,-0.127,-0.220+0.003*j*j),Vector3(j*0.021,-0.082,-0.217+0.003*j*j),0.003,CARBON)
	_loft([[-0.068,0.134,0.151,-0.014],[-0.044,0.144,0.171,-0.010],[0.054,0.147,0.171,-0.01],[0.070,0.132,0.154,-0.01]],VENT,0.42,28,1.78,4.50)
	_loft([[-0.058,0.135,0.167,-0.016],[-0.051,0.144,0.183,-0.012],[0.044,0.146,0.187,-0.009],[0.058,0.142,0.18,-0.010]],GASKET,0.34,32,1.98,4.30)
	_loft([[-0.045,0.143,0.181,-0.017],[0.002,0.148,0.188,-0.016],[0.045,0.147,0.186,-0.013]],LENS,0.14,32,2.04,4.24)
	_loft([[0.050,0.124,0.159,0.001],[0.066,0.155,0.217,-0.004],[0.090,0.167,0.256,-0.013]],RUBBER,0.46,26,1.72,4.56)
	_loft([[0.087,0.167,0.256,-0.013],[0.100,0.165,0.252,-0.013],[0.122,0.137,0.167,-0.003],[0.124,0.11,0.130,0.004]],TEAM,0.25,26,1.72,4.56)
	_loft([[0.088,0.168,0.258,-0.013],[0.095,0.167,0.256,-0.013]],SHELL,0.34,26,1.72,4.56)
	for s in [-1.0,1.0]:
		_oval(Vector3(s*0.137,0.054,-0.025),Vector3(0.015,0.028,0.036),CARBON,0.42)
		_oval(Vector3(s*0.149,0.055,-0.026),Vector3(0.007,0.011,0.011),ALLOY,0.27,true)
		_oval(Vector3(s*0.069,0.089,0.132),Vector3(0.025,0.015,0.023),VENT,0.47,true)
		_pipe(Vector3(s*0.057,0.075,0.142),Vector3(s*0.089,0.086,0.124),0.005,TRIM)
		_pipe(Vector3(s*0.128,-0.078,-0.061),Vector3(s*0.074,-0.118,-0.182),0.009,CARBON,0.38,false)
	_oval(Vector3(0,0.011,0.168),Vector3(0.047,0.026,0.006),RUBBER,0.47)
	_pipe(Vector3(-0.025,0.012,0.174),Vector3(0,0.004,0.176),0.005,TEAM)
	_pipe(Vector3(0,0.004,0.176),Vector3(0.025,0.012,0.174),0.005,SHELL)
