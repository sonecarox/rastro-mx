extends "res://arena/fabric.gd"
## A planta acompanha as duas retas da arena, as áreas técnicas e a curva do setor C.
const Spectators := preload("res://arena/spectators.gd")
const JERSEYS := [
	Color("#db201b"),Color("#fac10a"),Color("#f25e10"),Color("#1f355b"),
	Color("#176ab7"),Color("#4f819c"),Color("#312d3a"),Color("#bdc6c7"),
	Color("#cec099"),Color("#fbf3de"),Color("#29676f"),Color("#813054"),
	Color("#dd4521"),Color("#db7615"),Color("#f1f2ef"),Color("#263449")
]
const WIDTH := 9.45
const PITCH := .43

func layout() -> void:
	var shirt := shader("spectator",true)
	for i in 4:
		var key := "Torcida%d" % i
		shapes[key] = Spectators.new().mesh(i)
		palette[key] = shirt
	# Fachada oeste contínua junto à largada. Mirante e passagens entre setores.
	bleachers("RetaSul",Vector3(-13.15,0,21),PI*.5,7,10,16,true)
	bleachers("RetaNorte",Vector3(-13.15,0,-75),PI*.5,9,12,17,true)
	bleachers("CurvaNorte",Vector3(-14.0,0,-145),PI*.5,4,8,18,false)
	bleachers("Ferradura",Vector3(227,0,-98),-PI*.5,7,9,18,true)
	bleachers("Ritmo",Vector3(136,0,106.5),PI,9,8,19,false)
	bleachers("SaltoFinal",Vector3(42,0,106.5),PI,5,10,16,true)
	bleachers("Duplos",Vector3(104,0,-181),.32,5,7,19,false)
	booth(Vector3(-14,0,-22),PI*.5)
	pit_line(Vector3(15.,0,-31),-PI*.5,8)
	pit_line(Vector3(230,0,39),-PI*.5,5)
	score(Vector3(15,0,-197),-.1,0,23.)
	score(Vector3(66,0,69.),PI,1,17.2)
	score(Vector3(145,0,-190),-.13,3,21.6)
	score(Vector3(228,0,-14),-PI*.53,2,23.6)
	score(Vector3(-15,0,74),PI*.56,1,25.)
	score(Vector3(211,0,108.),PI*1.11,0,17.2)
	score(Vector3(160,0,-27.),PI*.53,2,14.5)
	bridge(Vector3(0,0,-28),0.,6)
	bridge(Vector3(106,0,92.9),PI*.5,8)
	bridge(Vector3(89.16,0,-82),0,4)
	timing(Vector3(20,0,-106.),-.58)
	timing(Vector3(68,0,-16.),PI*.52)
	timing(Vector3(191,0,70),-PI*.34)
	field_lights()
	flush()

func visitor(p: Vector3,rotation: float,weight: float=1.) -> void:
	var scale := rng.randf_range(.88,1.10)*weight
	var k := rng.randf()
	var pose := 0 if k<.51 else (1 if k<.72 else (2 if k<.915 else 3))
	var jersey: Color = JERSEYS[rng.randi_range(0,JERSEYS.size()-1)]
	var tilt := rng.randf_range(-.045,.045)
	var skin := Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
	emit("Torcida%d" % pose,p,Vector3.ONE*scale,jersey,skin,Basis.from_euler(Vector3(0,rotation,tilt)))
	stats.people += 1

