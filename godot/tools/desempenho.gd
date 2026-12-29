extends SceneTree
## Desempenho em tempo real nas quatro etapas, sem capturas ou passo fixo.
## A janela deve ser iniciada na área de trabalho oculta com --disable-vsync.
const Season = preload("res://rivals/season.gd")

var file := "user://desempenho.json"
var result := {}
var game

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for item in args:
		if item.begins_with("--json="):
			file = item.trim_prefix("--json=")
	if "--qa" not in args or DisplayServer.get_name()=="headless" or "--fixed-fps" in OS.get_cmdline_args() or not Engine.get_write_movie_path().is_empty():
		quit(4)
		return
	call_deferred("_measure")

func _measure() -> void:
	root.borderless = true
	root.size = Vector2i(1920,1080)
	await process_frame
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.demo = true
	game.command("difficulty",1)
	if game.v.vsync or game.v.quality!="high" or root.size!=Vector2i(1920,1080):
		quit(5)
		return
	result = {"godot":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"vendor":RenderingServer.get_video_adapter_vendor(),
		"width":root.size.x,"height":root.size.y,"vsync":game.v.vsync,"quality":game.v.quality,
		"limit":Engine.max_fps,"physics":Engine.physics_ticks_per_second,"rivals":5,
		"fromSeconds":5.0,"toSeconds":25.0,"tracks":[]}
	for stage in 4:
		game.command("quick",stage)
		while game.v.phase=="countdown" or game.v.elapsed<5.0:
			await process_frame
		if game.v.phase!="running" or game.v.rivals.size()!=5 or game.v.stage!=stage:
			quit(6)
			return
		var values := PackedInt64Array()
		var total := 0
		var draws := 0
		var geos := 0
		var hitches := 0
		var from: float = game.v.ride.s
		var last := Time.get_ticks_usec()
		while game.v.elapsed<25.0 and game.v.phase=="running":
			await process_frame
			var now := Time.get_ticks_usec()
			var span := now-last
			last = now
			values.append(span)
			if span > 50000:
				hitches += 1
			total += span
			draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			geos += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if game.v.phase!="running" or total < 18000000 or values.size()<100 or draws<1 or geos<1:
			quit(7)
			return
		values.sort()
		var n := values.size()
		var group := ceili(.01*n)
		var worst := 0
		for j in range(n-group,n):
			worst += values[j]
		var row := {"track":Season.TITLES[stage],"startM":from,"endM":game.v.ride.s,"timeUs":total,
			"n":n,"meanFps":n*1e6/total,"low1Fps":group*1e6/worst,"p99Ms":values[ceili(n*.99)-1]*.001,
			"longestMs":values[-1]*.001,"above50ms":hitches,"averageDraws":draws/float(n),"averagePrimitives":geos/float(n)}
		print("FPS ",row)
		result.tracks.append(row)
		game.command("menu")
		for j in 8:
			await process_frame
	var report := FileAccess.open(file,FileAccess.WRITE)
	if not report:
		quit(8)
		return
	report.store_string(JSON.stringify(result,"  ")+"\n")
	report.close()
	print("MEDICAO_OK ",result.gpu)
	game.command("quit")