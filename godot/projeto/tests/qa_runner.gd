extends SceneTree
## Run with --script res://tests/qa_runner.gd -- --qa --suite=integration --round=01
## integration and fixtures use --headless. On Windows, visual, smoke with images
## and lap MUST run via sem_janela.py, --audio-driver Dummy --resolution 1920x1080.
## No OS keyboard events, physical cursor movement or access to user save files.

const Assets = preload("res://tests/qa_assets.gd")
const Metrics = preload("res://tests/qa_metrics.gd")
const SHOTS := ["01-reta", "02-curva", "03-agua-lama", "04-alta-velocidade", "05-chuva-nevoa", "06a-blocos", "06b-combo", "07-comparador"]
const SUITES := ["self", "fixtures", "smoke", "integration", "visual", "lap"]

var game
var suite := "integration"
var label := "local"
var folder := ""
var graphical := false
var pictures := false
var failed := 0
var held: Array[Key] = []
var records := {"checks": [], "screenshots": {}, "status": "incomplete"}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--qa"):
		printerr("Use -- --qa para isolar as preferências do jogador.")
		quit(2)
		return
	for arg: String in args:
		if arg.begins_with("--suite="):
			suite = arg.trim_prefix("--suite=")
		if arg.begins_with("--round="):
			label = arg.trim_prefix("--round=")
	graphical = DisplayServer.get_name() != "headless"
	pictures = graphical and suite in ["smoke", "visual"]
	var invalid := label.is_empty() or label.length() > 48 or not label.replace("-", "_").is_valid_filename() or "." in label
	if not SUITES.has(suite) or invalid or (suite in ["visual", "lap"] and not graphical):
		printerr("Suíte, nome da rodada ou modo de exibição incompatível.")
		quit(2)
		return
	if graphical and (AudioServer.get_driver_name() != "Dummy" or OS.get_cmdline_args().has("--fixed-fps")):
		printerr("A medição gráfica requer áudio Dummy e relógio real.")
		quit(2)
		return
	folder = ProjectSettings.globalize_path("res://../relatorios/qa").simplify_path().path_join(label).path_join(suite)
	if suite != "self" and DirAccess.make_dir_recursive_absolute(folder) != OK:
		printerr("Não foi possível criar a pasta de resultados.")
		quit(2)
		return
	records["suite"] = suite
	records["round"] = label
	records["startedUtc"] = Time.get_datetime_string_from_system(true)
	records["engine"] = Engine.get_version_info().string
	records["physicsHz"] = Engine.physics_ticks_per_second
	records["display"] = DisplayServer.get_name()
	records["audio"] = AudioServer.get_driver_name()
	records["timingEnabled"] = graphical and suite in ["visual", "lap"]
	records["skipStudio"] = args.has("--skip-studio") and suite in ["integration", "smoke"]
	if graphical:
		records["gpu"] = RenderingServer.get_video_adapter_name()
		records["driver"] = RenderingServer.get_current_rendering_driver_name()
		records["renderer"] = RenderingServer.get_current_rendering_method()
	call_deferred("_run")


func _check(name: String, result: bool) -> bool:
	records.checks.append({"name": name, "ok": result})
	if not result:
		failed += 1
		printerr("FALHOU · ", name)
	return result


