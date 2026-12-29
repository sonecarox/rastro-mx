extends "res://arena/fabric.gd"
## Equipamentos de mineração em escala real, estacionados fora do percurso.
const LEAD := Color("#465161")
const OXIDE := Color("#aa5128")
const WORN := Color("#cf7f1f")
const YELLOW := Color("#ffb426")
const RUBBER := Color("#272a2a")
const GLASS := Color("#397289")
const MINE := Color("#e5962a")
const TITANIUM := Color("#adb6bc")
const SALT := Color("#d7d2bf")

func layout() -> void:
	root.name="Mineracao"
	var taper := CylinderMesh.new()
	taper.radial_segments=24
	taper.top_radius=.50
	taper.bottom_radius=.128
	taper.height=1.
	taper.rings=0
	shapes["Funil"]=taper
	palette["Funil"]=palette["Aço"]
	crusher(Vector3(132.,0.,-104.),PI*.6)
	crusher(Vector3(224.,0.,-181.),-.72)
	crane(Vector3(-20,0,-201.),.27,34.,48.)
	crane(Vector3(181,0,119.),PI+.075,29.,47.)
	ridgeline_sign(Vector3(189,25,-210),-.39)
	ridgeline_sign(Vector3(-39,22,41),PI*.61,true)
	haul(Vector3(111,0,-9.),-.12)
	haul(Vector3(26,0,-135.),-.48)
	haul(Vector3(194,0,-91.),PI+.34)
	haul(Vector3(169,0,50.),-PI*.44)
	excavator(Vector3(165.,0.,-117.),-1.17)
	excavator(Vector3(111.,0.,-48.),1.57)
	excavator(Vector3(148.,0.,51.),PI-.47)
	yard(Vector3(68,0,-40),PI*.5)
	yard(Vector3(153,0,72),.03)
	yard(Vector3(195,0,-21),PI*.21)
	yard(Vector3(65,0,-160),PI*.43)
	yard(Vector3(24,0,7),PI*1.03)
	yard(Vector3(217,0,-36.),-PI*.5)
	flush()

func ridgeline_sign(pos: Vector3,yaw: float,sponsor: bool=false) -> void:
	begin("Letreiro",pos,yaw)
	var type := TextMesh.new()
	type.text="RASTRO MX" if sponsor else "PEDREIRA"
	type.font=load("res://ui/display.ttf")
	type.font_size=190
	type.pixel_size=.056
	type.depth=.54
	type.curve_step=1.4
	type.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	type.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var wall := MeshInstance3D.new()
	wall.mesh=type
	wall.name="Letreiro"
	var paint := StandardMaterial3D.new()
	paint.albedo_color=Color("#ffe2ab") if sponsor else MILK
	paint.emission_enabled=true
	paint.emission=Color("#ff8833") if sponsor else Color("#ffeaca")
	paint.emission_energy_multiplier=1.04
	wall.material_override=paint
	wall.position=Z*.73
	unit.add_child(wall)
	wall.owner=root
	var size := type.get_aabb().size.x
	var left := size*-.51
	for j in [-1,1]:
		truss(Vector3(left,3.*j,0),Vector3(-left,3.*j,0),.65,LEAD,2.64,.103)
	var legs := ceili(size/6.1)
	for i in legs+1:
		var x := lerpf(left,-left,float(i)/legs)
		beam(Vector3(x,-pos.y-1.,-.06),Vector3(x,3.08,-.06),.46,LEAD)
		beam(Vector3(x,-pos.y-.8,-7.4),Vector3(x,2.78,-.14),.187,LEAD)
		if i!=legs:
			beam(Vector3(x,-3.,.09),Vector3(x+size/legs,3.,.08),.112,LEAD)
			var next := lerpf(left,-left,float(i+1)/legs)
			for tier in 3:
				var h := -pos.y + float(tier)*(pos.y-3.)/3.
				var peak := h+(pos.y-3.)/3.
				beam(Vector3(x,peak,-.25),Vector3(next,peak,-.25),.173,LEAD)
				beam(Vector3(x,h,-.25),Vector3(next,peak,-.25),.134,LEAD)
				beam(Vector3(x,peak,-.18),Vector3(next,h,-.18),.134,LEAD)
		rod(Vector3(x,-4.7,-.12),Vector3(x,-4.7,2.41),.052,LEAD)
		box(x,-4.58,2.38,.56,.33,.48,AMBER,LED,2.34)
		if i==0 or i==legs:
			post(x,3.09,0,1.6,.076,ALU)
			post(x,4.69,0,.23,.121,RED,PULSE,4.8)

