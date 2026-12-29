extends RefCounted
## Independent implementation of the scoring rules, used only on the snapshots
## produced by the game. IDs in this edition range from 0 (rider #27) to 5.

const POINTS := [25, 20, 16, 13, 11, 10]
const EPS := 0.001


static func same_times(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not is_finite(a[i]) or not is_finite(b[i]) or absf(a[i] - b[i]) > EPS:
			return false
	return true


static func _ahead(a: Dictionary, b: Dictionary) -> bool:
	if a.points != b.points:
		return a.points > b.points
	if a.wins != b.wins:
		return a.wins > b.wins
	if a.time != b.time:
		return a.time < b.time
	return a.id < b.id


static func independent_score(cup: Dictionary, player: Array, check: Callable, caption: String) -> Array:
	var prefix := caption + " · "
	var results: Array = cup.get("results", [])
	var rounds: int = cup.get("round", -1)
	var standings: Array = cup.get("standings", [])
	var count_ok := rounds == player.size() and results.size() == rounds and rounds >= 0 and rounds <= 4
	check.call(prefix + "Etapas confirmadas uma única vez", count_ok)
	if not count_ok or rounds < 1:
		return []
	var total: Dictionary = {}
	var valid := true
	var ranks := true
	var awarded := true
	var matches := true
	var identity := true
	for stage in rounds:
		var seen_ids := {}
		var seen_numbers := {}
		var last_time := -1.0
		var rows: Array = results[stage]
		if rows.size() != POINTS.size():
			valid = false
			break
		for index in rows.size():
			var row: Dictionary = rows[index]
			if not row.has_all(["id", "name", "number", "time", "points"]):
				valid = false
				break
			var rider := int(row.id)
			var number := int(row.number)
			var stamp := float(row.time)
			valid = valid and not seen_ids.has(rider) and not seen_numbers.has(number) and not str(row.name).is_empty()
			ranks = ranks and stamp > 0.0 and is_finite(stamp) and stamp >= last_time
			awarded = awarded and int(row.points) == POINTS[index]
			seen_ids[rider] = true
			seen_numbers[number] = true
			last_time = stamp
			if rider == 0:
				matches = matches and number == 27 and absf(stamp - player[stage].elapsed) < EPS and index + 1 == player[stage].position
			if not total.has(rider):
				total[rider] = {"id": rider, "name": row.name, "number": number, "points": 0, "time": 0.0, "wins": 0}
			identity = identity and total[rider].name == row.name and total[rider].number == number
			total[rider].points += POINTS[index]
			total[rider].time += stamp
			total[rider].wins += int(index == 0)
		valid = valid and seen_ids.size() == 6 and seen_ids.has(0)
	check.call(prefix + "Seis pilotos distintos em cada prova", valid and total.size() == 6)
	check.call(prefix + "Identidades e números estáveis", identity)
	check.call(prefix + "Tempos de prova válidos e ordenados", ranks)
	check.call(prefix + "Pontos de cada posição", awarded)
	check.call(prefix + "Tempo e posição do piloto 27 coincidem com a chegada", matches)
	var computed := total.values()
	computed.sort_custom(_ahead)
	var accurate := standings.size() == 6 and computed.size() == 6
	var order := accurate
	var points := 0
	var wins := 0
	for index in mini(standings.size(), computed.size()):
		var row: Dictionary = standings[index]
		var expected: Dictionary = computed[index]
		if not row.has_all(["id", "name", "number", "points", "time", "wins"]):
			accurate = false
			break
		order = order and row.id == expected.id
		accurate = accurate and row.name == expected.name and row.number == expected.number and row.points == expected.points
		accurate = accurate and row.wins == expected.wins and absf(row.time - expected.time) < EPS
		points += int(row.points)
		wins += int(row.wins)
	check.call(prefix + "Geral confere com a soma de pontos, vitórias e tempos", accurate)
	check.call(prefix + "Desempates por vitórias, tempo e identificação", order)
	check.call(prefix + "Conservação de 95 pontos e uma vitória por prova", points == 95 * rounds and wins == rounds)
	return computed


static func same_cup(a: Dictionary, b: Dictionary) -> bool:
	if a.get("round", -1) != b.get("round", -2) or a.get("difficulty", -1) != b.get("difficulty", -2):
		return false
	var first: Array = a.get("results", [])
	var second: Array = b.get("results", [])
	if first.size() != second.size():
		return false
	for round_index in first.size():
		var x: Array = first[round_index]
		var y: Array = second[round_index]
		if x.size() != y.size():
			return false
		for k in x.size():
			for key: String in ["id", "name", "number", "points"]:
				if x[k].get(key) != y[k].get(key):
					return false
			if absf(x[k].get("time", -1.0) - y[k].get("time", -2.0)) > EPS:
				return false
	return true
