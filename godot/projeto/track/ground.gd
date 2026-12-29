extends Node3D
## Monta setores pré-calculados a partir do circuito ativo. A cena inicial
## continua editável, com todos os setores da Serra acessíveis no inspetor.
const SCENES := ["res://scenes/serra.tscn","res://scenes/vale.tscn","res://scenes/dunas.tscn","res://scenes/arena.tscn"]

@export_enum("Serra da Neblina","Vale do Barro","Dunas do Farol","Arena da Pedreira") var circuito := 0
@onready var material := ($Trecho0000 as MeshInstance3D).material_override as ShaderMaterial
var _quality := ""
var _shadow := 1.0

func setup(track) -> void:
	if circuito == track.stage:
		return
	var scene := load(SCENES[track.stage]) as PackedScene
	var source := scene.instantiate() as Node3D
	circuito = track.stage
	_quality = ""
	_shadow = 1.0
	for old in get_children():
		remove_child(old)
		old.queue_free()
	# Lê as malhas e os materiais da cena que o artista editou. O nó raiz
	# permanece fixo para preservar referências do jogo durante uma troca.
	for item in source.get_children():
		item.owner = null
		source.remove_child(item)
		add_child(item)
	source.free()
	material = ($Trecho0000 as MeshInstance3D).material_override as ShaderMaterial

func update_view(v: Dictionary, t: float, dt: float) -> void:
	if _quality != v.quality:
		_quality = v.quality
		if circuito == 0:
			material.set_shader_parameter("ripples", _quality != "low")
		for sector: MeshInstance3D in get_children():
			if circuito == 0:
				sector.visibility_range_end = 190.0 if _quality == "low" else 252.0
			else:
				sector.visibility_range_end = 310.0 if _quality == "low" else 560.0
			sector.visibility_range_end_margin = 16.0
	var r: Dictionary = v.ride
	var a := 0.74 * sin(r.yaw)
	var b := 0.74 * cos(r.yaw)
	_shadow = move_toward(_shadow, 0.18 if r.airborne else 1.0, dt * 7.0)
	material.set_shader_parameter("tyres", Vector4(r.x + a, r.z - b, r.x - a, r.z + b))
	material.set_shader_parameter("contact_strength", _shadow)
	if circuito == 0:
		material.set_shader_parameter("clock", t)