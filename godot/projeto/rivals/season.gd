extends RefCounted
## A classificação é sempre reconstruída a partir das bandeiradas gravadas.
## Cada corrida pode adicionar exatamente uma linha ao histórico da Copa.

const TITLES := ["Serra da Neblina","Vale do Barro","Dunas do Farol","Arena da Pedreira"]
const NICKNAMES := ["SERRA","VALE","DUNAS","ARENA"]
const DISTANCE := [2000,1800,2200,1400]
const JUMPS := [14,14,14,19]
const CONDITIONS := ["Chuva","Tempo seco","Pôr do sol","Noturna"]
const TERRAIN := ["Lama e cascalho","Terra vermelha","Areia compacta","Terra batida"]
const LEVELS := ["Amador","Intermediário","Profissional"]
const POINTS := [25,20,16,13,11,10]
const NAMES := ["Você","Bia Lopes","Davi Nunes","Theo Cruz","Luna Reis","Caio Lima"]
const NUMBERS := [27,12,84,7,39,61]
const PALETTE := [Color("ff601b"), Color("27cdc7"), Color("ffd047"), Color("d4494c"), Color("4f8bed"), Color("a4d64d")]

static func driver(id: int) -> Dictionary:
	return {"id":id, "name":NAMES[id], "number":NUMBERS[id], "color":PALETTE[id]}

static func create(level: int = 0) -> Dictionary:
	var cup := {"round":0,"difficulty":clampi(level,0,2),"results":[],"standings":[]}
	tally(cup)
	return cup

static func init_state(v: Dictionary) -> void:
	v.merge({"stage":0, "position":1, "records":[-1.0,-1.0,-1.0,-1.0], "rivals":[],
		"championship":false, "grid":false, "mode":"time_trial", "cup":create(),
		"difficulty":0, "results":[], "coast":0.0, "save_error":false, "assist":false, "podium":false, "braking":false, "assist_note":0.},true)

static func _by_time(a: Dictionary,b: Dictionary) -> bool:
	if a.time != b.time:
		return a.time < b.time
	return a.id < b.id

static func _by_points(a: Dictionary,b: Dictionary) -> bool:
	if a.points != b.points:
		return a.points > b.points
	if a.wins != b.wins:
		return a.wins > b.wins
	return _by_time(a,b)

static func classify(times: Array) -> Array:
	var result: Array = []
	for id in POINTS.size():
		var row := driver(id)
		row.time = times[id]
		result.append(row)
	result.sort_custom(_by_time)
	for i in result.size():
		result[i].points = POINTS[i]
	return result

static func tally(cup: Dictionary) -> void:
	var table: Array = []
	for id in NAMES.size():
		var entry := driver(id)
		entry.merge({"points":0,"wins":0,"time":0.0})
		table.append(entry)
	for round_results: Array in cup.results:
		for i in round_results.size():
			var result: Dictionary = round_results[i]
			var entry: Dictionary = table[result.id]
			entry.points += result.points
			entry.time += result.time
			entry.wins += int(i == 0)
	table.sort_custom(_by_points)
	cup.standings = table
	cup.round = cup.results.size()

static func position(table: Array) -> int:
	for i in table.size():
		if table[i].id == 0:
			return i+1
	return 1

static func record(v: Dictionary, times: Array) -> void:
	v.records[v.stage] = v.best
	if not v.grid:
		return
	v.results = classify(times)
	v.position = position(v.results)
	if v.championship and v.stage == v.cup.round and v.stage < TITLES.size():
		v.cup.results.append(v.results.duplicate(true))
		tally(v.cup)

static func times_by_id(results: Array) -> Array:
	var times := [0.0,0.0,0.0,0.0,0.0,0.0]
	for item: Dictionary in results:
		times[item.id] = item.time
	return times

static func restore(level: int, rounds: Variant) -> Dictionary:
	var cup := create(level)
	if not rounds is Array:
		return cup
	for times in rounds:
		if cup.results.size() >= TITLES.size() or not times is Array or times.size() != POINTS.size():
			break
		var valid := true
		for value in times:
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value <= 0.0:
				valid = false
				break
		if not valid:
			break
		cup.results.append(classify(times))
	tally(cup)
	return cup