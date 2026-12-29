extends SceneTree
## Headless, independent recheck of captured evidence. Never loads the game.
## Example: --headless --script res://tests/qa_audit.gd -- --qa --suite=visual --round=01

var folder := ""
var issues: Array[String] = []
var report: Dictionary = {}
var result := {"images": {}, "intervals": 0}


func _initialize() -> void:
	var suite := "integration"
	var label := "local"
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--suite="):
			suite = arg.trim_prefix("--suite=")
		if arg.begins_with("--round="):
			label = arg.trim_prefix("--round=")
	if DisplayServer.get_name() != "headless" or not args.has("--qa") or not suite in ["integration", "visual", "smoke", "lap", "fixtures"] or not label.is_valid_filename() or "." in label:
		quit(2)
		return
	folder = ProjectSettings.globalize_path("res://../relatorios/qa").simplify_path().path_join(label).path_join(suite)
	var path := folder.path_join("report.json")
	if not FileAccess.file_exists(path):
		printerr("Não há relatório para esta rodada.")
		quit(2)
		return
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or raw.get("round") != label or raw.get("suite") != suite:
		printerr("Rodada ou suíte não confere.")
		quit(2)
		return
	report = raw
	result["sourceSHA256"] = FileAccess.get_sha256(path)
	result["suite"] = suite
	result["round"] = label
	if _verify() != true:
		issues.append("Auditoria incompleta.")
	result["passed"] = issues.is_empty()
	result["issues"] = issues
	var output := FileAccess.open(folder.path_join("audit.json"), FileAccess.WRITE)
	if not output or not output.store_string(JSON.stringify(result, "\t", true, true) + "\n"):
		printerr("Não foi possível salvar a auditoria.")
		quit(2)
		return
	output.close()
	print("QA AUDIT ", label, " ", suite, " · imagens ", result.images.size(), " · intervalos ", result.intervals, " · falhas ", issues.size())
	for issue: String in issues:
		printerr(issue)
	quit(0 if issues.is_empty() else 1)


func _verify() -> bool:
	if report.status != "passed" or report.checks.is_empty() or int(report.failed) != 0:
		issues.append("O ensaio de origem falhou ou ficou incompleto.")
	for check: Dictionary in report.checks:
		if not check.ok:
			issues.append(check.name)
	if report.suite in ["integration", "visual", "lap"]:
		var race: Dictionary = report.ride
		var total := 0.0
		for sector: float in race.splits:
			if sector <= 0.0:
				issues.append("Parcial inválida.")
			total += sector
		if race.phase != "finish" or race.splits.size() != 12 or absf(total - race.elapsed) >= 0.0001:
			issues.append("Cronometragem ou chegada inválida.")
		result["lapSeconds"] = race.elapsed
	if report.suite == "visual":
		for id: String in ["menu", "01-reta", "02-curva", "03-agua-lama", "04-alta-velocidade", "05-chuva-nevoa", "06a-blocos", "06b-combo", "07-comparador", "chegada"]:
			if not report.screenshots.has(id):
				issues.append("Captura ausente · " + id)
	for id: String in report.screenshots:
		if not _image(id, report.screenshots[id]):
			issues.append("Captura alterada, incompleta ou sem contraste · " + id)
	if report.suite in ["visual", "lap"] and not _timing():
		issues.append("Os intervalos brutos divergem do relatório.")
	return true


