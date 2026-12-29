@tool
extends RefCounted
## Conjuntos de construções das duas regiões. Cada prédio usa uma superfície.
const Kit = preload("res://forest/crafts.gd")
const CREAM := Color("f1e3c7")
const WHITE := Color("f2eee3")
const RUST := Color("a93e24")
const RED := Color("cf432b")
const TEAL := Color("167a78")
const BLUE := Color("2b6b90")
const INK := Color("283338")
const DARK := Color("49372d")
const WOOD := Color("955333")
const BEAM := Color("aa7043")
const IRON := Color("66777a")
const ZINC := Color("bac4bf")
const GLASS := Color("263f51")
const OCHRE := Color("e99d3a")
const LAMP := Color("ffdc89")

static func _window(g: Kit,x: float,y: float,z: float,w: float,h: float,trim: Color) -> void:
	g.box(Vector3(x,y,z),Vector3(w+0.26,h+0.24,0.16),trim,Kit.TIMBER)
	g.box(Vector3(x,y,z+0.092),Vector3(w,h,0.04),GLASS,Kit.GLASS)
	g.box(Vector3(x,y,z+0.138),Vector3(0.082,h,0.042),trim,Kit.TIMBER)
	g.box(Vector3(x,y,z+0.139),Vector3(w,0.071,0.042),trim,Kit.TIMBER)
	g.box(Vector3(x,y-h*0.5-0.105,z+0.035),Vector3(w+0.44,0.15,0.32),trim,Kit.TIMBER)

static func _roof(g: Kit,w: float,d: float,y: float,ridge: float,c: Color,tile: bool) -> void:
	var right := Vector3(w*0.5+0.57,0,0)
	var edge := Vector3(0,0,d*0.5+0.58)
	var top := Vector3(0,ridge,0)
	var material := Kit.TILE if tile else Kit.TIN
	for t: float in [-1.0,1.0]:
		var eave := t * right + Vector3(0,y-0.19,0)
		var q := t * edge
		g.quad(eave+q,eave-q,top-q,top+q,c,material)
		g.beam(eave+q,eave-q,0.18,0.16,DARK,Kit.TIMBER)
		g.beam(eave+q,top+q,0.22,0.16,CREAM,Kit.TIMBER)
		g.beam(eave-q,top-q,0.22,0.16,CREAM,Kit.TIMBER)
	g.tube(top-edge,top+edge,0.138,0.138,8,RUST if tile else IRON,material)

