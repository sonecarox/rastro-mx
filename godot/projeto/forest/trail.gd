@tool
extends RefCounted
## Piquetes, fitas, placas e proteções formam uma só superfície por setor.
## A malha do ambiente não participa da física. As barreiras ficam em sim.gd.

const TILE := 2048.0
const PAD_OFFSET := 1.185
const SIDES := [-1, 1]
const PENNANTS := [-22, -16, -10, -4, 4, 10, 16, 22]

var _track: RefCounted
var _stage := 0
var _offsets := PackedFloat64Array()
var _pos := PackedVector3Array()
var _normal := PackedVector3Array()
var _uv := PackedVector2Array()
var _color := PackedColorArray()
var _index := PackedInt32Array()

var _start := _tile(0, 0, 2048, 240, 6)
var _crossbar := _tile(0, 240, 2048, 152, 6)
var _flag := _tile(192, 392, 192, 928)
var _right := _tile(576, 964, 360, 356)
var _left := _tile(936, 964, -360, 356)
var _bumper := _tile(1296, 964, 752, 356)
var _warning := _tile(0, 1320, 2048, 145)
var _brand := _tile(0, 1465, 2048, 155)
var _orange := _tile(0, 1620, 512, 428, 28)
var _coal := _tile(512, 1620, 512, 428, 28)
var _ivory := _tile(1024, 1620, 512, 428, 28)
var _wood := _tile(1536, 1620, 512, 428, 28)

func _init(circuit: RefCounted) -> void:
	_track = circuit
	_stage = circuit.stage
	for m: float in circuit.margin_offsets:
		_offsets.append(-m)
	_offsets.reverse()
	_offsets.append_array(PackedFloat64Array(circuit.road_offsets))
	_offsets.append_array(PackedFloat64Array(circuit.margin_offsets))

func _tile(x: float, y: float, w: float, h: float, pad := 4.0) -> Vector4:
	var k := signf(w) * pad
	return Vector4(x + k, y + h - pad, w - 2.0 * k, 2.0 * pad - h) / TILE

func _position(s: float, d: float) -> Vector3:
	var p: Dictionary = _track.terrain_sample(s, d)
	return Vector3(p.x, p.y, p.z)

# Interpolação baricêntrica na diagonal exata do terreno, inclusive na emenda.
func _ground(s: float, d: float) -> Vector3:
	var row := floorf(2.0 * s) * 0.5
	var i := clampi(_offsets.bsearch(d), 1, _offsets.size() - 1)
	var left := _offsets[i - 1]
	var right := _offsets[i]
	var u := inverse_lerp(left, right, d)
	var v := (s - row) * 2.0
	var a := _position(row, right)
	var b := _position(row + 0.5, left)
	if u + v <= 1.0:
		return _position(row, left) * (1.0 - u - v) + a * u + b * v
	return _position(row + 0.5, right) * (u + v - 1.0) + a * (1.0 - v) + b * (1.0 - u)

func _frame(p: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -yaw), p)

func _heading(p: Vector3, s: float) -> float:
	var prev := _position(s - 13.0, 0.0)
	return atan2(p.x - prev.x, prev.z - p.z)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile: Vector4, shade := 1.0,
			base := 1.0, wave := 0.0, sag := Vector2.ZERO, normal := Vector3.ZERO) -> void:
	var i := _pos.size()
	var n := (b - a).cross(d - a).normalized() if normal == Vector3.ZERO else normal
	_pos.append_array(PackedVector3Array([a, b, c, d]))
	_normal.append_array(PackedVector3Array([n, n, n, n]))
	var uv := Vector2(tile.x, tile.y)
	_uv.append_array(PackedVector2Array([uv, uv + Vector2(tile.z, 0.0),
			uv + Vector2(tile.z, tile.w), uv + Vector2(0.0, tile.w)]))
	var k := shade / 1.1
	_color.append_array(PackedColorArray([
		Color(k * base, 0.0, sag.x), Color(k * base, wave, sag.y),
		Color(k, wave, sag.y), Color(k, 0.0, sag.x)
	]))
	_index.append_array(PackedInt32Array([i, i + 2, i + 1, i, i + 3, i + 2]))