func crusher(pos: Vector3,yaw: float) -> void:
	begin("Britagem",pos,yaw)
	contact(0,-1.,27.,21.)
	# Bateria dupla de silos com bocal de descarga, guarda-corpo e reforços.
	for i in 2:
		var x := -6.8+7.03*i
		var high := 21.+2*i
		for side: int in [-1,1]:
			for front: int in [-1,1]:
				var base := Vector3(x+side*2.39,0,front*2.3)
				block(base+Y*.27,Vector3(.94,.95,.94),CEMENT,STONE)
				beam(base,base+Y*11.12,.23,LEAD)
				beam(base+Y*.68,base+Y*5.33-X*4.78*side,.109,LEAD)
				beam(base+Y*5.33,base+Y*9.52-Z*4.6*front,.137,LEAD)
		post(x,4.31,0,1.41,.858,OXIDE)
		emit("Funil",Vector3(x,7.25,0),Vector3(6.08,4.97,6.08),IRON,Color(STEEL,0.,.7,1.))
		post(x,9.72,0,high-9.72,3.039,SALT)
		post(x,high-3.89,0,2.24,3.064,OXIDE,PAINT)
		emit("Funil",Vector3(x,high+.578,0),Vector3(6.41,1.25,6.41),LEAD,Color(STEEL,0.,.5,1.),Basis(X,PI))
		post(x,high+.89,0,1.8,.49,IRON)
		post(x,high+2.67,0,.26,.72,OXIDE)
		for j in range(0,9):
			post(x,9.74+j*(high-9.76)/8.,0,.093,3.1,IRON)
		for side: int in [-1,1]:
			for step in 5:
				var at := TAU*(step+5*(1+side))/15.
				post(x+cos(at)*3.064,9.4,sin(at)*3.064,high-9.4,.067,LEAD)
		post(x+2.99,.12,1.49,high+1.,.17,MINE)
		for side: int in [-1,1]:
			rod(Vector3(x+side*.365,.4,3.33),Vector3(x+side*.365,high+1.,3.33),.054,HONEY)
		for rung in int(high/.43):
			rod(Vector3(x-.395,.47+.43*rung,3.33),Vector3(x+.395,.47+.43*rung,3.33),.033,HONEY)
		box(x,high+.36,3.15,6.78,.13,1.61,LEAD)
		fence(Vector3(x-3.39,high+.43,3.92),Vector3(x+3.39,high+.43,3.92),1.095,HONEY)
		box(x,high-.23,3.79,.73,.24,.53,AMBER,LED,2.91)
		glare(Vector3(x,high-.28,3.89),Z,3.42,.68,AMBER)
		spot(Vector3(x,high-.48,4.84),Vector3(x,9.,.42),4.67,35.,19.,AMBER)
		post(x,high+2.87,0,.21,.11,RED,PULSE,5.)
	# Peneira, quadro de comando e casa de máquinas.
	for x: float in [4.68,11.12]:
		for z: float in [-2.7,2.7]:
			box(x,.39,z,.83,1.,.86,CEMENT,STONE)
			box(x,10.1,z,.312,20.2,.352,LEAD)
			for j in 4:
				beam(Vector3(x,j*4.8+.43,z),Vector3(x,(j+1)*4.8+.36,-z),.142,LEAD)
	for j in 4:
		var h := 5.28+j*4.92
		box(7.89,h,.0,8.96,.27,7.89,LEAD)
		fence(Vector3(3.5,h+.16,3.86),Vector3(12.33,h+.16,3.86),1.11,HONEY)
		fence(Vector3(12.33,h+.16,3.86),Vector3(12.33,h+.16,-3.86),1.11,HONEY)
		for i in 2:
			box(5.59+4.6*i,h-.28,3.6,1.48,.155,.21,AMBER,LED,2.41)
	box(8.,17.27,.0,6.92,6.52,6.17,GREY,RIBBED)
	for i in 5:
		box(5.37+1.31*i,18.71,3.114,1.198,1.27,.287,AMBER,ROOM,.98)
	box(8.,20.72,.0,8.03,.29,7.13,OXIDE,PAINT)
	box(7.84,16.44,3.721,8.31,1.63,.21,BLACK)
	signboard(Vector3(7.84,16.44,3.844),8.13,1.49,13,.61)
	post(10.,20.77,-2.2,8.68,.52,IRON)
	post(10.,25.78,-2.2,2.21,.526,RED,PAINT)
	post(10.,29.31,-2.2,.23,.744,RED,PAINT)
	post(10.,29.56,-2.2,.29,.128,RED,PULSE,5.3)
	box(7.9,3.04,-.42,6.03,4.42,5.16,OXIDE,RIBBED)
	for k in 4:
		box(7.9,2.22+k*.49,2.212,4.32,.247,.156,BLACK)
	conveyor(Vector3(7.6,14.53,-3.19),Vector3(6.96,2.66,-24.),true)
	conveyor(Vector3(-9.41,7.5,-.31),Vector3(-17.31,3.26,-1.86),false)

