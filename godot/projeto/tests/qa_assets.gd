extends RefCounted
## Independent checks on the original binary data and the runtime circuit.
## Loading a packed scene confirms the Godot import. Reading GLB JSON checks
## the source geometry separately, before any Godot LOD or mesh conversion.

const STUDIO_ASSETS := ["bike", "glove", "pine", "fern", "rock", "log", "gate"]
const GATES := [0, 166, 328, 492, 655, 832, 1000, 1172, 1326, 1502, 1666, 1846]


static func circuit(track, check: Callable) -> Dictionary:
	check.call("Circuito fechado de 2 km", is_equal_approx(track.length, 2000.0))
	var gates: Array[int] = []
	for position: float in track.checkpoints:
		gates.append(roundi(position))
	check.call("Doze postos nas distâncias da pista original", gates == GATES)
	var error_s := 0.0
	var error_d := 0.0
	var smallest := INF
	var largest := -INF
	var finite := true
	var n := 0
	for metre in range(0, 2000, 13):
		for d: float in [-2.5, 0.0, 2.5]:
			var p: Dictionary = track.sample(metre + 0.33, d)
			var near: Dictionary = track.nearest(p.x, p.z, p.s)
			var ds := absf(wrapf(near.s - p.s, -1000.0, 1000.0))
			error_s = maxf(error_s, ds)
			error_d = maxf(error_d, absf(d - near.d))
			smallest = minf(smallest, p.y)
			largest = maxf(largest, p.y)
			n += 1
			for value: float in [p.x, p.y, p.z, p.yaw, p.bank, p.pitch, p.curve, near.s, near.d]:
				finite = finite and is_finite(value)
	check.call("Amostras finitas e com desnível", finite and largest - smallest > 5.0)
	check.call("Projeção da pista recupera posição e lateral", error_s < 0.3 and error_d < 0.15)
	var a: Dictionary = track.sample(-0.25)
	var b: Dictionary = track.sample(1999.75)
	check.call("Coordenada negativa retorna ao fim da pista", Vector3(a.x, a.y, a.z).distance_to(Vector3(b.x, b.y, b.z)) < 0.002)
	var valid_surfaces := true
	for pair: Array in [[0, 0, "soil"], [151, 0, "gravel"], [262, 3, "mud"], [265, -1, "water"]]:
		valid_surfaces = valid_surfaces and track.sample(pair[0], pair[1]).surface == pair[2]
	check.call("Terra, cascalho, lama e água nas zonas previstas", valid_surfaces)
	return {"samples": n, "maxErrorSM": error_s, "maxErrorDM": error_d, "heightRangeM": [smallest, largest], "checkpoints": gates}


static func _triangle_count(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_32() != 0x46546c67 or file.get_32() != 2 or file.get_32() != file.get_length():
		return -1
	var length := file.get_32()
	if file.get_32() != 0x4e4f534a or length > file.get_length() - 20:
		return -1
	var data = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	file.close()
	if not data is Dictionary or not data.has("meshes"):
		return -1
	var total := 0
	var nodes: Array = data.scenes[int(data.get("scene", 0))].nodes.duplicate()
	while not nodes.is_empty():
		var node: Dictionary = data.nodes[int(nodes.pop_back())]
		nodes.append_array(node.get("children", []))
		if not node.has("mesh"):
			continue
		for primitive: Dictionary in data.meshes[int(node.mesh)].primitives:
			var accessor := int(primitive.get("indices", primitive.attributes.POSITION))
			var count := int(data.accessors[accessor].count)
			match int(primitive.get("mode", 4)):
				4:
					total += floori(float(count) / 3.0)
				5, 6:
					total += maxi(0, count - 2)
	return total


static func benchmark(check: Callable) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/comparison-benchmark.json"))
	check.call("Registro de comparação local", data is Dictionary and data.has("reference"))
	if not data is Dictionary or not data.has("reference"):
		return {}
	var files: Dictionary = {}
	for key: String in STUDIO_ASSETS + ["native"]:
		var path := "res://assets/astra-control/bike.glb" if key == "native" else "res://assets/tripo/" + key + ".glb"
		var scene = load(path) as PackedScene
		var count := _triangle_count(path)
		var input := FileAccess.open(path, FileAccess.READ)
		check.call("GLB importado com geometria · " + key, scene != null and scene.can_instantiate() and count > 0 and input != null)
		if not input:
			continue
		files[key] = {"triangles": count, "bytes": input.get_length(), "sha256": FileAccess.get_sha256(path)}
		input.close()
		if key == "bike" or key == "native":
			var item: Dictionary = data.tripo if key == "bike" else data.native
			check.call("Triângulos conferem com o comparador · " + key, count == int(item.triangles))
			# The original Tripo GLB uses Meshopt. The Godot copy is decoded by
			# tools/importar_modelos.mjs, with float normals and the same faces.
			files[key].originalBytes = int(item.bytes)
			files[key].originalSHA256 = item.sha256
			if key == "native":
				check.call("Moto nativa idêntica à original", files[key].bytes == int(item.bytes) and files[key].sha256 == item.sha256)
	check.call("Referência visual íntegra", FileAccess.get_sha256("res://data/reference.png") == data.reference.imageSHA256)
	check.call("Texto de referência íntegro", FileAccess.get_sha256("res://data/prompt.txt") == data.reference.promptSHA256)
	check.call("Custos históricos da criação dos sete modelos", int(data.totalCredits) == 755 and int(data.tripo.credits) == 155 and int(data.native.credits) == 0)
	return {"files": files, "historicalStudioCredits": int(data.totalCredits)}
