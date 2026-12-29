extends RefCounted
## Read only the production circuit. Check the closing segment as well as the
## straight portions, and compare bends independently of translation or scale.

const LENGTHS := [2000, 1800, 2200, 1400]
const BINS := 96


static func inspect(check: Callable) -> Dictionary:
	var courses: Array[Dictionary] = []
	var shapes: Array[Array] = []
	var total := 0
	for stage in LENGTHS.size():
		var course = load("res://track/circuit.gd").new(stage)
		var prefix := "Pista %d · " % (stage + 1)
		var length: int = course.length
		check.call(prefix + "Índice e distância", course.stage == stage and length == LENGTHS[stage])
		total += length
		var posts: Array = course.checkpoints.duplicate()
		var ordered: bool = posts.size() == 12 and posts[0] == 0 and posts[-1] < length
		for index in range(1, posts.size()):
			ordered = ordered and posts[index] > posts[index - 1]
		check.call(prefix + "Largada e onze postos intermediários em ordem", ordered)
		var ramps_ok: bool = course.ramps.size() == course.jumps.size() and not course.jumps.is_empty()
		var last := -1.0
		for ramp: Array in course.ramps:
			ramps_ok = ramps_ok and float(ramp[0]) > last and float(ramp[0]) < length and float(ramp[1]) > 0.0
			last = ramp[0]
		check.call(prefix + "Rampas associadas ao percurso", ramps_ok)
		var previous: Dictionary = course.sample(-1.0)
		var min_y := INF
		var max_y := -INF
		var min_width := INF
		var max_width := 0.0
		var max_vertical_step := 0.0
		var max_horizontal_error := 0.0
		var max_lateral_error := 0.0
		var max_forward_error := 0.0
		var max_remote_error := 0.0
		var projections := 0
		var planar_length := 0.0
		var total_turn := 0.0
		var surfaces: Dictionary = {}
		var finite := true
		var turn_left := false
		var turn_right := false
		for metre in length:
			var p: Dictionary = course.sample(metre)
			var segment := Vector2(p.x - previous.x, p.z - previous.z).length()
			planar_length += segment
			max_horizontal_error = maxf(max_horizontal_error, absf(segment - 1.0))
			max_vertical_step = maxf(max_vertical_step, absf(p.y - previous.y))
			min_y = minf(min_y, p.y)
			max_y = maxf(max_y, p.y)
			min_width = minf(min_width, p.halfWidth * 2.0)
			max_width = maxf(max_width, p.halfWidth * 2.0)
			total_turn += absf(angle_difference(previous.yaw, p.yaw))
			turn_left = turn_left or p.curve < -0.01
			turn_right = turn_right or p.curve > 0.01
			surfaces[p.surface] = int(surfaces.get(p.surface, 0)) + 1
			for field: String in ["x", "y", "z", "yaw", "curve", "pitch", "bank", "halfWidth"]:
				finite = finite and is_finite(p[field])
			previous = p
			if metre % 9 != 0:
				continue
			for side: float in [-2.5, 0.0, 2.5]:
				var real: Dictionary = course.sample(metre + 0.35, side)
				var near: Dictionary = course.nearest(real.x, real.z, real.s + 3.0)
				var ds := absf(wrapf(near.s - real.s, -length * 0.5, length * 0.5))
				var dd := absf(near.d - side)
				finite = finite and is_finite(ds) and is_finite(dd)
				max_forward_error = maxf(max_forward_error, ds)
				max_lateral_error = maxf(max_lateral_error, dd)
				projections += 1
			for side: float in [-24.0, 24.0]:
				var edge: Dictionary = course.terrain_sample(metre, side)
				finite = finite and Vector3(edge.x, edge.y, edge.z).is_finite()
		for post: float in posts:
			var gate: Dictionary = course.sample(post)
			var remote: Dictionary = course.nearest(gate.x, gate.z, post + length * 0.5)
			max_remote_error = maxf(max_remote_error, absf(wrapf(remote.s - post, -length * 0.5, length * 0.5)))
		check.call(prefix + "Geometria finita e pista trafegável", finite and min_width > 2.0)
		check.call(prefix + "Distância horizontal medida completa", absf(planar_length - length) < 1.0)
		check.call(prefix + "Emenda e continuidade a cada metro", max_horizontal_error < 0.01 and max_vertical_step < 1.0)
		check.call(prefix + "Curvas em ambos os sentidos e relevo", turn_left and turn_right and max_y - min_y > 0.5)
		check.call(prefix + "Posição na pista e deslocamento lateral", max_forward_error < 0.1 and max_lateral_error < 0.1)
		check.call(prefix + "Busca dos postos sem aproximação inicial", max_remote_error < 0.3)
		var expected: Array = ["soil", "gravel", "mud", "water"] if stage == 0 else ["soil", "gravel"]
		var surface_ok: bool = surfaces.size() == expected.size()
		for key: String in expected:
			surface_ok = surface_ok and surfaces.has(key)
		check.call(prefix + "Tipos de piso correspondem à pista", surface_ok)
		check.call(prefix + "Poças de água somente na primeira pista", course.pools.is_empty() == (stage != 0))
		var turns: Array[float] = []
		for k in BINS:
			var here: Dictionary = course.sample(float(k) * length / BINS)
			var next: Dictionary = course.sample(float(k + 1) * length / BINS)
			turns.append(angle_difference(here.yaw, next.yaw))
		shapes.append(turns)
		var source := "res://data/course.json" if stage == 0 else "res://data/course_%d.json" % stage
		courses.append({
			"stage": stage, "source": source, "sha256": FileAccess.get_sha256(source),
			"lengthM": length, "measuredPlanarLengthM": planar_length, "postsM": posts,
			"jumps": course.jumps.size(), "pools": course.pools.size(), "surfaceSamples": surfaces,
			"centerHeightM": [min_y, max_y], "widthM": [min_width, max_width],
			"maxRisePerM": max_vertical_step, "maxErrorPerM": max_horizontal_error,
			"projections": projections, "maxForwardErrorM": max_forward_error,
			"maxLateralErrorM": max_lateral_error, "maxRemoteErrorM": max_remote_error,
			"totalTurnDegrees": rad_to_deg(total_turn), "headingChangesRad": turns
		})
	var pairs: Array[Dictionary] = []
	for a in shapes.size():
		for b in range(a + 1, shapes.size()):
			# The same route rotated, scaled or starting at another gate would
			# still have a close match after aligning its angular signature.
			var closest := INF
			for offset in BINS:
				var sq := 0.0
				for k in BINS:
					sq += pow(shapes[a][k] - shapes[b][(k + offset) % BINS], 2.0)
				closest = minf(closest, sqrt(sq / BINS))
			pairs.append({"stages": [a, b], "minimumRmsTurnDifferenceDegrees": rad_to_deg(closest)})
			check.call("Traçados distintos · %d e %d" % [a + 1, b + 1], closest > 0.025)
	check.call("Quatro pistas e 7.400 metros", courses.size() == 4 and total == 7400)
	return {"courses": courses, "pairs": pairs, "lengthM": total}