func conveyor(a: Vector3,b: Vector3,lit: bool) -> void:
	var left := (b-a).cross(Y).normalized()
	truss(a,b,1.85,IRON,2.47,.083)
	beam(a+Y*.42,b+Y*.42,1.69,RUBBER,PAINT,0.,.19)
	for side: int in [-1,1]:
		var u := a+left*1.17*side
		var v := b+left*1.17*side
		fence(u+Y*.59,v+Y*.59,1.01,HONEY)
		beam(u+Y*.44,v+Y*.44,.14,YELLOW,STEEL)
		for i in 4:
			var p := u.lerp(v,(i+.77)/4.11)
			beam(p,Vector3(p.x,.0,p.z),.187,LEAD)
			if lit:
				block(p-Y*.21,Vector3(.55,.14,.55),AMBER,LED,2.28)

func crane(pos: Vector3,yaw: float,height: float,reach: float) -> void:
	begin("Grua",pos,yaw)
	var base := Vector3.ZERO
	var pivot := base+height*Y
	box(0,.76,0,6.72,2.43,6.72,CEMENT,STONE)
	truss(base+Y*1.56,pivot,2.71,HONEY,2.42,.148)
	for j in 4:
		box(0,height*.2*(j+1),0,3.13,.32,3.13,OXIDE)
	post(0,height-1.16,0,1.09,2.2,LEAD)
	box(0,height,.0,5.67,.51,4.83,MINE)
	truss(pivot-X*13.4,pivot+X*reach,1.93,HONEY,2.69,.128)
	var apex := pivot+Y*8.64
	for sign_dir: int in [-1,1]:
		var zz := Z*.94*sign_dir
		beam(apex+zz,pivot+zz+X*2.08,.196,HONEY)
		beam(apex+zz,pivot+zz-X*2.08,.196,HONEY)
		for j: float in [-12.36,reach*.51,reach*.93]:
			rod(apex+zz,pivot+X*j+zz+Y*.99,.077,ALU)
		rod(pivot-X*12.42+zz-Y*1.07,pivot+X*reach+zz-Y*1.07,.07,OXIDE)
		for lamp in 7:
			var p := pivot+X*(reach*lamp/6.)+zz-Y*1.09
			block(p,Vector3(.85,.25,.315),AMBER,LED,2.76)
			glare(p,sign_dir*Z,2.96,.68,AMBER)
	beam(apex+Z,apex-Z,.25,RED)
	post(0,height+8.71,0,.44,.22,RED,PULSE,8.)
	for k in 4:
		box(-12.91+k*.908,height-.48,0,.88,3.32,2.57,CEMENT,STONE)
	box(-7.43,height,.0,4.41,1.62,3.18,OXIDE,RIBBED)
	box(.91,height-1.12,2.33,2.87,2.31,1.98,MINE)
	box(.99,height-.682,2.33,2.92,1.17,2.09,Color("#aec5c8"),ROOM,.53)
	box(.98,height+.126,2.31,3.37,.23,2.31,HONEY)
	box(1.56,height-2.29,2.72,1.16,.27,.69,AMBER,LED,4.8)
	var hoist := reach*.72
	box(hoist,height-1.045,0,2.27,.71,2.04,IRON,STEEL)
	for side in [-1,1]:
		rod(pivot+X*(hoist+.73*side),Vector3(hoist+.18*side,height-10.,.0),.049,BLACK)
	box(hoist,height-9.75,.0,.984,1.29,.71,HONEY)
	rod(Vector3(hoist,height-10.3,0),Vector3(hoist,height-11.67,0),.102,IRON)
	rod(Vector3(hoist,height-11.65,0),Vector3(hoist-.42,height-11.19,0),.109,IRON)
	post(reach-.26,height+.89,0,.48,.18,RED,PULSE,5.4)