func _mesh() -> ArrayMesh:
	if _pos.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	arrays[Mesh.ARRAY_NORMAL] = _normal
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _color
	arrays[Mesh.ARRAY_INDEX] = _index
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_pos = PackedVector3Array()
	_normal = PackedVector3Array()
	_uv = PackedVector2Array()
	_color = PackedColorArray()
	_index = PackedInt32Array()
	return result

func _box(p: Vector3, yaw: float, size: Vector3, front: Vector4,
			edge := Vector4.ZERO, bevel := 0.0) -> void:
	var tr := _frame(p, yaw)
	var x := size.x * 0.5
	var z := size.z * 0.5
	var b := bevel
	var dy := Vector3.UP * size.y
	var side := front if edge == Vector4.ZERO else edge
	var pts := PackedVector3Array([
		Vector3(x-b,0,z), Vector3(-x+b,0,z), Vector3(-x,0,z-b), Vector3(-x,0,-z+b),
		Vector3(-x+b,0,-z), Vector3(x-b,0,-z), Vector3(x,0,-z+b), Vector3(x,0,z-b)
	])
	pts = tr * pts
	for i in 8:
		if i % 2 and b <= 0.0:
			continue
		var a := pts[i]
		var q := pts[(i + 1) % 8]
		var face := i % 4 == 0
		var shade := 1.0 if face else (0.71 if i % 2 == 0 else 0.84)
		_quad(q, a, a + dy, q + dy, front if face else side, shade, 0.77)
	_quad(pts[1]+dy, pts[0]+dy, pts[5]+dy, pts[4]+dy, side)
	_quad(pts[4], pts[5], pts[0], pts[1], side, 0.59)
	if b > 0.0:
		for j in [1, 5]:
			var u: Vector3 = pts[j]
			var v: Vector3 = pts[j + 1]
			var w: Vector3 = pts[j + 2]
			var q: Vector3 = pts[(j + 3) % 8]
			_quad(q+dy, w+dy, v+dy, u+dy, side)
			_quad(u, v, w, q, side, 0.59)

func _tape_point(a: Vector3, b: Vector3, sag: float, t: float) -> Vector3:
	return a.lerp(b, t) - Vector3.UP * (0.062 + sag * 4.0 * t * (1.0 - t))

func _tape(s: float, side: int) -> void:
	var p: Dictionary = _track.sample(s)
	var q: Dictionary = _track.sample(s + 5.0)
	var a := _ground(s, side * (p.halfWidth + 1.18))
	var b := _ground(s + 5.0, side * (q.halfWidth + 1.18))
	var lift := 0.88 if _stage == 0 else 1.01
	var height := lift + 0.055 * cos(s * 0.71 + side)
	var tip := a + Vector3.UP * height
	var end := b + Vector3.UP * (lift + 0.055 * cos(q.s * 0.71 + side))
	_box(a - Vector3.UP * 0.25, p.yaw, Vector3(0.071, height + 0.25, 0.077), _wood)
	_box(tip - Vector3.UP * 0.19, p.yaw, Vector3(0.076, 0.20, 0.082), _orange)
	_box(tip - Vector3.UP * 0.026, p.yaw, Vector3(0.079, 0.038, 0.085), _ivory)
	var branded: bool = s < 35.0 or s > _track.length - 35.0 or floori(s / 105.0) % 3 == 1
	var tile := _brand if branded else _warning
	if side > 0:
		tile.x += tile.z
		tile.z = -tile.z
	var sag := 0.052 + 0.03 * sin(s * 0.375)
	var strip := Vector3.UP * (0.175 if branded else 0.114)
	for i in 3:
		var x := float(i) / 3.0
		var y := float(i + 1) / 3.0
		var u := _tape_point(tip, end, sag, x)
		var v := _tape_point(tip, end, sag, y)
		var uv := Vector4(tile.x + tile.z * x, tile.y, tile.z / 3.0, tile.w)
		_quad(u - strip, v - strip, v, u, uv, 1.0, 1.0, 0.0,
				Vector2(0.0 if i == 0 else 1.0, 0.0 if i == 2 else 1.0))

