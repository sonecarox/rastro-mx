@tool
extends RefCounted
## Pequenos ramos de agulhas cobrem as extremidades dos galhos desta
## espécie de pinheiro. As malhas e as texturas do modelo ficam intactas.

var _pos := PackedVector3Array()
var _norm := PackedVector3Array()
var _uv := PackedVector2Array()
var _color := PackedColorArray()
var _ids := PackedInt32Array()
var _rng := RandomNumberGenerator.new()

func _panel(a: Vector3, b: Vector3, span: Vector3, n: Vector3, shade: float, tile: int) -> void:
	var u := 0.002 + (tile % 2) * 0.5
	var v := 0.248 + floorf(tile / 2.0) * 0.25
	var id := _pos.size()
	_pos.append_array([a - span * 0.55, b - span, b + span, a + span * 0.55])
	_norm.append_array([n, n, n, n])
	_uv.append_array([Vector2(u,v), Vector2(u + 0.496,v), Vector2(u + 0.496,v - 0.246), Vector2(u,v - 0.246)])
	var k := shade * 0.25
	var c := Color(k * _rng.randf_range(0.76, 1.05), k, k * 0.93)
	var root := Color(c.r * 0.53, c.g * 0.53, c.b * 0.53)
	_color.append_array([root, c, c, root])
	_ids.append_array([id, id+2, id+1, id, id+3, id+2])

func build(pine: Mesh) -> ArrayMesh:
	_rng.seed = 62337
	var points: PackedVector3Array = pine.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var heights := 21
	var sectors := 17
	var tips := PackedVector3Array()
	tips.resize(heights * sectors)
	for v in points:
		if v.y < 0.11:
			continue
		var i := floori(v.y * heights)
		var j := floori(fposmod(atan2(v.z,v.x) + i * 1.331, TAU) * sectors / TAU)
		var index := clampi(i * sectors + j, 0, tips.size() - 1)
		var old := tips[index]
		if Vector2(v.x,v.z).length_squared() > Vector2(old.x,old.z).length_squared():
			tips[index] = v
	for v in tips:
		if Vector2(v.x,v.z).length_squared() < 0.002:
			continue
		var radial := Vector3(v.x, 0, v.z).normalized()
		var side := radial.cross(Vector3.UP)
		var half := _rng.randf_range(0.079, 0.11)
		var a := Vector3(v.x * 0.23, v.y + _rng.randf_range(0.013,0.065), v.z * 0.23)
		var b := v + radial * _rng.randf_range(0.076,0.157) - Vector3.UP * _rng.randf_range(0.019,0.063)
		var normal := (radial + Vector3.UP * 2.4).normalized()
		var k := _rng.randf_range(0.56,0.86) + v.y * 0.19
		var cross_span := side + Vector3.UP * _rng.randf_range(-0.31, 0.31)
		var flat_span := side * _rng.randf_range(-0.66, 0.66) + Vector3.UP * 0.67
		_panel(a,b,flat_span*half,normal,k,_rng.randi_range(0,1))
		_panel(a,b,cross_span*half*1.32,normal,k,2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	arrays[Mesh.ARRAY_NORMAL] = _norm
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _color
	arrays[Mesh.ARRAY_INDEX] = _ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