static func barn() -> ArrayMesh:
	var g := Kit.new()
	g.box(Vector3(0,-1.74,0),Vector3(16.7,4.0,10.65),Color("78675a"),Kit.ROCK)
	g.box(Vector3(0,3.04,0),Vector3(16.3,5.7,10.2),RUST,Kit.TIMBER)
	for side: float in [-1.0,1.0]:
		var z := 5.1 * side
		g.triangle(Vector3(-8.15*side,5.83,z),Vector3(8.15*side,5.83,z),Vector3(0,9.17,z),RUST,Kit.TIMBER)
		for i in 9:
			var x := (i-4)*2.03
			g.box(Vector3(x,3.1,z),Vector3(0.145,5.7,0.2),CREAM,Kit.TIMBER)
		for i in 5:
			var dz := (i-2)*2.4
			g.box(Vector3(side*8.14,3.09,dz),Vector3(0.15,5.72,0.13),CREAM,Kit.TIMBER)
			g.box(Vector3(side*8.165,3.66,dz+0.84),Vector3(0.09,1.37,1.26),CREAM,Kit.TIMBER)
			g.box(Vector3(side*8.23,3.66,dz+0.84),Vector3(0.05,1.15,1.04),GLASS,Kit.GLASS)
		g.box(Vector3(0,5.78,z),Vector3(16.54,0.2,0.18),CREAM,Kit.TIMBER)
		g.box(Vector3(0,2.72,5.23*side),Vector3(6.86,5.14,0.18),DARK,Kit.TIMBER)
		for h: float in [-1.0,1.0]:
			var center := h * 1.65
			g.box(Vector3(center,2.72,5.34*side),Vector3(3.22,4.86,0.14),RED,Kit.TIMBER)
			for j: float in [-1.0,1.0]:
				g.box(Vector3(center,2.72+j*2.35,5.45*side),Vector3(3.26,0.17,0.12),CREAM,Kit.TIMBER)
				g.box(Vector3(center+j*1.55,2.72,5.45*side),Vector3(0.17,4.78,0.12),CREAM,Kit.TIMBER)
				g.beam(Vector3(center-j*1.45,0.45,5.49*side),Vector3(center+j*1.45,4.94,5.49*side),0.15,0.08,CREAM,Kit.TIMBER)
		_window(g,5.81*side,3.3,5.2,1.48,1.49,CREAM)
	g.box(Vector3(0,7.02,5.18),Vector3(2.3,1.45,0.13),CREAM,Kit.TIMBER)
	g.box(Vector3(0,7.02,5.27),Vector3(2.0,1.15,0.06),DARK,Kit.TIMBER)
	for j in 6:
		g.box(Vector3(0,6.54+j*0.184,5.32),Vector3(2.1,0.067,0.09),CREAM,Kit.TIMBER)
	_roof(g,16.3,10.2,5.78,9.23,Color("6b7b7e"),false)
	g.box(Vector3(0,9.41,0),Vector3(2.1,1.94,2.2),CREAM,Kit.TIMBER)
	_window(g,0,9.68,1.14,1.5,0.57,DARK)
	_roof(g,2.1,2.2,10.49,11.12,IRON,false)
	g.pillar(11.05,12.76,0.06,0.032,6,INK,Kit.STEEL)
	g.beam(Vector3(-0.81,12.4,0),Vector3(0.84,12.4,0),0.072,0.06,INK,Kit.STEEL)
	g.triangle(Vector3(-0.96,12.1,0),Vector3(-0.44,12.4,0),Vector3(-0.96,12.79,0),OCHRE,Kit.STEEL)
	return g.finish("Celeiro de madeira")

static func silo() -> ArrayMesh:
	var g := Kit.new()
	g.pillar(-4,0.48,3.62,3.45,24,Color("89847b"),Kit.ROCK)
	g.pillar(0.47,14.32,3.19,3.12,28,ZINC,Kit.TIN)
	for j in 13:
		var r := 3.235-0.006*j
		g.pillar(0.57+j*1.105,0.65+j*1.105,r,r,28,IRON,Kit.STEEL,false)
	g.pillar(11.2,12.28,3.17,3.18,28,RUST,Kit.STEEL,false)
	g.pillar(14.28,16.35,3.51,0.63,28,Color("646f70"),Kit.TIN)
	g.pillar(16.29,16.96,0.57,0.56,16,IRON,Kit.STEEL)
	g.pillar(16.92,17.34,0.7,0.12,16,INK,Kit.STEEL)
	for side: float in [-1.0,1.0]:
		g.beam(Vector3(0.38*side,0.1,3.49),Vector3(0.38*side,15.26,3.49),0.076,0.08,INK,Kit.STEEL)
	for j in 32:
		g.beam(Vector3(-0.38,0.4+j*0.46,3.49),Vector3(0.38,0.4+j*0.46,3.49),0.057,0.067,INK,Kit.STEEL)
	for j in 10:
		var y := 3.1+j*1.25
		g.beam(Vector3(0,y,3.1),Vector3(0,y,3.6),0.075,0.075,INK,Kit.STEEL)
	g.tube(Vector3(3.4,0,0),Vector3(3.4,15.95,0),0.21,0.21,10,IRON,Kit.STEEL)
	g.tube(Vector3(3.4,15.9,0),Vector3(0,16.83,0),0.21,0.21,10,IRON,Kit.STEEL)
	return g.finish("Silo galvanizado")