func bleachers(label: String,location: Vector3,yaw: float,bays: int,rows: int,section: int,cover: bool) -> void:
	begin(label,location,yaw)
	var size := WIDTH*bays
	var edge := size*.5
	var back := -2.5-rows*.91
	var top := 1.45+PITCH*(rows-1)
	var roof := top+4.
	contact(0,back*.5,size+7,-back+5)
	box(0,.66,-1.07,size,1.52,2.48,CEMENT,STONE)
	box(0,1.4,-1.04,size,.12,2.69,IRON)
	box(0,.66,.186,size,1.20,.11,BLACK)
	box(0,1.288,.225,size,.042,.057,FLAME,LED,.92)
	fence(Vector3(-edge,1.46,.12),Vector3(edge,1.46,.12),.98)
	for i in rows:
		var y := 1.45+i*PITCH
		var z := -2.76-i*.91
		box(0,y-.249,z,size,.50,.918,Color("#77716e"),STONE)
		box(0,y-.05,z+.455,size,.078,.054,IRON,STEEL)
		box(0,y-.36,z+.452,size,.19,.048,BLACK)
		for bay in bays:
			var center := -edge+WIDTH*(bay+.5)
			var seats := 11
			var color := FLAME if (i+bay*3)%7 in [1,2] else GREY
			box(center,y+.273,z-.242,WIDTH-1.45,.12,.39,color)
			box(center,y+.415,z-.387,WIDTH-1.45,.255,.09,color)
			for j in seats:
				if rng.randf() < .127:
					continue
				var person := Vector3(center+(j-5)*.697+rng.randf_range(-.06,.06),y,z+.093+rng.randf_range(-.068,.081))
				visitor(person,rng.randf_range(-.28,.28))
			# Escadas com bordas refletivas e patamar livre na primeira fila.
			var step_x := center-WIDTH*.5+.22
			box(step_x,y-.105,z+.442,1.,.207,.484,CEMENT,STONE)
			box(step_x,y+.007,z+.663,1.02,.032,.065,HONEY,LED,.4)
	for j in bays:
		var x := -edge+WIDTH*(j+.5)
		var number: int = [4,5,7,4,6,5,9][(j+section)%7]
		signboard(Vector3(x,.68,.249),WIDTH-.12,1.075,number,.285)
		if not cover:
			signboard(Vector3(x,top+2.09,back-.62),WIDTH-.11,1.265,4 if j%2==0 else 5,.46)
			box(x,top+2.1,back-.714,WIDTH-.05,1.42,.13,BLACK)
		if j%2==0:
			var tip := Vector3(x-3.6,top+3.97,back+.1)
			if cover:
				tip = Vector3(x-3.6,roof+3.54,-1.55)
			rod(tip-Y*3.88,tip,.044,MILK)
			pennant(tip-Y*.65,2.38,1.26,3 if j%4==0 else 2,.18)
		if cover:
			box(x,roof+.441,.33,WIDTH-.08,1.35,.126,BLACK)
			signboard(Vector3(x,roof+.43,.405),WIDTH-.15,1.214,6 if j==bays/2 else (4 if j%2==0 else 7),.6)
			box(x,roof-.258,.28,WIDTH,.068,.124,FLAME,LED,3.4)
			box(x,roof-.43,-.22,WIDTH-.14,.10,.24,ICE,LED,3.35)
			for k in 3:
				var point := Vector3(x-3.+3*k,roof-.471,-.20)
				block(point,Vector3(.88,.225,.45),IRON,PAINT)
				block(point+Vector3(0,-.11,.132),Vector3(.774,.159,.412),ICE,LED,5.8,Basis(X,.495))
				glare(point+Y*(-.23)+Z*.21,Vector3(0,-.49,.8),2.72,.65)
		if j%3==1:
			var light := Vector3(x,roof-.48 if cover else top+3.51, .17 if cover else back+.2)
			var target := Vector3(x,top*.4,back*.5)
			spot(light,target,4.6,58.,22.,Color("#fff0d9"))
	for i in bays+1:
		var x := -edge+WIDTH*i
		box(x,top*.5,back-.36,.405,top+.65,.5,IRON,STEEL)
		box(x,.22,back-.36,.98,.512,.98,CEMENT,STONE)
		beam(Vector3(x,1.034,-2.1),Vector3(x,top-.3,back-.36),.23,IRON)
		box(x,1.66,.24,.09,1.52,.09,ALU,STEEL)
		var stair := Vector3(x,2.38,-2.2)
		fence(stair-Y,Vector3(x,top,back-.22),1.)
		if cover:
			truss(Vector3(x,0,back-.32),Vector3(x,roof+2.31,back-.32),.517,ALU,1.53,.066)
			truss(Vector3(x,roof-.32,back-.32),Vector3(x,roof+.1,.32),.53,ALU,1.75,.071)
			beam(Vector3(x,top+1.08,back-.5),Vector3(x,roof-.38,back+4.77),.17,IRON)
			rod(Vector3(x,roof+2.35,back-.32),Vector3(x,roof+.49,-1.31),.049,ALU)
			rod(Vector3(x,roof+2.35,back-.32),Vector3(x,roof+.2,back+3.91),.051,ALU)
			box(x,roof+2.34,back-.32,.72,.26,.72,FLAME)
		else:
			rod(Vector3(x,top,back-.71),Vector3(x,top+3.5,back-.71),.085,ALU)
		if i%2==0:
			signboard(Vector3(x+.35,1.93,.3),.8,.8,section,.5)
	if cover:
		box(0,roof+.108,back*.5-.17,size+.64,.194,.87-back,Color("#657282"),RIBBED,.0,Basis(X,-.42/(.87-back)))
	box(0,top-.02,back-.493,size,.88,.18,BLACK)
	fence(Vector3(-edge,top,back-.4),Vector3(edge,top,back-.4))
	for i in [-1.,1.]:
		var side := edge*float(i)
		fence(Vector3(side,1.49,.14),Vector3(side,1.49,-2.22))
		for k in range(0,rows,3):
			var y := 1.45+PITCH*k
			var z := -2.76-.91*k
			box(side,y*.5,z,.102,y,1.,IRON,STEEL)

