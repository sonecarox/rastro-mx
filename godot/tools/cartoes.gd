extends SceneTree
## Fotografa o cenário real de cada circuito para a tela de seleção.
## -- --qa --output=... para ensaiar. --gravar grava a tomada escolhida.
const SHOTS := [
	[[43.,-3.7,1.6,26.,.55,53.],[56.,-4.,2.3,37.,.5,43.],[467.,-4.3,1.92,34.,.8,49.],[138.,3.2,1.7,25.,1.3,44.],[946.,-3.,2.8,33.,1.8,52.],[1846.,-4.4,1.7,38.,1.85,42.],[1985.,-3.6,1.,18.,2.5,57.],[250.,-2.7,2.,32.,1.35,49.]],
	[[8.,-4.,2.4,34.,1.1,58.],[523.,-5.,5.,39.,1.6,47.],[1528.,-8.,9.,44.,.7,49.],[659.,-4.,3.,42.,1.65,47.],[915.,-6.,4.,38.,1.5,48.],[122.,-5.,3.,41.,1.,47.],[1110.,-3.,3.,40.,1.,50.],[336.,4.3,3.,50.,1.4,54.]],
	[[13.,4.,2.0,42.,1.77,54.],[48.,5.,4.8,49.,2.,51.],[187.,8.,5.,47.,2.,52.],[312.,8.,6.,57.,4.,51.],[276.,4.,3.,41.,2.,47.],[330.,-5.,3.,32.,1.7,58.],[416.,6.,4.,48.,2.,55.],[2170.,-4.,7.,51.,1.,57.]],
	[[1380.,-3.,1.4,24.,2.7,51.],[0.,-4.,1.5,31.,3.,50.],[25.,5.,2.7,41.,2.,58.],[122.,-3.,3.,29.,1.,48.],[558.,-4.,3.,40.,1.,57.],[950.,4.,3.,38.,1.,60.],[1192.,-6.,4.,38.,2.,61.],[1358.,-3.,3.,34.,2.3,57.]]
]
const CHOSEN := [2,0,2,7]
var game
var target := "user://cartoes"
var publish := false
var stages := [0,1,2,3]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name()=="headless":
		quit(2)
		return
	for a in args:
		if a.begins_with("--output="):
			target = a.trim_prefix("--output=")
		if a.begins_with("--pista="):
			stages = [a.trim_prefix("--pista=").to_int()]
	publish = "--gravar" in args
	if publish:
		target = "res://ui/pistas"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target))
	call_deferred("_run")

func _run() -> void:
	root.borderless = true
	root.size = Vector2i(2560,1440) if publish else Vector2i(960,540)
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.set_physics_process(false)
	for n in stages:
		game.command("menu")
		game.command("time_trial",n)
		assert(game.track.stage==n)
		game.bike.hide()
		game.hud.hide()
		for k in SHOTS[n].size():
			if publish and k!=CHOSEN[n]:
				continue
			var pose: Array = SHOTS[n][k]
			var src: Dictionary = game.track.sample(pose[0],pose[1])
			var dst: Dictionary = game.track.sample(pose[0]+pose[3],0.)
			game.sim.reset(pose[0])
			game.v.phase="running"
			game.camera.set_perspective(pose[5],.06,350. if n==0 else 580.)
			var eye := Vector3(src.x,src.y+pose[2],src.z)
			var aim := Vector3(dst.x,dst.y+pose[4],dst.z)
			game.camera.look_at_from_position(eye,aim,Vector3.UP)
			game.camera.rotate_y(.112)
			game.ground.update_view(game.v,2.1,.0167)
			game.ground.material.set_shader_parameter("contact_strength",0.)
			game.forest.update_view(game.v,2.1,.0167)
			for j in (24 if publish else 7):
				game.scene_clock += 1./60.
				game.weather.update_view(game.v,game.scene_clock,1./60.)
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var result: Error
			if publish:
				img.resize(1920,1080,Image.INTERPOLATE_LANCZOS)
				result = img.save_webp(target.path_join("pista%d.webp" % n),true,.955)
			else:
				result = img.save_jpg(target.path_join("c%d-%d.jpg" % [n,k]),.93)
			print("FOTO ",n,".",k," ",result)
			if result!=OK:
				quit(4)
				return
	game.command("quit")