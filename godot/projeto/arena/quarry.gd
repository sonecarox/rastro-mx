extends "res://arena/fabric.gd"
## Cortes sucessivos da mina. Um circuito fechado de bancadas estratificadas
## protege o horizonte, com frentes assimétricas e saias de cascalho no sopé.
const CENTRE := Vector3(106.5,0.,-44.5)
const SAMPLES := 768
const LEVELS := [
	Vector2(-2.64,-6.4), Vector2(.24,-3.3), Vector2(1.4,-1.74), Vector2(2.6,.0),
	Vector2(4.9,.82), Vector2(8.1,1.44), Vector2(10.34,2.08), Vector2(10.76,2.92),
	Vector2(11.22,8.5), Vector2(12.46,9.71), Vector2(15.13,10.6), Vector2(19.6,11.22),
	Vector2(22.45,11.72), Vector2(23.18,12.38), Vector2(23.76,19.1), Vector2(24.93,20.72),
	Vector2(28.04,21.8), Vector2(33.21,22.71), Vector2(36.88,23.81), Vector2(37.36,24.56),
	Vector2(38.56,31.61), Vector2(40.36,33.7), Vector2(44.1,34.4), Vector2(48.4,35.8),
	Vector2(50.72,37.01), Vector2(51.62,40.5), Vector2(51.83,48.2), Vector2(48.2,66.),
]
var rock: ShaderMaterial
var noise := FastNoiseLite.new()
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var triangles := PackedInt32Array()

func cliff_base(t: float) -> Vector3:
	var c := cos(t)
	var s := sin(t)
	var k := pow(pow(absf(c),11.)+pow(absf(s),11.),-1./11.)
	return CENTRE+Vector3(161.82*c*k,0,193.5*s*k)

func radial(t: float) -> Vector3:
	return (cliff_base(t+.001)-cliff_base(t-.001)).normalized().cross(Y)*-1.

func height_factor(t: float) -> float:
	return .836+.18*cos(t*5.0)+.136*sin(t*7.)+.086*cos(t*17.)+.034*sin(t*91.)

func pt(t: float,level: int) -> Vector3:
	var row: Vector2=LEVELS[level]
	var anchor := cliff_base(t)
	var jitter := noise.get_noise_3d(anchor.x,4.61*row.x,anchor.z)
	var grain := noise.get_noise_3d(anchor.z*3.8,row.x*2.12,anchor.x*3.8)
	var cuts := noise.get_noise_2d(anchor.x*.412,anchor.z*.412)
	var rise := row.x*height_factor(t)+jitter*.65+grain*.54+cuts*row.x*.31
	var depth := row.y+2.6*sin(t*13.)+1.54*cos(t*5.+.30)+jitter*2.52+grain*1.46+cuts*14.5
	return anchor+radial(t)*depth+Y*rise

func layout() -> void:
	root.name="Bancadas"
	noise.seed=733
	noise.frequency=.098
	noise.fractal_octaves=3
	rock=shader("quarry")
	rock.set_shader_parameter("cliff",load("res://textures/copa/quarry_wall_Diffuse.jpg"))
	rock.set_shader_parameter("normals",load("res://textures/copa/quarry_wall_nor_gl.jpg"))
	rock.set_shader_parameter("gravel",load("res://textures/copa/dry_ground_rocks_Diffuse.jpg"))
	# A saia fica abaixo da malha da pista e cobre as junções distantes das bordas.
	begin("Fundo",CENTRE)
	var base := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(468.,519.)
	base.mesh=ground
	base.material_override=rock
	base.position=Vector3(0,-1.86,0)
	base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unit.add_child(base)
	base.owner=root
	for k in 8:
		begin("Bancada",Vector3.ZERO)
		strata(k)
		for i in 2:
			var t := (k*2+i+.49)*TAU/16.
			bench_light(t,.0 if i==0 else 12.)
	begin("Brita",Vector3.ZERO)
	for i in 68:
		var t := TAU*i/68.
		var f := pt(t,2)-Y*2.4-radial(t)*rng.randf_range(.8,4.51)
		heap(f,rng.randf_range(4.,9.7),rng.randf_range(2.,6.4),rng.randf_range(3.1,7.2),12)
	for entry: Array in [
		[174.,-104.,14.,5.,10.],[182.,-97.,9.,3.,7.],
		[147.,-89.,11.,3.1,7.],[149.,-82.,5.,1.74,3.87],
		[111.,-67.,6.,3.75,13.],[110.,-83.,4.1,2.31,8.42],
		[23.,-125.,5.,2.27,8.8],[24.,-119.,5.,2.71,5.7],
		[21.,36.,6.,2.2,6.65],[24.,28.,5.7,3.6,5.84],
		[73.,-111.,2.5,1.8,4.68],
		[118.,45.,8.,3.2,9.47],[141.,51.,9.,3.3,8.08],[133.,53.,12.,6.6,12.5],
		[46.,-205.,10.,5.24,9.],[184.,-193.,11.,5.52,12.],
		[233.,-54.,9.1,4.1,10.],[231.,-41.,8.2,3.72,7.56],
		[90.,122.,7.4,4.7,9.45],[-30.,-178.,11.,5.1,13.],
	]:
		heap(Vector3(entry[0],-.28,entry[1]),float(entry[2]),float(entry[3]),float(entry[4]),22)
	commit("Taludes")
	flush()

