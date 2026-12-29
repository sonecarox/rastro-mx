extends RefCounted
## Only read the live race. Timing is wall time between consecutive process
## frames, including any stalls caused by the screenshot following frame N.
## Never turn a headless or fixed-FPS run into a graphics benchmark.

const HEADER := "time_us,dt_us,s_mm,d_mm,elapsed_ms,speed_mm_s,gear,rpm,surface,lean_mrad,airborne,front_mm,rear_mm,impact_1000,draw_calls,primitives,after_picture"
const CLEAN_START := 320000
const CLEAN_END := 600000

var rendered := false
var rows: Array[PackedInt64Array] = []
var surfaces: Array[String] = []
var gears: Array[int] = []
var checkpoints: Array[int] = []
var peak_speed := 0.0
var peak_offset := 0.0
var peak_stroke_delta := 0.0
var peak_impact := 0.0
var peak_camera_step := 0.0
var left_lean := 0.0
var right_lean := 0.0
var airtimes := 0
var analog := {"gas": false, "brake": false, "steer": false}
var valid := true
var _pitch := 0.0
var _roll := 0.0
var _previous_us := -1
var _last_air := false


func record(v: Dictionary, now_us: int, after_picture: bool) -> void:
	var r: Dictionary = v.ride
	var cam: Dictionary = r.camera
	for value: float in [r.s, r.d, r.x, r.y, r.z, r.speed, r.rpm, r.front, r.rear, r.lean, r.pitch, r.yaw, cam.x, cam.y, cam.z, cam.pitch, cam.roll, cam.yaw]:
		if not is_finite(value):
			valid = false
			return
	if not surfaces.has(r.surface):
		surfaces.append(r.surface)
	if not gears.has(r.gear):
		gears.append(r.gear)
	if checkpoints.is_empty() or checkpoints[-1] != v.checkpoint:
		checkpoints.append(v.checkpoint)
	for axis: String in analog:
		var amount := absf(v.input[axis])
		if amount > 0.02 and amount < 0.98:
			analog[axis] = true
	if r.airborne and not _last_air:
		airtimes += 1
	_last_air = r.airborne
	peak_speed = maxf(peak_speed, r.speed)
	peak_offset = maxf(peak_offset, absf(r.d))
	peak_stroke_delta = maxf(peak_stroke_delta, absf(r.front - r.rear))
	peak_impact = maxf(peak_impact, r.impact)
	left_lean = minf(left_lean, r.lean)
	right_lean = maxf(right_lean, r.lean)
	if _previous_us >= 0:
		var step := maxf(absf(angle_difference(_pitch, cam.pitch)), absf(angle_difference(_roll, cam.roll)))
		peak_camera_step = maxf(peak_camera_step, step)
	_pitch = cam.pitch
	_roll = cam.roll
	if rendered and _previous_us >= 0 and now_us > _previous_us:
		var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		rows.append(PackedInt64Array([
			now_us, now_us - _previous_us, roundi(r.s * 1000), roundi(r.d * 1000),
			roundi(v.elapsed * 1000), roundi(r.speed * 1000), r.gear, roundi(r.rpm),
			surfaces.find(r.surface), roundi(r.lean * 1000), int(r.airborne),
			roundi(r.front * 1000), roundi(r.rear * 1000), roundi(r.impact * 1000),
			calls, primitives, int(after_picture)
		]))
	_previous_us = now_us


func ride_summary() -> Dictionary:
	return {
		"surfaces": surfaces, "gears": gears, "checkpoints": checkpoints, "analog": analog,
		"airborneEpisodes": airtimes, "peakSpeedKmh": peak_speed * 3.6, "maxOffsetM": peak_offset,
		"maxStrokeDifferenceM": peak_stroke_delta, "maxImpact": peak_impact,
		"leanDegrees": [rad_to_deg(left_lean), rad_to_deg(right_lean)],
		"maxCameraStepDegrees": rad_to_deg(peak_camera_step)
	}


func save_frames(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_line(HEADER)
	for row: PackedInt64Array in rows:
		var cells := PackedStringArray()
		for value: int in row:
			cells.append(str(value))
		cells[8] = surfaces[row[8]]
		file.store_line(",".join(cells))
	file.flush()
	var result := file.get_error() == OK
	file.close()
	return result


func timing(clean: bool) -> Dictionary:
	var times := PackedInt64Array()
	var total := 0
	var draws := 0
	var primitives := 0
	var pictures := 0
	var slow: Array[Dictionary] = []
	var zero_draws := 0
	for row: PackedInt64Array in rows:
		if clean and (row[2] < CLEAN_START or row[2] > CLEAN_END):
			continue
		times.append(row[1])
		total += row[1]
		draws += row[14]
		primitives += row[15]
		pictures += row[16]
		if row[14] <= 0 or row[15] <= 0:
			zero_draws += 1
		if row[1] > 50000:
			slow.append({"s": row[2] / 1000.0, "ms": row[1] / 1000.0, "afterPicture": bool(row[16])})
	var n := times.size()
	if n == 0 or total <= 0:
		return {}
	times.sort()
	var bottom := ceili(n * 0.01)
	var worst := 0
	for index in range(n - bottom, n):
		worst += times[index]
	return {
		"intervals": n, "durationUs": total, "meanFps": n * 1e6 / total,
		"onePercentLowFps": bottom * 1e6 / worst, "onePercentCount": bottom,
		"p99Ms": times[ceili(n * 0.99) - 1] / 1000.0, "maxMs": times[-1] / 1000.0,
		"meanDrawCalls": float(draws) / n, "meanPrimitives": float(primitives) / n,
		"zeroCounters": zero_draws, "afterPictureCount": pictures, "above50Ms": slow
	}
