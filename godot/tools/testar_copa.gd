extends SceneTree
## Regressão da distribuição. Testa o conteúdo embutido com o motor do editor
## e --main-pack, sem exigir que os scripts de QA sejam exportados.
var game
var result := {"checks":0,"failures":[],"rounds":[],"assist":[]}
var output := ""

func _initialize() -> void:
	if "--qa" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless":
		quit(2)
		return
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--json="):
			output=s.trim_prefix("--json=")
	call_deferred("_run")

func check(condition: bool,title: String) -> void:
	result.checks+=1
	if not condition:
		result.failures.append(title)
		printerr("FALHA ",title)

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	check(game.ready_to_play,"Jogo inicializado")
	game.set_process(false)
	game.set_physics_process(false)
	for i in 4:
		var file := "res://ui/pistas/pista%d.webp" % i
		var loaded := load(file) as Texture2D
		check(loaded!=null and loaded.get_size()==Vector2(1920,1080),"Fotografia %d" % i)
	var stats := [2000,1800,2200,1400]
	game.command("difficulty",1)
	game.command("championship")
	for n in 4:
		await process_frame
		var v: Dictionary = game.v
		var group := "Pista %d " % n
		check(v.stage==n and v.cup.round==n and v.phase=="countdown" and v.championship,group+"largada")
		check(game.track.length==stats[n],group+"distância")
		check(v.grid and v.rivals.size()==5 and game._opponents.get_child_count()>=5,group+"pelotão")
		check(game.ground.get_child_count()==stats[n]/50,group+"quantidade de malhas")
		for mesh: MeshInstance3D in game.ground.get_children():
			check(mesh.mesh!=null and mesh.mesh.get_surface_count()==1 and mesh.material_override!=null and mesh.material_override.shader!=null,group+mesh.name)
		var driver=game._rider
		for k in 24000:
			game.step_race(1./120.,driver.drive(game.track,game.v.ride))
			if k%120==0:
				check(v.position>=1 and v.position<=6,group+"posição")
				game._present(1./60.)
			if v.phase in ["crash","finish"]:
				break
		game._present(1./60.)
		check(v.phase=="finish" and v.splits.size()==12,group+"volta completa")
		check(v.cup.round==n+1 and v.results.size()==6,group+"registro da corrida")
		check(v.newBest and v.records[n]==v.elapsed,group+"recorde próprio")
		var sum_points := 0
		for pilot in v.cup.standings:
			sum_points+=int(pilot.points)
		check(sum_points==95*(n+1),group+"soma de pontos")
		check(game.hud.button_for("next").visible,group+"botão de avanço")
		game.command("restart")
		check(v.phase=="finish" and v.cup.round==n+1,group+"etapa protegida")
		if n==3:
			check(v.podium and game._podium!=null and game._podium.podium.get_child_count()>=6,"Pódio final")
			result["podium"]=v.cup.standings.map(func(x): return [x.name,x.points])
		result.rounds.append([n,v.position,v.elapsed,v.cup.round,v.splits.size()])
		print("Etapa ",result.rounds.back())
		game.command("next")
	check(game.v.phase=="menu" and game.v.cup.round==4,"Encerramento")
	game.command("podium")
	check(game.v.podium and game.v.cup.round==4 and game.v.stage==3,"Revisitar pódio")
	game.command("next")
	game.command("assist")
	check(game.v.assist,"Freio assistido ativado")
	var history: Array=game.v.cup.results.duplicate(true)
	for n in 4:
		game.command("time_trial",n)
		await process_frame
		var brakes := 0
		var steering := true
		var max_speed := 0.
		var jumps := 0
		var in_air := false
		for k in 27000:
			var control: Dictionary = game._rider.drive(game.track,game.v.ride)
			var turn: float = control.steer
			control.gas = 1.
			control.brake = 0.
			game._assist(control)
			steering = steering and turn==control.steer and control.rear==0.
			brakes += int(game.v.braking)
			game.step_race(1./120.,control)
			var ride: Dictionary = game.v.ride
			max_speed=maxf(max_speed,ride.speed*3.6)
			if ride.airborne and not in_air:
				jumps+=1
			in_air=ride.airborne
			if game.v.phase in ["crash","finish"]:
				break
		game._present(1./60.)
		result.assist.append([n,game.v.phase,game.v.elapsed,brakes,max_speed,jumps,game.v.ride.s])
		print("Assistência ",result.assist.back())
		check(steering and brakes>0,"Freio independente do guidão %d" % n)
		check(game.v.phase=="finish" and game.v.splits.size()==12,"Volta com freio assistido %d" % n)
		check(not game.v.grid and game.v.rivals.is_empty() and history==game.v.cup.results,"Contrarrelógio isolado %d" % n)
		game.command("menu")
	game.command("assist")
	var control := {"gas":.95,"brake":0.,"steer":.5,"rear":.26}
	var keep := control.duplicate()
	game._assist(control)
	check(control==keep,"Sem alteração no modo manual")
	game.audio.finish()
	for i in 6:
		await process_frame
	print("RESULTADO ",JSON.stringify(result))
	if not output.is_empty():
		var f := FileAccess.open(output,FileAccess.WRITE)
		f.store_string(JSON.stringify(result,"\t")+"\n")
		f.close()
	quit(0 if result.failures.is_empty() else 1)