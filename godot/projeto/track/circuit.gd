@tool
extends RefCounted
## Cada circuito é fechado e amostrado a cada metro.
## s avança com a volta. d cresce à direita. O norte é -Z.

const DATA_PATH := "res://data/course.json"
const SERRA_RAMPS := [
	[78, 66], [218, 50], [437, 56], [565, 58], [589, 58], [636, 47], [914, 47],
	[1135, 46], [1242, 42], [1392, 49], [1550, 58], [1574, 61], [1780, 58], [1972, 65],
]

var stage: int
var length: int
var checkpoints: Array
var pools: Array
var jumps: Array
var ramps: Array
var zones: Dictionary
var line: Array
var road_offsets: Array
var margin_offsets: Array
var _limits: PackedFloat64Array
var _rim_height: PackedFloat64Array
var _pools_by_metre: Array

func _init(stage_index: int = 0) -> void:
	stage = clampi(stage_index, 0, 3)
	var path := DATA_PATH if stage == 0 else "res://data/course_%d.json" % stage
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	length = int(data.length)
	checkpoints = data.checkpoints
	line = data.line
	pools = data.pools
	jumps = data.jumps
	ramps = data.get("ramps", SERRA_RAMPS)
	zones = data.zones
	_limits = PackedFloat64Array(data.limits)
	_rim_height = PackedFloat64Array(data.get("rimHeight", []))
	road_offsets = data.roadOffsets
	margin_offsets = data.marginOffsets
	_pools_by_metre.resize(length)
	for i in length:
		_pools_by_metre[i] = []
	for pool: Array in pools:
		for i in range(floori(pool[0] - 1.2 * pool[2]), ceili(pool[0] + 1.2 * pool[2]) + 1):
			_pools_by_metre[posmod(i, length)].append(pool)

func puddle(s: float, d: float) -> float:
	var matches: Array = _pools_by_metre[posmod(floori(s), length)]
	if matches.is_empty():
		return 0.0
	var noise := 0.075 * sin(s * 2.5 + d * 2.2) + 0.055 * sin(s * 4.1 - d * 1.2) + 0.06 * cos(d * 8.4)
	var peak := 0.0
	for pool: Array in matches:
		var ds: float = (s - pool[0]) / pool[2]
		var dd: float = (d - pool[1]) / pool[3]
		peak = maxf(peak, 1.0 - ds * ds - dd * dd + noise)
	return peak

func patch(s: float, ranges: Array, fade := 5.0) -> float:
	for r: Array in ranges:
		if s >= r[0] - fade and s <= r[1] + fade:
			return smoothstep(0.0, 1.0, 0.5 + minf(s - r[0], r[1] - s) * 0.5 / fade)
	return 0.0

func _extra_height(s: float, d: float, k: float, bank: float, half_width: float) -> float:
	var edge := absf(d) - half_width
	var berm := smoothstep(-2.6, 1.5, edge) * smoothstep(0.002, 0.027, absf(k)) * (0.98 if signf(k) * d < 0.0 else 0.12)
	var ruts := (cos(d * 4.5 + sin(s * 0.33) * 0.38) + 0.6 * sin(d * 8.0 + 0.21 * s)) * 0.015 + 0.01 * sin(s * 1.9 - d * 2.0)
	if stage != 0:
		# Saída e chegada niveladas. Tamanhos e alturas dos relevos são
		# distintos no vale seco, na costa e na pista de supercross.
		var fade := smoothstep(21.0, 42.0, minf(s, length - s))
		var new_rise := bank * clampf(d, -7.0, 7.0) + berm + ruts * fade * (0.42 if stage == 3 else 0.73)
		var shoulder := smoothstep(-0.12, 3.2, edge)
		if stage == 3:
			return new_rise + shoulder * 0.095
		if shoulder <= 0.0:
			return new_rise
		var lip := _shoulder_profile(s, d)
		# O ruído do acostamento precisa ser contínuo ao fechar a volta.
		if s > length - 6.0:
			lip = lerpf(lip, _shoulder_profile(s - length, d), smoothstep(length - 6.0, length, s))
		return new_rise + shoulder * lip
	var rise := bank * clampf(d, -7.0, 7.0) + berm + ruts
	if edge > -0.28:
		rise += (0.28 + 0.72 * sin(0.12 * s + signf(d) * 4) + 0.25 * sin(s * 0.43 - d * 0.51) + 0.28 * cos(1.42 * d + 0.6 * s)) * smoothstep(-0.28, 3.8, edge)
		rise += smoothstep(-0.1, 1.7, edge) * 0.22
	if edge > 2.0:
		rise += smoothstep(2, 20, edge) * (2.2 + 1.9 * sin(0.066 * s + d * 0.24) + 2.85 * sin(s * 0.039 + d * 0.08) + 1.38 * sin(0.22 * s + 0.45 * d))
	return rise

func _shoulder_profile(s: float, d: float) -> float:
	if stage == 2:
		return 0.12 + 0.14 * sin(0.127 * s + d * 0.48)
	return 0.32 + 0.34 * sin(s * 0.13 + d * 0.33) + 0.16 * cos(1.7 * d + s * 0.59)