func tyre(at: Vector3,side: int) -> void:
	var outward:=Z*side
	rod(at-outward*.493,at+outward*.489,1.319,RUBBER,PAINT,.0,true)
	rod(at+outward*.461,at+outward*.523,.843,BLACK,PAINT,.0,true)
	rod(at+outward*.51,at+outward*.553,.673,WORN,STEEL,.0,true)
	rod(at+outward*.55,at+outward*.701,.407,LEAD,STEEL,.0,true)
	thin=true
	for k in 19:
		var angle:=TAU*k/19.
		var radial:=Vector3(cos(angle),sin(angle),.0)
		block(at+radial*1.284,Vector3(.19,.327,1.017),Color("#302d2c"),PAINT,0.,Basis(Z,angle)*Basis(X,.16*side))
		if k%2==0:
			var place:=at+radial*.52
			rod(place+outward*.547,place+outward*.587,.076,IRON,STEEL,.0,true)
	thin=false

func haul(pos: Vector3,yaw: float) -> void:
	begin("ForaEstrada",pos,yaw)
	contact(0.,0.,17.,8.)
	box(0,1.26,0,10.23,1.12,2.82,LEAD,STEEL)
	for side: int in [-1,1]:
		tyre(Vector3(3.22,1.36,side*1.863),side)
		tyre(Vector3(-3.36,1.36,side*1.863),side)
		# Caçamba com quebra traseira e viga de topo.
		var z:=2.283*side
		box(-1.877,3.926,z,7.17,2.16,.31,YELLOW,PAINT)
		box(-5.48,4.188,z,.86,1.72,.32,YELLOW,PAINT,0.,Basis(Z,-.34))
		box(-2.062,5.07,z,7.81,.24,.4,WORN)
		box(-1.89,2.847,z,7.3,.241,.39,OXIDE)
		for i in 5:
			box(-4.7+i*1.39,3.94,z+.171*side,.23,2.17,.14,WORN,PAINT,.0,Basis(Z,.16))
		signboard(Vector3(-1.84,3.91,z+side*.253),5.99,.88,13,.32,Basis(Y,PI) if side<0 else R)
		box(3.56,3.13,z,4.08,.23,.47,YELLOW)
		box(4.84,2.46,z,.59,1.37,.47,WORN)
		fence(Vector3(2.14,3.24,z),Vector3(5.34,3.24,z),.928,YELLOW)
		box(5.452,2.75,1.92*side,.117,.468,.447,AMBER,LED,2.8)
		glare(Vector3(5.56,2.75,1.92*side),X,1.74,.65,AMBER)
		box(-5.34,2.19,1.9*side,.24,.283,.445,RED,LED,1.7)
	box(-1.863,2.816,0,7.283,.38,4.56,MINE)
	box(-5.468,3.928,0,.375,2.52,4.533,YELLOW,PAINT,.0,Basis(Z,.268))
	var slope := Basis(Z,.268)
	var tail := Vector3(-5.465,3.928,0)
	for j in 5:
		block(tail+slope*Vector3(-.249,.0,-1.992+.996*j),Vector3(.134,2.456,.14),WORN,STEEL,.0,slope)
	for y in [-1.,1.]:
		block(tail+slope*Vector3(-.223,1.106*y,.0),Vector3(.184,.192,4.62),OXIDE,PAINT,.0,slope)
	var badge:=tail+slope*Vector3(-.345,-.03,0)
	block(badge,Vector3(.069,.823,3.813),BLACK,PAINT,0.,slope)
	signboard(badge-slope*X*.048,3.71,.706,4,.32,slope*Basis(Y,-PI*.5))
	box(-5.31,1.92,0,.231,.491,4.447,RUBBER)
	for k in 11:
		box(-5.44,1.912,-1.62+.324*k,.055,.361,.171,AMBER,LED,.37,Basis(X,-.42))
	for side in [-1,1]:
		box(-4.9,.813,1.808*side,.161,1.22,1.18,RUBBER)
		box(-5.367,2.276,1.9*side,.311,.51,.841,RUBBER)
		box(-5.536,2.274,1.782*side,.073,.242,.298,RED,LED,2.21)
		box(-5.536,2.274,2.049*side,.073,.242,.183,HONEY,LED,1.22)
		rod(Vector3(-4.99,1.56,.42*side),Vector3(-5.08,.969,.42*side),.115,IRON,STEEL,.0,true)
	box(1.512,3.94,0,.342,2.37,4.58,HONEY)
	box(4.08,2.13,0,2.58,2.2,4.2,MINE)
	box(4.02,3.18,0,3.04,.275,4.71,WORN)
	box(5.385,2.037,.0,.152,1.53,2.815,BLACK)
	for k in 6:
		box(5.49,1.42+.242*k,.0,.103,.08,2.83,IRON)
	box(3.36,4.22,.867,2.12,2.147,1.98,YELLOW)
	box(3.51,4.608,.87,2.06,1.036,2.05,GLASS,ROOM,.256)
	box(3.43,5.34,.86,2.46,.217,2.23,MINE)
	box(2.31,5.583,0,3.99,.281,4.99,YELLOW)
	box(1.73,5.258,0,.269,1.13,4.83,HONEY)
	post(3.58,3.186,-1.2,2.46,.203,RUBBER)
	post(3.58,5.59,-1.2,.226,.247,IRON)
	post(4.44,5.47,1.47,.288,.148,AMBER,PULSE,3.3)
	for i in [-1,1]:
		box(5.719,2.273,.629*i,.077,2.86,.071,YELLOW)
		box(4.352,4.632,.856+.949*i,.082,1.18,.114,BLACK)
	for i in 7:
		box(5.71,1.124+.425*i,.0,.158,.072,1.273,IRON)
	spot(Vector3(3.45,5.75,-.96),Vector3(8.,0.,0.),2.7,37.,14.,AMBER)

