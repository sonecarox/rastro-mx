extends "res://tests/qa_runner.gd"
## Independent integration tests for the four-stage championship.
## See relatorios/copa/TESTES.md. Never substitutes player or opponent poses.

const Routes := preload("res://tests/qa_routes.gd")
const CupRules := preload("res://tests/qa_cup_rules.gd")
const CupRide := preload("res://tests/qa_cup_ride.gd")
const PROFILE := "user://teste_copa.cfg"
const CASES := ["routes", "rules", "cup", "modes", "ui", "visual", "menus", "solo", "transitions"]
const USE_DISK := ["rules", "cup", "modes"]
const RENDERED := ["visual", "menus", "transitions"]
var _reserved := false
var _had_test_file := false
var _previous_test_data := PackedByteArray()
var _bests: Array = [-1.0, -1.0, -1.0, -1.0]
var _finishes: Array[Dictionary] = []
var _previous_table: Dictionary = {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	suite = "routes"
	for argument: String in args:
		if argument.begins_with("--suite="):
			suite = argument.trim_prefix("--suite=")
		if argument.begins_with("--round="):
			label = argument.trim_prefix("--round=")
	graphical = DisplayServer.get_name() != "headless"
	pictures = graphical
	var invalid := label.is_empty() or label.length() > 48 or not label.is_valid_filename() or "." in label
	if invalid or not CASES.has(suite) or graphical != RENDERED.has(suite):
		printerr("Identificador, suíte ou modo de exibição inválido.")
		quit(2)
		return
	if not args.has("--qa") or args.has("--profile-test") or args.has("--cup-profile-test") != USE_DISK.has(suite) or AudioServer.get_driver_name() != "Dummy":
		printerr("Use --qa e o driver Dummy. O perfil descartável só é permitido nas suítes rules, cup e modes.")
		quit(2)
		return
	if suite == "transitions" and "--transitions" not in args:
		printerr("O teste de transições requer --transitions.")
		quit(2)
		return
	var destination := "res://../.work/copa/qa/diagnosticos" if "--diagnose" in args else "res://../relatorios/copa"
	folder = ProjectSettings.globalize_path(destination).simplify_path().path_join(label).path_join(suite)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Não foi possível criar a pasta de resultados.")
		quit(2)
		return
	records.merge({
		"suite": suite, "round": label, "startedUtc": Time.get_datetime_string_from_system(true),
		"engine": Engine.get_version_info().string, "physicsHz": Engine.physics_ticks_per_second,
		"audio": AudioServer.get_driver_name(), "display": DisplayServer.get_name(), "timingEnabled": false,
		"testProfile": USE_DISK.has(suite), "races": [], "snapshots": [], "interactions": []
	}, true)
	if graphical:
		records["renderer"] = RenderingServer.get_current_rendering_method()
		records["driver"] = RenderingServer.get_current_rendering_driver_name()
		records["gpu"] = RenderingServer.get_video_adapter_name()
	call_deferred("_execute_cases")


func _ensure_fixture() -> bool:
	# This is the explicit QA-only path in Profile.setup(). Real saves are
	# never read. Preserve any older *test* file if it happened to exist.
	_had_test_file = FileAccess.file_exists(PROFILE)
	if _had_test_file:
		var source := FileAccess.open(PROFILE, FileAccess.READ)
		if not source:
			return _check("Ler o perfil descartável anterior", false)
		_previous_test_data = source.get_buffer(source.get_length())
		source.close()
	_reserved = true
	return _check("Perfil de teste isolado", ConfigFile.new().save(PROFILE) == OK)


func _release_fixture() -> void:
	if not _reserved:
		return
	var restored := false
	if _had_test_file:
		var dest := FileAccess.open(PROFILE, FileAccess.WRITE)
		if dest:
			dest.store_buffer(_previous_test_data)
			dest.close()
			restored = FileAccess.get_file_as_bytes(PROFILE) == _previous_test_data
	else:
		restored = not FileAccess.file_exists(PROFILE) or DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE)) == OK
	_check("Perfil descartável liberado", restored)
	_reserved = false


func _unload() -> void:
	_release_all()
	if is_instance_valid(game):
		game.queue_free()
		await _frames(3)
		game = null
		# Dummy mixes on wall time. The fixed-step runner can otherwise exit
		# while the final WAV stream is still queued on its audio thread.
		var drain_until := Time.get_ticks_msec() + 160
		while Time.get_ticks_msec() < drain_until:
			OS.delay_msec(4)
			await process_frame


