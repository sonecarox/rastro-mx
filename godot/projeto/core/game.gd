extends Node3D
## Ponto de entrada da versão nativa. Um único relógio de física a 120 Hz
## mantém corrida, moto e cronômetro sincronizados em qualquer qualidade.

const Circuit := preload("res://track/circuit.gd")
const Race := preload("res://core/race.gd")
const Controls := preload("res://core/controls.gd")
const Season := preload("res://rivals/season.gd")
const Ceremony := preload("res://core/ceremony.gd")
const Visual := preload("res://rivals/visual.gd")
const Field := preload("res://rivals/field.gd")
const Forest := preload("res://forest/forest.gd")
const Profile := preload("res://core/profile.gd")
const TestRider := preload("res://tests/driver.gd")
const QUALITY_SCALE := {"low": 0.65, "medium": 0.83, "high": 1.0}

@export_group("Visão do piloto")
@export_range(58.0,96.0,0.5,"suffix:°") var campo_de_visao := 78.0
@export_range(0.0,10.0,0.5,"suffix:°") var abertura_em_velocidade := 5.0
@export_group("Menu")
@export_range(0.0,0.25,0.005,"suffix:rad") var movimento_da_camera := 0.105

@onready var track := Circuit.new()
@onready var sim = $Simulacao
@onready var camera: Camera3D = $Camera
@onready var ground = $Pista
@onready var forest = $Floresta
@onready var bike = $Moto
@onready var weather = $Clima
@onready var hud = $Interface/HUD
@onready var audio = $Audio
var studio
var field := Field.new()
var _opponents: Visual
var _podium: Ceremony
var race: Race
var v: Dictionary
var ready_to_play := false
var demo := false
var qa := false
var scene_clock := 0.0
var _profile := Profile.new()
var _rider := TestRider.new()
var _return_phase := "menu"
var _was_focused := true
var _delay_save := -1.0
var _last_quality := ""
var _closing := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	demo = "--demo" in args
	qa = "--qa" in args or demo or DisplayServer.get_name() == "headless"
	get_tree().auto_accept_quit = false
	sim.setup(track)
	race = Race.new(track, sim)
	v = race.v
	Season.init_state(v)
	_profile.setup(v, qa)
	if "--disable-vsync" in args or (DisplayServer.get_name() != "headless" and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED):
		v.vsync = false
	_sync_display()
	v.gamepad = not Input.get_connected_joypads().is_empty()
	_quality()
	_pose_camera()
	weather.setup(camera)
	ground.setup(track)
	forest.setup(track)
	bike.setup()
	hud.setup(track)
	hud.command.connect(command)
	audio.setup(v)
	Input.joy_connection_changed.connect(_pad_changed)
	ready_to_play = true
	_present(0.0)
	print("RASTRO_MX_READY  Godot ",Engine.get_version_info().string,"  ",v.quality,"  ",track.length," m  VSync=",v.vsync,"  modo=",DisplayServer.window_get_vsync_mode())
	if demo or "--play" in args:
		command("start")
	elif "--oficina" in args:
		command("compare")

func _pad_changed(device: int, connected: bool) -> void:
	v.gamepad = not Input.get_connected_joypads().is_empty()
	if not connected and not qa and not v.gamepad and v.phase in Race.ACTIVE:
		command("pause")
	if qa:
		print("Controle ", device, " • ", connected)

func _notification(what: int) -> void:
	if not ready_to_play:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_shutdown()
	elif not qa and what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_was_focused = false
		audio.focus_change(false)
		if v.phase in Race.ACTIVE:
			command("pause")
	elif not qa and what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_was_focused = true
		audio.focus_change(true)

func _exit_tree() -> void:
	if ready_to_play and _delay_save >= 0.0:
		_save_now()
	if ready_to_play and is_instance_valid(audio):
		# O encerramento por --quit-after pula a notificação de janela.
		# O driver de teste continua em tempo real mesmo com --fixed-fps.
		audio.finish()
		if qa and AudioServer.get_driver_name() == "Dummy" and Engine.get_write_movie_path().is_empty():
			OS.delay_msec(130)

