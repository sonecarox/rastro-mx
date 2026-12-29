extends SceneTree
## Valida os arquivos de setor já gravados, sem refazer a pista nem usar GPU.
## godot --headless --path projeto --script ../tools/tracados/verificar_malhas.gd

const Circuit := preload("res://track/circuit.gd")
const ROWS := 101
const STEP := 0.5
const SECTOR := 50

func _initialize() -> void:
	for stage in [1, 2, 3]:
		if not _verify(stage):
			quit(1)
			return
	quit(0)


func _fail(stage: int, start: int, msg: String) -> bool:
	push_error("Pista %d, setor %d m — %s" % [stage, start, msg])
	return false


func _verify(stage: int) -> bool:
	var track := Circuit.new(stage)
	var rim := 1 if stage < 3 else 0
	var offsets: Array = []
	if rim:
		offsets.append(-72.0)
	for j in range(track.margin_offsets.size() - 1, -1, -1):
		offsets.append(-track.margin_offsets[j])
	offsets.append_array(track.road_offsets)
	offsets.append_array(track.margin_offsets)
	if rim:
		offsets.append(72.0)
	var cols := offsets.size()
	var first_pos := PackedVector3Array()
	var first_normal := PackedVector3Array()
	var prev_pos := PackedVector3Array()
	var prev_normal := PackedVector3Array()
	var total := 0
	var checked := 0
	var road_triangles := 0
	var gap := 0.0
	var normal_gap := 0.0
	var height_error := 0.0
	var worst := Vector2.ZERO
	var min_area := INF
	for start in range(0, track.length, SECTOR):
		var mesh := load("res://track/stage%d/sector_%04d.res" % [stage, start]) as ArrayMesh
		if not mesh or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			return _fail(stage, start, "recurso inválido")
		var arrays := mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var mask: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var tangent: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count := ROWS * cols
		if pos.size() != count or normal.size() != count or uv.size() != count or mask.size() != count or tangent.size() != count * 4 or paint.size() != count or index.is_empty() or index.size() % 3:
			return _fail(stage, start, "buffers incompletos")
		total += index.size() / 3
		if start == 0:
			first_pos = pos.slice(0, cols)
			first_normal = normal.slice(0, cols)
		else:
			for j in cols:
				gap = maxf(gap, pos[j].distance_to(prev_pos[j]))
				normal_gap = maxf(normal_gap, normal[j].distance_to(prev_normal[j]))
		prev_pos = pos.slice(count - cols)
		prev_normal = normal.slice(count - cols)
		for row in ROWS:
			var s := start + row * STEP
			for j in cols:
				var i := row * cols + j
				var d: float = offsets[j]
				var t := Vector3(tangent[i * 4], tangent[i * 4 + 1], tangent[i * 4 + 2])
				if not (pos[i].is_finite() and normal[i].is_finite() and uv[i].is_finite() and mask[i].is_finite() and t.is_finite()):
					return _fail(stage, start, "dados inválidos no vértice %d" % i)
				if absf(normal[i].length() - 1) > 0.002 or absf(t.length() - 1) > 0.002 or uv[i].y != s:
					return _fail(stage, start, "normal, tangente ou UV longitudinal inválida no vértice %d" % i)
				if absf(d) > 71:
					continue
				var p := track.terrain_sample(s, d)
				var point := Vector3(p.x, p.y, p.z)
				if pos[i].distance_to(point) > 0.0001 or absf(uv[i].x - d) > 0.0001 or absf(mask[i].x - (absf(d) - p.halfWidth)) > 0.0001:
					return _fail(stage, start, "posição ou UV divergente no vértice %d" % i)
				checked += 1
				if absf(d) <= 9:
					if normal[i].y < 0.5 or absf(normal[i].dot(t)) > 0.002:
						return _fail(stage, start, "base tangente inválida na faixa da moto")
					if row + 1 < ROWS and d < 9:
						var mid := (pos[i + 1] + pos[i + cols]) * 0.5
						var sample := track.sample(s + STEP * 0.5, (d + offsets[j + 1]) * 0.5)
						var error := absf(mid.y - sample.y)
						if error > height_error:
							height_error = error
							worst = Vector2(s + STEP * 0.5, (d + offsets[j + 1]) * 0.5)
		for a in range(0, index.size(), 3):
			var i := index[a]
			var j := index[a + 1]
			var k := index[a + 2]
			if mini(i, mini(j, k)) < 0 or maxi(i, maxi(j, k)) >= count:
				return _fail(stage, start, "índice fora dos limites")
			if maxf(absf(uv[i].x), maxf(absf(uv[j].x), absf(uv[k].x))) > 9:
				continue
			var face := (pos[j] - pos[i]).cross(pos[k] - pos[i])
			if face.y >= -0.00001:
				return _fail(stage, start, "triângulo invertido ou nulo na faixa da moto")
			min_area = minf(min_area, face.length() * 0.5)
			road_triangles += 1
	for j in cols:
		gap = maxf(gap, first_pos[j].distance_to(prev_pos[j]))
		normal_gap = maxf(normal_gap, first_normal[j].distance_to(prev_normal[j]))
	if road_triangles != track.length * 4 * (track.road_offsets.size() - 1):
		return _fail(stage, 0, "cobertura incompleta na faixa da moto")
	print("Pista %d | %d setores | %d faces (%d rodáveis) | %d amostras | desnível na emenda %.7f m | delta normal %.7f | área mín. %.5f m² | desvio máximo nas diagonais %.5f m em (s,d) = %s" % [
		stage, track.length / SECTOR, total, road_triangles, checked, gap, normal_gap, min_area, height_error, worst
	])
	if gap > 0.0001 or normal_gap > 0.001 or height_error > 0.04:
		return _fail(stage, 0, "emenda aberta ou desvio superior ao tolerado")
	return true