func _execute_cases() -> void:
	await process_frame
	if graphical and root.size != Vector2i(1920, 1080):
		root.borderless = true
		root.size = Vector2i(1920, 1080)
		await _frames(3)
	_check("Simulação a 120 Hz", Engine.physics_ticks_per_second == 120)
	if suite == "routes":
		records["routes"] = Routes.inspect(_check)
	elif not USE_DISK.has(suite) or _ensure_fixture():
		var action := "_case_" + suite
		if not has_method(action) or await call(action) != true:
			_check("Concluir o roteiro " + suite, false)
	if failed and pictures and is_instance_valid(game):
		await _picture("falha")
	await _unload()
	_release_fixture()
	for shot: Dictionary in records.screenshots.values():
		shot["sha256"] = FileAccess.get_sha256(folder.path_join(shot.file))
	records["endedUtc"] = Time.get_datetime_string_from_system(true)
	records["status"] = "passed" if failed == 0 else "failed"
	records["failed"] = failed
	var out := FileAccess.open(folder.path_join("report.json"), FileAccess.WRITE)
	if not out or not out.store_string(JSON.stringify(records, "\t", true, true) + "\n"):
		printerr("Falha ao gravar relatório da Copa.")
		quit(2)
		return
	out.close()
	print("COPA RESULT ", suite, " ", records.checks.size() - failed, "/", records.checks.size(), " · ", records.status)
	quit(1 if failed else 0)


func _load_game() -> bool:
	var scene := load("res://scenes/main.tscn") as PackedScene
	if not _check("Cena inicial disponível", scene != null):
		return false
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	if not await _until(func(): return game.ready_to_play, 45.0, "Carregamento da cena"):
		return false
	await _frames(4)
	if not _check("Ambiente de testes", game.qa and game.v.phase == "menu"):
		return false
	if _reserved and not _check("Caminho de teste exclusivo", game._profile.path == PROFILE):
		return false
	var v: Dictionary = game.v
	if not _check("Dados da Copa disponíveis", v.has_all(["cup", "position", "championship", "stage", "rivals", "grid", "best", "records"])):
		return false
	if not _check("Quatro recordes independentes", v.records.size() == 4 and CupRules.same_times(_bests, v.records)):
		return false
	_check("Câmera principal ativa", game.camera == root.get_camera_3d())
	_check("Modelos completos disponíveis", v.hasTripo and v.detailed)
	_check("Trilha em reprodução no driver de teste", game.audio.score.playing and game.audio.score.bus == &"Music")
	if graphical:
		_check("Vulkan Forward+ em 1080p", records.driver == "vulkan" and records.renderer == "forward_plus" and root.size == Vector2i(1920, 1080))
	records["viewport"] = [root.size.x, root.size.y]
	return true


func _case_rules() -> bool:
	# All values here are synthetic test fixtures. Actual race times are only
	# captured by _drive() while the production scene runs.
	records["syntheticFixtures"] = true
	var season = load("res://rivals/season.gd")
	var profile = load("res://core/profile.gd")
	var first := [99., 100., 101., 102., 103., 104.]
	var second := [150., 102., 100., 99., 103., 151.]
	var tied := [150., 101., 100., 99., 103., 151.]
	var fixture: Dictionary = season.restore(1, [first, second])
	var expected := [{"position": 1, "elapsed": 99.0}, {"position": 5, "elapsed": 150.0}]
	CupRules.independent_score(fixture, expected, _check, "Empate triplo")
	var ids: Array = fixture.standings.map(func(row): return row.id)
	_check("Desempate por vitórias antes do tempo total", ids == [3, 0, 2, 1, 4, 5])
	var by_id: Dictionary = season.restore(1, [first, tied])
	ids = by_id.standings.map(func(row): return row.id)
	_check("Desempate pelo identificador quando o tempo também empata", ids == [3, 0, 1, 2, 4, 5])
	var same: Array = season.classify([100., 100., 100., 100., 100., 100.])
	_check("Empate na linha de chegada", same.map(func(row): return row.id) == range(6))
	var too_long: Dictionary = season.restore(1, [first, first, first, first, second])
	_check("Quinta etapa descartada durante recuperação", too_long.round == 4)
	var good := 0
	for invalid in [[], null, true, [1], [1, 2, 3, 4, 5, -1], [1, 2, 3, 4, 5, NAN], [1, 2, 3, 4, INF, 6], [1, 2, "3", 4, 5, 6]]:
		var partial: Dictionary = season.restore(2, [first, invalid, second])
		if partial.round == 1 and partial.results.size() == 1 and partial.results[0][0].id == 0:
			good += 1
	_check("Oito formatos inválidos preservam apenas as etapas anteriores válidas", good == 8)
	_check("Arquivo sem lista de provas começa com placar zerado", season.restore(0, {}).round == 0)
	var legacy := ConfigFile.new()
	legacy.set_value("serra", "recorde", 137.125)
	legacy.set_value("video", "qualidade", "medium")
	legacy.set_value("video", "vsync", false)
	legacy.set_value("audio", "musica", 42)
	legacy.set_value("audio", "efeitos", 81)
	if not _check("Criar amostra de perfil da edição anterior", legacy.save(PROFILE) == OK):
		return false
	var v: Dictionary = {"quality": "high"}
	var old = profile.new()
	old.setup(v, true)
	if not _check("Leitura restrita ao perfil descartável", old.path == PROFILE):
		return false
	_check("Migração do recorde da Serra apenas para a pista original", CupRules.same_times(v.records, [137.125, -1., -1., -1.]) and v.best == 137.125)
	_check("Preferências antigas preservadas", not v.vsync and v.music == 42 and v.effects == 81 and v.quality == "medium")
	_check("Perfil antigo inicia com frenagem manual", not v.assist)
	_check("Nenhuma etapa inventada na migração", v.cup.round == 0 and v.cup.results.is_empty())
	v.cup = fixture
	v.records = [137.125, 100.5, 101.125, 95.25]
	v.difficulty = 2
	v.assist = true
	old.save(v)
	_check("Gravação concluída e sem arquivo temporário pendente", not v.save_error and not FileAccess.file_exists(PROFILE + ".tmp"))
	var fresh = profile.new()
	var state: Dictionary = {"quality": "high"}
	fresh.setup(state, true)
	_check("Freio assistido preservado em nova instância", state.assist)
	_check("Leitura dos quatro recordes em uma nova instância", CupRules.same_times(v.records, state.records))
	_check("Preferência de categoria independente da Copa iniciada", state.difficulty == 2 and state.cup.difficulty == 1)
	_check("Classificação reconstruída a partir dos tempos gravados", CupRules.same_cup(fixture, state.cup) and state.cup.standings == fixture.standings)
	return true