func _flag_point(tr: Transform3D, s: float, h: float, u: float, v: float) -> Vector3:
	var width := h * 0.155
	return tr * Vector3((u + 0.17 * pow(v, 6)) * width,
			h * (0.15 + 0.85 * v) - u * (0.10 + 0.18 * pow(v, 7)),
			u * 0.11 * sin(v * 7.0 + s * 0.67) + u * u * 0.055)

func _pennant(s: float, side: int, h: float) -> void:
	var p := _ground(s, side * (_track.sample(s).halfWidth + 1.9))
	var yaw := _heading(p, s) + side * 0.23
	_box(p - Vector3.UP * 0.34, yaw, Vector3(0.058, h + 0.38, 0.058), _coal)
	var tr := _frame(p, yaw)
	for i in 8:
		var a := i / 8.0
		var b := (i + 1) / 8.0
		var tile := Vector4(_flag.x, _flag.y + a * _flag.w, _flag.z, _flag.w / 8.0)
		_quad(_flag_point(tr,s,h,0,a), _flag_point(tr,s,h,1,a),
				_flag_point(tr,s,h,1,b), _flag_point(tr,s,h,0,b), tile, 1.05, 1.0, 1.0)

func _near_marker(s: float, range_m: float) -> bool:
	for mark: float in _track.checkpoints:
		var delta := absf(mark - s)
		if minf(delta, _track.length - delta) < range_m:
			return true
	return false

func _pad(s: float, side: int) -> void:
	var p: Dictionary = _track.sample(s)
	var hero: bool = s < 22.0 or s > _track.length - 28.0
	if _near_marker(s, 2.0):
		return
	var protected: bool = _stage == 3 and (absf(p.curve) > 0.017 or floori(s / 28.0) % 4 == 0)
	if not hero and not protected and (absf(p.curve) <= 0.021 or signf(p.curve) != -side or floori(s / 15.0) % 3 == 2):
		return
	var pos := _ground(s, side * (p.halfWidth + PAD_OFFSET)) - Vector3.UP * 0.35
	var yaw: float = p.yaw + side * PI * 0.5
	var bright := floori(s * 0.5) % 3 == 0
	_box(pos, yaw, Vector3(1.82, 1.06, 0.50), _orange if bright else _bumper,
			_orange if bright else _coal, 0.056)
	if bright:
		_box(pos + Vector3.UP * 0.78, yaw, Vector3(1.825, 0.092, 0.504), _ivory if hero else _coal)

func _sign(s: float) -> void:
	var turn: float = _track.sample(s + 3.0).curve
	if absf(turn) < 0.018 or _near_marker(s, 5.0):
		return
	var pos := _ground(s, -signf(turn) * (_track.sample(s).halfWidth + 1.36))
	var yaw := _heading(pos, s)
	_box(pos - Vector3.UP * 0.27, yaw, Vector3(0.105, 2.2, 0.122), _wood)
	var plate := _frame(pos, yaw) * Vector3(0, 0.91, 0.106)
	_box(plate, yaw, Vector3(1.09, 1.08, 0.10), _right if turn > 0.0 else _left, _coal, 0.024)

func _finish() -> void:
	# Same diagonal as the track. The checkerboard hugs the ruts.
	var lift := Vector3.UP * 0.009
	var width := 5.0 if _stage == 0 else floorf(float(_track.sample(0.0).halfWidth) * 2.0) / 2.0
	for i in int(width * 4.0):
		for j in 2:
			var d := -width + 0.5 * i
			var s := -0.5 + 0.5 * j
			var tone := 0.68 + 0.12 * sin(i * 0.85 + j * 0.42)
			var tile := _ivory if (i + j) % 2 == 0 else _coal
			_quad(_position(s+0.5,d)+lift, _position(s,d)+lift, _position(s,d+0.5)+lift,
					_position(s+0.5,d+0.5)+lift, tile, tone)

