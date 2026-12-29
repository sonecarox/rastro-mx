extends SceneTree
## Cria a pista de efeitos de uma volta pelo Movie Maker.
## O som usa o mesmo mixer, o mesmo piloto e o mesmo relógio de filmar.gd.
## O vídeo desta tomada é descartável. O arquivo final usa apenas seu áudio.

var sim
var race
var mixer
var driver
var course
var v: Dictionary
var tick := -1
var last_phase := ""
var finish := -1

func _initialize() -> void:
	if not "--qa" in OS.get_cmdline_user_args() or Engine.get_write_movie_path().is_empty():
		quit(2)
		return
	call_deferred("_start")

func _start() -> void:
	course = load("res://track/circuit.gd").new()
	sim = load("res://core/sim.gd").new()
	root.add_child(sim)
	sim.setup(course)
	race = load("res://core/race.gd").new(course,sim)
	driver = load("res://tests/driver.gd").new()
	v = race.v
	v.music = 0
	mixer = load("res://audio/mixer.gd").new()
	root.add_child(mixer)
	mixer.setup(v)
	race.menu()
	physics_frame.connect(_physics)
	process_frame.connect(_mix)

func _physics() -> void:
	if v.phase in ["running","countdown"]:
		race.step(1.0/120.0,driver.drive(course,v.ride))

func _mix() -> void:
	tick += 1
	if tick == 210:
		race.start()
		mixer.update_view(v,0.0)
	if v.phase != last_phase:
		print("EVENTO ",tick,"  ",tick/60.0,"  ",v.phase,"  ",v.elapsed)
		last_phase = v.phase
		if v.phase == "finish":
			finish = tick
	if tick > 8000 or v.phase == "crash":
		quit(1)
		return
	mixer.update_view(v,1.0/60.0)
	if finish >= 0 and tick > finish + 245:
		process_frame.disconnect(_mix)
		physics_frame.disconnect(_physics)
		print("EFEITOS ",mixer.hits)
		mixer.finish()
		for i in 8:
			await process_frame
		quit(0)