func _image(id: String, metadata: Dictionary) -> bool:
	if not id.is_valid_filename() or "." in id or metadata.file != id + ".png":
		return false
	var path := folder.path_join(metadata.file)
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != metadata.sha256:
		return false
	var img := Image.load_from_file(path)
	if not img or img.get_size() != Vector2i(1920, 1080):
		return false
	var low := 1.0
	var high := 0.0
	var samples := 0
	var black := 0
	var magenta := 0
	var columns := [{}, {}, {}]
	for y in range(0, img.get_height(), 8):
		for x in range(0, img.get_width(), 8):
			var color := img.get_pixel(x, y)
			var luma := color.get_luminance()
			low = minf(low, luma)
			high = maxf(high, luma)
			black += int(luma < 0.012)
			magenta += int(color.r > 0.92 and color.b > 0.92 and color.g < 0.08)
			samples += 1
			var column := floori(float(x) / 640.0)
			columns[column][color.to_rgba32()] = true
	var colors := [columns[0].size(), columns[1].size(), columns[2].size()]
	result.images[id] = {"luminanceRange": high - low, "samples": samples, "magenta": magenta, "nearBlack": black, "colorsByThird": colors}
	if id == "07-comparador" and colors.min() < 80:
		return false
	return high - low > 0.15 and black < samples * 0.92 and magenta < samples * 0.002


func _timing() -> bool:
	if not report.timingEnabled or report.timing.file != "frames.csv":
		return false
	var path := folder.path_join("frames.csv")
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != report.timing.sha256:
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	var columns := file.get_csv_line()
	if columns.size() != 17 or columns[1] != "dt_us":
		return false
	var all: Array[int] = []
	var clean: Array[int] = []
	var prev := -1
	var last_elapsed := -1
	var calls := 0
	var primitives := 0
	var clean_calls := 0
	var clean_primitives := 0
	var gates: Array = report.get("gateFrames", [])
	var gate_intervals: Array[float] = []
	if report.has("gateFrames") and gates.size() != 12:
		return false
	while file.get_position() < file.get_length():
		var cells := file.get_csv_line()
		if cells.size() != columns.size():
			return false
		var t := int(cells[0])
		var dt := int(cells[1])
		var s := int(cells[2])
		var elapsed := int(cells[4])
		if dt <= 0 or (prev >= 0 and t - prev != dt) or elapsed < last_elapsed:
			return false
		var gate_index := gate_intervals.size()
		if gate_index < gates.size() and int(gates[gate_index].timeUs) == t - dt:
			if int(gates[gate_index].index) != gate_index or float(gates[gate_index].elapsed) > elapsed * 0.001 + 0.0005:
				return false
			gate_intervals.append(dt * 0.001)
		prev = t
		last_elapsed = elapsed
		all.append(dt)
		calls += int(cells[14])
		primitives += int(cells[15])
		if s >= 320000 and s <= 600000:
			if int(cells[16]) != 0:
				return false
			clean.append(dt)
			clean_calls += int(cells[14])
			clean_primitives += int(cells[15])
	file.close()
	if not gates.is_empty():
		if gate_intervals.size() != gates.size():
			return false
		result["afterGateMs"] = gate_intervals
	result.intervals = all.size()
	return _compare("all", all, calls, primitives) and _compare("noPictures320to600", clean, clean_calls, clean_primitives)


func _compare(id: String, samples: Array[int], calls: int, primitives: int) -> bool:
	var ref: Dictionary = report.timing[id]
	var n := samples.size()
	if n == 0 or n != int(ref.intervals):
		return false
	samples.sort()
	samples.reverse()
	var count := ceili(float(n) / 100.0)
	var tail: int = samples.slice(0, count).reduce(func(a, b): return a + b, 0)
	var duration: int = samples.reduce(func(a, b): return a + b, 0)
	var measured := {
		"meanFps": 1e6 / (float(duration) / n), "onePercentLowFps": 1e6 / (float(tail) / count),
		"meanDrawCalls": float(calls) / n, "meanPrimitives": float(primitives) / n,
		"durationUs": duration, "maxMs": samples[0] * 0.001
	}
	result[id] = measured
	for name: String in measured:
		if absf(measured[name] - ref[name]) > 0.000001:
			return false
	var p99 := samples[n - ceili(n * 0.99)] * 0.001
	if absf(float(ref.p99Ms) - p99) > 0.000001:
		return false
	result[id]["p99Ms"] = p99
	result[id]["medianMs"] = (samples[floori((n - 1) * 0.5)] + samples[floori(n * 0.5)]) * 0.0005
	return true