func sample(raw: float, d: float = 0.0) -> Dictionary:
	var s := fposmod(raw, length)
	var i := floori(s)
	var t := s - i
	var p: Dictionary = line[i]
	var q: Dictionary = line[(i + 1) % length]
	var yaw := lerp_angle(p.yaw, q.yaw, t)
	var curve := lerpf(p.curve, q.curve, t)
	var bank := lerpf(p.bank, q.bank, t)
	var width := lerpf(p.halfWidth, q.halfWidth, t)
	var surface: String = p.surface
	if surface == "mud" and puddle(s, d) > 0.06:
		surface = "water"
	return {
		"s": s, "x": lerpf(p.x, q.x, t) + cos(yaw) * d, "z": lerpf(p.z, q.z, t) + sin(yaw) * d,
		"y": lerpf(p.y, q.y, t) + _extra_height(s, d, curve, bank, width),
		"yaw": yaw, "curve": curve, "bank": bank, "halfWidth": width, "surface": surface,
		"pitch": lerpf(p.pitch, q.pitch, t)
	}

## Recorta as encostas perto de cotovelos e pistas adjacentes.
func terrain_sample(raw: float, d: float = 0.0) -> Dictionary:
	var dist := absf(d)
	if dist <= 9.0:
		return sample(raw, d)
	var s := fposmod(raw, length)
	var i := floori(s)
	var side := 1 if d > 0 else 0
	var limit := lerpf(_limits[2 * i + side], _limits[2 * ((i + 1) % length) + side], s - i)
	var reach := dist
	if dist > limit * 0.8 and limit < 76.0:
		reach = lerpf(dist, minf(dist, limit * 1.025), smoothstep(limit * 0.8, limit, dist))
	var p := sample(s, signf(d) * reach)
	if stage == 3:
		p.y *= 1.0 - smoothstep(9.0, 12.5, reach)
		return p
	if not _rim_height.is_empty() and reach > 30.0:
		# A altura da crista é comum aos ramos que se aproximam. Assim,
		# uma rampa não se estende até outra parte da pista pelo talude.
		var rim := lerpf(_rim_height[2 * i + side], _rim_height[2 * ((i + 1) % length) + side], s - i)
		var crest := clampf(limit * 0.99, 35.0, 54.0)
		p.y = lerpf(p.y, rim, smoothstep(30.0, crest, reach))
	if stage == 2:
		var swell := 1.3 * sin(p.x * 0.11 + p.z * 0.047) + 0.74 * sin(p.z * 0.159 - p.x * 0.179)
		p.y += smoothstep(10, 38, reach) * (2.2 + swell)
		if p.x < -8.5:
			var beach: float = (p.x + 24.0) * 0.153 + 0.15 * cos(p.z * 0.19)
			p.y = lerpf(p.y, beach, smoothstep(8.5, 22.0, -p.x))
		return p
	if stage == 1:
		var ridge: float = 5.6 + 3.9 * sin(p.x * 0.062 + 0.047 * p.z) + 3.0 * cos(p.z * 0.097 - p.x * 0.031)
		p.y += smoothstep(9.0, 39.0, reach) * ridge
		return p
	p.y += smoothstep(13, 50, reach) * (2.8 + 1.5 * sin(s * 0.153))
	return p

## Janela local para as rodas. Após um teleporte há busca global e refinamento.
func nearest(x: float, z: float, hint: float = 0.0) -> Dictionary:
	var best := INF
	var index := 0
	var start := roundi(hint)
	for k in range(start - 12, start + 13):
		var i := posmod(k, length)
		var p: Dictionary = line[i]
		var dx: float = p.x - x
		var dz: float = p.z - z
		var dist := dx * dx + dz * dz
		if dist < best:
			index = i
			best = dist
	if best > 144.0:
		for i in range(0, length, 8):
			var p: Dictionary = line[i]
			var dx: float = p.x - x
			var dz: float = p.z - z
			var dist := dx * dx + dz * dz
			if dist < best:
				index = i
				best = dist
		start = index
		for k in range(start - 8, start + 9):
			var i := posmod(k, length)
			var p: Dictionary = line[i]
			var dx: float = p.x - x
			var dz: float = p.z - z
			var dist := dx * dx + dz * dz
			if dist < best:
				index = i
				best = dist
	var r: Dictionary = line[index]
	var along: float = (x - r.x) * sin(r.yaw) - (z - r.z) * cos(r.yaw)
	var d: float = (x - r.x) * cos(r.yaw) + (z - r.z) * sin(r.yaw)
	# Corrige a projeção com a tangente interpolada, inclusive na emenda da volta.
	var s: float = fposmod(index + along / maxf(0.55, 1.0 - d * r.curve), length)
	for iteration in 2:
		var i := floori(s)
		var p: Dictionary = line[i]
		var q: Dictionary = line[(i + 1) % length]
		var turn := angle_difference(p.yaw, q.yaw)
		var a: float = p.yaw + turn * (s - i)
		var dx := x - lerpf(p.x, q.x, s - i)
		var dz := z - lerpf(p.z, q.z, s - i)
		var sn := sin(a)
		var cs := cos(a)
		d = dx * cs + dz * sn
		along = dx * sn - dz * cs
		var scale: float = (q.x - p.x) * sn - (q.z - p.z) * cs - d * turn
		s = fposmod(s + along / maxf(0.55, scale), length)
		if absf(along) < 0.00001:
			break
	return {"s": s, "d": d}