func _run() -> void:
	await process_frame
	# Native decorations can reduce the client area by 19 px on a 1080p
	# desktop. Size the hidden client before the game creates any viewports.
	if graphical and root.size != Vector2i(1920, 1080):
		root.borderless = true
		root.size = Vector2i(1920, 1080)
		await _frames(3)
	var tasks: Array[String]
	match suite:
		"self":
			tasks = ["_self_test"]
		"fixtures":
			tasks = ["_fixtures"]
		"lap":
			tasks = ["_boot", "_lap"]
		"smoke":
			tasks = ["_boot", "_panels", "_comparison", "_start"]
		_:
			tasks = ["_boot", "_panels", "_comparison", "_start", "_controls", "_collision", "_lap"]
	if records.skipStudio:
		tasks.erase("_comparison")
	for method: String in tasks:
		print("QA ", suite, " · ", method, " · ", Time.get_ticks_msec(), " ms")
		if await call(method) != true:
			_check("Concluir " + method, false)
			break
	if failed and pictures and is_instance_valid(game):
		await _picture("falha")
	_release_all()
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
		await process_frame
		# The dummy audio thread runs on a real clock even with --fixed-fps.
		# Let its pending WAV playbacks drain after the scene has been freed.
		var drain_until := Time.get_ticks_msec() + 140
		while Time.get_ticks_msec() < drain_until:
			OS.delay_msec(4)
			await process_frame
	if records.checks.is_empty():
		_check("Executar pelo menos uma verificação", false)
	for shot: Dictionary in records.screenshots.values():
		shot["sha256"] = FileAccess.get_sha256(folder.path_join(shot.file))
	records["endedUtc"] = Time.get_datetime_string_from_system(true)
	records["status"] = "passed" if failed == 0 else "failed"
	records["failed"] = failed
	if suite != "self":
		var file := FileAccess.open(folder.path_join("report.json"), FileAccess.WRITE)
		if not file or not file.store_string(JSON.stringify(records, "\t", true, true) + "\n"):
			printerr("Falha ao gravar report.json")
			quit(2)
			return
		file.close()
	print("QA RESULT ", records.checks.size() - failed, "/", records.checks.size(), " · ", records.status)
	quit(1 if failed else 0)


func _self_test() -> bool:
	_check("Caminho de saída delimitado", folder.ends_with("/relatorios/qa/" + label + "/self"))
	var metrics := Metrics.new()
	metrics.rows = [PackedInt64Array([10000, 10000, 340000, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 10, 100, 0]),
		PackedInt64Array([40000, 30000, 610000, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 20, 200, 1])]
	_check("Fórmula de FPS", is_equal_approx(metrics.timing(false).meanFps, 50.0))
	_check("Fórmula de 1% baixo", is_equal_approx(metrics.timing(false).onePercentLowFps, 100.0 / 3.0))
	_check("Amostra separada de desempenho", metrics.timing(true).intervals == 1 and metrics.timing(true).afterPictureCount == 0)
	_key(KEY_W, true)
	await process_frame
	_check("Entrada sintética no processo", Input.is_key_pressed(KEY_W) and Input.is_physical_key_pressed(KEY_W))
	_key(KEY_W, false)
	await process_frame
	_check("Liberação da entrada sintética", not Input.is_key_pressed(KEY_W) and not Input.is_physical_key_pressed(KEY_W))
	if OS.get_cmdline_user_args().has("--negative"):
		_check("Falha deliberada para validar o código de saída", false)
	return true


func _fixtures() -> bool:
	var circuit = load("res://track/circuit.gd").new()
	records["track"] = Assets.circuit(circuit, _check)
	records["models"] = Assets.benchmark(_check)
	return not records.track.is_empty() and not records.models.is_empty()


