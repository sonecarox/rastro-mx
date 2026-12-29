extends Node3D
## Common joint geometry for the race and the awards ceremony.
const PARTS := [&"arm", &"forearm", &"thigh", &"shin", &"boot", &"glove"]
var _holder: Node3D
var _torso: MeshInstance3D
var _helmet: MeshInstance3D
var _limbs: Array[Dictionary] = []

func _dress(parent: Node3D, gear: Dictionary, material: ShaderMaterial) -> void:
	_holder = parent
	_torso = _piece("Torso", gear.torso, material)
	_helmet = _piece("Helmet", gear.helmet, material)
	for side in ["Left", "Right"]:
		var set_of_limbs := {}
		for key: StringName in PARTS:
			set_of_limbs[key] = _piece(side + String(key).capitalize(), gear[key], material)
		_limbs.append(set_of_limbs)

func _piece(label: String, shape: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = shape
	part.material_override = material
	part.lod_bias = 0.84
	_holder.add_child(part)
	return part

# Circle of intersection of spheres around the two anchors. Select the
# point in the plane of the pole so elbows stay out and knees face forward.
func _solve(start: Vector3, end: Vector3, pole: Vector3, a: float, b: float) -> Vector3:
	var delta := end - start
	var distance := maxf(delta.length(), 0.00001)
	var along := (a * a - b * b + delta.length_squared()) / (2.0 * distance)
	var axis := delta / distance
	var height := sqrt(maxf(0.0, a * a - along * along))
	return start + axis * along + pole.slide(axis).normalized() * height

func _span(part: Node3D, low: Vector3, high: Vector3, length: float) -> void:
	var y := high - low
	var x := Vector3.RIGHT.slide(y.normalized()).normalized()
	part.transform = Transform3D(Basis(x, y / length, x.cross(y).normalized()), low)
