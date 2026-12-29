extends SceneTree
## Uma tomada contínua por prova, com o mesmo campeonato nas quatro tomadas.
## A posição, o cronômetro e as bandeiradas vêm da simulação do jogo.
const Season := preload("res://rivals/season.gd")
const FPS := 60

class Piloto extends "res://tests/driver.gd":
	var state: Dictionary
	func drive(track, ride: Dictionary) -> Dictionary:
		var input := super.drive(track,ride)
		var throttle := [.704,.725,.763,.734]
		input.gas *= throttle[track.stage] if state.elapsed>=.62 else 0.
		return input

var folder := "user://copa-filme"
var stage := 0
var test := false
var game
var out_frame := -1
var markers: Dictionary = {}
var last := ""
var cameras: Array = []
var report := {"frames":[]}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" not in args or DisplayServer.get_name()=="headless":
		quit(2)
		return
	for token in args:
		if token.begins_with("--pista="):
			stage=token.trim_prefix("--pista=").to_int()
		if token.begins_with("--output="):
			folder=token.trim_prefix("--output=")
	test = "--ensaio" in args
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	call_deferred("_run")

func _click(key: String) -> void:
	var button = game.hud.button_for(key)
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		push_error("Botão indisponível na filmagem: "+key)
		quit(3)
		return
	button.grab_focus()
	button.pressed.emit()

func _run() -> void:
	root.borderless = true
	root.size = Vector2i(1920,1080)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.demo = true
	var driver := Piloto.new()
	driver.state=game.v
	game._rider = driver
	game.command("music",0)
	game.command("difficulty",1)
	if stage>0:
		var prev := folder.path_join("etapa%d.json" % (stage-1))
		if not FileAccess.file_exists(prev):
			quit(2)
			return
		var prior: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(prev))
		game.v.cup=Season.restore(1,prior.times)
		game.v.records=prior.records
		game.v.best=game.v.records[0]
		if game.v.cup.round!=stage:
			quit(3)
			return
		game.hud._sync(game.v)
		game.hud._go("cup")
	var start := 333 if stage==0 else 161
	print("COPA_VIDEO ",stage," | ",root.size," | ",AudioServer.get_mix_rate()," | ",Engine.get_write_movie_path())
	for i in FPS*142:
		await process_frame
		if i==164 and stage==0:
			_click("cup")
		if i==start:
			_click("championship")
		var v: Dictionary = game.v
		var r: Dictionary = v.ride
		var label: String = v.phase+"/"+game.hud._page
		if label!=last:
			print("FRAME ",i,"  ",label," ",v.stage," ",v.elapsed)
			markers[label]=i
			last=label
		if v.phase=="crash":
			push_error("Queda durante a demonstração")
			quit(5)
			return
		if v.phase=="running":
			report.frames.append([i,snappedf(r.s,.01),v.position,int(r.airborne),r.surface,v.checkpoint,roundi(r.speed*3.6),snappedf(v.turn,.01)])
			if i%600==0:
				print("TRECHO ",i,"   ",r.s," m    ",v.position,"º   ",r.surface)
		if v.phase=="finish":
			if out_frame<0:
				out_frame=i
				print("CHEGADA ",stage," ",v.elapsed," s  |  ",v.position,"º")
			var offset:=i-out_frame
			if stage<3:
				if offset==222:
					_click("standings")
				if offset==409:
					_click("back")
				if offset>=473:
					break
			else:
				if offset==339:
					_click("stage_result")
				if offset==534:
					_click("back")
				if offset==622:
					_click("standings")
				if offset==931:
					_click("back")
				if offset>=1150:
					break
		if test and i>=658:
			break
	if not test and (out_frame<0 or game.v.cup.round!=stage+1 or game.v.splits.size()!=12):
		quit(6)
		return
	var times: Array = []
	for rows: Array in game.v.cup.results:
		times.append(Season.times_by_id(rows))
	report["times"]=times
	report["stage"]=stage
	report["records"]=game.v.records
	report["markers"]=markers
	report["finish"]=out_frame
	report["hits"]=game.audio.hits.duplicate()
	var f := FileAccess.open(folder.path_join("ensaio.json" if test else "etapa%d.json" % stage),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()
	print("FIM ",times,"  ",game.audio.hits)
	game.set_process(false)
	game.set_physics_process(false)
	game.audio.finish()
	for i in 4:
		await process_frame
	quit()