func _shutdown() -> void:
	if _closing:
		return
	_closing = true
	_save_now()
	ready_to_play = false
	set_process(false)
	set_physics_process(false)
	# Deixe o servidor de áudio consumir a última fila antes de liberar os WAV.
	audio.finish()
	var until := Time.get_ticks_msec() + 120
	while is_inside_tree() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if is_inside_tree():
		get_tree().quit()

func _save_now() -> void:
	_delay_save = -1.0
	if not demo or "--cup-profile-test" in OS.get_cmdline_user_args():
		_profile.save(v)

func _quality() -> void:
	if _last_quality == v.quality:
		return
	_last_quality = v.quality
	var viewport := get_viewport()
	viewport.scaling_3d_scale = QUALITY_SCALE[v.quality]
	viewport.msaa_3d = Viewport.MSAA_2X if v.quality == "high" else Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	viewport.mesh_lod_threshold = 1.0 if v.quality == "high" else 2.0

func _sync_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != mode:
		DisplayServer.window_set_vsync_mode(mode)

func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.alt_pressed and event.keycode == KEY_ENTER):
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			get_viewport().set_input_as_handled()
			return
	if v.phase == "compare":
		if studio != null and studio.handle(event):
			get_viewport().set_input_as_handled()
		return
	if hud.modal_open():
		return
	var action := Controls.action_for(event)
	if action.is_empty():
		return
	if action == "pause" and v.phase == "finish":
		action = "menu"
	if action == "start" and v.phase in Race.ACTIVE:
		return
	command(action)
	get_viewport().set_input_as_handled()

func _change_track(index: int) -> void:
	if index == track.stage:
		return
	track = Circuit.new(index)
	v.stage = track.stage
	v.best = v.records[v.stage]
	sim.setup(track)
	race.track = track
	camera.far = 350.0 if index == 0 else 580.0
	ground.setup(track)
	remove_child(forest)
	forest.queue_free()
	forest = Forest.new()
	forest.name = "Floresta"
	add_child(forest)
	forest.setup(track)
	hud.change_track(track)

func _clear_field() -> void:
	v.podium = false
	if is_instance_valid(_podium):
		remove_child(_podium)
		_podium.queue_free()
		_podium = null
		if camera.attributes is CameraAttributesPractical:
			camera.attributes.dof_blur_amount = .048
			camera.attributes.dof_blur_far_enabled = false
	bike.show()
	if is_instance_valid(_opponents):
		remove_child(_opponents)
		_opponents.queue_free()
		_opponents = null

func _grid() -> void:
	_clear_field()
	field.setup(track,v)
	if not v.grid:
		return
	_opponents = Visual.new()
	_opponents.name = "Pelotao"
	add_child(_opponents)
	_opponents.setup(track,v.rivals)

func _ceremony() -> void:
	_clear_field()
	_podium = Ceremony.new()
	_podium.name = "Podio"
	add_child(_podium)
	_podium.setup(v.cup.standings)
	bike.hide()
	v.podium = true

func _enter_race(mode: String, index: int) -> void:
	if index < 0 or index >= Season.TITLES.size():
		return
	if mode == "championship" and index != v.cup.round:
		return
	_change_track(index)
	v.mode = mode
	v.braking = false
	v.assist_note = 0.
	v.championship = mode == "championship"
	v.grid = mode != "time_trial"
	v.best = v.records[index]
	race.restart()
	_grid()

func _home() -> void:
	if v.phase == "compare":
		_close_studio()
	_clear_field()
	v.rivals = []
	v.grid = false
	v.championship = false
	v.position = 1
	race.menu()
	if v.stage != 0:
		sim.reset([47.,32.,42.,27.][v.stage])

