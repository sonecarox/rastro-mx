@tool
extends RefCounted
## Rig for the segmented Studio P2 export. Uniform scaling and whole-node
## transforms preserve the source meshes, UVs and material resources.

const STUDIO_PATH := "res://assets/tripo/bike.glb"
const CONTROL_PATH := "res://assets/astra-control/bike.glb"
const GLOVE_PATH := "res://assets/tripo/glove.glb"

const BARS := [4, 31, 32, 36, 37, 39, 40, 74, 83, 116, 130]
const UPPER := [15, 30, 55, 57, 70, 72, 84]
const LOWER := [8, 23, 43, 45, 46, 49, 50, 52, 59, 60, 80, 81, 93, 108, 135]
const FRONT := [0, 10, 19, 22, 41, 54, 61, 76, 112, 115, 131, 139, 143]
const ARM := [6, 26, 33, 35, 38, 79, 94]
const REAR := [2, 7, 9, 16, 28, 34, 78, 104, 107, 117, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 136]
const SPINDLE := Vector3(-0.023, 1.045, -0.418)
const FRONT_CENTER := Vector3(0.0058, 0.3602, -0.7493)
const REAR_CENTER := Vector3(-0.0232, 0.359, 0.735)
const BAR_CENTER := Vector3(-0.027, 1.228, -0.347)
const FORK_AXIS := Vector3(0.0, 0.904, 0.426)
const LENGTH := 2.17

# Keep calibration only, never hold imported scenes or GPU resources globally.
static var _calibration: Dictionary = {}

static func group(parent: Node3D, label: StringName, pos := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = pos
	if parent != null:
		parent.add_child(node)
	return node

static func _import_scene(path: String) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Não foi possível carregar %s." % path)
		return null
	return scene.instantiate() as Node3D

# Works before adding the rig to a viewport. In particular this avoids
# global_transform access when building both detached workshop models.
static func relative(node: Node3D, ancestor: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node != null and node != ancestor:
		result = node.transform * result
		node = node.get_parent_node_3d()
	return result

static func bounds(root: Node3D) -> AABB:
	var first := true
	var box := AABB()
	for child: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if child.mesh == null:
			continue
		var pose := root.transform * relative(child, root)
		# A rotated tire's local AABB would add several cm at the floor.
		# Use the actual vertices only for parts which can expand the box.
		var estimate: AABB = pose * child.get_aabb()
		if not first and box.encloses(estimate):
			continue
		for i in child.mesh.get_surface_count():
			var points: PackedVector3Array = child.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for p: Vector3 in points:
				var point := pose * p
				if first:
					box = AABB(point, Vector3.ZERO)
					first = false
				else:
					box = box.expand(point)
	return box

static func _ground(node: Node3D, length: float, key: StringName) -> void:
	if _calibration.has(key):
		node.transform = _calibration[key]
		return
	var box := bounds(node)
	if not box.is_finite() or box.size.z <= 0.0:
		push_error("Sem geometria para calibrar %s." % key)
		return
	var k := length / box.size.z
	var origin := -box.get_center()
	origin.y = -box.position.y
	node.transform = Transform3D(node.basis.scaled(Vector3.ONE * k), origin * k)
	_calibration[key] = node.transform

static func glove() -> Node3D:
	var model := group(null, &"Luva")
	model.add_child(_import_scene(GLOVE_PATH))
	_ground(model, 0.214, &"glove")
	return model

static func control_bike() -> Node3D:
	var model := group(null, &"MotoControle")
	model.add_child(_import_scene(CONTROL_PATH))
	# The control GLB stores its paint and race numbers in linear COLOR_0.
	# Godot 4.7 imports those colors but leaves their material flag off.
	# Use local overrides, preserving the shared imported materials and maps.
	var materials := {}
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as StandardMaterial3D
			if mat == null or not (m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR):
				continue
			if not materials.has(mat):
				var shaded := mat.duplicate() as StandardMaterial3D
				shaded.vertex_color_use_as_albedo = true
				shaded.vertex_color_is_srgb = false
				materials[mat] = shaded
			m.set_surface_override_material(i, materials[mat])
	return model

static func _straighten(normal: Vector3) -> Basis:
	return Basis(Quaternion(normal.normalized(), Vector3.RIGHT))

static func _mount(parts: Dictionary, parent: Node3D, label: StringName, ids: Array,
		center: Vector3, offset: Vector3, orientation := Basis.IDENTITY) -> Node3D:
	var anchor := group(parent, label, offset)
	anchor.basis = orientation
	for id: int in ids:
		var entry: Array = parts[id]
		var piece: MeshInstance3D = entry[0]
		var pose: Transform3D = entry[1]
		pose.origin -= center
		piece.owner = null
		piece.reparent(anchor, false)
		piece.transform = pose
	return anchor

static func tripo_bike() -> Node3D:
	var model := group(null, &"MotoTripo")
	var assembly := group(model, &"Montagem")
	var shell := group(assembly, &"Quadro")
	shell.add_child(_import_scene(STUDIO_PATH))
	_ground(shell, LENGTH, &"source")
	var parts := {}
	for m: MeshInstance3D in shell.find_children("tripo_part_*", "MeshInstance3D", true, false):
		var id := String(m.name).trim_prefix("tripo_part_").to_int()
		parts[id] = [m, relative(m, assembly)]
	if parts.size() != 138 or not parts.has_all(BARS + UPPER + [48, 25] + LOWER + FRONT + ARM + REAR):
		push_error("A moto segmentada precisa das 138 peças originais do Studio.")
		return model

	var steerer := _straighten(Vector3(0.904, -0.154, 0.398))
	var bars := _straighten(Vector3(0.810, -0.100, 0.396))
	var steering := group(assembly, &"steering", SPINDLE)
	_mount(parts, steering, &"handlebars", BARS, BAR_CENTER, BAR_CENTER - SPINDLE + Vector3(0.004, 0, 0), bars)
	_mount(parts, steering, &"tripleClamp", UPPER, SPINDLE, Vector3.ZERO, steerer)
	_mount(parts, steering, &"numberPlate", [48], SPINDLE, Vector3(-0.048, 0, -0.005), steerer)
	var mudguard := Vector3(-0.025, 0.92, -0.673)
	_mount(parts, steering, &"fender", [25], mudguard, mudguard - SPINDLE + Vector3(0.002, 0, -0.011), _straighten(Vector3(0.965, 0, 0.265)))

	# Both stanchions end flush at the lower clamp. A 26 mm static sag
	# lets the fork rebound without exposing a hole above either leg.
	var fork := group(steering, &"fork", FORK_AXIS.normalized() * 0.026)
	_mount(parts, fork, &"lowerFork", LOWER, SPINDLE, Vector3.ZERO, steerer)
	var hub := steerer * (FRONT_CENTER - SPINDLE)
	hub.y = FRONT_CENTER.y - SPINDLE.y
	var front := group(fork, &"frontWheel", hub)
	# The tire was turned independently in the source. Keep the correction
	# under the wheel pivot so animating the X axis never overwrites it.
	_mount(parts, front, &"frontTirePose", FRONT, FRONT_CENTER, Vector3.ZERO, _straighten(Vector3(0.89412, 0.00377, 0.4478)))
	var swing := group(assembly, &"swingarm", Vector3(-0.023, 0.492, 0.17))
	_mount(parts, swing, &"rearArms", ARM, swing.position, Vector3.ZERO)
	_mount(parts, swing, &"rearWheel", REAR, REAR_CENTER, REAR_CENTER - swing.position)
	assembly.rotation.x = -0.016596896
	_ground(assembly, LENGTH, &"posed")
	return model