static func mill() -> ArrayMesh:
	var g := Kit.new()
	for n in 4:
		var corner := Vector3(1 if n < 2 else -1,0,1 if n%3 == 0 else -1)
		var next := Vector3(1 if (n+1)%4 < 2 else -1,0,1 if (n+1)%4%3 == 0 else -1)
		g.beam(corner*2.17-Vector3.UP*3.5,corner*0.39+Vector3.UP*13.15,0.175,0.175,IRON,Kit.STEEL)
		for j in 5:
			var y := j*2.5
			var r := 1.80 - 0.27*j
			g.beam(corner*r+Vector3.UP*y,next*(r-0.27)+Vector3.UP*(y+2.5),0.072,0.09,INK,Kit.STEEL)
			g.beam(next*r+Vector3.UP*y,corner*(r-0.27)+Vector3.UP*(y+2.5),0.072,0.09,INK,Kit.STEEL)
			g.beam(next*r+Vector3.UP*y,corner*r+Vector3.UP*y,0.11,0.105,IRON,Kit.STEEL)
	g.box(Vector3(0,12.55,0),Vector3(1.74,0.21,1.73),DARK,Kit.TIMBER)
	g.box(Vector3(0,13.2,0),Vector3(0.84,0.8,1.63),RUST,Kit.STEEL)
	g.beam(Vector3(0,13.2,0),Vector3(0,13.85,-4.8),0.13,0.13,IRON,Kit.STEEL)
	g.quad(Vector3(0,13.4,-3.3),Vector3(0,12.93,-5.45),Vector3(0,15.15,-5.45),Vector3(0,14.25,-3.3),RED,Kit.STEEL)
	return g.finish("Torre e leme do cata-vento")

static func rotor() -> ArrayMesh:
	var g := Kit.new()
	for i in 15:
		var t := TAU * i / 15.0
		var u := Vector3(cos(t),sin(t),0)
		var v := Vector3(-sin(t),cos(t),0)
		var next := Vector3(cos(t+TAU/15.0),sin(t+TAU/15.0),0)
		g.beam(Vector3.ZERO,u*3.53,0.049,0.046,INK,Kit.STEEL)
		g.beam(u*2.91,next*2.91,0.052,0.075,IRON,Kit.STEEL)
		var a := u * 1.28 - v * 0.21
		var b := u * 3.53 - v * 0.43
		g.quad(a,b,b+v*0.83+Vector3.BACK*0.23,a+v*0.36+Vector3.BACK*0.14,WHITE if i%3 else OCHRE,Kit.STEEL)
	g.tube(Vector3(0,0,-0.33),Vector3(0,0,0.42),0.54,0.33,14,RED,Kit.STEEL)
	return g.finish("Rotor de quinze pás")

static func house(coastal: bool) -> ArrayMesh:
	var g := Kit.new()
	var trim := TEAL if coastal else BLUE
	g.box(Vector3(0,-1.62,0),Vector3(11.26,4.0,7.76),Color("857460"),Kit.ROCK)
	g.box(Vector3(0,2.33,0),Vector3(11,4.03,7.5),WHITE if coastal else CREAM)
	for side: float in [-1.0,1.0]:
		g.triangle(Vector3(-5.5*side,4.3,3.75*side),Vector3(5.5*side,4.3,3.75*side),Vector3(0,6.45,3.75*side),CREAM)
		for j in 2:
			_window(g,side*(2.06+j*2.01),2.23,3.8,1.26,1.55,trim)
			g.box(Vector3(5.55*side,2.35,j*3.25-1.6),Vector3(0.14,1.92,1.8),trim,Kit.TIMBER)
			g.box(Vector3(5.64*side,2.35,j*3.25-1.6),Vector3(0.08,1.56,1.52),GLASS,Kit.GLASS)
	g.box(Vector3(0,1.81,3.86),Vector3(1.59,2.99,0.25),trim,Kit.TIMBER)
	g.box(Vector3(0,2.33,4.0),Vector3(1.2,1.29,0.05),GLASS,Kit.GLASS)
	g.box(Vector3(0,0.11,4.95),Vector3(11.4,0.65,2.55),Color("bcaa91"),Kit.ROCK)
	for n in 5:
		g.box(Vector3((n-2)*2.68,1.88,5.88),Vector3(0.17,3.03,0.18),trim,Kit.TIMBER)
	g.box(Vector3(0,3.46,4.99),Vector3(11.87,0.18,2.76),RUST,Kit.TILE,Basis(Vector3.RIGHT,0.21))
	_roof(g,11.0,7.5,4.26,6.54,Color("c55433"),true)
	g.box(Vector3(3.17,5.99,-1.87),Vector3(0.81,2.18,0.79),CREAM)
	g.box(Vector3(3.17,7.06,-1.87),Vector3(1.0,0.19,0.96),RUST,Kit.TILE)
	return g.finish("Casa do faroleiro" if coastal else "Casa caiada")

