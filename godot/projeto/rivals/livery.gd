extends RefCounted
## A small mipmapped print per rider, shared between bike and jersey.
## Drawing the font's glyph masks on the CPU avoids one viewport per driver.
const NUMBERS := preload("res://ui/display.ttf")
const LETTERS := preload("res://ui/bold.ttf")
const MACHINE := preload("res://rivals/machine.gdshader")
const KIT := preload("res://rivals/kit.gdshader")
const SOURCE := preload("res://assets/astra-control/bike.glb")

var _fonts: Array[FontFile] = [NUMBERS.duplicate(), LETTERS.duplicate()]
var _bike_base := ShaderMaterial.new()

func _init() -> void:
	_bike_base.shader = MACHINE
	var reference := SOURCE.instantiate()
	var tire := _material(reference, "frontWheel_tread")
	var alloy := _material(reference, "frontWheel_aluminum")
	_bike_base.set_shader_parameter("tread", tire.albedo_texture)
	_bike_base.set_shader_parameter("tread_relief", tire.normal_texture)
	_bike_base.set_shader_parameter("alloy", alloy.albedo_texture)
	_bike_base.set_shader_parameter("alloy_relief", alloy.normal_texture)
	_bike_base.set_shader_parameter("grit", _material(reference, "bike_stained").albedo_texture)
	_bike_base.set_shader_parameter("grip_relief", _material(reference, "bike_vinyl").normal_texture)
	reference.free()

func _material(root: Node, part: String) -> StandardMaterial3D:
	var mesh := root.find_child(part, true, false) as MeshInstance3D
	return mesh.get_active_material(0) as StandardMaterial3D

func make(entry: Dictionary, style: int) -> Array[ShaderMaterial]:
	var surface := Image.create(256, 256, false, Image.FORMAT_LA8)
	var last_name := String(entry.name).get_slice(" ", String(entry.name).count(" ")).to_upper()
	_print(surface, str(entry.number), 0, 192, Rect2i(9, 5, 238, 176))
	_print(surface, last_name, 1, 52, Rect2i(4, 195, 248, 52))
	surface.convert(Image.FORMAT_RGBA8)
	surface.generate_mipmaps()
	var logo := ImageTexture.create_from_image(surface)
	var bike := _bike_base.duplicate() as ShaderMaterial
	var rider := ShaderMaterial.new()
	rider.shader = KIT
	for effect: ShaderMaterial in [bike, rider]:
		effect.set_shader_parameter("paint", entry.color)
		effect.set_shader_parameter("livery", float(style))
		effect.set_shader_parameter("print_mask", logo)
	return [bike, rider]

func plaque(text: String, slot: int) -> ImageTexture:
	# Use the same glyph masks as the jersey. The italic outlines have
	# overlapping contours, so a triangulated font is unsuitable here.
	var draw := Image.create(1024, 192, false, Image.FORMAT_LA8)
	_print(draw, text, slot, 128, Rect2i(4, 4, 1016, 184))
	var box := draw.get_used_rect()
	if box.has_area():
		draw = draw.get_region(box.grow(2))
	draw.convert(Image.FORMAT_RGBA8)
	draw.generate_mipmaps()
	return ImageTexture.create_from_image(draw)

func _print(target: Image, text: String, slot: int, size: int, area: Rect2i) -> void:
	var font := _fonts[slot]
	var scale_key := Vector2i(size, 0)
	var canvas := Image.create(1024, 256, false, Image.FORMAT_LA8)
	var pen := Vector2i(18, 196)
	var pages := {}
	# A page index only has meaning at a given face and raster size.
	# Populate the face before reading the atlas, including accented letters.
	for i in text.length():
		font.render_glyph(0, scale_key, font.get_glyph_index(size, text.unicode_at(i), 0))
	for i in text.length():
		var glyph := font.get_glyph_index(size, text.unicode_at(i), 0)
		if text.unicode_at(i) == 32:
			pen.x += roundi(size * 0.21)
			continue
		var page := font.get_glyph_texture_idx(0, scale_key, glyph)
		if page < 0:
			continue
		var uv := Rect2i(font.get_glyph_uv_rect(0, scale_key, glyph))
		var off := Vector2i(font.get_glyph_offset(0, scale_key, glyph))
		if not pages.has(page):
			pages[page] = font.get_texture_image(0, scale_key, page)
		canvas.blend_rect(pages[page], uv, pen + off)
		pen.x += roundi(font.get_glyph_advance(0, size, glyph).x) + (1 if slot == 0 else 3)
	var box := canvas.get_used_rect()
	if not box.has_area():
		return
	var cropped := canvas.get_region(box)
	var width := mini(area.size.x, roundi(float(box.size.x) * area.size.y / box.size.y))
	cropped.resize(width, area.size.y, Image.INTERPOLATE_LANCZOS)
	target.blit_rect(cropped, Rect2i(Vector2i.ZERO, cropped.get_size()), area.position + Vector2i((area.size.x - width) / 2, 0))