func _boot() -> bool:
	var scene := load("res://scenes/main.tscn") as PackedScene
	if not _check("Carregar a cena principal", scene != null):
		return false
	game = scene.instantiate()
	root.add_child(game)
	current_scene = game
	if not await _until(func(): return game.ready_to_play, 40.0, "Concluir carregamento"):
		return false
	await _frames(4)
	records["viewport"] = [root.size.x, root.size.y]
	_check("Física a 120 Hz", Engine.physics_ticks_per_second == 120)
	_check("Menu inicial", game.v.phase == "menu")
	_check("Modo detalhado com Tripo", game.v.detailed and game.v.hasTripo)
	_check("Câmera principal em uso", game.camera == root.get_camera_3d())
	_check("Preferências de volume válidas", game.v.music >= 0 and game.v.music <= 100 and game.v.effects >= 0 and game.v.effects <= 100)
	var score: AudioStreamPlayer = game.audio.score
	_check("Trilha local em reprodução contínua", score.playing and score.bus == &"Music" and score.stream is AudioStreamWAV and score.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	var playing := true
	for name: String in ["idle", "mid", "high", "rain", "wind", "dirt", "mud", "gravel", "skid"]:
		var voice: AudioStreamPlayer = game.audio.voices[name]
		playing = playing and voice.playing and voice.stream != null and voice.bus == &"Effects"
	_check("Camadas de motor, ambiente e terreno carregadas", playing)
	if graphical:
		records["vsyncMode"] = DisplayServer.window_get_vsync_mode()
		records["maxFps"] = Engine.max_fps
		if "--expect-sync-off" in OS.get_cmdline_user_args() and records.vsyncMode != DisplayServer.VSYNC_DISABLED:
			return _check("VSync desativado na janela", false)
		if "--expect-sync-on" in OS.get_cmdline_user_args() and records.vsyncMode != DisplayServer.VSYNC_ENABLED:
			return _check("VSync ativado na janela", false)
		_check("Forward+ em Vulkan", records.renderer == "forward_plus" and str(records.driver).to_lower() == "vulkan")
		_check("Janela de teste em 1920 × 1080", root.size == Vector2i(1920, 1080))
	if suite == "integration":
		records["track"] = Assets.circuit(game.track, _check)
		records["models"] = Assets.benchmark(_check)
		if records.track.is_empty() or records.models.is_empty():
			return false
	await _picture("menu")
	return true


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _until(condition: Callable, seconds: float, test: String) -> bool:
	var deadline := Time.get_ticks_msec() + roundi(seconds * 1000)
	var frames_left := ceili(seconds * 300.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline or frames_left <= 0:
			return _check(test, false)
		frames_left -= 1
		await process_frame
	return _check(test, true)


func _phase(expected: String, seconds: float = 4.0) -> bool:
	return await _until(func(): return game.v.phase == expected, seconds, "Entrar em " + expected)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	if down and not held.has(code):
		held.append(code)
	elif not down:
		held.erase(code)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _release_all() -> void:
	for code: Key in held.duplicate():
		_key(code, false)


func _press(code: Key) -> void:
	_key(code, true)
	await process_frame
	_key(code, false)
	await process_frame


func _click(action: String, settle_frames := 2) -> bool:
	await _frames(2)
	var button: BaseButton = game.hud.button_for(action)
	if not _check("Botão visível · " + action, is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled):
		return false
	var center: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	_check("Botão acessível e dentro da tela · " + action, root.get_visible_rect().has_point(center) and (button.focus_mode == Control.FOCUS_ALL or game.v.phase in ["running", "crash", "countdown"]))
	var move := InputEventMouseMotion.new()
	move.position = center
	move.global_position = center
	root.push_input(move, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	move.position = Vector2.ONE
	move.global_position = Vector2.ONE
	root.push_input(move, true)
	await _frames(settle_frames)
	return true


func _picture(id: String) -> void:
	if not pictures or records.screenshots.has(id):
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if not _check("Imagem renderizada · " + id, img != null and not img.is_empty()):
		return
	var filename := id + ".png"
	var state: Dictionary = game.v
	var start := Time.get_ticks_usec()
	var ok := img.save_png(folder.path_join(filename)) == OK
	records.screenshots[id] = {
		"file": filename, "width": img.get_width(), "height": img.get_height(),
		"phase": state.phase, "s": state.ride.s, "speedKmh": state.ride.speed * 3.6,
		"gear": state.ride.gear, "surface": state.ride.surface, "elapsed": state.elapsed,
		"detailed": state.detailed, "quality": state.quality, "encodeUs": Time.get_ticks_usec() - start
	}
	_check("Salvar PNG integral · " + id, ok and img.get_size() == Vector2i(1920, 1080))
	print("QA foto ", id, " · ", roundi(state.ride.s), " m")


func _panels() -> bool:
	if not await _click("settings"):
		return false
	if not _check("Ajustes abertos", game.hud.modal_open()):
		return false
	var muted: bool = game.v.muted
	await _press(KEY_M)
	_check("Atalho de áudio no painel", game.v.muted != muted)
	var music_bus := AudioServer.get_bus_index("Music")
	var effects_bus := AudioServer.get_bus_index("Effects")
	_check("Silenciamento nos dois barramentos", AudioServer.is_bus_mute(music_bus) == game.v.muted and AudioServer.is_bus_mute(effects_bus) == game.v.muted)
	await _click("sound")
	_check("Botão de áudio restaura o estado", game.v.muted == muted)
	for quality: String in ["low", "medium", "high"]:
		await _click(quality)
		_check("Qualidade selecionada · " + quality, game.v.quality == quality)
	for kind: String in ["music", "effects"]:
		var slider: HSlider = game.hud.slider_for(kind)
		if not _check("Controle visível · " + kind, is_instance_valid(slider) and slider.is_visible_in_tree()):
			return false
		var original := int(slider.value)
		var target := 38 if original != 38 else 67
		slider.value = target
		await _frames(2)
		_check("Volume independente · " + kind, int(game.v[kind]) == target)
		var which := music_bus if kind == "music" else effects_bus
		var other := music_bus if kind == "effects" else effects_bus
		slider.value = 0
		await _frames(2)
		_check("Zerar apenas o barramento escolhido · " + kind, AudioServer.is_bus_mute(which) and not AudioServer.is_bus_mute(other))
		slider.value = original
	await _frames(3)
	await _picture("ajustes")
	if suite == "smoke":
		var initial: bool = game.v.vsync
		var modes: Array[int] = []
		for expected: bool in [not initial, initial]:
			if not await _click("vsync"):
				return false
			await _frames(3)
			_check("Sincronização na interface · " + str(expected), game.v.vsync == expected)
			if graphical:
				var actual := DisplayServer.window_get_vsync_mode()
				modes.append(actual)
				_check("Sincronização aplicada na janela · " + str(expected), actual == (DisplayServer.VSYNC_ENABLED if expected else DisplayServer.VSYNC_DISABLED))
				if not expected:
					await _picture("vsync-desligado")
		records["vsyncAfterClicks"] = modes
	await _press(KEY_ESCAPE)
	_check("Esc fecha apenas a gaveta", not game.hud.modal_open() and game.v.phase == "menu")
	# The championship menu places Models inside a paused race. The previous
	# edition also exposed the same drawer directly on the title screen.
	if not is_instance_valid(game.hud.button_for("assets")):
		return true
	return await _models_drawer("menu")


func _models_drawer(source: String) -> bool:
	if not await _click("assets"):
		return false
	_check("Painel de modelos aberto", game.hud.modal_open())
	if source == "running":
		_check("Modelos pausam a corrida", game.v.phase == "paused")
	await _picture("modelos")
	for down: bool in [true, false]:
		var joy := InputEventJoypadButton.new()
		joy.button_index = JOY_BUTTON_Y
		joy.pressed = down
		root.push_input(joy, true)
	await _frames(2)
	_check("Botão Y sintético alterna modelos na gaveta", not game.v.detailed)
	await _press(KEY_B)
	_check("B restaura os modelos na gaveta", game.v.detailed)
	if source == "running":
		await _press(KEY_ESCAPE)
	else:
		await _click("close")
	return _check("Fechar os modelos e retornar à tela de origem", not game.hud.modal_open() and game.v.phase == source)


func _comparison() -> bool:
	if not await _click("compare") or not await _phase("compare", 15.0):
		return false
	await _frames(5)
	var viewer = game.studio
	if not _check("Oficina 3D visível", is_instance_valid(viewer) and viewer.is_visible_in_tree()):
		return false
	if suite in ["smoke", "ui", "menus"]:
		await _studio_details(viewer)
	_check("Oficina mantém a trilha e silencia efeitos da pista", game.audio.score.playing and AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")))
	if not viewer.spinning:
		viewer.act("spin")
	var angle: float = viewer.angle
	await _frames(16)
	_check("Giro automático", absf(angle_difference(angle, viewer.angle)) > 0.0001)
	viewer.act("spin")
	angle = viewer.angle
	await _frames(6)
	_check("Pausa do giro", not viewer.spinning and absf(angle_difference(angle, viewer.angle)) < 0.00001)
	viewer.act("reset")
	if viewer.spinning:
		viewer.act("spin")
	await _frames(5)
	await _picture("07-comparador")
	viewer.act("mesh")
	await _frames(3)
	_check("Malha ativa", viewer.wire)
	await _picture("malha")
	viewer.act("mesh")
	viewer.act("zoom_in")
	await _frames(4)
	var after_zoom: float = viewer.zoom
	_check("Aproximação altera o zoom", absf(after_zoom - 1.0) > 0.001)
	viewer.act("zoom_out")
	await _frames(4)
	_check("Afastamento reverte a direção do zoom", absf(viewer.zoom - 1.0) < absf(after_zoom - 1.0))
	viewer.act("reset")
	await _frames(3)
	_check("Enquadramento restaurado", not viewer.wire and is_equal_approx(viewer.zoom, 1.0))
	viewer.act("info")
	await _frames(3)
	_check("Ficha técnica aberta", viewer.details)
	await _picture("ficha")
	await _press(KEY_ESCAPE)
	_check("Esc fecha apenas a ficha", game.v.phase == "compare" and not viewer.details)
	if game.v.phase == "compare":
		viewer.act("back")
	return await _phase("menu")


func _studio_details(viewer) -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/comparison-benchmark.json"))
	_check("Dados integrais da oficina correspondem ao registro local", expected == viewer.data)
	var left = viewer.left
	var right = viewer.right
	_check("Contagem de triângulos em cada bancada", left.stats.triangles == int(expected.tripo.triangles) and right.stats.triangles == int(expected.native.triangles))
	_check("Mesmo comprimento de exibição em metros", absf(left.stats.size.z - right.stats.size.z) < 0.001)
	var first: Environment = left.viewport.find_world_3d().environment
	var second: Environment = right.viewport.find_world_3d().environment
	_check("Mundos independentes com lente e exposição ACES idênticas", first and second and first != second and first.tonemap_mode == Environment.TONE_MAPPER_ACES and first.tonemap_mode == second.tonemap_mode and first.tonemap_exposure == second.tonemap_exposure and first.tonemap_white == second.tonemap_white and left.camera.fov == right.camera.fov)
	var lights: Array = []
	for bench in [left, right]:
		var rig: Array = []
		for light: DirectionalLight3D in bench.viewport.find_children("*", "DirectionalLight3D", false, false):
			rig.append([light.transform, light.light_color, light.light_energy, light.shadow_enabled, light.shadow_opacity])
		lights.append(rig)
	_check("Três luzes iguais com as mesmas sombras nas duas bancadas", lights[0].size() == 3 and lights[0] == lights[1])
	viewer.act("reset")
	await _frames(3)
	var angle: float = viewer.angle
	await _press(KEY_RIGHT)
	await _frames(3)
	_check("Órbita sincronizada por teclado", viewer.angle != angle and left.camera.transform.is_equal_approx(right.camera.transform))
	var lens: float = left.camera.fov
	await _press(KEY_PLUS)
	await _frames(3)
	_check("Zoom sincronizado nas duas câmeras", left.camera.fov < lens and left.camera.fov == right.camera.fov)
	await _press(KEY_R)
	await _frames(3)
	_check("Restaurar a órbita e as lentes", viewer.angle == angle and left.camera.fov == lens and right.camera.fov == lens)
	var digests := {
		"tripo": expected.tripo.sha256, "astra": expected.native.sha256,
		"ref": expected.reference.imageSHA256, "prompt": expected.reference.promptSHA256,
		"results": FileAccess.get_sha256("res://data/comparison-benchmark.json"),
		"credits": FileAccess.get_sha256("res://licenses/creditos.txt"),
		"studio_log": FileAccess.get_sha256("res://data/tripo-asset-log.json")
	}
	records["workshopFiles"] = {}
	for key: String in digests:
		var bytes: PackedByteArray = viewer.content(key)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(bytes)
		var digest := ctx.finish().hex_encode()
		records.workshopFiles[key] = {"sha256": digest, "bytes": bytes.size()}
		_check("Conteúdo da oficina íntegro · " + key, not bytes.is_empty() and digest == digests[key])


func _start_solo() -> bool:
	if is_instance_valid(game.hud.button_for("time_trial")):
		if not await _click("time_trial"):
			return false
		await _frames(4)
		return await _click("stage0")
	return await _click("start")


func _start() -> bool:
	game.demo = false
	if not await _start_solo() or not await _phase("countdown"):
		return false
	_key(KEY_UP, true)
	await _frames(5)
	_key(KEY_UP, false)
	_check("Contagem bloqueia aceleração e cronômetro", game.v.ride.speed < 0.01 and game.v.elapsed == 0 and game.v.remaining > 0)
	await _picture("contagem")
	if not await _phase("running", 8.0):
		return false
	if not await _until(func(): return game.v.elapsed > 0.9, 3.0, "Cronômetro avança após a largada"):
		return false
	var start_s: float = game.v.ride.s
	await _press(KEY_B)
	await _frames(3)
	_check("Atalho B mostra os blocos", not game.v.detailed)
	await _picture("06a-blocos")
	await _click("toggle")
	_check("Botão restaura Combo sem deslocar a moto", game.v.detailed and absf(game.v.ride.s - start_s) < 0.2)
	await _picture("06b-combo")
	return true


func _controls() -> bool:
	await _press(KEY_TAB)
	_check("Tab permite navegar pelos botões da prova", root.gui_get_focus_owner() == game.hud.button_for("pause"))
	await _press(KEY_ESCAPE)
	_check("Esc sai da navegação sem pausar", game.v.phase == "running")
	if not await _models_drawer("running"):
		return false
	if not await _phase("running"):
		return false
	_key(KEY_W, true)
	if not await _until(func(): return game.v.ride.speed > 7.0, 3.0, "W acelera a moto"):
		return false
	_check("Rotação responde ao acelerador", game.v.ride.rpm > 2500.0)
	_key(KEY_A, true)
	await _until(func(): return game.v.ride.steer < -0.25, 0.6, "A esterça à esquerda")
	_key(KEY_A, false)
	_key(KEY_RIGHT, true)
	await _until(func(): return game.v.ride.steer > 0.25, 0.6, "Seta esterça à direita")
	_key(KEY_RIGHT, false)
	_key(KEY_W, false)
	var r: Dictionary = game.v.ride
	var data: Dictionary = game.hud.telemetry()
	_check("HUD coincide com velocidade, rotação e marcha", int(data.speed) == roundi(r.speed * 3.6) and int(data.rpm) == roundi(r.rpm) and int(data.gear) == int(r.gear))
	_key(KEY_SPACE, true)
	await _until(func(): return game.v.input.rear > 0.5 and game.v.ride.slip > 0.1, 0.75, "Espaço aciona derrapagem")
	_key(KEY_SPACE, false)
	var speed: float = game.v.ride.speed
	_key(KEY_S, true)
	await _until(func(): return game.v.input.brake > 0.5 and game.v.ride.speed < speed - 0.75, 0.8, "S reduz a velocidade")
	_key(KEY_S, false)
	await _press(KEY_ESCAPE)
	if not await _phase("paused"):
		return false
	var t: float = game.v.elapsed
	var s: float = game.v.ride.s
	await _frames(12)
	_check("Pausa congela posição e tempo", t == game.v.elapsed and s == game.v.ride.s)
	await _picture("pausa")
	await _click("resume")
	if not await _phase("running"):
		return false
	await _press(KEY_R)
	_check("Reposição sem zerar o tempo", absf(game.v.ride.s) < 0.4 and game.v.ride.speed < 0.1 and game.v.elapsed >= t)
	return true


func _collision() -> bool:
	# Cross a real gate before a deliberate impact. Repositioning only uses R,
	# the same checkpoint command exposed to the player.
	game.demo = true
	if not await _until(func(): return game.v.checkpoint == 1 and game.v.ride.s > 183.0, 25.0, "Cruzar o primeiro posto"):
		return false
	game.demo = false
	_check("Primeira parcial positiva", game.v.splits.size() == 1 and game.v.split > 0)
	await _press(KEY_R)
	var gate: float = game.track.checkpoints[1]
	_check("Retorno manual ao primeiro posto", absf(game.v.ride.s - gate) < 0.4 and game.v.ride.speed < 0.1)
	_key(KEY_W, true)
	if not await _until(func(): return game.v.ride.speed > 8.0, 3.0, "Retomar após o posto"):
		return false
	_key(KEY_D, true)
	if not await _phase("crash", 5.0):
		return false
	_release_all()
	var t: float = game.v.elapsed
	var at_s: float = game.v.ride.s
	var offset: float = game.v.ride.d
	_check("Queda após colisão lateral", absf(offset) > 4.5 and game.v.ride.crash)
	await _picture("queda")
	if not await _phase("running", 5.0):
		return false
	records["recovery"] = {"collisionS": at_s, "offsetM": offset, "returnS": game.v.ride.s, "elapsedS": game.v.elapsed - t}
	_check("Penalidade no cronômetro", game.v.elapsed - t > 0.8)
	_check("Recuperação no mesmo posto", game.v.checkpoint == 1 and absf(game.v.ride.s - gate) < 0.4 and game.v.ride.speed < 0.1 and not game.v.ride.crash)
	return true


func _scenario(r: Dictionary) -> String:
	var s: float = r.s
	if s >= 15.0 and s < 22.0:
		return "01-reta"
	if s >= 125.0 and s < 132.0:
		return "02-curva"
	if s >= 258.0 and s < 272.0 and r.surface == "water":
		return "03-agua-lama"
	if s >= 775.0 and s < 785.0:
		return "05-chuva-nevoa"
	if s > 1045.0 and r.speed * 3.6 > 95.0:
		return "04-alta-velocidade"
	if s >= 1232.0 and s < 1238.0:
		return "cotovelo"
	if s >= 1810.0 and s < 1817.0:
		return "aproximacao"
	return ""


func _lap() -> bool:
	if suite == "lap":
		if not await _start_solo():
			return false
	else:
		await _press(KEY_T)
	if not await _phase("countdown"):
		return false
	var v: Dictionary = game.v
	_check("Nova largada limpa parciais e distância", v.elapsed == 0.0 and v.checkpoint == 0 and v.splits.is_empty() and v.progress == 0.0)
	_check("Volta em alta qualidade com Combo", v.quality == "high" and v.detailed and v.hasTripo)
	game.demo = true
	var counts: Array[int] = []
	var baseline: Dictionary = game.audio.hits.duplicate()
	var deadline := Time.get_ticks_msec() + 150000
	while game.v.phase == "countdown" and Time.get_ticks_msec() < deadline:
		var count := ceili(game.v.remaining)
		if count > 0 and not counts.has(count):
			counts.append(count)
		await process_frame
	_check("Contagem 3, 2 e 1", counts == [3, 2, 1])
	if not _check("Prova em movimento", game.v.phase == "running"):
		return false
	var stats := Metrics.new()
	stats.rendered = graphical
	var after_picture := false
	var previous_gate := -1
	# Keep console and file writes off the measured path. On Windows, the
	# redirected console can block even when print() writes a very short line.
	var trace_gates := OS.get_cmdline_user_args().has("--trace-gates")
	var gates: Array[Dictionary] = []
	while game.v.phase == "running":
		var now := Time.get_ticks_usec()
		v = game.v
		stats.record(v, now, after_picture)
		if not stats.valid or Time.get_ticks_msec() >= deadline or v.elapsed > 155.0:
			return _check("Finalizar dentro do prazo com estado finito", false)
		if v.checkpoint != previous_gate:
			previous_gate = v.checkpoint
			var gate := {"index": previous_gate, "elapsed": v.elapsed, "timeUs": now}
			if trace_gates:
				var start := Time.get_ticks_usec()
				print("QA posto ", previous_gate, " · ", snappedf(v.elapsed, 0.001), " s")
				gate["printUs"] = Time.get_ticks_usec() - start
			gates.append(gate)
		after_picture = false
		if pictures:
			var name := _scenario(v.ride)
			if not name.is_empty() and not records.screenshots.has(name):
				await _picture(name)
				after_picture = true
		await process_frame
	game.demo = false
	v = game.v
	records["gateFrames"] = gates
	records["traceGates"] = trace_gates
	records["ride"] = stats.ride_summary()
	records.ride["phase"] = v.phase
	records.ride["elapsed"] = v.elapsed
	records.ride["best"] = v.best
	records.ride["splits"] = v.splits.duplicate()
	if graphical:
		var file := folder.path_join("frames.csv")
		_check("Salvar os intervalos brutos", stats.save_frames(file))
		var all_frames := stats.timing(false)
		var segment := stats.timing(true)
		records["timing"] = {
			"file": "frames.csv", "sha256": FileAccess.get_sha256(file),
			"all": all_frames, "noPictures320to600": segment,
			"method": "Microssegundos reais entre sinais process_frame do Godot durante a volta. A média divide os intervalos pelo tempo total. O 1% baixo usa a média dos intervalos mais lentos, com a quantidade arredondada para cima. Os contadores de chamadas e primitivas são os do próprio motor."
		}
		if not _check("Amostras de desempenho na volta e no trecho limpo", not all_frames.is_empty() and not segment.is_empty()):
			return false
		# Godot consumes some command-line switches before get_cmdline_args().
		# Refuse a fast-forwarded clock even if --fixed-fps isn't exposed.
		if float(all_frames.durationUs) * 0.000001 < float(v.elapsed) - 0.5:
			return _check("Medição gráfica sem aceleração artificial do relógio", false)
		_check("Trecho de 320 a 600 m sem capturas", segment.afterPictureCount == 0)
		_check("Contadores de desenho e primitivas", all_frames.meanDrawCalls > 0 and all_frames.meanPrimitives > 0)
		print("QA FPS ", all_frames.meanFps, " · 1% baixo ", all_frames.onePercentLowFps)
	if not _check("Volta completa sem queda", v.phase == "finish" and v.progress == 1 and v.ride.speed > 0):
		return false
	_check("Doze postos na ordem", stats.checkpoints == range(12))
	_check("Cinco marchas", stats.gears == [1, 2, 3, 4, 5])
	_check("Quatro superfícies", stats.surfaces.size() == 4 and stats.surfaces.has("water") and stats.surfaces.has("gravel") and stats.surfaces.has("mud") and stats.surfaces.has("soil"))
	_check("Comandos analógicos parciais", stats.analog.gas and stats.analog.brake and stats.analog.steer)
	_check("Inclinação nos dois sentidos", stats.left_lean < -0.15 and stats.right_lean > 0.15)
	_check("Há saltos e impactos", stats.airtimes > 0 and stats.peak_impact > 0.1)
	_check("Suspensão independente", stats.peak_stroke_delta > 0.035)
	_check("Pico acima de 90 km/h", stats.peak_speed * 3.6 > 90.0)
	var sum := 0.0
	var positive := true
	for split: float in v.splits:
		positive = positive and split > 0.0
		sum += split
	_check("Doze parciais positivas somam o tempo da volta", positive and v.splits.size() == 12 and absf(sum - v.elapsed) < 0.0001)
	_check("Primeiro recorde da sessão", v.newBest and absf(v.best - v.elapsed) < 0.0001)
	await _frames(4)
	var hits: Dictionary = game.audio.hits.duplicate()
	records["audioEvents"] = hits
	var events := true
	for key: String in ["go", "gear", "splash", "landing", "gate", "finish"]:
		events = events and hits[key] > baseline[key]
	_check("Som da largada, troca, água, pouso, posto e chegada", events)
	if suite != "lap":
		_check("Som da colisão deliberada", hits.crash > 0)
	_check("Trilha permanece ativa na chegada", game.audio.score.playing)
	var telemetry: Dictionary = game.hud.telemetry()
	var ms := roundi(v.elapsed * 1000.0)
	var clock := "%02d:%02d.%03d" % [floori(ms / 60000.0), floori(ms / 1000.0) % 60, ms % 1000]
	_check("Tempo e recorde no HUD", telemetry.total == clock and telemetry.best == clock)
	await _picture("chegada")
	if pictures:
		for name: String in SHOTS:
			_check("Cenário registrado · " + name, records.screenshots.has(name))
	var best: float = v.best
	await _click("restart")
	if not await _phase("countdown"):
		return false
	_check("Reiniciar conserva o recorde da sessão", game.v.best == best and game.v.elapsed == 0.0)
	await _press(KEY_ESCAPE)
	if not await _phase("paused"):
		return false
	await _click("menu")
	return await _phase("menu")