func excavator(pos: Vector3,yaw: float) -> void:
	begin("Escavadeira",pos,yaw)
	contact(0.,0.,11.,7.64)
	box(0.,.89,0.,4.36,.736,2.78,BLACK)
	for side: int in [-1,1]:
		var z:=1.55*side
		box(0.,.71,z,4.36,1.34,.811,LEAD,STEEL)
		for i in 6:
			var a:=Vector3(-2.24+.894*i,.72,z)
			var b:=Z*.443*side
			rod(a-b,a+b,.631 if i in [0,5] else .436,BLACK,PAINT,0.,true)
			rod(a+b,a+b*1.06,.28,IRON,STEEL,0.,true)
		thin=true
		for i in 15:
			for y: float in [.087,1.312]:
				block(Vector3(-2.237+.32*i,y,z),Vector3(.297,.171,1.01),RUBBER)
		for k in 7:
			var rot:=PI*k/6.
			for dir: int in [-1,1]:
				block(Vector3(dir*(2.22+.65*sin(rot)),.71-.65*cos(rot),z),Vector3(.292,.152,.978),RUBBER,PAINT,0.,Basis(Z,rot*dir))
		thin=false
	post(0.,1.16,0.,.62,1.65,LEAD)
	box(-.29,1.99,0.,4.93,.57,3.49,MINE)
	box(-1.82,2.68,0.,2.49,1.256,3.482,YELLOW)
	box(.37,2.798,-1.12,1.808,1.08,.932,LEAD)
	for side in [-1,1]:
		var z: float=side*1.748
		box(-1.83,3.214,z,2.32,.13,.134,WORN)
		box(-1.82,2.296,z,2.36,.134,.14,WORN)
		fence(Vector3(-2.91,3.32,z),Vector3(-.762,3.32,z),.776,HONEY)
		for k in 4:
			box(-2.393+.4*k,2.632,z,.067,.62,.05,BLACK)
	box(-.04,2.626,-1.757,2.94,.58,.071,BLACK)
	signboard(Vector3(-.04,2.626,-1.804),2.839,.464,4,.4,Basis(Y,PI))
	for i in 5:
		box(-3.088,2.383+.15*i,0.,.119,.069,2.753,BLACK)
	box(.43,3.38,.975,2.02,2.223,1.57,YELLOW)
	box(.58,3.522,.995,1.79,1.53,1.598,GLASS,ROOM,.314)
	box(.49,4.45,1.,2.184,.18,1.873,MINE)
	for x: float in [-.24,1.356]:
		box(x,3.55,1.81,.082,1.655,.084,BLACK)
	lookouts(Vector3(-1.92,3.38,-1.14))
	signboard(Vector3(-1.782,2.806,1.755),1.93,.407,4,.48)
	var low:=Vector3(1.19,2.49,-.415)
	var high:=Vector3(4.15,7.44,-.415)
	var end:=Vector3(7.483,6.35,-.415)
	var bucket:=Vector3(8.48,1.39,-.415)
	beam(low,high,.957,YELLOW,PAINT,.0,.71)
	beam(high,end,.865,HONEY,PAINT,.0,.67)
	beam(end,bucket,.653,MINE,PAINT,.0,.62)
	beam(low+Y*.26-Z*.36,high-Z*.36,.132,OXIDE,STEEL)
	beam(low-X*.25+Z*.246,high-X*.44+Z*.27,.076,BLACK)
	for j in 2:
		var k := Y*(.469+.103*j)-Z*.24
		rod(high+k,end+k+Y*.04,.046,RUBBER)
		rod(end+k+Y*.04,bucket+X*.382-Z*.24,.047,RUBBER)
	for joint: Vector3 in [low,high,end,bucket]:
		rod(joint-Z*.43,joint+Z*.43,.346,LEAD,STEEL,0.,true)
	for side: int in [-1,1]:
		var offset:=Z*.384*side
		var begin_pos:=low+offset+.716*X-Y*.18
		var upper:=high+offset+.25*X-Y*.9
		rod(begin_pos,upper,.118,ALU,STEEL,0.,true)
		rod(begin_pos,begin_pos.lerp(upper,.62),.219,WORN,PAINT,0.,true)
		rod(high+offset+Y*.46,end+offset+Y*.809,.072,BLACK)
		rod(end+offset+Y*.809,bucket+offset-X*.21,.111,ALU)
		rod(end+offset+Y*.809,end.lerp(bucket,.48)+offset+X*.17,.197,WORN)
	block(bucket+X*.23-Y*.25,Vector3(.57,1.54,1.69),LEAD,STEEL,0.,Basis(Z,-.12))
	block(bucket-Y*.93-X*.45,Vector3(1.75,.24,1.718),IRON,STEEL,.0,Basis(Z,.143))
	for side in [-1,1]:
		block(bucket-Y*.486-X*.29+Z*.827*side,Vector3(1.35,.874,.116),LEAD,STEEL,0.,Basis(Z,.507))
		block(bucket-Y*.639-X*.421+Z*.89*side,Vector3(1.393,.137,.103),WORN,STEEL,0.,Basis(Z,.403))
	for j in 6:
		block(bucket-Y*1.073-X*1.365+Z*(-.67+j*.267),Vector3(.44,.173,.17),WORN)
	spot(Vector3(1.7,4.31,1.03),bucket,4.16,42.,17.,AMBER)