func booth(pos: Vector3,yaw: float) -> void:
	begin("Cronometragem",pos,yaw)
	contact(0,-6,24,19)
	box(0,5.11,-7,16.46,10.22,12.15,Color("#343c46"),RIBBED)
	for floor_id in 3:
		var h := 1.94+3.72*floor_id
		box(0,h-1.69,-6,17.33,.27,13.85,ALU,STEEL)
		box(0,h-.02,-.82,16.76,2.45,.55,BLACK)
		for i in 8:
			var color := AMBER if (i+floor_id)%3==0 else Color("#82b6ce")
			box(-7.+2*i,h,-.44,1.9,1.89,.29,color,ROOM,.9 if floor_id else .43)
		for i: int in [-1,1]:
			for window in 5:
				box(i*8.26,h,-2.2-window*2.38,.18,1.91,2.31,AMBER,ROOM,.72)
		if floor_id>0:
			fence(Vector3(-8.6,h-1.54,.795),Vector3(8.6,h-1.54,.795),1.,IRON)
		box(0,h+1.46,-6,17.7,.27,14.26,FLAME,LED,.92)
	signboard(Vector3(0,7.49,1.28),16.,1.8,12,.55)
	box(0,7.49,1.191,16.4,1.95,.161,BLACK)
	truss(Vector3(-8,11.4,-1),Vector3(8,11.4,-1),.54)
	box(0,12.45,-.62,16.7,2.25,.39,BLACK)
	signboard(Vector3(0,12.45,-.405),16.5,2.14,4,.9)
	for x: float in [-6.,6.]:
		post(x,10.,-6.,8.,.113,ALU)
		post(x,18.,-6.,.26,.137,RED,PULSE,4.5)
		for i in 4:
			box(x,15.68+i*.55,-6.,2.15,.064,.09,ALU,STEEL)