func _case_solo() -> bool:
	if not await _boot() or not await _panels() or not await _comparison():
		return false
	if not await _start() or not await _controls() or not await _collision():
		return false
	return await _lap()


func _snapshot(name: String) -> void:
	var view: Dictionary = game.v
	records.snapshots.append({
		"label": name, "stage": view.stage, "championship": view.championship, "grid": view.grid,
		"phase": view.phase, "position": view.position, "records": view.records.duplicate(),
		"best": view.best, "cup": view.cup.duplicate(true), "assist": view.assist, "podium": view.podium
	})


func _photo(name: String) -> void:
	if not pictures:
		return
	await _picture(name)
	if records.screenshots.has(name):
		records.screenshots[name].merge({
			"stage": game.v.stage, "cup": game.v.championship, "position": game.v.position,
			"grid": game.v.grid, "round": game.v.cup.round, "assist": game.v.assist, "podium": game.v.podium
		})
		if game.v.grid and game.has_node("Pelotao"):
			var in_front: Array[int] = []
			for rider: Dictionary in game.v.rivals:
				var pose := Vector3(rider.x, rider.y + 1.0, rider.z)
				if rider.active and game.camera.is_position_in_frustum(pose):
					in_front.append(rider.number)
			records.screenshots[name]["ridersInFrustum"] = in_front


func _dispatch(action: String, value: Variant = null) -> void:
	records.interactions.append({"command": action, "value": value, "from": game.v.phase})
	game.command(action, value)
	await _frames(2)


func _pad(button: JoyButton) -> void:
	records.interactions.append({"gamepad": int(button), "from": game.v.phase})
	for state: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = state
		root.push_input(event, true)
		await _frames(2)


func _at_grid(index: int, cup: bool, opponents: bool) -> bool:
	if not await _phase("countdown", 30.0):
		return false
	var v: Dictionary = game.v
	var prefix := "Largada %d · " % (index + 1)
	if not _check(prefix + "Pista e extensão da etapa", v.stage == index and game.track.stage == index and game.track.length == Routes.LENGTHS[index]):
		return false
	if not _check(prefix + "Modalidade solicitada", v.championship == cup and v.grid == opponents):
		return false
	_check(prefix + "Relógio, postos e parciais zerados", v.elapsed == 0 and v.splits.is_empty() and v.checkpoint == 0 and v.progress == 0)
	_check(prefix + "Recorde da pista selecionada", absf(v.best - _bests[index]) < CupRules.EPS and CupRules.same_times(_bests, v.records))
	_check(prefix + "Reiniciar preserva o histórico", not cup or (v.cup.round == index and v.cup.results.size() == index))
	var field: Node3D = game.get_node_or_null("Pelotao")
	if opponents:
		if not _check(prefix + "Pelotão na cena da corrida", is_instance_valid(field) and field.is_visible_in_tree()):
			return false
		var count := 0
		for opponent: Dictionary in v.rivals:
			var actor := field.get_node_or_null("Racer%d" % opponent.number) as Node3D
			if not actor or not actor.is_visible_in_tree():
				continue
			var pose := Vector3(opponent.x, opponent.y, opponent.z)
			if actor.global_position.distance_to(pose) > 0.05:
				continue
			if actor.find_child("Helmet", true, false) and actor.find_child("frontWheel", true, false) and actor.find_child("rearWheel", true, false):
				count += 1
		_check(prefix + "Cinco pilotos com capacete e rodas montados em posição", count == 5)
	else:
		_check(prefix + "Cena solo livre do pelotão anterior", field == null and v.rivals.is_empty())
	return true


