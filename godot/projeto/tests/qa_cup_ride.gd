extends RefCounted
## Observe each race at the normal SceneTree boundary. This object only reads
## game state and buffers samples, including any inconsistent frames.

const Metrics := preload("res://tests/qa_metrics.gd")
const REQUIRED := ["number", "name", "s", "d", "speed", "active", "color", "y", "air", "pitch", "yaw", "lean"]
const FIELDS := ["s", "d", "speed", "y", "yaw", "pitch", "lean"]

var stats := Metrics.new()
var entries: Array[Dictionary] = []
var positions: Array[int] = []
var roster := {}
var grid: bool
var stage: int
var length: float
var first_error := ""
var checks := 0
var active_peak := 0
var airborne_rivals := 0
var comparisons := 0
var mismatches := 0
var nearest_opponent_m := INF
var closest_pair_m := INF
var gross_overlaps := 0
var max_progress := 0.0
var _last_tick := -1.0
var _next_sample := 0.0
var _last_gate := -1
var _last_pos := -1


func _init(index: int, distance: float, opponents: bool) -> void:
	stage = index
	length = distance
	grid = opponents


func _error(what: String, when: float) -> void:
	if first_error.is_empty():
		first_error = "%s em %.3f s" % [what, when]


func record(v: Dictionary) -> void:
	stats.record(v, Time.get_ticks_usec(), false)
	checks += 1
	if v.stage != stage or v.grid != grid:
		_error("Pista ou modalidade mudou durante a corrida", v.elapsed)
	if not stats.valid or v.elapsed < _last_tick or not is_finite(v.elapsed):
		_error("Tempo ou estado inválido", v.elapsed)
	if v.progress < -0.001 or v.progress > 1.001 or not is_finite(v.progress):
		_error("Progresso fora do percurso", v.elapsed)
	max_progress = maxf(max_progress, v.progress)
	if v.checkpoint < _last_gate or v.checkpoint > _last_gate + 1:
		_error("Posto fora de ordem", v.elapsed)
	var position := int(v.position)
	if position < 1 or position > 6:
		_error("Posição fora do intervalo da prova", v.elapsed)
	if not positions.has(position):
		positions.append(position)
	var take: bool = v.elapsed >= _next_sample or _last_gate != v.checkpoint or _last_pos != position
	var sample: Array = []
	var identities := {}
	var active := 0
	var ahead := 0
	var clear: bool = v.ride.s > 20.0 and v.ride.s < length - 20.0
	for rival: Dictionary in v.rivals:
		if not rival.has_all(REQUIRED):
			_error("Informações incompletas de um rival", v.elapsed)
			continue
		var number := int(rival.number)
		if number == 27 or identities.has(number):
			_error("Numeração repetida no pelotão", v.elapsed)
		identities[number] = true
		if not roster.has(number):
			roster[number] = {"name": str(rival.name), "number": number, "color": str(rival.color), "minS": rival.s, "maxS": rival.s, "maxSpeed": 0.0, "activeSamples": 0}
		var info: Dictionary = roster[number]
		if info.name != str(rival.name) or info.color != str(rival.color):
			_error("Identidade de rival alterada", v.elapsed)
		for key: String in FIELDS:
			if not is_finite(rival[key]):
				_error("Coordenada de rival inválida", v.elapsed)
				break
		if rival.active:
			active += 1
			info.activeSamples += 1
			info.maxSpeed = maxf(info.maxSpeed, rival.speed)
			info.minS = minf(info.minS, rival.s)
			info.maxS = maxf(info.maxS, rival.s)
			if bool(rival.air):
				airborne_rivals += 1
			ahead += int(rival.s > v.ride.s)
			var separation := Vector2(rival.s - v.progress * length, rival.d - v.ride.d).length()
			nearest_opponent_m = minf(nearest_opponent_m, separation)
			gross_overlaps += int(separation < 0.5)
			for other: Dictionary in v.rivals:
				if not other.active or other.number >= number:
					continue
				var gap := Vector2(rival.s - other.s, rival.d - other.d).length()
				closest_pair_m = minf(closest_pair_m, gap)
				gross_overlaps += int(gap < 0.5)
			if absf(rival.s - v.ride.s) < 0.30 or rival.s < 0.0 or rival.s > length:
				clear = false
		if take:
			sample.append([number, snappedf(rival.s, 0.001), snappedf(rival.d, 0.001), snappedf(rival.speed, 0.001), int(rival.active)])
	if grid and v.rivals.size() != 5:
		_error("Quantidade de rivais diferente de cinco", v.elapsed)
	if not grid and active != 0:
		_error("Rival ativo no contrarrelógio", v.elapsed)
	if grid and clear and active == 5:
		comparisons += 1
		mismatches += int(ahead + 1 != position)
	active_peak = maxi(active_peak, active)
	if take:
		entries.append({
			"ms": roundi(v.elapsed * 1000), "s": snappedf(v.ride.s, 0.001), "d": snappedf(v.ride.d, 0.001),
			"kmh": snappedf(v.ride.speed * 3.6, 0.01), "surface": v.ride.surface, "gear": int(v.ride.gear),
			"position": position, "checkpoint": v.checkpoint, "rivals": sample
		})
		_next_sample = v.elapsed + 0.5
	_last_tick = v.elapsed
	_last_gate = v.checkpoint
	_last_pos = position