func lookouts(at: Vector3) -> void:
	rod(at,at+Y*.693,.069,IRON)
	rod(at+Y*.693,at+Y*.916,.124,AMBER,PULSE,4.2,true)

func yard(pos: Vector3,yaw: float) -> void:
	begin("Carga",pos,yaw)
	contact(0.,0.,16.,9.1)
	container(Vector3(-3.18,.0,1.28),OXIDE,5)
	container(Vector3(3.18,.0,1.28),IRON,4)
	container(Vector3(-3.13,2.57,1.28),LEAD,11)
	container(Vector3(2.75,.0,-1.61),MINE,13)
	rod(Vector3(-5.904,.0,-.52),Vector3(-5.904,7.42,-.52),.112,IRON)
	box(-5.904,7.34,.45,.69,.223,2.27,IRON)
	box(-5.904,7.19,1.29,.624,.154,.634,AMBER,LED,2.72)
	glare(Vector3(-5.904,7.15,1.43),Vector3(0,-.43,.98),2.31,.66,AMBER)

func container(at: Vector3,hue: Color,tile: int) -> void:
	block(at+Y*1.291,Vector3(6.,2.51,2.43),hue,RIBBED)
	for side: int in [-1,1]:
		var p:=at+side*Z*1.249
		signboard(p+Y*1.349,5.24,.87,tile,.22,Basis(Y,PI) if side<0 else R)
		for i: int in [0,1]:
			block(p+Y*(i*2.46+.063),Vector3(6.13,.14,.147),LEAD)
		for sign_x: int in [-1,1]:
			block(p+2.992*sign_x*X+Y*1.29,Vector3(.142,2.57,.166),LEAD)
		for j in 3:
			var c:=at+3.063*side*X+Z*(-.79+j*.79)
			rod(c+Y*.16,c+Y*2.45,.041,ALU)
