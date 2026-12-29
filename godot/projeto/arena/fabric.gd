extends RefCounted
## Componentes em metros. +Z é a fachada e +X a direita para quem a vê.
const BLACK := Color("#141b24")
const GREY := Color("#39424a")
const IRON := Color("#677589")
const ALU := Color("#bfc7cd")
const MILK := Color("#f2efdf")
const CEMENT := Color("#87837f")
const FLAME := Color("#fc4b19")
const RED := Color("#cb3320")
const HONEY := Color("#ec9716")
const AMBER := Color("#ffb75e")
const ICE := Color("#e4efff")
const BLUE := Color("#579bde")
const DARK := Color("#11141c")
const PAINT := 0
const STEEL := 1
const STONE := 2
const ROOM := 3
const RIBBED := 4
const LED := 5
const PULSE := 6
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const R := Basis.IDENTITY

var root := Node3D.new()
var unit: Node3D
var palette: Dictionary
var shapes: Dictionary
var rng := RandomNumberGenerator.new()
var lots := {}
var counters := {}
var stats := {"meshes":0, "instances":0, "lights":0, "people":0, "quads":0}
var thin := false

func _init() -> void:
	root.name = "Pedreira"
	rng.seed = 27042026
	var plate := shader("graphics",true)
	plate.set_shader_parameter("atlas",load("res://arena/art.res"))
	var shell := shader("materials",true)
	shell.set_shader_parameter("grain",load("res://textures/gravel_road_Diffuse.jpg"))
	var glare := shader("glare")
	var rounded := CylinderMesh.new()
	rounded.radial_segments = 16
	rounded.rings = 0
	rounded.top_radius = .5
	rounded.bottom_radius = .5
	rounded.height = 1.
	var rod := CylinderMesh.new()
	rod.radial_segments = 6
	rod.rings = 0
	rod.top_radius = .5
	rod.bottom_radius = .5
	rod.height = 1.
	rod.cap_top = false
	rod.cap_bottom = false
	var box_mesh := BoxMesh.new()
	var quad := QuadMesh.new()
	var fabric := QuadMesh.new()
	fabric.subdivide_width = 11
	fabric.subdivide_depth = 3
	shapes = {"Aço":box_mesh,"Detalhes":box_mesh,"Cilindros":rounded,"Trilhos":rod,"Conexões":rod,
		"Impressos":quad,"Luz":quad,"Bandeiras":fabric,"Oclusão":quad}
	palette = {"Aço":shell,"Detalhes":shell,"Cilindros":shell,"Trilhos":shell,"Conexões":shell,
		"Impressos":plate,"Luz":glare,"Bandeiras":plate,"Oclusão":shader("shadow")}