func _exercise_controls() -> bool:
	game.demo = false
	await _press(KEY_B)
	_check("B ativa os blocos", not game.v.detailed)
	await _pad(JOY_BUTTON_Y)
	_check("Y restaura o modo Combo", game.v.detailed)
	_key(KEY_UP, true)
	await _frames(3)
	_key(KEY_UP, false)
	_check("Contagem bloqueia a aceleração", game.v.phase == "countdown" and game.v.elapsed == 0 and game.v.ride.speed < 0.01)
	if not await _phase("running", 10.0):
		return false
	await _press(KEY_F)
	_check("F habilita a assistência e mostra o aviso durante a prova", game.v.assist and game.v.assist_note > 0.)
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB devolve o freio ao piloto", not game.v.assist and game.v.assist_note > 0.)
	_key(KEY_W, true)
	if not await _until(func(): return game.v.ride.speed > 6.0, 4.0, "Teclado acelera na Copa"):
		return false
	_key(KEY_W, false)
	_key(KEY_LEFT, true)
	await _until(func(): return game.v.ride.steer < -0.20, 0.5, "Seta esquerda esterça")
	_key(KEY_LEFT, false)
	_key(KEY_D, true)
	await _until(func(): return game.v.ride.steer > 0.20, 0.5, "Tecla D esterça")
	_key(KEY_D, false)
	var previous: float = game.v.ride.speed
	_key(KEY_S, true)
	await _until(func(): return game.v.ride.speed < previous - 0.5, 0.75, "Tecla S freia")
	_key(KEY_S, false)
	await _pad(JOY_BUTTON_START)
	if not await _phase("paused", 1.0):
		return false
	var race_time: float = game.v.elapsed
	var player_s: float = game.v.ride.s
	var old_rivals: Array = game.v.rivals.duplicate(true)
	await _frames(12)
	_check("Pausa congela relógio, piloto e rivais", race_time == game.v.elapsed and player_s == game.v.ride.s and old_rivals == game.v.rivals)
	await _press(KEY_ESCAPE)
	if not await _phase("running", 1.0):
		return false
	await _pad(JOY_BUTTON_X)
	_check("X retorna ao posto sem apagar o tempo", game.v.ride.s < 0.3 and game.v.ride.speed < 0.1 and game.v.elapsed >= race_time)
	await _press(KEY_T)
	return await _at_grid(0, true, true)


func _drive(race_id: String, index: int, cup: bool, opponents: bool, delay := 0.0) -> bool:
	if not await _at_grid(index, cup, opponents):
		return false
	game.demo = delay <= 0.0
	var counts: Array[int] = []
	var guard := Time.get_ticks_msec() + 180000
	var number := "%02d" % (index + 1)
	while game.v.phase == "countdown" and Time.get_ticks_msec() < guard:
		var seconds := ceili(game.v.remaining)
		if seconds > 0 and not counts.has(seconds):
			counts.append(seconds)
			if seconds == 2 and pictures:
				await _photo(number + "-largada")
		await process_frame
	_check(race_id + " · Contagem 3, 2 e 1", counts == [3, 2, 1])
	if not _check(race_id + " · Largada autorizada", game.v.phase == "running"):
		return false
	var race := CupRide.new(index, game.track.length, opponents)
	var took_start := false
	var took_scene := false
	var target: float = [259.0, 660.0, 1050.0, 692.0][index]
	while game.v.phase == "running":
		var v: Dictionary = game.v
		if delay > 0.0 and v.elapsed >= delay:
			game.demo = true
		race.record(v)
		if Time.get_ticks_msec() >= guard or v.elapsed >= 180.0 or not race.stats.valid:
			return _check(race_id + " · Volta dentro do limite com estado finito", false)
		if pictures and not took_start and v.elapsed >= 4.2:
			await _photo(number + "-pelotao")
			took_start = true
		if pictures and not took_scene and v.ride.s >= target:
			await _photo(number + "-pista")
			took_scene = true
		await process_frame
	game.demo = false
	var final: Dictionary = game.v
	if not _check(race_id + " · Chegada sem queda no percurso automático", final.phase == "finish"):
		return false
	var trace := race.review(final, _check, race_id, folder)
	records.races.append(trace)
	var improved: bool = _bests[index] < 0.0 or final.elapsed < float(_bests[index]) - 0.00001
	if improved:
		_bests[index] = final.elapsed
	_check(race_id + " · Apenas o recorde da pista atual pode melhorar", CupRules.same_times(_bests, final.records) and absf(final.best - _bests[index]) < CupRules.EPS)
	_check(race_id + " · Aviso de recorde coerente", final.newBest == improved)
	if cup:
		_finishes.append({"elapsed": final.elapsed, "position": final.position})
		if not _previous_table.is_empty():
			var preserved: Dictionary = final.cup.duplicate(true)
			preserved.round = _previous_table.round
			preserved.results = preserved.results.slice(0, _previous_table.round)
			_check(race_id + " · Etapas anteriores preservadas", CupRules.same_cup(_previous_table, preserved))
		_previous_table = final.cup.duplicate(true)
		trace["computedTable"] = CupRules.independent_score(final.cup, _finishes, _check, race_id)
	elif not _previous_table.is_empty():
		_check(race_id + " · Modalidade externa não pontua na Copa", CupRules.same_cup(_previous_table, final.cup))
	_snapshot(race_id)
	var podium: bool = cup and index == 3
	if not _check(race_id + " · Premiação exclusiva da última etapa", bool(final.get("podium", false)) == podium):
		return false
	if podium and not await _inspect_podium():
		return false
	await _frames(8)
	await _photo(number + "-resultado")
	print("COPA ETAPA ", race_id, " · ", snappedf(final.elapsed, 0.001), " s · posição ", final.position, " · ", final.cup.round, " etapas")
	return true


