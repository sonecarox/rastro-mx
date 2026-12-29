extends SceneTree
## Exercita tanto a árvore de fontes quanto um PCK isolado. Sem conexão,
## teclado do sistema, troca de foco ou alterações no perfil do jogador.

var game
var errors := 0
var checks := 0
var result := {}
var output := ""
var capture: AudioEffectCapture
var capture_index := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--qa") or DisplayServer.get_name() != "headless":
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--json="):
			output = arg.trim_prefix("--json=")
	call_deferred("_run")

func verify(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ",what)

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	verify(game.ready_to_play,"Inicialização")
	game.set_process(false)
	game.set_physics_process(false)
	_track()
	_studio()
	await _check_audio()
	_profile()
	await _race()
	print("Fim da volta ",Time.get_ticks_msec())
	var player = game.audio
	for voice in player.voices.values():
		voice.stop()
	player.score.stop()
	print("Fim de áudio ",Time.get_ticks_msec())
	for i in 5:
		await process_frame
	game.queue_free()
	print("Desmontando cena ",Time.get_ticks_msec())
	for i in 16:
		await process_frame
	print("Cena liberada ",Time.get_ticks_msec())
	result["checks"] = checks
	result["failures"] = errors
	print("AUDITORIA ",checks - errors,"/",checks, " ",JSON.stringify(result))
	if output:
		var handle := FileAccess.open(output,FileAccess.WRITE)
		handle.store_string(JSON.stringify(result,"\t")+"\n")
		handle.close()
	quit(1 if errors > 0 else 0)

func _track() -> void:
	game.command("start")
	var track = game.track
	var peak := 0.0
	var sampled := 0
	var visible := 0
	var mesh_error := 0.0
	var sectors := {}
	var camera: Camera3D = game.camera
	var world: Array = game.weather.find_children("*","WorldEnvironment",true,false)
	var lights: Array = game.weather.find_children("*","Light3D",true,false)
	verify(camera.current and root.get_camera_3d() == camera,"Câmera principal")
	verify(world.size() > 0 and world[0].environment.sky != null,"Céu do jogo")
	verify(lights.size() > 0 and lights[0].light_energy > 0.0,"Luz do jogo")
	verify(game.ground.get_child_count() == 40,"Setores")
	for i in range(0,track.length,2):
		game.sim.reset(float(i))
		game._pose_camera()
		var next := posmod(i+8,track.length)
		var p: Dictionary = track.sample(next)
		var pt := Vector3(p.x,p.y,p.z)
		var target: MeshInstance3D = game.ground.get_child(next/50)
		var aim := camera.is_position_in_frustum(pt) and not camera.is_position_behind(pt)
		var distance := camera.global_position.distance_to(target.global_transform*target.get_aabb().get_center())
		var active := target.is_visible_in_tree() and (target.layers & camera.cull_mask) != 0 and distance < target.visibility_range_end
		if not sectors.has(target.name):
			sectors[target.name] = target.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var k := (next % 50)*2*69+34
		var actual: Vector3 = sectors[target.name][k]
		mesh_error = maxf(mesh_error,pt.distance_to(actual))
		var near: Dictionary = track.nearest(pt.x,pt.z,i)
		peak = maxf(peak,absf(wrapf(near.s-next,-1000,1000)))
		sampled += 1
		if aim and active:
			visible += 1
			# Tem de ser o setor da curva, inclusive na transição de 1999 a 0.
		verify(aim and active,"Pista 8 m à frente de %d m" % i)
	verify(sectors.size() == 40 and mesh_error < 0.002,"Perfis físico e renderizado")
	verify(peak < 0.001,"Projeção longitudinal")
	result["camera"] = {"positions":sampled,"inFrustum":visible,"sectors":sectors.size(),
		"maxMeshPositionErrorM":mesh_error, "maxProjectionErrorM":peak}
	game.command("menu")

func _studio() -> void:
	game.command("compare")
	var st = game.studio
	verify(game.v.phase=="compare" and st.visible,"Entrada na oficina")
	for id: String in st.SAVES:
		var bytes: PackedByteArray = st.content(id)
		verify(not bytes.is_empty(),"Conteúdo "+id)
		if id in ["ref","prompt","astra","tripo"]:
			var expected: String = st.data.reference.imageSHA256
			match id:
				"prompt": expected = st.data.reference.promptSHA256
				"astra": expected = st.data.native.sha256
				"tripo": expected = st.data.tripo.sha256
			var hash := HashingContext.new()
			hash.start(HashingContext.HASH_SHA256)
			hash.update(bytes)
			verify(hash.finish().hex_encode() == expected,"Original exato "+id)
	st.act("spin")
	st.act("mesh")
	st.act("zoom_in")
	st.update_view(game.v,0.1)
	verify(st.wire and st.zoom > 1.0,"Malha e zoom")
	verify(st.left.camera.global_transform == st.right.camera.global_transform and st.left.camera.fov == st.right.camera.fov,"Câmeras sincronizadas")
	verify(st.left.stats.triangles == 57669 and st.right.stats.triangles == 93830,"Contagem das malhas")
	result.studio = {"triangles":[st.left.stats.triangles,st.right.stats.triangles],"files":st.SAVES.size()}
	st.act("mesh")
	st.act("back")
	verify(game.v.phase == "menu" and not st.visible,"Retorno da oficina")

func _sample_mix(label: String, frames: int) -> float:
	print("Áudio ",label," ",Time.get_ticks_msec())
	for i in 9:
		game.audio.update_view(game.v,1.0/60.0)
		await process_frame
	capture.clear_buffer()
	for i in frames:
		game.audio.update_view(game.v,1.0/60.0)
		await process_frame
	var n := capture.get_frames_available()
	verify(n>0,"Amostras capturadas "+label)
	var pcm := capture.get_buffer(n)
	var sum := 0.0
	var peak := 0.0
	for pair: Vector2 in pcm:
		peak = maxf(peak,maxf(absf(pair.x),absf(pair.y)))
		sum += pair.length_squared()
	var level := sqrt(sum/maxf(1,2*n))
	result.audio[label] = {"frames":n, "rms":level, "peak":peak}
	print("   ",n," quadros, RMS ",level)
	verify(peak < 1.0,"Pico "+label)
	return level

func _check_audio() -> void:
	var mixer = game.audio
	result.audio = {}
	var song: AudioStreamWAV = mixer.score.stream
	verify(song.loop_mode == AudioStreamWAV.LOOP_FORWARD and song.loop_end - song.loop_begin == 5440000, "Ciclo musical de 68 compassos")
	verify(song.stereo and song.mix_rate == 48000,"PCM 48 kHz")
	for id: String in mixer.LOOPS:
		var stream: AudioStreamWAV = mixer.voices[id].stream
		verify(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end > 0, "Efeito em ciclo "+id)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 1.0
	capture_index = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	game.command("music",65)
	game.command("effects",0)
	var music_level := await _sample_mix("music",20)
	verify(music_level > 0.001,"Trilha audível")
	game.command("music",0)
	game.command("effects",100)
	game.command("start")
	for i in 9:
		await process_frame
	var motor_level := await _sample_mix("engine",18)
	verify(motor_level > 0.001,"Efeitos audíveis")
	game.command("sound")
	verify(await _sample_mix("muted",12) < 0.0001,"Silêncio global")
	game.command("sound")
	game.command("music",65)
	game.command("compare")
	verify(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")),"Silenciar efeitos na oficina")
	verify(await _sample_mix("studio",12) > 0.001,"Música na oficina")
	mixer.score.seek(song.get_length()-0.09)
	print("Busca no último compasso")
	var before: float = mixer.score.get_playback_position()
	verify(await _sample_mix("afterLoop",18) > 0.001, "Trilha após reiniciar")
	var after: float = mixer.score.get_playback_position()
	verify(after < 3.0 and mixer.score.playing, "Reinício musical")
	result.audio["loopPositions"] = [before, after]
	AudioServer.remove_bus_effect(0,capture_index)
	game.command("menu")

func _profile() -> void:
	var profile = load("res://core/profile.gd").new()
	var saved: Dictionary = game.v.duplicate(true)
	saved.merge({"best":131.757,"quality":"medium","detailed":false,"muted":true,"music":37,"effects":53,"vsync":false},true)
	profile.path = "user://verificacao-%d.cfg" % OS.get_process_id()
	profile.save(saved)
	var restored: Dictionary = game.v.duplicate(true)
	profile.setup(restored,false)
	for id in ["best","detailed","quality","muted","music","effects","vsync"]:
		verify(restored[id]==saved[id],"Preferência "+id)
	if FileAccess.file_exists(profile.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))

func _race() -> void:
	print("Volta de verificação ",Time.get_ticks_msec())
	game.command("start")
	game.demo = true
	var dt := 1.0/120.0
	var max_rpm := 0.0
	var max_pace := 0.0
	var over_water := 0
	var airborne := 0
	var prev_air := false
	for i in 16200:
		# Entrega os comandos pendentes ao servidor de áudio em lotes de meio segundo.
		if i%60 == 0:
			await process_frame
		if i%2400 == 0:
			print("Teste ",i," ",game.v.phase, " ",game.v.ride.s)
		game._physics_process(dt)
		if i % 4 == 0:
			game.audio.update_view(game.v,1.0/30.0)
		var r: Dictionary = game.v.ride
		max_rpm = maxf(max_rpm,r.rpm)
		max_pace = maxf(max_pace,r.speed)
		if r.surface == "water": over_water += 1
		if r.airborne and not prev_air: airborne += 1
		prev_air = r.airborne
		if game.v.phase in ["finish","crash"]:
			game.audio.update_view(game.v,dt)
			break
	var v: Dictionary = game.v
	result["race"] = {"phase":v.phase, "seconds":v.elapsed, "maxRPM":max_rpm,"peakKmh":max_pace*3.6,
		"jumps":airborne,"splits":v.splits,"waterTicks":over_water,"soundEvents":game.audio.hits}
	verify(v.phase == "finish" and v.splits.size() == 12,"Volta completa")
	verify(airborne == 14 and over_water > 0 and max_rpm > 11000,"Saltos, poças e rotação")
	for id in ["go","gear","landing","splash","finish"]:
		verify(game.audio.hits[id]>0,"Disparo de "+id)