func command(action: String, value: Variant = null) -> void:
	if not ready_to_play:
		return
	if v.phase == "compare" and action not in ["sound","music","effects","back","menu","quit"]:
		return
	match action:
		"start":
			if v.phase == "paused":
				race.resume()
			elif v.phase == "menu":
				_enter_race("time_trial",v.stage)
			elif v.phase == "finish":
				command("next")
				return
		"podium":
			if v.cup.round!=4 or v.phase!="menu":
				return
			_change_track(3)
			v.mode = "championship"
			v.championship = true
			v.grid = true
			v.results = v.cup.results[3].duplicate(true)
			v.position = Season.position(v.results)
			v.elapsed = v.results[v.position-1].time
			v.newBest = false
			v.phase = "finish"
			sim.reset(0.)
			_ceremony()
		"championship":
			if v.phase == "menu" and v.cup.round < 4:
				if v.cup.round == 0:
					v.cup.difficulty = v.difficulty
				_enter_race("championship",v.cup.round)
		"reset_cup":
			if v.phase not in ["menu","finish"]:
				return
			v.difficulty = clampi(int(value) if value!=null else v.difficulty,0,2)
			v.cup = Season.create(v.difficulty)
			_save_now()
			_enter_race("championship",0)
		"quick","time_trial":
			if v.phase in ["menu","finish"]:
				_enter_race(action,int(value) if value != null else v.stage)
		"difficulty":
			if v.phase != "menu":
				return
			v.difficulty = clampi(int(value),0,2)
			_delay_save = .15
		"next":
			if v.phase != "finish":
				return
			if not v.championship:
				_enter_race(v.mode,v.stage)
			elif v.cup.round < 4:
				_enter_race("championship",v.cup.round)
			else:
				_home()
		"restart":
			if v.phase != "menu" and not (v.championship and v.phase == "finish"):
				race.restart()
				_grid()
		"pause":
			race.pause()
		"resume":
			race.resume()
		"reset":
			race.reset()
			if v.phase == "countdown":
				_grid()
		"menu":
			_home()
		"compare":
			_open_studio()
		"back":
			if v.phase == "compare":
				_close_studio()
			elif hud.modal_open():
				hud.back()
		"quality":
			if value in QUALITY_SCALE:
				v.quality = value
				_quality()
				_delay_save = 0.15
		"vsync":
			v.vsync = not v.vsync
			_sync_display()
			_delay_save = 0.15
		"assist":
			v.assist = not v.assist
			v.assist_note = 1.6 if v.phase=="running" else 0.
			_delay_save = .15
		"toggle":
			v.detailed = not v.detailed
			_delay_save = 0.15
		"sound":
			v.muted = not v.muted
			_delay_save = 0.15
		"music", "effects":
			v[action] = clampi(int(value),0,100)
			_delay_save = 0.30
		"quit":
			_shutdown()
			return
		_:
			return
	_present(0.0)

func _open_studio() -> void:
	if v.phase in Race.ACTIVE:
		race.pause()
	_return_phase = v.phase
	if studio == null:
		var script = load("res://studio/workshop.gd")
		if script == null:
			return
		studio = script.new()
		studio.name = "Oficina"
		$Interface.add_child(studio)
		studio.command.connect(command)
		studio.setup(v)
	v.phase = "compare"
	hud.update_view(v,scene_clock,0.0)
	camera.cull_mask = 0
	studio.open(v)

func _close_studio() -> void:
	if studio != null:
		studio.close()
	v.phase = _return_phase
	camera.cull_mask = 0xFFFFF

func _physics_process(dt: float) -> void:
	if not ready_to_play or v.phase not in Race.ACTIVE or hud.busy():
		return
	var control: Dictionary
	if demo:
		control = _rider.drive(track,v.ride)
	elif not _was_focused or hud.modal_open():
		control = Race.IDLE
	else:
		control = Controls.read()
		_assist(control)
	step_race(dt,control)