func pit_line(pos: Vector3,yaw: float,n: int) -> void:
	begin("Boxes",pos,yaw)
	var span := 6.92*n
	contact(0,-3.6,span+5,17.)
	box(0,3.42,-5.64,span,6.84,10.35,IRON,RIBBED)
	box(0,1.94,-.42,span-.10,3.84,.4,BLACK)
	box(0,4.15,-4.66,span+1,.27,12.914,IRON)
	box(0,7.29,-4.82,span+1,.33,12.639,MILK)
	box(0,7.21,1.51,span+.99,.16,.19,FLAME,LED,2.9)
	fence(Vector3(-span*.5,4.3,1.73),Vector3(span*.5,4.3,1.73),1.02)
	fence(Vector3(-span*.5,7.5,1.35),Vector3(span*.5,7.5,1.35),1.12,IRON)
	for k in n:
		var x := -span*.5+(k+.5)*6.92
		for j in 4:
			box(x-2.51+j*1.68,5.74,-.33,1.604,2.22,.457,AMBER if rng.randf()>.5 else Color("#9ab7de"),ROOM,.72)
		for j in 6:
			visitor(Vector3(x-2.56+j*1.02,4.26 if j%3 else 7.49,.72),rng.randf_range(-.4,.4))
		box(x,4.22,1.77,6.88,1.13,.169,BLACK)
		signboard(Vector3(x,4.22,1.87),6.83,1.011,[4,11,7,5][k%4],.67)
		box(x-3.22,2.037,.01,.374,4.114,.56,HONEY)
		box(x,3.46,.04,6.23,.22,.44,GREY)
		box(x,3.39,.26,5.84,.09,.073,ICE,LED,3.24)
		box(x,3.72,1.33,5.2,.074,.15,MILK,LED,2.4)
		if k%3==2:
			box(x,1.65,.022,6.06,3.22,.26,IRON,RIBBED)
			signboard(Vector3(x,1.5,.17),4.49,.65,4,.35)
		else:
			for i in 2:
				var px := x-2+3.5*i
				box(px,.58,.39,1.53,1.17,.9,RED if i==0 else BLUE)
				box(px,1.18,.39,1.57,.12,1.05,BLACK)
				for j in 4:
					box(px,.29+j*.225,.85,1.46,.047,.02,ALU,STEEL)
			for j in 3:
				post(x+2.46,.22*j,.98,.214,.43,BLACK)
			visitor(Vector3(x-.04,0,.847),rng.randf_range(.22,1.),.97)
		rod(Vector3(x+2.2,7.3,-.99),Vector3(x+2.2,10.92,-.99),.044)
		pennant(Vector3(x+2.2,10.27,-.99),1.97,1.08,3 if k%2==0 else 0,.24)
		if k%3==1:
			spot(Vector3(x,3.49,1.22),Vector3(x,0,2.4),3.,68.,12.,AMBER)
	for side: float in [-1.,1.]:
		var x := side*(span*.5+.016)
		signboard(Vector3(x,5.22,-5.84),8.33,1.49,10 if side>0 else 15,.64,Basis(Y,side*PI*.5))
		for k in 4:
			box(x+.125*side,1.72,-2.14-k*2.32,.157,2.33,2.11,BLUE,ROOM,.37)
		rod(Vector3(x+.17*side,.1,-.94),Vector3(x+.17*side,7.35,-.94),.13,RED,PAINT)
	signboard(Vector3(.0,5.43,-10.85),span*.59,2.5,6,.45,Basis(Y,PI))

func score(pos: Vector3,yaw: float,poster: int,width: float) -> void:
	begin("Telão",pos,yaw)
	var bottom := 3.27
	var height := width*.50
	var middle := bottom+height*.5
	var crest := bottom+height+.6
	contact(0,0,width+5.,6.)
	box(0,middle,.0,width+.66,height+.76,.94,BLACK,PAINT)
	signboard(Vector3(0,middle,.492),width,height,poster,1.32,R,true)
	box(0,bottom-.27,.48,width+.63,.092,.12,FLAME,LED,2.77)
	truss(Vector3(-width*.54,crest,-.38),Vector3(width*.54,crest,-.38),.614,ALU,1.44)
	for side: float in [-1.,1.]:
		var x := side*(width*.5+.43)
		box(x,.353,-.41,2.45,.935,3.4,CEMENT,STONE)
		truss(Vector3(x,0,-.38),Vector3(x,crest+.76,-.38),.89,IRON,1.42,.084)
		rod(Vector3(x,crest+1.,-.4),Vector3(x,crest+1.26,-.4),.109,RED,PULSE,5.4,true)
		box(x-.173*side,middle,.437,.124,height+.29,.13,FLAME,LED,1.74)
		beam(Vector3(x,crest-1.4,-.67),Vector3(x,.5,-3.67),.195,IRON)
		for j in 3:
			var slot := width*(.37-j*.139)*side
			box(slot,crest+.47,-.27,.74,.43,.42,BLACK)
			box(slot,crest+.47,-.045,.64,.3,.024,ICE,LED,4.5)
			glare(Vector3(slot,crest+.47,.015),Z,2.84,.66)
	fence(Vector3(-width*.5,bottom-.36,-1.25),Vector3(width*.5,bottom-.36,-1.25))
	box(0,bottom-.49,-.85,width,.13,1.6,IRON)
	for i in 3:
		box(0,bottom+.07+height*i*.445,-.61,width,.24,.185,IRON,STEEL)
	signboard(Vector3(0,middle,-.749),width*.78,width*.135,4,.52,Basis(Y,PI))

