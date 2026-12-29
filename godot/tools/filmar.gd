extends SceneTree
## Tomadas determinísticas para o Movie Maker do Godot.
## O piloto percorre o circuito por meio dos comandos do jogo. Sem teleporte.
## As opções são --take=volta, --take=oficina, --take=ensaio e --take=blocos.

const FPS := 60
var game
var take := "volta"
var seconds := 0.0
var first_frame := 0
var prev_post := -1
var prev_state := ""
var last_surface := ""
var last_air := false
var finish_at := -1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--take="):
			take = a.trim_prefix("--take=")
	if "--qa" not in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("_start")

func _start() -> void:
	root.borderless = true
	root.size = Vector2i(1920,1080)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.demo = true
	first_frame = Engine.get_process_frames()
	game.command("menu")
	print("TOMADA ",take," | ",root.size," | ",Engine.get_frames_per_second()," | ",AudioServer.get_driver_name()," | ",AudioServer.get_mix_rate())
	if take == "oficina":
		game.command("compare")
	for frame in range(0,FPS*134):
		await process_frame
		seconds = float(frame)/FPS
		if take == "oficina":
			if _workshop(frame):
				break
		elif take == "blocos":
			if _blocks(frame):
				break
		else:
			if _ride(frame):
				break
	var success: bool = (take != "volta" or game.v.phase=="finish") and game.v.phase!="crash"
	print("FIM ",seconds," s  /  ",game.v.phase,"  /  ",game.v.elapsed,"  /  ",game.audio.hits)
	game.set_process(false)
	game.set_physics_process(false)
	game.audio.finish()
	for i in 5:
		await process_frame
	quit(0 if success else 1)

func _ride(frame: int) -> bool:
	if frame == 210:
		game.command("start")
	var v: Dictionary = game.v
	if v.checkpoint != prev_post or v.phase != prev_state or v.ride.surface != last_surface or v.ride.airborne != last_air:
		print("TIMECODE %.3f s   %s    %.3f m    %s    %d    ar=%s   %.1f km/h" % [seconds,v.phase,v.ride.s,v.ride.surface,v.checkpoint,str(v.ride.airborne),v.ride.speed*3.6])
		prev_post = v.checkpoint
		prev_state = v.phase
		last_surface = v.ride.surface
		last_air = v.ride.airborne
	if take == "ensaio" and frame >= 672:
		return true
	if v.phase == "finish" and finish_at < 0:
		finish_at = frame
	if v.phase == "crash":
		return true
	return finish_at >= 0 and frame > finish_at + 245

func _blocks(frame: int) -> bool:
	if frame == 90:
		game.command("toggle")
	if frame == 222:
		game.command("toggle")
	if frame == 360:
		game.command("start")
	if frame == 660 or frame == 778:
		game.command("toggle")
	return frame > 960

func _workshop(frame: int) -> bool:
	var studio = game.studio
	if frame == 336 or frame == 510:
		studio.act("mesh")
	if frame >= 555 and frame < 730:
		var u := smoothstep(0,1,(frame-555)/174.0)
		studio.spinning = false
		studio.angle = lerp_angle(2.79,0.40,u)
		studio.pitch = lerpf(0.047,0.15,sin(PI*u))
		studio.zoom = 1.0+0.35*sin(PI*u)
		studio._refresh()
	if frame == 740:
		studio.act("info")
	if frame == 959:
		studio.act("back")
	if frame == 990:
		studio.act("spin")
	return frame > 1100
