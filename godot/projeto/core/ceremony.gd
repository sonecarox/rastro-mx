extends Node3D
## Pódio montado na reta da Pedreira. A premiação usa os pontos efetivos,
## independentemente de quem ganhou a última corrida.
const Podium := preload("res://rivals/podium.gd")
const COLORS := [Color("ffad20"),Color("ff712b"),Color("ffe8ba"),Color("f9fcff"),Color("e14817")]
var podium: Podium
var _paper: MultiMesh
var _ribbons: Array[Vector4] = []
var _clock := 0.

func setup(table: Array) -> void:
	position = Vector3(.0,.003,-23.)
	rotation.y = -.48
	podium = Podium.new()
	podium.name = "Premiacao"
	add_child(podium)
	podium.setup(table)
	_light(Vector3(-2.5,4.7,3.6),Color("fff0d5"),2.64,true)
	_light(Vector3(3.3,3.7,-2.5),Color("aecaff"),3.17,false)
	_celebration()

func _light(where: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var lamp := SpotLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.spot_range = 10.
	lamp.spot_angle = 41.
	lamp.spot_attenuation = 1.2
	lamp.shadow_enabled = shadow
	lamp.light_volumetric_fog_energy = .23
	lamp.position = where
	add_child(lamp)
	lamp.look_at(to_global(Vector3(0,1.3,0)))

func _celebration() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 450
	var sheet := QuadMesh.new()
	sheet.size = Vector2(.036,.083)
	var paper := StandardMaterial3D.new()
	paper.vertex_color_use_as_albedo = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	paper.metallic = .34
	paper.roughness = .33
	sheet.material=paper
	_paper=MultiMesh.new()
	_paper.mesh=sheet
	_paper.transform_format=MultiMesh.TRANSFORM_3D
	_paper.use_colors=true
	_paper.instance_count=240
	_paper.custom_aabb=AABB(Vector3(-7.,-.4,-5.),Vector3(14.,6.4,8.))
	for i in _paper.instance_count:
		_ribbons.append(Vector4(rng.randf_range(-5.6,5.6),rng.randf_range(-4.8,1.85),rng.randf_range(.76,1.45),rng.randf_range(0.,5.2)))
		_paper.set_instance_color(i,COLORS[rng.randi_range(0,COLORS.size()-1)])
	var burst := MultiMeshInstance3D.new()
	burst.name = "Serpentinas"
	burst.multimesh=_paper
	burst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(burst)

func compose(camera: Camera3D,dt: float) -> void:
	_clock += dt
	podium.update_view(_clock,dt)
	for i in _ribbons.size():
		var ribbon := _ribbons[i]
		var t := _clock*ribbon.z
		var altitude := 5.17-fposmod(ribbon.w+t,5.2)
		var center := Vector3(ribbon.x+.22*sin(t*4.+ribbon.z*21.)+.11*cos(t*7.),altitude,ribbon.y+.155*sin(t*3.1+ribbon.x))
		var angle := Vector3(t*7.+ribbon.w*4.,ribbon.x+t*5.,t*2.+ribbon.y)
		_paper.set_instance_transform(i,Transform3D(Basis.from_euler(angle),center))
	var travel := exp(-_clock*1.15)
	var eye := Vector3(.18+.29*sin(_clock*.37),1.64+.26*travel,7.46+.63*travel)
	var height := 2.*camera.near*tan(deg_to_rad(35.2)*.5)
	camera.set_frustum(height,Vector2(-height*16./9.*.157,0.),camera.near,camera.far)
	camera.look_at_from_position(to_global(eye),to_global(Vector3(0,1.5,0.)),Vector3.UP)
	if camera.attributes is CameraAttributesPractical:
		var lens := camera.attributes as CameraAttributesPractical
		lens.dof_blur_far_distance = 8.23+travel*.55
		lens.dof_blur_far_enabled = true
		lens.dof_blur_amount = .073