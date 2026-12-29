extends SceneTree
## Abre a mesma amostra que o inspetor e percorre as quatro cenas da Copa.
## Se --output for informado, salva duas fotos de cada pista na pasta dada.

var folder := ""

func _initialize() -> void:
	if "--qa" not in OS.get_cmdline_user_args():
		quit(4)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			folder = arg.trim_prefix("--output=")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	call_deferred("_inspect")

func _inspect() -> void:
	var scene: Node3D = load("res://scenes/main.tscn").instantiate()
	scene.set_script(null)
	root.add_child(scene)
	current_scene = scene
	var preview = scene.get_node("PreviaNoEditor")
	var camera = scene.get_node("Camera")
	preview._prepare()
	var count := 0
	for stage in [0,1,2,3,0]:
		preview.etapa = stage
		if preview._circuit.stage != stage or not scene.get_node("Pista").visible:
			quit(3)
			return
		for sample in [0.0,[240.,542.,249.,295.][stage],2199.9]:
			preview.metro_da_pista = sample
			camera.global_transform = preview._bike.global_transform * Transform3D(Basis.from_euler(Vector3(-0.18,0.66,0)),Vector3(3.75,1.32,4.1))
			for _frame in 8:
				await process_frame
			if not camera.is_position_in_frustum(preview._bike.global_position+Vector3.UP*0.6):
				printerr("Modelo fora de quadro.")
				quit(3)
				return
			print("Prévia ",stage," / ",sample," m | ",preview._bike.global_position)
			if not folder.is_empty() and DisplayServer.get_name() != "headless" and sample<2199.9 and count<12:
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				if image.save_png(folder.path_join("editor%d.png"%int(count/3*2+count%3))) != OK:
					quit(5)
					return
			count+=1
		preview.mostrar_cenario = false
		if preview._bike.visible or preview._grove.visible:
			quit(2)
			return
		preview.mostrar_cenario = true
	scene.queue_free()
	await process_frame
	await process_frame
	print("AMOSTRAS ",count)
	quit(0)