static func tower() -> ArrayMesh:
	var g := Kit.new()
	g.pillar(-5.16,0.32,5.29,4.95,24,Color("80776d"),Kit.ROCK)
	g.pillar(0.30,1.72,4.71,4.44,24,WHITE)
	g.pillar(1.70,2.06,4.59,4.56,24,INK,Kit.STEEL)
	for j in 6:
		var h := 2.0 + j * 4.7
		var r := 4.22 - j*0.305
		g.pillar(h,h+4.70,r,r-0.305,32,WHITE if j%2==0 else RED,Kit.STUCCO,false)
		for side in [1.0,-1.0]:
			var p := Vector3(0,h+2.47,side*(r-0.135))
			g.box(p,Vector3(0.98,1.77,0.24),CREAM,Kit.ROCK)
			g.box(p+Vector3.BACK*side*0.141,Vector3(0.68,1.36,0.08),INK,Kit.GLASS)
			g.box(p+Vector3.BACK*side*0.20,Vector3(0.095,1.36,0.04),CREAM,Kit.STEEL)
			g.box(p+Vector3.BACK*side*0.20,Vector3(0.68,0.091,0.04),CREAM,Kit.STEEL)
	g.pillar(30.17,31.16,2.42,3.74,32,WHITE)
	g.pillar(31.15,31.58,3.91,3.94,32,INK,Kit.STEEL)
	g.pillar(31.55,32.09,2.27,2.21,20,RUST,Kit.STEEL)
	for i in 24:
		var t := TAU*i/24.0
		var u := Vector3(cos(t),0,sin(t))
		g.beam(3.73*u+Vector3.UP*31.48,3.73*u+Vector3.UP*32.91,0.094,0.087,INK,Kit.STEEL)
		if not i%2:
			g.beam(2.07*u+Vector3.UP*32.0,2.07*u+Vector3.UP*35.45,0.21,0.16,INK,Kit.STEEL)
	for height in [32.1,32.85]:
		g.hoop(height,3.74,0.11,24,INK)
	g.pillar(32.06,35.35,1.66,1.66,18,Color("ef8d31"),Kit.STEEL,false)
	for i in 8:
		g.hoop(32.24+i*0.4,1.71,0.098,18,CREAM)
	g.pillar(35.32,35.69,2.57,2.57,20,INK,Kit.STEEL)
	g.pillar(35.68,36.82,2.55,1.43,20,RED,Kit.STEEL)
	g.pillar(36.82,37.33,1.42,0.37,20,RUST,Kit.STEEL)
	g.pillar(37.3,40.24,0.145,0.04,7,INK,Kit.STEEL)
	return g.finish("Farol das Dunas")

static func beacon() -> ArrayMesh:
	var g := Kit.new()
	for side: float in [-1.0,1.0]:
		var u := Vector3.BACK*side
		g.tube(u*1.56,u*1.80,1.02,0.86,18,Color("fd9a35"),Kit.STEEL)
		g.tube(u*1.79,u*1.921,0.85,0.59,20,LAMP,Kit.LENS)
	return g.finish("Lente rotativa")

static func bale() -> ArrayMesh:
	var g := Kit.new()
	var axis := Vector3.BACK
	var center := Vector3.UP*0.79
	var color := Color("e2ae55")
	g.tube(center-axis*0.941,center+axis*0.941,1.01,1.01,18,color,Kit.STRAW)
	for side: float in [-1.0,1.0]:
		var c := center + axis*side*0.597
		g.tube(c-axis*0.052,c+axis*0.052,1.025,1.025,18,Color("765127"),Kit.TIMBER,false)
		# Espiral de palha prensada e laços de amarração.
		var origin := center+axis*0.948*side
		var last := origin
		for j in 67:
			var t := j*0.54
			var r := (j+1)*0.01428
			var point := origin+Vector3(r*cos(t),r*sin(t),0)
			g.beam(last,point,0.027,0.022,Color("986328"),Kit.STRAW)
			last = point
	return g.finish("Fardo de capim")