func grid(i: int,j: int,cols: int,base: int=0,invert: bool=false) -> void:
	var a := base+i*cols+j
	var b := a+cols
	if invert:
		triangles.append_array(PackedInt32Array([a,b+1,b,a,a+1,b+1]))
	else:
		triangles.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))

func strata(k: int) -> void:
	var cols := LEVELS.size()
	var steps := SAMPLES/8
	for i in steps+1:
		var t := TAU*(steps*k+i)/SAMPLES
		for j in cols:
			var p := pt(t,j)
			var shade := 1.
			if j in [0,1,8,14,20]:
				shade=.59
			elif j in [2,9,15,21]:
				shade=.84
			vertices.append(p)
			colors.append(Color(shade,.52+.45*noise.get_noise_2d(p.x,p.z),.5,.34 if j<3 else 1.))
			if i<steps and j<cols-1:
				grid(i,j,cols,0,true)
	commit("Frente")

func heap(pos: Vector3,rx: float,rise: float,rz: float,n: int) -> void:
	var base := vertices.size()
	var off := rng.randf_range(.0,TAU)
	for i in n+1:
		var t := TAU*i/n
		var crag := .97+.086*sin(t*5.+off)+.03*cos(11.*t)
		for j in 6:
			var r := (1.-j*.198)*crag
			var x := pos.x+rx*(cos(t)*r+.115*(1.-r)*sin(off))
			var z := pos.z+rz*(sin(t)*r+.116*(1.-r)*cos(off))
			var y := pos.y-.26+rise*pow((1.-minf(1.,r)),1.13)+noise.get_noise_2d(x*4.43,z*4.43)*.42
			vertices.append(Vector3(x,y,z))
			colors.append(Color(.62+.38*sin(j*.45),rng.randf_range(.36,.68),.5,.0))
			if i<n and j<5:
				grid(i,j,6,base)
	# Cume pequeno fechado.
	for i in range(1,n-1):
		triangles.append_array(PackedInt32Array([base+5,base+5+6*i,base+5+6*(i+1)]))

func commit(title: String) -> void:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for tri in range(0,triangles.size(),3):
		var i := triangles[tri]
		var j := triangles[tri+1]
		var k := triangles[tri+2]
		var normal := (vertices[k]-vertices[i]).cross(vertices[j]-vertices[i]).normalized()
		for vtx: int in [i,j,k]:
			normals[vtx]+=normal
	for idx in vertices.size():
		normals[idx]=normals[idx].normalized()
	var channels: Array=[]
	channels.resize(Mesh.ARRAY_MAX)
	channels[Mesh.ARRAY_VERTEX]=vertices
	channels[Mesh.ARRAY_NORMAL]=normals
	channels[Mesh.ARRAY_COLOR]=colors
	channels[Mesh.ARRAY_INDEX]=triangles
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,channels)
	var part := MeshInstance3D.new()
	part.name=title
	part.mesh=shape
	part.material_override=rock
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unit.add_child(part)
	part.owner=root
	stats.quads += triangles.size()/6
	vertices.clear()
	colors.clear()
	triangles.clear()

func bench_light(t: float,y: float) -> void:
	var centre := pt(t,2 if y<1. else 8)
	var dir := radial(t)
	var pos := centre-dir*8.
	pos.y = 1.16 if y<1. else centre.y+1.77
	var hit := pt(t,6 if y<1. else 12)
	spot(pos,hit,8.8,51.,43.,Color("#ffad57") if y<1. else Color("#e3be86"))
	post(pos.x,pos.y-2.37,pos.z,2.44,.15,IRON)
	block(pos,Vector3(1.04,.65,.54),BLACK,PAINT)
	block(pos+Y*.30,Vector3(.87,.12,.59),AMBER,LED,2.5)
	if y>.5:
		for k in 7:
			var peg := pt(t-.052+k*.019,8)
			post(peg.x,peg.y-.68,peg.z,1.38,.099,HONEY)
			post(peg.x,peg.y+.63,peg.z,.21,.127,AMBER,LED,2.1)