func bridge(at: Vector3,yaw: float,word: int) -> void:
	begin("Travessia",at,yaw)
	for side: float in [-1.,1.]:
		var x := 11.65*side
		box(x,.39,0,1.73,1.,1.9,CEMENT,STONE)
		truss(Vector3(x,.77,0),Vector3(x,10.19,0),1.1,ALU,1.32,.093)
		rod(Vector3(x,10,0),Vector3(x,13.4,0),.065,ALU)
		pennant(Vector3(x,12.65,0),2.48,1.35,3 if side>0. else 2,.28)
		box(x,2.72,.62,1.47,4.46,.28,BLACK)
		signboard(Vector3(x,3.99,.779),1.38,1.37,20,.71)
		for k in 4:
			box(x,1.21+.42*k,.78,1.10,.144,.061,HONEY,LED,.84,Basis(Z,.23))
		beam(Vector3(x,5.71,0),Vector3(x*.856,8.09,0),.178,ALU)
		rod(Vector3(x,9.62,-.5*side),Vector3(x,11.68,-.5*side),.044,ALU)
		box(.0,8.86,.675*side,17.67,2.12,.115,BLACK)
		signboard(Vector3(.0,8.86,.75*side),17.35,1.92,word if side>0 else 4,.7,Basis(Y,PI) if side<0 else R)
		box(0,7.741,.688*side,17.73,.109,.084,FLAME,LED,3.2)
		for j in 4:
			var lamp_pos := Vector3(side*(.87+2.19*j),7.612,0.)
			block(lamp_pos,Vector3(1.23,.18,.87),GREY)
			block(lamp_pos-Y*.103,Vector3(1.,.11,.63),ICE,LED,5.)
			glare(lamp_pos-Y*.1,Vector3(0,-.77,1),2.48,.65)
	truss(Vector3(-12.18,8.59,0),Vector3(12.18,8.59,0),1.24,ALU,1.52,.089)
	spot(Vector3(.1,7.33,.0),Vector3(0,0,1.9),3.4,63.,23.)

func timing(pos: Vector3,yaw: float) -> void:
	begin("Totem",pos,yaw)
	contact(0,0,6,7)
	box(0,.42,0,4.62,.98,4.62,CEMENT,STONE)
	box(0,8.27,0,2.95,15.,2.95,BLACK,RIBBED)
	for i in 4:
		var frame := Basis(Y,i*PI*.5)
		for j in 4:
			var number: int = [20,16,23,21][j]
			signboard(frame*Vector3(0,3.21+3.14*j,1.495),2.9,2.9,number,.88,frame)
		rod(frame*Vector3(1.53,1.26,1.53),frame*Vector3(1.53,15.76,1.53),.051,FLAME,LED,2.1)
		rod(frame*Vector3(1.42,15.29,-1.42),frame*Vector3(1.42,15.29,1.42),.08,ICE,LED,1.46)
		box(0,1.59+i*3.08,0,3.27,.109,3.27,IRON)
	box(0,15.82,0,3.68,.38,3.68,IRON,STEEL)
	post(0,15.9,0,4.47,.092)
	pennant(Vector3(.0,19.42,.0),3.46,1.75,3,.22)
	post(0,20.39,0,.26,.11,RED,PULSE,6.)