func _inspect_podium() -> bool:
	var awards: Node3D = game.get_node_or_null("Podio/Premiacao")
	if not _check("Pódio visível substitui as motos", awards != null and awards.is_visible_in_tree() and not game.bike.is_visible_in_tree() and not game.has_node("Pelotao")):
		return false
	var recipients: Array = []
	for position in 3:
		var step: Node3D = awards.get_node_or_null("Step%d" % (position + 1))
		var athlete: Node3D = awards.get_node_or_null("Place%d" % (position + 1))
		if not _check("Degrau e piloto da posição %d" % (position + 1), step and athlete and athlete.is_visible_in_tree() and step.has_node("Driver") and step.has_node("Points")):
			return false
		var entry: Dictionary = game.v.cup.standings[position]
		var material: ShaderMaterial = step.get_node("Face").mesh.material
		var team: Color = material.get_shader_parameter("team")
		_check("Cor do piloto classificado em %dº" % (position + 1), team.is_equal_approx(entry.color))
		recipients.append({"id": entry.id, "name": entry.name, "points": entry.points})
	var trophy: Node3D = awards.get_node("Place1")._cup
	if not _check("Troféu nas mãos do vencedor", trophy and trophy.is_visible_in_tree()):
		return false
	var before: float = trophy.global_position.y
	await _frames(42)
	var lift: float = trophy.global_position.y - before
	records["podium"] = {"topThree": recipients, "liftM": lift}
	_check("Vencedor levanta o troféu", lift > 0.3)
	_check("Três premiados no enquadramento", [1, 2, 3].all(func(i): return game.camera.is_position_in_frustum(awards.get_node("Place%d" % i).global_position + Vector3.UP)))
	return true


func _reopen(label_id: String) -> bool:
	var assist: bool = game.v.assist
	await _frames(12)
	await _unload()
	var cfg := ConfigFile.new()
	if not _check("Perfil descartável gravado em disco", cfg.load(PROFILE) == OK and not cfg.get_sections().is_empty()):
		return false
	_check("Assistência gravada no arquivo de teste", cfg.get_value("pilotagem", "freio_assistido", null) == assist)
	if not await _load_game():
		return false
	var view: Dictionary = game.v
	_check("Retomar conserva o modo de frenagem", view.assist == assist)
	_snapshot(label_id)
	_check("Retomar conserva a Copa e seus resultados", CupRules.same_cup(_previous_table, view.cup))
	CupRules.independent_score(view.cup, _finishes, _check, label_id)
	_check("Retomar conserva cada recorde", CupRules.same_times(_bests, view.records))
	return true


func _case_cup() -> bool:
	if not await _load_game():
		return false
	_check("Freio manual por padrão", not game.v.assist)
	await _dispatch("championship")
	if not await _at_grid(0, true, true) or not await _exercise_controls():
		return false
	for index in 4:
		if not await _drive("copa-%d" % (index + 1), index, true, true):
			return false
		await _dispatch("restart")
		_check("Chegada definitiva bloqueia uma segunda pontuação", game.v.phase == "finish" and CupRules.same_cup(game.v.cup, _previous_table))
		if index == 0:
			if not await _mouse("menu") or not await _mouse("settings") or not await _mouse("assist") or not await _mouse("close"):
				return false
			_check("Assistência habilitada no painel antes da gravação", game.v.assist)
			if not await _reopen("retomar-primeira"):
				return false
			if not await _mouse("settings") or not await _mouse("assist") or not await _mouse("close"):
				return false
			_check("Voltar ao modo manual conserva o campeonato", not game.v.assist and game.v.cup.round == 1)
			await _dispatch("championship")
		else:
			await _dispatch("next")
	if not await _phase("menu", 20.0):
		return false
	if not await _reopen("retomar-final"):
		return false
	if not await _review_podium():
		return false
	return _check("Quatro etapas encerradas com quatro recordes", game.v.cup.round == 4 and _bests.min() > 0.0)