func _assist(control: Dictionary) -> void:
	v.braking = false
	if not v.assist or v.phase!="running" or v.ride.airborne:
		return
	var excess: float = v.ride.speed-field.safe_speed(v.ride.s)
	if excess>-.96:
		control.gas = minf(control.gas,clampf(.47-excess*.68,0.,1.))
		if excess>.28:
			v.braking = true
			control.brake = maxf(control.brake,clampf((excess-.18)*.36,0.,.85))

func step_race(dt: float, control: Dictionary) -> void:
	var racing: bool = v.phase == "running"
	race.step(dt,control)
	if v.grid and (racing or v.phase == "crash" or (v.phase == "running" and v.remaining <= 0. and v.elapsed > 0.)):
		field.step(v,dt)
	if racing and v.phase == "finish":
		var times := field.finish(v.elapsed) if v.grid else []
		Season.record(v,times)
		if demo and qa:
			print("RASTRO_MX_VOLTA  ",v.elapsed," s  ",v.splits.size()," setores  ",track.length," m")
		if v.newBest or v.championship:
			_save_now()
		if v.championship and v.cup.round==4:
			_ceremony()

func _process(delta: float) -> void:
	if not ready_to_play:
		return
	var dt := minf(delta, 0.25)
	if _delay_save >= 0.0:
		_delay_save -= dt
		if _delay_save <= 0.0:
			_save_now()
	if v.phase not in ["paused","compare"]:
		scene_clock += dt
		v.assist_note = maxf(0.,v.assist_note-dt)
	_present(dt)

func _present(dt: float) -> void:
	v.coast = 1.0 - smoothstep(5.,132.,v.ride.x) if v.stage == 2 else 0.
	audio.update_view(v,dt)
	if v.phase == "compare":
		weather.update_view(v,scene_clock,0.0)
		studio.update_view(v,dt)
		return
	var step := 0.0 if v.phase == "paused" else dt
	if not v.get("podium",false):
		_pose_camera()
	ground.update_view(v,scene_clock,step)
	forest.update_view(v,scene_clock,step)
	bike.update_view(v,scene_clock,step)
	if is_instance_valid(_opponents):
		_opponents.update_view(v,scene_clock,step)
	weather.update_view(v,scene_clock,step)
	if is_instance_valid(_podium):
		ground.material.set_shader_parameter("contact_strength",0.)
		_podium.compose(camera,step)
	hud.update_view(v,scene_clock,dt)

func _pose_camera() -> void:
	var r: Dictionary = v.ride
	if v.phase == "menu":
		var radius := 6.58 * 9.0 / 16.0
		var azimuth: float = 0.47 + sin(scene_clock * 0.137) * movimento_da_camera - r.yaw
		var origin := Vector3(r.x + cos(azimuth)*radius, r.y + 1.03 + 0.063*sin(scene_clock*0.21), r.z - sin(azimuth)*radius)
		var target := Vector3(r.x, r.y + 0.65, r.z + 0.015)
		# Projeção assimétrica. A moto fica à direita sem distorcer a perspectiva.
		var height := 2.0*camera.near*tan(deg_to_rad(33.0)*0.5)
		camera.set_frustum(height, Vector2(-height*16.0/9.0*0.176,-height*0.018),camera.near,camera.far)
		camera.look_at_from_position(origin, target, Vector3.UP)
		return
	var c: Dictionary = r.camera
	var falling: bool = v.phase == "crash" or (v.phase == "paused" and race.before_pause == "crash")
	var fall := clampf((1.3-v.remaining)*1.8,0.0,1.0) if falling else 0.0
	camera.set_perspective(campo_de_visao+clampf((r.speed-14.0)*0.33,0.0,abertura_em_velocidade),camera.near,camera.far)
	camera.position = Vector3(c.x,c.y-fall*0.29,c.z)
	camera.rotation = Vector3(c.pitch-0.085*fall,-c.yaw,-c.roll-(1.0 if r.d>=0.0 else -1.0)*fall*0.54)