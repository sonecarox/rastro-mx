extends SceneTree
## A partir da pasta do projeto já importado, execute
## godot --headless --path . --script res://forest/rebuild.gd

const Track = preload("res://track/circuit.gd")
const Trail = preload("res://forest/trail.gd")
const Cache = preload("res://forest/course_data.gd")
const MODEL := preload("res://assets/tripo/gate.glb")
const ART := preload("res://forest/course.webp")

func _initialize() -> void:
	quit(0 if _bake() else 1)

func _bake() -> bool:
	var data := Cache.new()
	var track := Track.new()
	var builder := Trail.new(track)
	# Decal only accepts full textures. Store the two prints with mipmaps
	# so the game never has to read the complete atlas back from the GPU.
	var atlas := ART.get_image()
	if atlas.is_compressed() and atlas.decompress() != OK:
		push_error("Não foi possível converter a arte dos arcos")
		return false
	for rect: Rect2i in [Rect2i(6, 6, 2036, 228), Rect2i(6, 246, 2036, 140)]:
		var print_image := atlas.get_region(rect)
		print_image.generate_mipmaps()
		data.prints.append(ImageTexture.create_from_image(print_image))
	var scene := MODEL.instantiate()
	var gate := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var bounds := gate.mesh.get_aabb()
	scene.free()
	for start in range(0, track.length, 40):
		var signs := builder.course(start, start + 40)
		signs.resource_name = "Trecho %04d" % start
		data.signs.append(signs)
	for i in track.checkpoints.size():
		var s: float = track.checkpoints[i]
		var top := builder.lintel(s)
		data.plates.append(builder.arch(i, top, false))
		data.basics.append(builder.arch(i, top, true))
		data.gates.append(builder.gate(s, top, bounds))
	if data.signs.size() * 40 != track.length or data.plates.has(null) or data.basics.has(null):
		push_error("Falha na geometria da pista")
		return false
	var status := ResourceSaver.save(data, "res://forest/course.res", ResourceSaver.FLAG_COMPRESS)
	if status != OK:
		push_error(error_string(status))
		return false
	print("Sinalização atualizada em %d setores e %d postos" % [data.signs.size(), data.gates.size()])
	return true