func _case_modes() -> bool:
	if not await _load_game():
		return false
	for invalid in [-1, 4]:
		await _dispatch("time_trial", invalid)
		_check("Pista fora do catálogo ignorada", game.v.phase == "menu" and game.v.cup.round == 0)
	await _dispatch("reset_cup", 2)
	if not await _drive("copa-antes-dos-modos", 0, true, true):
		return false
	_check("Dificuldade alta preservada", game.v.cup.difficulty == 2)
	for mode: Array in [["quick", 2, 0.0], ["time_trial", 1, 0.0], ["time_trial", 3, 0.0], ["time_trial", 2, 1.2], ["time_trial", 0, 0.8]]:
		await _dispatch("menu")
		if not await _phase("menu", 20.0):
			return false
		await _dispatch(mode[0], mode[1])
		var race_id := "%s-%d" % [mode[0], int(mode[1]) + 1]
		if not await _drive(race_id, mode[1], false, mode[0] == "quick", mode[2]):
			return false
	if not await _reopen("apos-modos"):
		return false
	await _dispatch("difficulty", 0)
	_check("Nova preferência não muda a dificuldade da Copa em curso", game.v.difficulty == 0 and game.v.cup.difficulty == 2)
	await _dispatch("championship")
	if not await _at_grid(1, true, true):
		return false
	await _dispatch("menu")
	if not await _phase("menu", 20.0):
		return false
	for level in [0, 1]:
		await _dispatch("reset_cup", level)
		if not await _at_grid(0, true, true):
			return false
		_check("Nova Copa · dificuldade %d e placar inicial" % level, game.v.cup.difficulty == level and game.v.cup.round == 0 and game.v.cup.results.is_empty())
		_check("Nova Copa conserva os quatro recordes", CupRules.same_times(_bests, game.v.records))
		await _dispatch("menu")
		if not await _phase("menu", 20.0):
			return false
	return true


func _case_visual() -> bool:
	if not await _load_game():
		return false
	if not await _mouse("cup"):
		return false
	if not await _mouse("difficulty"):
		return false
	# Native pointer queries are independent of the synthetic cursor pushed
	# into a hidden viewport. The click must cycle by one position either
	# way. Choose the remaining step explicitly with the keyboard.
	if not _check("Clique seleciona a linha de dificuldade", _focused("difficulty")):
		return false
	if not _check("Clique altera a categoria", game.v.difficulty in [1, 2]):
		return false
	if game.v.difficulty == 1:
		await _press(KEY_RIGHT)
	if not _check("Categoria Profissional selecionada pelo menu", game.v.difficulty == 2):
		return false
	if not await _mouse("championship"):
		return false
	for index in 4:
		# A short normal reaction time keeps the pack visible at launch.
		if not await _drive("etapa-%d" % (index + 1), index, true, true, 0.65):
			return false
		if index == 3:
			if not _layout("Pódio", ["next", "standings", "stage_result"]):
				return false
			if not await _mouse("standings"):
				return false
			await _frames(8)
			await _photo("classificacao-final")
			if not await _mouse("back"):
				return false
			if not await _mouse("stage_result"):
				return false
			await _frames(8)
			await _photo("ultima-corrida")
			if not await _mouse("back"):
				return false
			_check("Voltar ao pódio após rever a última corrida", game.v.podium and _available("next") and _available("stage_result"))
		if not await _mouse("next"):
			return false
	if not await _phase("menu", 20.0):
		return false
	await _frames(16)
	await _photo("menu-final")
	_check("Sair da premiação restaura a moto", not game.v.podium and game.bike.is_visible_in_tree() and not game.has_node("Podio"))
	if not await _review_podium():
		return false
	return _check("Quatro largadas, pelotões, trechos, resultados, classificação e menu", records.screenshots.size() >= 21)


func _review_podium() -> bool:
	if not await _mouse("cup"):
		return false
	if not _layout("Campeonato encerrado", ["podium", "standings", "new_cup", "back"]):
		return false
	_check("Copa completa não oferece quinta largada", not _available("championship"))
	await _frames(12)
	await _photo("copa-completa")
	if suite == "cup":
		if not _check("Ver pódio recebe o foco na Copa encerrada", _focused("podium")):
			return false
		await _press(KEY_ENTER)
	elif not await _mouse("podium"):
		return false
	if not await _phase("finish"):
		return false
	if not _check("Premiação reaberta na Arena", game.v.stage == 3 and game.v.podium and game.has_node("Podio/Premiacao")):
		return false
	await _frames(36)
	await _photo("podio-reaberto")
	_snapshot("rever-podio")
	var last: Dictionary = _finishes.back()
	_check("Pódio conserva pontos e recordes", CupRules.same_cup(_previous_table, game.v.cup) and CupRules.same_times(_bests, game.v.records))
	_check("Tempo e posição da etapa final reaparecem sem novo recorde", absf(game.v.elapsed - last.elapsed) < CupRules.EPS and game.v.position == last.position and not game.v.newBest)
	if not await _mouse("stage_result"):
		return false
	var fourth: Array = game.v.cup.results[3]
	_check("Ordem da corrida da Arena restaurada", game.v.results == fourth)
	if not await _mouse("back") or not await _mouse("standings") or not await _mouse("back"):
		return false
	if not await _mouse("next") or not await _phase("menu"):
		return false
	return _check("Rever a cerimônia não altera a Copa", not game.v.podium and game.bike.is_visible_in_tree() and CupRules.same_cup(_previous_table, game.v.cup))


func _available(key: String) -> bool:
	var button: BaseButton = game.hud.button_for(key)
	return is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled


func _focused(key: String) -> bool:
	return _available(key) and root.gui_get_focus_owner() == game.hud.button_for(key)


func _mouse(key: String) -> bool:
	if key == "quit" and _available("cancel"):
		return _check("Roteiro não confirma a saída", false)
	records.interactions.append({"mouse": key, "from": game.v.phase})
	if not await _click(key):
		return false
	if game.hud.busy():
		if not await _until(func(): return not game.hud.busy(), 35.0, "Transição concluída · " + key):
			return false
	return true


