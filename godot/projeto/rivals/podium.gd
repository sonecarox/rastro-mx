extends Node3D
## Local +Z is the front. The center of the winning step sits at the origin
## on ground level. The race controller supplies the final sorted table.
const Livery := preload("res://rivals/livery.gd")
const Tailor := preload("res://rivals/tailor.gd")
const Awardee := preload("res://rivals/awardee.gd")
const Trophy := preload("res://rivals/trophy.gd")
const STAGE := preload("res://rivals/stage.gdshader")
const DISPLAY := 0
const BOLD := 1
const FINISH := [Color("ffc04d"), Color("d2e3ec"), Color("e08852")]
const HEIGHT := [0.826, 0.628, 0.466]
const CENTER := [0.0, -1.601, 1.601]

var _athletes: Array[Awardee] = []
var _time := 0.0
var _rubber: StandardMaterial3D
var _steel: StandardMaterial3D
var _white: StandardMaterial3D

func setup(standings: Array) -> void:
	_rubber = _metal(Color("10151c"), 0.08, 0.78, 0.015)
	_steel = _metal(Color("63707c"), 0.65, 0.29, 0.045)
	_white = _metal(Color("fffdf5"), 0.11, 0.44, 0.50)
	var kit := Tailor.new().ceremony()
	var paint := Livery.new()
	for i in mini(3, standings.size()):
		var entry: Dictionary = standings[i]
		_step(i, entry, paint)
		var rider := Awardee.new()
		rider.name = "Place%d" % (i+1)
		add_child(rider)
		rider.position = Vector3(CENTER[i], HEIGHT[i], 0.131)
		rider.rotation.y = PI - signf(CENTER[i]) * 0.133
		var style := int(entry.id) - 1 if int(entry.id)>0 else 5
		var colors := paint.make(entry, style)
		rider.setup(i, kit, colors[1], Trophy.new().craft() if i == 0 else null)
		_athletes.append(rider)
	update_view(0.0, 0.0)

func update_view(_t: float, dt: float) -> void:
	# Local elapsed time starts the lift on entry, independently of race time.
	_time += maxf(0.0, dt)
	for rider in _athletes:
		rider.celebrate(_time)

func _step(rank: int, entry: Dictionary, paint: Livery) -> void:
	var step := Node3D.new()
	step.name = "Step%d" % (rank + 1)
	add_child(step)
	step.position.x = CENTER[rank]
	var h: float = HEIGHT[rank]
	var medal: Color = FINISH[rank]
	var cap := _metal(medal, 0.37, 0.29, 0.25)
	var digit := _metal(medal, 0.18, 0.36, 0.61)
	var face := ShaderMaterial.new()
	face.shader = STAGE
	face.set_shader_parameter(&"medal", medal)
	face.set_shader_parameter(&"team", entry.color)
	var mid := h*0.5 - 0.007
	_box(step, "Foot", Vector3(1.555,0.063,1.331), Vector3(0.0,0.001,0.0), _rubber)
	_box(step, "Rail", Vector3(1.595,0.018,1.414), Vector3(0.0,0.038,0.0), _steel)
	_box(step, "Face", Vector3(1.574,h-0.104,1.384), Vector3(0.0,mid,0.0), face)
	_box(step, "Bead", Vector3(1.597,0.028,1.426), Vector3(0.0,h-0.050,0.0), cap)
	var deck := ShaderMaterial.new()
	deck.shader = STAGE
	deck.set_shader_parameter(&"footing", true)
	var span := 0.212 if rank == 0 else 0.186
	var stagger := 0.047 if rank == 1 else -0.047
	var yaw := Basis(Vector3.UP, PI - signf(CENTER[rank])*0.133)
	var left := yaw * Vector3(-span,0,-stagger-0.054)
	var right := yaw * Vector3(span,0,stagger-0.054)
	deck.set_shader_parameter(&"soles", Vector4(left.x, left.z+0.131, right.x, right.z+0.131))
	_box(step, "Rubber", Vector3(1.594,0.036,1.418), Vector3(0.0,h-0.018,0.0), deck)
	for side in [-1.0,1.0]:
		_box(step, "Tread", Vector3(1.460,0.006,0.034), Vector3(0.0,h-0.003,0.643*side), _steel)
	_text(paint, step, "Rank", str(rank+1), DISPLAY, Vector3(-0.521,mid,0.697), Vector2(0.294,minf(0.395,h-0.165)), digit)
	_text(paint, step, "Driver", String(entry.name).to_upper(), DISPLAY, Vector3(0.182,mid+0.061,0.697), Vector2(0.817,0.136), _white)
	_text(paint, step, "Points", "%d PTS" % int(entry.get("points",0)), BOLD,
			Vector3(0.182,mid-0.089,0.697), Vector2(0.646,0.082), digit)

func _metal(color: Color, metallic: float, roughness: float, glow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = glow
	return mat

func _box(root: Node3D, label: String, size: Vector3, at: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.position = at
	root.add_child(obj, true)

func _text(paint: Livery, root: Node3D, label: String, text: String, font: int,
		at: Vector3, size: Vector2, mat: StandardMaterial3D) -> void:
	var tex := paint.plaque(text, font)
	var ratio := tex.get_size()
	var ink := mat.duplicate() as StandardMaterial3D
	ink.albedo_texture = tex
	ink.texture_repeat = false
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var mesh := QuadMesh.new()
	mesh.size = ratio * minf(size.x/ratio.x, size.y/ratio.y)
	mesh.material = ink
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.position = at
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(obj)