func course(start: int, end: int) -> ArrayMesh:
	if start == 0:
		_finish()
	for side: int in SIDES:
		for s in range(start, end, 5):
			_tape(s, side)
		for s in range(start + 1, end, 2):
			_pad(s, side)
		for marker: float in _track.checkpoints:
			for off: int in PENNANTS if marker == 0.0 else [-8, 5]:
				var pos := fposmod(marker + off, _track.length)
				if pos >= start and pos < end:
					_pennant(pos, side, 4.35 if marker == 0.0 else 3.74)
	for s in range(start + 5, end, 10):
		_sign(s)
	return _mesh()

# The clearance is measured from the high side of the bank, not the centre
# of the track. The two gates following jumps also clear a fast landing.
func lintel(s: float) -> float:
	var width: float = _track.sample(s).halfWidth
	var high := -INF
	for i in range(-12, 13):
		for k in range(-3, 4):
			high = maxf(high, _ground(s + 0.5 * k, width * i / 12.0).y)
	var landing := s == 0.0
	for jump: Array in _track.jumps:
		var distance := fposmod(s - float(jump[0]),_track.length)
		var limit := maxf(31.0,float(jump[3]) + 11.0)
		if distance <= limit or distance >= _track.length - 4.0:
			landing = true
			break
	return high + (6.76 if landing else 4.76)

func arch(marker: int, height: float, simple: bool) -> ArrayMesh:
	var s: float = _track.checkpoints[marker]
	var p: Dictionary = _track.sample(s)
	var span: float = p.halfWidth + 1.54
	var number := _tile(576 + 244 * (marker % 6), 392 + floori(marker / 6.0) * 286, 244, 286)
	for side: int in SIDES:
		if simple:
			var base := _ground(s, side * span) - Vector3.UP * 0.61
			_box(base, p.yaw, Vector3(0.92, height - base.y, 0.84), _orange, _coal)
		var spot := _ground(s - (0.58 if simple else 1.55), side * span)
		var yaw := _heading(spot, s)
		var anchor := spot + Vector3.UP * maxf(1.07, p.y + 1.31 - spot.y)
		if not simple:
			var pole := _frame(spot, yaw) * Vector3(0, -0.26, -0.13)
			_box(pole, yaw, Vector3(0.112, anchor.y - spot.y + 0.38, 0.115), _coal)
		_box(anchor, yaw, Vector3(1.06, 1.245, 0.10), number, _coal, 0.03)
	if simple:
		var size := Vector3(span * 2.0 + 0.92, 1.52 if marker == 0 else 0.99, 1.04)
		_box(Vector3(p.x, height, p.z), p.yaw, size, _start if marker == 0 else _crossbar, _coal)
	return _mesh()

func gate(s: float, height: float, bounds: AABB) -> Transform3D:
	var p: Dictionary = _track.sample(s)
	# A 12.8 m calibrated arch has 8.22 m clear between its two piers.
	var width: float = (p.halfWidth + 0.58) / 4.09
	var dx := 5.25 * width
	var base := minf(_ground(s, dx).y, _ground(s, -dx).y) - 0.38
	var tr := _frame(Vector3(p.x, base, p.z), p.yaw)
	tr = tr.scaled_local(Vector3(width, (height - base) / 8.185, 0.68))
	tr = tr.rotated_local(Vector3.UP, -PI * 0.5)
	tr = tr.scaled_local(Vector3.ONE * (12.8 / bounds.size.z))
	var center := bounds.get_center()
	return tr.translated_local(-Vector3(center.x, bounds.position.y, center.z))