func _layout(caption: String, actions: Array) -> bool:
	var rects: Array[Rect2] = []
	var valid := true
	for key: String in actions:
		if not _available(key):
			valid = false
			continue
		var button: BaseButton = game.hud.button_for(key)
		var box: Rect2 = button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
		valid = valid and root.get_visible_rect().grow(0.01).encloses(box) and button.focus_mode == Control.FOCUS_ALL
		for other in rects:
			valid = valid and not other.has_point(box.get_center()) and not box.has_point(other.get_center())
		rects.append(box)
	return _check(caption + " · Botões visíveis, navegáveis e sem sobreposição dos centros", valid)


func _case_ui() -> bool:
	return await _case_menus()


func _case_transitions() -> bool:
	if not await _load_game():
		return false
	records["transitions"] = []
	for flow: Array in [["cup", "championship", 0], ["quick", "stage2", 2]]:
		if not await _mouse(flow[0]):
			return false
		await _frames(10)
		if not await _watch_transition(flow[1], flow[2]):
			return false
		if not await _mouse("pause") or not await _phase("paused") or not await _mouse("resume"):
			return false
		if not await _phase("running", 8.0):
			return false
		_key(KEY_W, true)
		var accepted := await _until(func(): return game.v.ride.speed > 6.0 and game.v.ride.s >= 5.0, 5.0, "Acelerador liberado após a transição de " + str(flow[0]))
		_key(KEY_W, false)
		if not accepted:
			return false
		await _press(KEY_F)
		_check("F aceito após dissolução", game.v.assist and game.v.assist_note > 0.)
		await _photo(flow[1] + "-corrida")
		await _pad(JOY_BUTTON_LEFT_SHOULDER)
		_check("LB aceito após dissolução", not game.v.assist and game.v.assist_note > 0.)
		if not await _mouse("pause") or not await _phase("paused") or not await _mouse("menu") or not await _phase("menu"):
			return false
	return true


func _watch_transition(action: String, index: int) -> bool:
	var shade: Control = game.hud._shade
	var before: bool = not shade.visible and not game.hud.busy()
	var prefix := "Transição de " + action + " · "
	records.interactions.append({"mouse": action, "from": game.v.phase})
	if not await _click(action, 0):
		return false
	if not _check(prefix + "Iniciada com o clique", before and game.hud.busy() and shade.is_visible_in_tree() and shade.modulate.a <= 0.001):
		return false
	var frames: Array = []
	var protected := true
	var solid := false
	var rising := false
	var falling := false
	var frozen := true
	var observed_countdown := false
	while game.hud.busy() and frames.size() < 120:
		var alpha := shade.modulate.a
		frames.append({"a": snappedf(alpha, 0.001), "phase": game.v.phase})
		protected = protected and game.hud._pending_stage == index and shade.is_visible_in_tree() and shade.mouse_filter == Control.MOUSE_FILTER_STOP
		if game.v.phase == "countdown":
			observed_countdown = true
			frozen = frozen and game.v.elapsed == 0 and game.v.remaining >= 2.99 and game.v.ride.speed < 0.01
		if alpha > 0.01 and alpha < 0.99:
			rising = rising or not solid
			falling = falling or solid
		if not solid and alpha >= 0.999:
			solid = true
			await _photo(action + "-transicao")
		await process_frame
	frames.append({"a": snappedf(shade.modulate.a, 0.001), "phase": game.v.phase})
	records.transitions.append({"action": action, "stage": index, "samples": frames})
	_check(prefix + "Entrada gradual, cobertura total e dissolução", rising and solid and falling)
	_check(prefix + "Destino correto e mouse bloqueado durante a troca", protected)
	_check(prefix + "A contagem só começa ao terminar a transição", observed_countdown and frozen)
	if not _check(prefix + "Sem bloqueio residual de comandos", not game.hud.busy() and not shade.visible and shade.modulate.a < 0.001 and shade.mouse_filter == Control.MOUSE_FILTER_IGNORE):
		return false
	if not await _at_grid(index, action == "championship", true):
		return false
	await _photo(action + "-largada")
	return true


