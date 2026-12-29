extends Node3D
## Hands are rigid instances of the same imported glove. Both sleeves use
## one mesh made from elliptical sections measured along the player's arm.

const Assembly := preload("res://bike/assembly.gd")
const Parts := preload("res://bike/parts.gd")
const WRIST_PITCH := -0.43
const JERSEY := [
	# z, x, y, half width, half height
	[0.088, 0.005, 0.004, 0.032, 0.030],
	[0.114, 0.005, 0.005, 0.036, 0.034],
	[0.129, 0.006, 0.004, 0.037, 0.035],
	[0.138, 0.007, 0.002, 0.040, 0.037],
	[0.146, 0.008, -0.002, 0.044, 0.038],
	[0.156, 0.010, -0.008, 0.049, 0.043],
	[0.165, 0.011, -0.013, 0.051, 0.047],
	[0.182, 0.014, -0.025, 0.054, 0.049],
	[0.216, 0.022, -0.051, 0.061, 0.056],
	[0.275, 0.039, -0.096, 0.072, 0.071],
	[0.365, 0.055, -0.168, 0.078, 0.084],
	[0.500, 0.066, -0.281, 0.091, 0.093]
]
var _wrists: Array[Node3D] = []
var _throttle := 0.0

func _ready() -> void:
	name = "Piloto"
	var jersey := _cloth()
	var sleeve := _sleeve()
	for s in [-1.0, 1.0]:
		var grip := Assembly.group(self, &"Embreagem" if s < 0 else &"Acelerador")
		grip.position = Vector3(-0.454, 0.183, 0.071) if s < 0 else Vector3(0.462, 0.184, 0.074)
		grip.basis = Basis(Vector3.UP, 0.14 if s < 0 else -0.22) * Basis.from_scale(Vector3(s, 1, 1))
		var wrist := Assembly.group(grip, &"Punho", Vector3(0.006, 0.010, 0.013))
		wrist.rotation = Vector3(WRIST_PITCH, -0.025, 0.14)
		_wrists.append(wrist)
		# The cuff runs diagonally down and back in the source GLB.
		var glove := Assembly.glove()
		var a := 0.655
		var b := sqrt(1.0 - a * a)
		# Apply the palm offset AFTER the source's centering transform.
		var orient := Basis(Vector3.UP, Vector3(a, 0, -b), Vector3(-b, 0, -a))
		glove.transform = Transform3D(orient, Vector3(-0.313 * 0.214, 0.005, 0.455 * 0.214)) * glove.transform
		wrist.add_child(glove)
		Parts.piece(wrist, sleeve, jersey).name = "Manga"

func update_hands(controls: Dictionary, delta: float) -> void:
	_throttle = lerpf(_throttle, controls.gas, 1.0 - exp(-15.0 * delta))
	_wrists[1].rotation.x = WRIST_PITCH + 0.055 * _throttle
	_wrists[0].rotation.x = WRIST_PITCH - 0.04 * controls.rear

static func _cloth() -> StandardMaterial3D:
	var jersey := Parts.paint("ffffff", 0.71)
	jersey.vertex_color_use_as_albedo = true
	jersey.vertex_color_is_srgb = true
	jersey.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	jersey.cull_mode = BaseMaterial3D.CULL_DISABLED
	var weave := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for row in range(0, 128, 4):
		for col in range(0, 128, 4):
			var warp := (row + col) % 8 == 0
			weave.fill_rect(Rect2i(col, row, 4, 4), Color("c5c5c2") if warp else Color("b9b9b7"))
			weave.fill_rect(Rect2i(col, row, 3 if warp else 2, 2 if warp else 3), Color("f9f9f4"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 98213
	for i in 93:
		var pos := Vector2i(rng.randi_range(0, 126), rng.randi_range(0, 124))
		weave.fill_rect(Rect2i(pos, Vector2i(1 + i % 2, 1 + i % 4)), Color("886441"))
	weave.generate_mipmaps()
	jersey.albedo_texture = ImageTexture.create_from_image(weave)
	weave.clear_mipmaps()
	weave.bump_map_to_normal_map(1.6)
	weave.generate_mipmaps()
	jersey.normal_enabled = true
	jersey.normal_scale = 0.5
	jersey.normal_texture = ImageTexture.create_from_image(weave)
	return jersey

static func _sleeve() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cursor := _section(surface, 0, 0, 12, Color("16191e"), 0.0, 0.0, TAU)
	cursor = _section(surface, cursor, 3, 6, Color("0a0d0f"), 0.002, 0.0, TAU)
	cursor = _section(surface, cursor, 6, 12, Color("ff5117"), 0.002, -0.88, 1.76)
	cursor = _section(surface, cursor, 7, 12, Color("16191e"), 0.003, -0.51, 0.95)
	_section(surface, cursor, 7, 12, Color("ece8d3"), 0.0035, -0.68, -0.58)
	surface.generate_normals()
	surface.generate_tangents()
	return surface.commit()

static func _section(surface: SurfaceTool, first: int, start: int, end: int, tint: Color, seam: float, a0: float, a1: float) -> int:
	const SEGMENTS := 28
	for i in range(start, end):
		var row: Array = JERSEY[i]
		var z: float = row[0]
		for j in SEGMENTS + 1:
			var a := lerpf(a0, a1, j / float(SEGMENTS))
			var r := 1.0 + 0.018 * sin(a * 6 + z * 134) + 0.012 * sin(3 * a + z * 81)
			var x: float = row[1] + sin(a) * (row[3] + seam) * r
			var y: float = row[2] + cos(a) * (row[4] + seam) * r
			surface.set_color(tint)
			surface.set_uv(Vector2(a / PI, (z - 0.08) * 8.25))
			surface.add_vertex(Vector3(x, y, z))
			if i > start and j > 0:
				var n := first + (i - start) * (SEGMENTS + 1) + j
				for k in [n, n - 1, n - SEGMENTS - 1, n - 1, n - SEGMENTS - 2, n - SEGMENTS - 1]:
					surface.add_index(k)
	return first + (end - start) * (SEGMENTS + 1)