func review(v: Dictionary, check: Callable, race_id: String, folder: String) -> Dictionary:
	var prefix := race_id + " · "
	check.call(prefix + "Estado e numeração consistentes " + first_error, first_error.is_empty())
	check.call(prefix + "Prova completa com tempo positivo", v.phase == "finish" and v.elapsed > 0.0 and v.progress == 1.0 and max_progress > 0.99)
	check.call(prefix + "Todos os postos em sequência", stats.checkpoints == range(12))
	var total := 0.0
	var positive := true
	for split: float in v.splits:
		positive = positive and is_finite(split) and split > 0.0
		total += split
	check.call(prefix + "Doze setores somam o tempo da prova", positive and v.splits.size() == 12 and absf(total - v.elapsed) < 0.0001)
	check.call(prefix + "Cinco marchas e inclinação para ambos os lados", stats.gears == [1, 2, 3, 4, 5] and stats.left_lean < -0.1 and stats.right_lean > 0.1)
	check.call(prefix + "Suspensão, salto e aterrissagem", stats.airtimes > 0 and stats.peak_impact > 0.05 and stats.peak_stroke_delta > 0.02)
	check.call(prefix + "Terra e cascalho percorridos", "soil" in stats.surfaces and "gravel" in stats.surfaces)
	if stage == 0:
		check.call(prefix + "Chão úmido e água na primeira prova", "mud" in stats.surfaces and "water" in stats.surfaces)
	if grid:
		var moving := roster.size() == 5
		for rival: Dictionary in roster.values():
			moving = moving and rival.maxSpeed > 2.0 and rival.maxS - rival.minS > 50.0 and rival.activeSamples > 5
		check.call(prefix + "Cinco adversários identificados e em movimento", moving and active_peak == 5)
		check.call(prefix + "Posição na pista confere com as ultrapassagens", comparisons > 0 and mismatches == 0)
		check.call(prefix + "Centros das motos separados em pelo menos 0,5 m na pista", gross_overlaps == 0)
		var classified: bool = v.results.size() == 6
		var unique: Dictionary = {}
		var last := -1.0
		for i in v.results.size():
			var row: Dictionary = v.results[i]
			classified = classified and row.time > 0 and row.time >= last and not unique.has(row.number)
			unique[row.number] = true
			last = row.time
			if row.number == 27:
				classified = classified and i + 1 == v.position and absf(row.time - v.elapsed) < 0.001
			else:
				classified = classified and roster.has(row.number) and roster[row.number].name == row.name
		check.call(prefix + "Resultado da prova ordenado e nomes conferidos", classified and unique.has(27))
	else:
		check.call(prefix + "Volta livre sem adversários", active_peak == 0 and v.results.is_empty())
	var name := race_id + ".json"
	var path := folder.path_join(name)
	var out := FileAccess.open(path, FileAccess.WRITE)
	var saved: bool = out != null and out.store_string(JSON.stringify(entries) + "\n")
	if out:
		out.close()
	check.call(prefix + "Telemetria registrada", saved and entries.size() >= 12)
	var result := stats.ride_summary()
	result.merge({
		"id": race_id, "stage": stage, "lengthM": length, "grid": grid, "championship": v.championship,
		"elapsed": v.elapsed, "splits": v.splits.duplicate(), "best": v.best, "newBest": v.newBest,
		"records": v.records.duplicate(), "position": v.position, "positions": positions,
		"activePeak": active_peak, "roster": roster.values(), "airborneRivalSamples": airborne_rivals,
		"nearestOpponentM": nearest_opponent_m if grid else null, "closestRivalPairM": closest_pair_m if grid else null,
		"overlapSamples": gross_overlaps, "results": v.results.duplicate(true),
		"frameChecks": checks, "rankComparisons": comparisons, "rankMismatches": mismatches,
		"samples": entries.size(), "trace": name, "sha256": FileAccess.get_sha256(path) if saved else ""
	}, true)
	return result
