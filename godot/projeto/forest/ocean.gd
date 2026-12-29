@tool
extends MeshInstance3D
## Ondas em metros, com grade densa perto da praia e gradualmente mais
## espaçada no alto-mar. O perfil da espuma acompanha a cota zero da areia.

const SEA := preload("res://forest/ocean.gdshader")
const START_Z := -790
const END_Z := 450
var water := ShaderMaterial.new()

static func ripple_map() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 2145
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.051
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	noise.fractal_lacunarity = 2.15
	var raw := noise.get_seamless_image(512, 512, false, false, 0.19)
	var field := raw.get_data()
	var bytes := PackedByteArray()
	bytes.resize(field.size() * 3)
	for y in 512:
		for x in 512:
			var i := x + y * 512
			var u := int(field[((x + 1) & 511) + y * 512]) - int(field[((x + 511) & 511) + y * 512])
			var v := int(field[x + ((y + 1) & 511) * 512]) - int(field[x + ((y + 511) & 511) * 512])
			bytes[i * 3] = field[i]
			bytes[i * 3 + 1] = clampi(128 + u * 2, 0, 255)
			bytes[i * 3 + 2] = clampi(128 + v * 2, 0, 255)
	var tex := Image.create_from_data(512, 512, false, Image.FORMAT_RGB8, bytes)
	tex.generate_mipmaps()
	return ImageTexture.create_from_image(tex)

static func coastline(track) -> PackedVector2Array:
	var shore := PackedVector2Array()
	for k in range(-150, 550, 2):
		var base: Dictionary = track.sample(k)
		if base.x > 68.0:
			continue
		var far: Dictionary = track.terrain_sample(k, -69.0)
		if far.y > 0.0:
			continue
		var a := 6.0
		var b := 69.0
		for i in 10:
			var d := (a + b) * 0.5
			var sample: Dictionary = track.terrain_sample(k, -d)
			if sample.y > 0.0:
				a = d
			else:
				b = d
		var edge: Dictionary = track.terrain_sample(k, -b)
		if shore.is_empty() or edge.z < shore[-1].y:
			shore.append(Vector2(edge.x, edge.z))
	return shore

static func edge_at(z: float, edge: PackedVector2Array) -> float:
	if edge.is_empty():
		return -24.0
	if z >= edge[0].y:
		return edge[0].x
	for j in range(1, edge.size()):
		if edge[j].y <= z:
			var t := inverse_lerp(edge[j-1].y,edge[j].y,z)
			return lerpf(edge[j-1].x, edge[j].x, t)
	return edge[-1].x

static func grid(edge: PackedVector2Array) -> Mesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var depth := PackedFloat32Array()
	var x := 24.0
	while x > -541.0:
		depth.append(x)
		x -= 0.67 if x > -72.0 else (1.96 if x > -180.0 else 6.2)
	var rows := 0
	var z := float(START_Z)
	var stride := depth.size()
	while z < float(END_Z):
		var shore := edge_at(z,edge)
		for i in stride:
			var q := p.size()
			p.append(Vector3(depth[i],0,z))
			uv.append(Vector2(shore,0.0))
			if i > 0 and rows > 0:
				index.append_array([q-stride-1,q-1,q-stride, q-stride,q-1,q])
		rows += 1
		z += 1.42 if z >= -448.0 and z <= 126.0 else 5.2
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.resource_name = "Mar aberto"
	return result

func setup(geometry: Mesh, texture: Texture2D) -> void:
	name = "Mar"
	mesh = geometry
	water.shader = SEA
	water.set_shader_parameter("ripples",texture)
	material_override = water
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 1.6

func update_view(v: Dictionary, t: float, _dt: float) -> void:
	water.set_shader_parameter("seconds", t)
	water.set_shader_parameter("detail", 0.0 if v.quality == "low" else 1.0)