static func sloop(trim: Color) -> ArrayMesh:
	var g := Kit.new()
	var n := 13
	var port := PackedVector3Array()
	var starboard := PackedVector3Array()
	for i in n+1:
		var t := float(i)/n
		var x := (t-0.5)*9.42
		var w := 1.29*pow(sin(t*PI*0.96+0.123),0.67)+0.43*(1.0-t)
		var y := 0.69+0.47*pow(absf(2.0*t-1.0),2.35)
		port.append(Vector3(x,y,w))
		starboard.append(Vector3(x,y,-w))
		if i == 0:
			continue
		g.quad(port[i-1],port[i],starboard[i],starboard[i-1],CREAM,Kit.TIMBER)
		for row in [port,starboard]:
			var p: Vector3 = row[i-1]
			var q: Vector3 = row[i]
			var a := Vector3(p.x*0.98,p.y-0.27,p.z*0.965)
			var b := Vector3(q.x*0.98,q.y-0.27,q.z*0.965)
			var u := Vector3(p.x*0.87,-0.91,p.z*0.51)
			var v := Vector3(q.x*0.87,-0.91,q.z*0.51)
			g.quad(a,b,q,p,trim,Kit.TIMBER)
			g.quad(u,v,b,a,WHITE,Kit.TIMBER)
			g.beam(p,q,0.091,0.064,INK,Kit.TIMBER)
	for i in [0,n]:
		var p := port[i]
		var q := starboard[i]
		g.quad(Vector3(p.x*0.87,-0.91,p.z*0.51),Vector3(q.x*0.87,-0.91,q.z*0.51),q,p,WHITE,Kit.TIMBER)
	g.box(Vector3(-1.02,0.84,0),Vector3(3.91,0.69,1.88),WHITE)
	g.box(Vector3(-1.12,1.22,0),Vector3(3.53,0.34,1.94),GLASS,Kit.GLASS)
	g.box(Vector3(-1.12,1.42,0),Vector3(3.68,0.13,2.01),WHITE)
	var mast := Vector3(0.88,0,0)
	var top := mast+Vector3(-0.33,13.22,0)
	g.tube(mast,top,0.095,0.061,8,ZINC,Kit.STEEL)
	g.beam(mast+Vector3.UP*1.82,Vector3(-4.4,1.99,0),0.12,0.096,INK,Kit.STEEL)
	g.triangle(top,top-Vector3.UP*0.61,top+Vector3(-1.29,-0.31,0),RED,Kit.CLOTH)
	for sign_side: float in [-1.0,1.0]:
		var base := mast+Vector3(sign_side*0.21,1.91 if sign_side < 0.0 else 1.45,0)
		var foot := Vector3(-4.31,2.02,0) if sign_side < 0.0 else Vector3(4.44,1.37,0)
		var end := top+Vector3(sign_side*0.18,-0.87 if sign_side < 0.0 else -2.27,0)
		var prev := base
		var prev_side := foot
		var last_mid := prev.lerp(prev_side,0.59)+Vector3.BACK*(0.61*sin(PI*0.15))
		for j in range(1,11):
			var t := j/10.0
			var a := base.lerp(end,t)
			var b := foot.lerp(end,t)
			var edge := Vector3.BACK*(0.09*sin(t*PI))
			var bulge := Vector3.BACK*(0.61*(1.0-t)*sin((0.15+0.67*t)*PI))
			var mid := a.lerp(b,0.59)+bulge
			var c := trim if j in [3,8] and sign_side<0.0 else WHITE
			if j == 10:
				g.triangle(prev,last_mid,a,c,Kit.CLOTH)
				g.triangle(last_mid,prev_side,a,c,Kit.CLOTH)
			else:
				g.quad(prev,last_mid,mid,a,c,Kit.CLOTH)
				g.quad(last_mid,prev_side,b+edge,mid,c,Kit.CLOTH)
			prev = a
			prev_side = b+edge
			last_mid = mid
		g.beam(top,foot-Vector3.UP*0.34,0.024,0.023,INK,Kit.STEEL)
	return g.finish("Veleiro de cabotagem")
