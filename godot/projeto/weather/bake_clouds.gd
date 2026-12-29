extends SceneTree
## Gera apenas os dados de densidade e iluminação das nuvens. Requer Forward+
## com GPU e usa um SubViewport sem áudio. Os três .res acompanham o jogo.
## Para executar, use Godot --script res://weather/bake_clouds.gd no desktop oculto.

const BAKE := preload("res://weather/bake_clouds.gdshader")
const SOURCES := [
	["vale", Vector3(0.63, 0.669, -0.393), Vector3(9.4, 20.5, 7.96), 0.721, 0.74],
	["dunas", Vector3(-0.727, 0.188, -0.661), Vector3(15.6, 2.9, 2.1), 0.751, 0.385],
	["arena", Vector3(0.523, 0.310, -0.794), Vector3(38.6, 17.5, 54.6), 0.716, 0.53]
]

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	await process_frame
	var target := SubViewport.new()
	target.size = Vector2i(4096, 1024)
	target.disable_3d = true
	target.use_hdr_2d = true
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(target)
	var quad := ColorRect.new()
	quad.size = target.size
	var mat := ShaderMaterial.new()
	mat.shader = BAKE
	mat.set_shader_parameter("field", _noise())
	quad.material = mat
	target.add_child(quad)
	for profile: Array in SOURCES:
		mat.set_shader_parameter("sunlight", profile[1].normalized())
		mat.set_shader_parameter("offset", profile[2])
		mat.set_shader_parameter("cover", profile[3])
		mat.set_shader_parameter("thickness", profile[4])
		target.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var values := target.get_texture().get_image()
		values.convert(Image.FORMAT_RGB8)
		values.generate_mipmaps()
		var path := "res://weather/clouds_%s.res" % profile[0]
		var data := ImageTexture.create_from_image(values)
		var error := ResourceSaver.save(data, path, ResourceSaver.FLAG_COMPRESS)
		print("Nuvens ",path, " ", values.get_size(), " ",error_string(error))
		if error != OK:
			quit(1)
			return
	quit()

func _noise() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88207
	var field := PackedByteArray()
	field.resize(256 * 256 * 2)
	for i in 256 * 256:
		field[2 * i] = rng.randi() & 255
	for x in 256:
		for y in 256:
			var next := ((y + 17) & 255) * 256 + ((x + 37) & 255)
			field[2 * (256 * y + x) + 1] = field[next * 2]
	return ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_RG8, field))
