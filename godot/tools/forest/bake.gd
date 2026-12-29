extends SceneTree

const Grove = preload("res://forest/grove_data.gd")
var staging := ProjectSettings.globalize_path("res://").path_join("../.work/floresta").simplify_path()
const TARGET := "res://forest/"

func _initialize() -> void:
	quit(0 if bake() else 1)

func save_field() -> bool:
	var data := FileAccess.get_file_as_bytes(staging.path_join("contact.raw"))
	if data.size() != 8192 * 192:
		push_error("Execute prepare.mjs antes de gerar a oclusão")
		return false
	var image := Image.create_from_data(8192, 192, false, Image.FORMAT_R8, data)
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	tex.resource_name = "Sombras de contato, 2 km × 48 m"
	var err := ResourceSaver.save(tex, TARGET + "contacts.res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error(error_string(err))
		return false
	var check := load(TARGET + "contacts.res") as Texture2D
	print("Contact data loaded ", check, " ", check.get_size())
	return check.get_size() == Vector2(8192, 192)

func bake() -> bool:
	if not FileAccess.file_exists(staging.path_join("grove.bin")) or not save_field():
		return false
	var f := FileAccess.open(staging.path_join("grove.bin"),FileAccess.READ)
	var out := Grove.new()
	var model_count := f.get_32()
	for index in model_count:
		var part_name := f.get_pascal_string()
		var n := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(f.get_32() * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.resource_name = part_name
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.prototypes[part_name] = mesh
	var sectors := f.get_32()
	var total := 0
	for i in sectors:
		var sector := {}
		var layers := f.get_32()
		for l in layers:
			var kind := f.get_pascal_string()
			var size := f.get_32()
			sector[kind] = f.get_buffer(size * 4).to_float32_array()
			total += size
			if kind == "tripo_pine":
				sector["sky_pine"] = f.get_buffer((size / 12) * 64).to_float32_array()
		out.sectors.append(sector)
	print("Converted ", out.prototypes.size()," ArrayMesh templates ",total, " floats ",out.sectors.size(), " × 40 m · ",f.get_position()," / ",f.get_length())
	if f.get_position() != f.get_length() or out.sectors.size() != 50 or out.prototypes.size() != 13:
		return false
	var err := ResourceSaver.save(out, TARGET + "grove.res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error(error_string(err))
	return err == OK
