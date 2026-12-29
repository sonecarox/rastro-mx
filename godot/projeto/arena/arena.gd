@tool
extends Node3D
## Arena da Pedreira. O cenário é construído antes da prova e salvo em venue.scn.
const VENUE := "res://arena/venue.scn"
var _decor: Node3D
var _quality := ""
var _night: Array[SpotLight3D] = []
var _materials: Array[ShaderMaterial] = []
var _fine: Array[GeometryInstance3D] = []

func setup(track) -> void:
	if is_instance_valid(_decor) or track.stage != 3:
		return
	if not ResourceLoader.exists(VENUE):
		push_error("Cenário da Arena da Pedreira ausente em " + VENUE)
		return
	var scene := load(VENUE) as PackedScene
	if scene == null:
		push_error("Falha ao carregar " + VENUE)
		return
	_decor = scene.instantiate() as Node3D
	add_child(_decor)
	for lamp: Node in _decor.find_children("*","SpotLight3D",true,false):
		_night.append(lamp as SpotLight3D)
	for item: Node in _decor.find_children("*","GeometryInstance3D",true,false):
		var obj := item as GeometryInstance3D
		if obj.has_meta("detail"):
			_fine.append(obj)
		var material := obj.material_override as ShaderMaterial
		if material and material.has_meta("animated") and material not in _materials:
			_materials.append(material)

func update_view(v: Dictionary,t: float,_dt: float) -> void:
	if _decor == null:
		return
	for mat: ShaderMaterial in _materials:
		mat.set_shader_parameter("clock",t)
	if _quality == v.quality:
		return
	_quality = v.quality
	var level := 2 if _quality == "high" else (1 if _quality == "medium" else 0)
	for lamp: SpotLight3D in _night:
		lamp.distance_fade_begin = [66.0,100.0,157.0][level]
		lamp.distance_fade_length = [20.0,27.0,41.0][level]
		lamp.light_volumetric_fog_energy = 0.22 if level == 2 else 0.0
	for node: GeometryInstance3D in _fine:
		var distance: float = node.get_meta("detail")
		node.visibility_range_end = distance * [0.6,0.83,1.0][level]
