@tool
extends Node3D
## Prévia local só para o editor. Usa os mesmos GLBs, setores, luz e materiais
## do jogo. Os nós auxiliares não têm owner e não são gravados na cena.

const Circuit := preload("res://track/circuit.gd")
const Forest := preload("res://forest/forest.gd")
const Assembly := preload("res://bike/assembly.gd")
const Ground := preload("res://track/ground.gd")
const Weather := preload("res://weather/weather.gd")

@export_group("Prévia no editor")
## Troca o traçado, o cenário e a luz só na prévia. A ordem da Copa é fixa.
@export_enum("Serra da Neblina","Vale do Barro","Dunas do Farol","Arena da Pedreira") var etapa := 0:
	set(value):
		if etapa == value:
			return
		etapa = clampi(value,0,3)
		if is_instance_valid(_room) and is_inside_tree():
			_room.free()
			_prepare()
## Desative para trabalhar somente na malha da pista.
@export var mostrar_cenario := true:
	set(value):
		mostrar_cenario = value
		_refresh()
## Define a posição da moto e da floresta em torno dela, sem mudar a largada.
@export_range(0.0,2199.9,0.1,"suffix:m") var metro_da_pista := 0.0:
	set(value):
		metro_da_pista = value
		_refresh()
## O modo médio permite editar o cenário com menos carga na placa de vídeo.
@export_enum("Baixa","Média","Alta") var qualidade_da_previa := 1:
	set(value):
		qualidade_da_previa = value
		_refresh()

var _circuit
var _bike: Node3D
var _grove
var _room: Node3D
var _environment: Environment

func _ready() -> void:
	if Engine.is_editor_hint():
		call_deferred("_prepare")

func _original_sectors(restore: bool) -> void:
	# Não grava alterações de visibilidade na cena principal.
	var base := get_node_or_null("../Pista")
	if not base:
		return
	for child in base.get_children():
		if child is MeshInstance3D:
			RenderingServer.instance_set_visible(child.get_instance(),restore and child.is_visible_in_tree())

func _exit_tree() -> void:
	if is_instance_valid(_room) and etapa != 0:
		_original_sectors(true)

func _prepare() -> void:
	if is_instance_valid(_room) or not is_inside_tree():
		return
	_circuit = Circuit.new(etapa)
	_room = Node3D.new()
	_room.name = "Amostra"
	add_child(_room)
	_original_sectors(etapa == 0)
	if etapa != 0:
		var stage := load(Ground.SCENES[etapa]) as PackedScene
		_room.add_child(stage.instantiate())
	_grove = Forest.new()
	_grove.name = "Arvores"
	_room.add_child(_grove)
	_grove.setup(_circuit)
	_bike = Assembly.tripo_bike()
	_room.add_child(_bike)
	_bike.add_child(_contact_shadow())
	var sky_mat := ShaderMaterial.new()
	if etapa == 0:
		sky_mat.shader = Weather.SKY_SHADER
		sky_mat.set_shader_parameter("cloud_dome",Weather.CLOUD_DOME)
		sky_mat.set_shader_parameter("canopy",Weather.CANOPY)
	else:
		var noise := PackedByteArray()
		var rng := RandomNumberGenerator.new()
		rng.seed = 27892
		noise.resize(64*64)
		for i in noise.size():
			noise[i] = rng.randi() & 255
		var horizon := Color(Weather.HORIZON[etapa]).srgb_to_linear()
		sky_mat.shader = Weather.DRY_SHADER
		sky_mat.set_shader_parameter("stage",etapa)
		sky_mat.set_shader_parameter("noise_map",ImageTexture.create_from_image(Image.create_from_data(64,64,false,Image.FORMAT_R8,noise)))
		sky_mat.set_shader_parameter("cloud_field",Weather.CLOUDS[etapa])
		sky_mat.set_shader_parameter("horizon",Vector3(horizon.r,horizon.g,horizon.b))
		sky_mat.set_shader_parameter("sun",Weather.SUNLIGHT[etapa].normalized())
	var env := Environment.new()
	_environment = env
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(Weather.AMBIENT_TINT[etapa])
	env.ambient_light_energy = Weather.AMBIENT_POWER[etapa]
	env.ambient_light_sky_contribution = Weather.SKY_WEIGHT[etapa]
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(Weather.HORIZON[etapa])
	env.fog_depth_begin = Weather.HAZE_START[etapa]
	env.fog_depth_curve = Weather.HAZE_CURVE[etapa]
	env.fog_depth_end = Weather.FAR_HAZE[etapa]
	env.fog_sky_affect = 0.0
	env.fog_density = 1.0 if etapa == 0 else 0.87
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = [0.0,0.08,0.16,0.34][etapa]
	env.glow_hdr_threshold = 1.12 if etapa == 3 else 1.65
	env.glow_hdr_scale = 1.74
	var environment := WorldEnvironment.new()
	environment.environment = env
	_room.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.light_color = Color(Weather.SUN_TINT[etapa])
	sun.light_energy = Weather.SUN_ENERGY[etapa]
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42.0
	_room.add_child(sun)
	sun.look_at_from_position(Weather.SUNLIGHT[etapa],Vector3.ZERO,Vector3.UP)
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(_bike) or not is_inside_tree():
		return
	_environment.ssao_enabled = qualidade_da_previa > 0
	_environment.ssr_enabled = qualidade_da_previa == 2 and etapa in [0,2]
	_environment.glow_enabled = qualidade_da_previa > 0 and etapa != 0
	_bike.visible = mostrar_cenario
	_grove.visible = mostrar_cenario
	var s := minf(metro_da_pista,_circuit.length-0.1)
	var p: Dictionary = _circuit.sample(s)
	var y1: float = _circuit.sample(s+0.74).y
	var y2: float = _circuit.sample(s-0.74).y
	_bike.transform = Transform3D(Basis.from_euler(Vector3(atan((y1-y2)/1.48),-p.yaw,0.0)), Vector3(p.x,(y1+y2)*0.5,p.z))
	var level: String = ["low","medium","high"][qualidade_da_previa]
	_grove.update_view({"ride":p,"quality":level,"detailed":true},0.0,0.0)

## Só a amostra do editor usa este decalque. Projeta a base sobre o
## solo e a faixa de largada sem alterar ou salvar os materiais da pista.
func _contact_shadow() -> Decal:
	var pixels := Image.create(96,144,false,Image.FORMAT_RGBA8)
	for row in 144:
		var z := absf((row+0.5)/60.0-1.2)
		for col in 96:
			var x := (col+0.5)/60.0-0.8
			var tyre := exp(-48.0*(z-0.74)*(z-0.74)-82.0*x*x)
			var chassis := exp(-2.2*z*z-8.0*x*x)
			var fade := 1.0-smoothstep(0.94,1.2,z)
			pixels.set_pixel(col,row,Color(0.0,0.0,0.0,fade*minf(0.94,tyre*0.88+chassis*0.52)))
	pixels.generate_mipmaps()
	var shadow := Decal.new()
	shadow.size = Vector3(1.6,0.38,2.4)
	shadow.texture_albedo = ImageTexture.create_from_image(pixels)
	return shadow