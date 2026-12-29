extends SceneTree
## Recria as malhas editáveis a partir do mesmo perfil usado pelos pneus.
## godot --headless --path projeto --script res://track/bake_course.gd
## Para as três pistas novas, acrescente: -- 1 2 3

const Circuit = preload("res://track/circuit.gd")
const SEGMENT := 50
const STEP := 0.5
const ROWS := 100
const NAMES := ["Serra", "Vale", "Dunas", "Arena"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args.append("0")
	for arg in args:
		if arg not in ["0", "1", "2", "3"]:
			push_error("Número de pista inválido: " + arg)
			quit(1)
			return
		if not _bake(arg.to_int()):
			quit(1)
			return
	quit(0)

func _bake(stage: int) -> bool:
	var course = Circuit.new(stage)
	var output := "res://track/sectors" if stage == 0 else "res://track/stage%d" % stage
	var offsets: Array = []
	if stage == 1 or stage == 2:
		offsets.append(-72.0)
	for i in range(course.margin_offsets.size() - 1, -1, -1):
		offsets.append(-course.margin_offsets[i])
	offsets.append_array(course.road_offsets)
	offsets.append_array(course.margin_offsets)
	if stage == 1 or stage == 2:
		offsets.append(72.0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var triangles := 0
	for start in range(0, course.length, SEGMENT):
		var mesh := _generate(course, start, offsets)
		var path := output + "/sector_%04d.res" % start
		var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error("Não foi possível salvar " + path)
			return false
		triangles += mesh.surface_get_array_index_len(0) / 3
	print("%s • %d setores de %d m  |  %d triângulos" % [NAMES[stage], course.length / SEGMENT, SEGMENT, triangles])
	return true

func _generate(course, start: int, offsets: Array) -> ArrayMesh:
	var cols := offsets.size()
	var count := (ROWS + 1) * cols
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var mask := PackedVector2Array()
	var paint := PackedColorArray()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	var extended := PackedVector3Array()
	# Duas faixas auxiliares evitam quebras na iluminação entre os setores.
	extended.resize(count + 2 * cols)
	uv.resize(count)
	mask.resize(count)
	paint.resize(count)
	normals.resize(count)
	tangents.resize(count * 4)
	indices.resize(6 * ROWS * (cols - 1))
	for i in range(-1, ROWS + 2):
		var s := start + i * STEP
		var along := fposmod(s, course.length)
		var stone: float = course.patch(along, course.zones.gravel, 8.0)
		var mud: float = course.patch(along, course.zones.mud, 6.0)
		for j in cols:
			var k := i * cols + j
			var d: float = offsets[j]
			var point: Dictionary = course.terrain_sample(along, clampf(d, -71.0, 71.0))
			if absf(d) > 71.0:
				# Fecho da encosta, orientado para fora e texturizado à escala
				# do desnível. Fica abaixo da base dos morros e do plano do mar.
				var bottom := minf(point.y - 0.25, -13.0 if course.stage == 1 else -6.0)
				d = signf(d) * (71.0 + point.y - bottom)
				point.x += signf(d) * cos(point.yaw) * 0.17
				point.z += signf(d) * sin(point.yaw) * 0.17
				point.y = bottom
			extended[k + cols] = Vector3(point.x, point.y, point.z)
			if i < 0 or i > ROWS:
				continue
			uv[k] = Vector2(d, s)
			mask[k] = Vector2(absf(d) - point.halfWidth, course.puddle(along, d) if absf(d) < 6.0 else 0.0)
			paint[k] = Color(stone, mud, 0.0, 1.0)
	vertices = extended.slice(cols, count + cols)
	var a := 0
	for k in count:
		var j := k % cols
		var edge := vertices[k + int(j + 1 < cols)] - vertices[k - int(j > 0)]
		var forward := extended[k + 2 * cols] - extended[k]
		if edge.length_squared() < 0.00001:
			edge = Vector3(-forward.z, 0.0, forward.x)
		if edge.length_squared() < 0.00001:
			edge = Vector3.RIGHT
		var t := edge.normalized()
		var n := t.cross(forward).normalized()
		if n.length_squared() < 0.001:
			n = Vector3.UP
		if n.y < 0.0:
			n = -n
		normals[k] = n
		tangents[4*k] = t.x
		tangents[4*k+1] = t.y
		tangents[4*k+2] = t.z
		tangents[4*k+3] = 1.0
		if j < cols - 1 and k < count - cols:
			# Em cotovelos fechados a margem interna encurta até a bissetriz.
			# Ignore os triângulos de área nula que sobram após esse recorte.
			if course.stage == 0 or vertices[k] != vertices[k + 1]:
				indices[a] = k
				indices[a+1] = k + cols
				indices[a+2] = k + 1
				a += 3
			if course.stage == 0 or vertices[k+cols] != vertices[k+cols+1]:
				indices[a] = k + cols
				indices[a+1] = k + cols + 1
				indices[a+2] = k + 1
				a += 3
	indices.resize(a)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = mask
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = "%s %04d m" % [NAMES[course.stage], start]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
