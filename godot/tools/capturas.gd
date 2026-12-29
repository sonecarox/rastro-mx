extends SceneTree

var game
var target := "user://capturas/"
var mode := "preview"

func _initialize() -> void:
	if "--qa" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--output="):
			target = a.trim_prefix("--output=").path_join("")
		if a.begins_with("--screen="):
			mode = a.trim_prefix("--screen=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target))
	call_deferred("_run")

func _run() -> void:
	root.borderless = true
	root.size = Vector2i(1920,1080)
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 5:
		await process_frame
	if not game.ready_to_play:
		quit(2)
		return
	match mode:
		"preview":
			await snap("menu",30)
			game.hud.open_panel("settings")
			await snap("ajustes")
			game.hud.back()
			game.command("start")
			await snap("largada",20)
			game.demo = true
			while game.v.phase != "running":
				await process_frame
			for s in [14,37,46,75,83,105,146,169,259,475]:
				while game.v.ride.s < s and game.v.phase == "running":
					await process_frame
				await snap("corrida_%03d" % s,1)
			game.command("pause")
			await snap("pausa")
		"quick":
			await snap("menu",35)
			game.command("start")
			await snap("largada",20)
		"studio":
			game.command("compare")
			await snap("oficina",30)
			game.studio.act("spin")
			game.studio.act("mesh")
			await snap("malha")
			game.studio.act("mesh")
			game.studio.act("zoom_in")
			game.studio.act("zoom_in")
			await snap("zoom")
			game.studio.act("reset")
			game.studio.act("info")
			await snap("ficha")
			game.studio.act("back")
			game.studio.act("back")
			await snap("volta")
		"calibrate":
			for preset in ["high","medium","low"]:
				game.command("quality",preset)
				await snap("menu_"+preset,30)
				game.command("start")
				await snap("largada_"+preset,10)
				game.command("menu")
	print("MIX • ",game.audio.hits)
	game.command("quit")

func snap(id:String,frames:=7) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var err := frame.save_png(target.path_join(id+".png"))
	print("SHOT ",id," ",frame.get_size()," ",game.v.phase," ",game.v.ride.s," ",err)
	if err != OK:
		quit(3)