static func shader(name: String,animate: bool=false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://arena/"+name+".gdshader")
	mat.resource_name = "Arena · "+name
	if animate:
		mat.set_meta("animated",true)
	return mat

func begin(label: String, location: Vector3, yaw: float=0.0) -> void:
	flush()
	unit = Node3D.new()
	counters[label] = int(counters.get(label,0))+1
	unit.name = "%s_%02d" % [label,counters[label]]
	unit.transform = Transform3D(Basis(Y,yaw),location)
	root.add_child(unit)
	unit.owner = root

func flush() -> void:
	if unit == null:
		return
	for key: String in lots:
		var data: Array = lots[key]
		if data.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = shapes[key]
		mm.instance_count = data.size()/3
		var bounds: AABB
		for i in mm.instance_count:
			var transform: Transform3D = data[i*3]
			mm.set_instance_transform(i,transform)
			mm.set_instance_color(i,data[i*3+1])
			mm.set_instance_custom_data(i,data[i*3+2])
			var aabb := transform * mm.mesh.get_aabb()
			bounds = aabb if i==0 else bounds.merge(aabb)
		mm.custom_aabb = bounds.grow(45 if key=="Luz" else 1.2)
		var item := MultiMeshInstance3D.new()
		item.name = key
		item.multimesh = mm
		item.material_override = palette[key]
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key=="Aço" or key=="Cilindros":
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if key in ["Detalhes","Conexões","Oclusão"]:
			item.visibility_range_end = 118
			item.visibility_range_end_margin = 6
			item.set_meta("detail",118.0)
		if key in ["Trilhos","Bandeiras"]:
			item.visibility_range_end = 264
			item.visibility_range_end_margin = 10
			item.set_meta("detail",264.0)
		if key.begins_with("Torcida"):
			item.visibility_range_end = 247
			item.visibility_range_end_margin = 12
			item.set_meta("detail",247.0)
		unit.add_child(item)
		item.owner = root
		stats.meshes += 1
		stats.instances += mm.instance_count
	lots.clear()
	thin = false

func emit(key: String, at: Vector3, size: Vector3, color: Color, params: Color, frame: Basis=R) -> void:
	if not lots.has(key):
		lots[key] = []
	var part: Array = lots[key]
	part.append(Transform3D(frame.scaled_local(size),at))
	part.append(color.srgb_to_linear())
	part.append(params)

func box(x: float,y: float,z: float,w: float,h: float,d: float,col: Color,style: float=0.,watts: float=0.,rotation: Basis=R) -> void:
	emit("Detalhes" if thin else "Aço",Vector3(x,y,z),Vector3(w,h,d),col,Color(style,watts,rng.randf(),1),rotation)

func block(pos: Vector3,size: Vector3,col: Color,style: float=0.,watts: float=0.,rotation: Basis=R) -> void:
	emit("Detalhes" if thin else "Aço",pos,size,col,Color(style,watts,rng.randf(),1),rotation)

static func upright(delta: Vector3) -> Basis:
	var up := delta.normalized()
	var ref := Z if absf(up.z) < .98 else X
	var side := up.cross(ref).normalized()
	return Basis(side, up, side.cross(up))

func rod(a: Vector3,b: Vector3,radius: float,col: Color=ALU,style: float=STEEL,watts: float=0.,cap: bool=false) -> void:
	var dir := b-a
	if dir.length_squared()<.000001:
		return
	var key := "Cilindros" if cap else ("Conexões" if thin else "Trilhos")
	emit(key,(a+b)*.5,Vector3(2.*radius,dir.length(),2.*radius),col,Color(style,watts,rng.randf(),1),upright(dir))

func beam(a: Vector3,b: Vector3,width: float,col: Color,style: float=STEEL,watts: float=0.,depth: float=-1.) -> void:
	var delta := b-a
	if delta.length_squared()<.000001:
		return
	block((a+b)*.5,Vector3(width,delta.length(),width if depth<0 else depth),col,style,watts,upright(delta))

func post(x: float,y: float,z: float,h: float,r: float,ink: Color=ALU,style: float=STEEL,lum: float=.0) -> void:
	rod(Vector3(x,y,z),Vector3(x,y+h,z),r,ink,style,lum,true)

func signboard(pos: Vector3,width: float,height: float,number: int,glow: float=.22,turn: Basis=R,cycling: bool=false) -> void:
	emit("Impressos",pos,Vector3(width,height,1),Color.WHITE,Color(number,glow,0.,1. if cycling else 0.),turn)

func pennant(pos: Vector3,width: float,height: float,number: int,turn: float) -> void:
	var yaw := Basis(Y,turn)
	emit("Bandeiras",pos+yaw*Vector3(width*.5,0.,0.),Vector3(width,height,1),Color.WHITE,Color(number,.21,.44,0.),yaw)

func glare(pos: Vector3,normal: Vector3,diameter: float,intensity: float=1.,color: Color=ICE,length: float=0.) -> void:
	var frame := Basis.looking_at(-normal.normalized(),Y if absf(normal.normalized().y)<.96 else X)
	emit("Luz",pos,Vector3.ONE,color,Color(diameter,length,1. if length>0. else 0.,intensity),frame)

func contact(x: float,z: float,w: float,d: float) -> void:
	emit("Oclusão",Vector3(x,.016,z),Vector3(w,d,1),BLACK,Color.BLACK,Basis(X,-PI*.5))

func spot(pos: Vector3,target: Vector3,strength: float,angle: float,reach: float,color: Color=ICE) -> void:
	var lamp := SpotLight3D.new()
	lamp.name = "Foco_%03d" % stats.lights
	lamp.light_color = color
	lamp.light_energy = strength
	lamp.light_specular = .7
	lamp.light_volumetric_fog_energy = .2
	lamp.shadow_enabled = false
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_angle_attenuation = 1.8
	lamp.spot_attenuation = .36
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 154
	lamp.distance_fade_length = 32
	lamp.position = pos
	lamp.basis = Basis.looking_at(target-pos, X if absf((target-pos).normalized().y)>.993 else Y)
	unit.add_child(lamp)
	lamp.owner = root
	stats.lights += 1

func truss(a: Vector3,b: Vector3,width: float,col: Color=ALU,step: float=1.5,dia: float=.055) -> void:
	var axis := upright(b-a)
	var x := axis.x*width*.5
	var z := axis.z*width*.5
	var ends := [x+z,x-z,-x-z,-x+z]
	var stems := ceili(a.distance_to(b)/step)
	for k in 4:
		var u: Vector3 = ends[k]
		var v: Vector3 = ends[(k+1)%4]
		rod(a+u,b+u,dia,col,STEEL)
		for j in stems:
			var p := a.lerp(b,float(j)/stems)
			var q := a.lerp(b,float(j+1)/stems)
			rod(p+(u if j%2==0 else v),q+(v if j%2==0 else u),dia*.57,col,STEEL)
			if j%3==0:
				rod(p+u,p+v,dia*.62,col,STEEL)
		rod(b+u,b+v,dia*.65,col,STEEL)

func fence(a: Vector3,b: Vector3,height: float=1.08,col: Color=ALU) -> void:
	var n := ceili(a.distance_to(b)/2.2)
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		rod(p,p+Y*height,.033,col)
	for h: float in [height*.48,height]:
		rod(a+Y*h,b+Y*h,.034,col)