func _case_menus() -> bool:
	if not await _load_game():
		return false
	await _frames(24)
	if not _layout("Início", ["cup", "quick", "time_trial", "compare", "settings", "quit"]):
		return false
	_check("Campeonato selecionado ao iniciar", _focused("cup"))
	await _photo("menu")
	await _press(KEY_S)
	_check("S destaca corrida rápida", _focused("quick"))
	await _press(KEY_W)
	_check("W destaca a Copa", _focused("cup"))
	await _pad(JOY_BUTTON_A)
	await _frames(12)
	if not _layout("Copa inicial", ["championship", "difficulty", "back"]):
		return false
	_check("Copa nova sem classificação herdada", not _available("standings") and not _available("new_cup") and not _available("podium"))
	await _photo("copa")
	await _press(KEY_S)
	await _press(KEY_RIGHT)
	_check("Seta avança a dificuldade", game.v.difficulty == 1)
	await _press(KEY_LEFT)
	_check("Seta retrocede a dificuldade", game.v.difficulty == 0)
	await _pad(JOY_BUTTON_B)
	_check("Controle B retorna ao campeonato no menu", _focused("cup"))
	if not await _panels():
		return false
	if not await _mouse("settings") or not _layout("Ajustes", ["low", "medium", "high", "sound", "vsync", "assist", "close"]):
		return false
	if not _check("Modo manual ao iniciar", not game.v.assist) or not await _mouse("assist"):
		return false
	_check("Clique ativa o freio assistido", game.v.assist)
	await _frames(6)
	await _photo("assistido")
	await _press(KEY_F)
	_check("F também desliga a assistência nos ajustes", not game.v.assist)
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB também liga a assistência nos ajustes", game.v.assist)
	if not await _mouse("close"):
		return false
	if not await _comparison():
		return false
	if not await _mouse("quit"):
		return false
	_check("Confirmação de saída começa em Cancelar", _focused("cancel"))
	await _press(KEY_ESCAPE)
	if not _check("Cancelar a saída mantém o jogo aberto", _available("cup")):
		return false
	if not await _mouse("quick"):
		return false
	await _frames(14)
	if not _layout("Corrida rápida", ["stage0", "stage1", "stage2", "stage3", "difficulty", "back"]):
		return false
	_check("Primeira pista selecionada", _focused("stage0"))
	await _photo("pistas-serra")
	for index in range(1, 4):
		await _press(KEY_S)
		await _frames(9)
		_check("Selecionar pista %d por tecla" % (index + 1), _focused("stage%d" % index))
		await _photo(["", "pistas-vale", "pistas-dunas", "pistas-arena"][index])
	await _press(KEY_T)
	_check("Reinício não pula o seletor", game.v.phase == "menu" and _available("stage3"))
	if not await _mouse("stage2") or not await _at_grid(2, false, true):
		return false
	_check("Freio assistido selecionado na largada", game.v.assist)
	await _frames(4)
	await _photo("largada-assistida")
	await _press(KEY_F)
	_check("F volta ao modo manual durante a contagem", not game.v.assist)
	await _press(KEY_ESCAPE)
	if not await _phase("paused"):
		return false
	if not _layout("Pausa", ["resume", "reset", "restart", "settings", "assets", "menu"]):
		return false
	await _frames(10)
	await _photo("pausa")
	if not await _models_drawer("paused"):
		return false
	if not await _mouse("resume") or not await _phase("countdown"):
		return false
	if not await _mouse("pause") or not await _mouse("menu") or not await _phase("menu"):
		return false
	if not await _mouse("time_trial"):
		return false
	_check("Contrarrelógio não oferece nível de adversários", not _available("difficulty"))
	_check("Pista anterior mantida ao alternar modalidade", _focused("stage2"))
	await _pad(JOY_BUTTON_DPAD_DOWN)
	if not _check("Direcional seleciona a Arena", _focused("stage3")):
		return false
	await _pad(JOY_BUTTON_A)
	if not await _until(func(): return not game.hud.busy(), 35.0, "A abre a pista selecionada"):
		return false
	if not await _at_grid(3, false, false):
		return false
	await _pad(JOY_BUTTON_START)
	if not await _phase("paused") or not await _mouse("menu"):
		return false
	if not await _mouse("cup"):
		return false
	if not _check("Foco em iniciar a Copa", _focused("championship")):
		return false
	await _press(KEY_ENTER)
	if not await _until(func(): return not game.hud.busy(), 35.0, "Enter inicia a Copa"):
		return false
	if not await _drive("copa-pelo-menu", 0, true, true):
		return false
	if not _layout("Chegada", ["next", "standings", "menu"]):
		return false
	if not await _mouse("standings"):
		return false
	await _frames(10)
	await _photo("classificacao-parcial")
	await _pad(JOY_BUTTON_B)
	if not _check("Voltar da classificação preserva o resultado", _available("next") and game.v.cup.round == 1):
		return false
	if not await _mouse("menu") or not await _mouse("cup"):
		return false
	if not _layout("Copa em andamento", ["championship", "standings", "new_cup", "back"]):
		return false
	_check("Pódio indisponível antes da quarta etapa", not _available("podium"))
	await _frames(10)
	await _photo("continuar")
	if not await _mouse("new_cup"):
		return false
	if not _check("Confirmar nova Copa começa em Cancelar", _focused("cancel")):
		return false
	await _frames(10)
	await _photo("confirmacao")
	await _pad(JOY_BUTTON_A)
	_check("Cancelar preserva o progresso", _available("championship") and CupRules.same_cup(_previous_table, game.v.cup))
	if not await _mouse("championship") or not await _at_grid(1, true, true):
		return false
	if not await _mouse("pause") or not await _mouse("menu") or not await _mouse("cup"):
		return false
	if not await _mouse("new_cup") or not await _mouse("reset_cup"):
		return false
	if not await _at_grid(0, true, true):
		return false
	return _check("Confirmar nova Copa limpa classificação e conserva recorde", game.v.cup.round == 0 and CupRules.same_times(_bests, game.v.records))