func field_lights() -> void:
	# Cada torre é orientada para uma zona de aterrissagem, curva ou reta.
	for setting: Array in [
		[-11.58,31., 0.,5.,21.], [-11.59,-63.,0.,-41.,21.],
		[31.,-79.,0.,-102.,23.],[-11.51,-128.,0.,-153.,22.],
		[23.,-146.,21.,-178.,22.],[60.,-91.,44.,-100.,21.],
		[64.,-127.,48.,-140.,24.],[66.,-65.,48.,-53.,22.],
		[22.,13.,45.,-8.,20.],[67.,23.,59.,48.,23.],
		[105.,-32.,89.,-9.,24.],[68.,-82.,89.,-59.,23.],
		[119.,-109.,85.,-122.,24.],[156.,-136.,131.,-156.,23.],
		[229.,-160.,201.,-143.,24.],[189.,-117.,213.,-96.,21.],
		[184.,-76.,189.,-56.,20.],[120.,-25.,141.,-37.,22.],
		[158.,31.,155.,8.,21.],[193.,39.,211.,55.,24.],
		[170.,71.,188.,91.,22.],[108.,65.,124.,91.,23.],
		[30.,69.,51.,93.,21.],[16.,49.,0.,73.,21.],
	]:
		var pos := Vector3(setting[0],0.,setting[1])
		var target := Vector3(setting[2],0.,setting[3])
		light_mast(pos,target,float(setting[4]))

func light_mast(pos: Vector3,target: Vector3,h: float) -> void:
	var delta := target-pos
	begin("Refletor",pos,atan2(delta.x,delta.z))
	var top := Y*h
	contact(0,0,4.31,4.31)
	box(0,.38,0,1.97,1.09,1.97,CEMENT,STONE)
	box(0,.95,0,1.41,.136,1.41,IRON,STEEL)
	post(0,1.,0,h*.45,.424,IRON)
	post(0,h*.45+.94,0,h*.35,.33,ALU)
	post(0,h*.8+.94,0,h*.20-.94,.25,ALU)
	for i in 8:
		post(0,1.+.27*i,0,.266,.43,HONEY if i%2 else BLACK,PAINT)
	for i in 5:
		post(0,3.6+i*(h-6.)/5.,0,.16,.46 if i<2 else .365,BLACK)
	thin = true
	for i: float in [-.231,.231]:
		rod(Vector3(i,.7,-.533),Vector3(i,h-.88,-.533),.031,ALU)
	for i in range(0,int((h-1.)/.4)):
		rod(Vector3(-.246,.38+i*.4,-.536),Vector3(.246,.38+i*.4,-.536),.024,IRON)
	thin = false
	box(0,h-1.85,.0,4.61,.14,2.61,IRON,STEEL)
	fence(top+Vector3(-2.25,-1.79,-1.23),top+Vector3(2.25,-1.79,-1.23),.98,HONEY)
	post(0,h,0,2.29,.062,IRON)
	post(0,h+2.31,0,.27,.137,RED,PULSE,7.)
	var normal := Vector3(.0,-h,delta.length()).normalized()
	var face := Basis.looking_at(-normal,Y)
	var center := top+Z*.66
	block(center,Vector3(4.86,2.77,.37),BLACK,STEEL,.0,face)
	for row in 3:
		for j in 6:
			var at := center+face*Vector3((j-2.5)*.788,(row-1.)*.862,.22)
			block(at,Vector3(.758,.813,.26),ALU,STEEL,.0,face)
			rod(at+normal*.13,at+normal*.18,.356,BLACK,STEEL,0.,true)
			rod(at+normal*.176,at+normal*.211,.316,ICE,LED,rng.randf_range(6.3,9.4),true)
	glare(center+normal*.46,normal,12.78,1.03,ICE)
	glare(center+normal*.51,normal,2.82,1.,ICE,minf(49.,h/(-normal.y)))
	spot(center+normal*.56,Vector3(.0,.6,delta.length()),7.7,42.,69.,ICE)

