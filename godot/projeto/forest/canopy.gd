@tool
extends "res://forest/crafts.gd"
## Cada coqueiro tem raque arqueada e pares de folíolos. O perfil da
## palmeira distante conserva a direção e o comprimento das folhas.
const UP := Vector3.UP
const GOLDEN := 2.39996323

func _band(a: Vector3,b: Vector3,c: Vector3,d: Vector3,base: Color,top: Color,
		norm: Vector3,ta := 0.0,tb := 1.0) -> void:
	var i := pos.size()
	pos.append_array([a,b,c,d])
	shade.append_array([base,base,top,top])
	uv.append_array([Vector2(0.0,ta),Vector2(1.0,ta),Vector2(1.0,tb),Vector2(0.0,tb)])
	normal.append_array([norm,norm,norm,norm])
	idx.append_array([i,i+2,i+1,i,i+3,i+2])

func _rachis(root: Vector3,ray: Vector3,side: Vector3,reach: float,rise: float,
		fall: float,u: float) -> Vector3:
	return root + ray*reach*u + UP*(rise*u-fall*u*u) + side*0.31*u*u

func _palm_leaf(rng: RandomNumberGenerator,root: Vector3,angle: float,elevation: float,
		size: float,young: float,simple: bool) -> void:
	var ray := Vector3(cos(angle),0,sin(angle))
	var side := ray.cross(UP)
	var reach := cos(elevation)*size
	var rise := sin(elevation)*size
	var fall := size*(0.49-0.18*young)
	var tint := Color("527920").lerp(Color("94b236"),young)*rng.randf_range(0.78,1.2)
	if young < 0.15:
		tint = tint.lerp(Color("80672b"),0.5)
	tint.a = 1.0
	var bottom := Color("788532")
	var rib := Color("bdc452")
	var n_steps := 6 if simple else 9
	for k in n_steps:
		var a := float(k)/n_steps
		var b := float(k+1)/n_steps
		var p := _rachis(root,ray,side,reach,rise,fall,a)
		var q := _rachis(root,ray,side,reach,rise,fall,b)
		var norm := side.cross(q-p).normalized()
		var u := side*(0.061-0.046*a)
		var v := side*(0.061-0.046*b)
		if simple:
			u *= 0.73+13.65*sin(a*PI)
			v *= 0.73+13.65*sin(b*PI)
			_band(p-u,p+u,q+v,q-v,tint,tint,norm,a,b)
		else:
			_band(p-u,p+u,q+v,q-v,bottom,rib,norm,a,b)
	if simple:
		return
	var count := maxi(20,roundi(size*6.0))
	for j in count:
		for side_sign: float in [-1.0,1.0]:
			var a := 0.115+0.847*(j+rng.randf_range(0.0,0.28))/count
			var b := minf(0.998,a+0.92/count)
			var p := _rachis(root,ray,side,reach,rise,fall,a)
			var q := _rachis(root,ray,side,reach,rise,fall,b)
			var tangent := q-p
			var norm := side.cross(tangent).normalized()
			var reach_out := (0.14 + 0.86*pow(sin(a*PI),0.69))*size*0.173*rng.randf_range(0.93,1.13)
			var fin := (side*side_sign + tangent.normalized()*(0.45+0.82*a))*reach_out
			var weight := reach_out * rng.randf_range(0.35,1.09)
			var mid := p.lerp(q,0.5)+fin*0.56-UP*weight*0.23
			var tip := p.lerp(q,0.5)+fin-UP*weight
			var h := tangent*0.41
			var offset := norm*0.026
			var light := tint*rng.randf_range(0.86,1.11)
			light.a = 1.0
			var shade1 := light*0.66
			shade1.a = 1.0
			var shade2 := light*1.12
			shade2.a = 1.0
			var bent := (norm+side*side_sign*0.38).normalized()
			_band(p,q,mid+h+offset,mid-h,shade1,light,bent,0.0,0.52)
			_band(mid-h,mid+h+offset,tip+0.045*h,tip-0.045*h,light,shade2,
					(bent+side*side_sign*0.41).normalized(),0.52,1.0)

func palm(kind: int,simple: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2894+41*kind
	var height: float = [9.4,11.52,8.61][kind]
	var bow: float = [2.84,1.41,3.67][kind]
	var count := 6 if simple else 15
	var last := Vector3(0,-0.86,0)
	var radius := 0.365
	for j in count:
		var t := float(j+1)/count
		var p := Vector3(bow*(t-0.23*sin(t*PI)),height*t,0.5*sin(PI*t))
		var r := 0.187+0.095*pow(1.0-t,3.0)+0.046*pow(t,7.0)
		tube(last,p,radius,r,6 if simple else 10,Color.WHITE,0,false)
		if not simple:
			var ring := (p-last).normalized()*0.043
			tube(p-ring,p+ring,r*1.031,r*1.075,9,Color("baa387"),0,false)
		radius = r
		last = p
	if not simple:
		for j in 7:
			var t := j * GOLDEN
			var q := last+Vector3(cos(t)*0.32,0.045-j*0.071,sin(t)*0.32)
			tube(q-UP*0.205,q+UP*0.031,0.134,0.18,7,Color("8d9e31"),6)
			tube(q+UP*0.031,q+UP*0.213,0.18,0.094,7,Color("aab23c"),6)
	var params := []
	for j in 21:
		var t := j / 20.0
		var angle := j*GOLDEN + rng.randf_range(-0.126,0.126)
		var tilt := lerpf(0.043,1.23,t)+rng.randf_range(-0.073,0.073)
		var size := (4.77-0.89*t)*rng.randf_range(0.87,1.14)
		params.append([angle,tilt,size])
	for j in 21:
		if simple and j%4 == 2:
			continue
		var p: Array = params[j]
		var u := j/20.0
		_palm_leaf(rng,last+UP*(-0.23+u*0.75),p[0],p[1],p[2],u,simple)
	return finish("Coqueiro %d%s" % [kind," distante" if simple else ""])

func _tuft(root: Vector3,angle: float,size: float,slant: float,light: float) -> void:
	var out := Vector3(cos(angle),0,sin(angle))
	var u := Vector3(-sin(angle),0,cos(angle))*size
	var v := (UP+out*slant)*size*0.93
	var i := pos.size()
	pos.append_array([root-u,root+u,root+u+v,root-u+v])
	var n := (out*0.67+UP*0.8).normalized()
	normal.append_array([(n-u*0.27).normalized(),(n+u*0.27).normalized(),(n+u*0.21+UP*0.38).normalized(),(n-u*0.21+UP*0.38).normalized()])
	var dim := 0.41*light
	var bright := 0.94*light
	var a := Color(dim,dim,dim,1.0)
	var b := Color(bright,bright,bright,1.0)
	shade.append_array([a,a,b,b])
	uv.append_array([Vector2(0.502,0.998),Vector2(0.998,0.998),Vector2(0.998,0.806),Vector2(0.502,0.806)])
	idx.append_array([i,i+2,i+1,i,i+3,i+2])

func canopy(kind: int,simple: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 72632+kind*459
	var h := 2.84 if kind == 0 else 3.42
	var spread := 1.15 if kind == 0 else 0.94
	var knee := Vector3(-0.18,h*0.49,-0.118)
	var fork := Vector3(0.145,h,0.032)
	var c := Color("dfc19b")
	tube(UP*-0.85,knee,0.481,0.285,6 if simple else 10,c,0,false)
	tube(knee,fork,0.303,0.235,6 if simple else 10,c,0,false)
	for j in 10:
		var t := j*GOLDEN+rng.randf_range(-0.21,0.21)
		var u := j/9.0
		var direction := Vector3(cos(t),0,sin(t))
		var cross := direction.cross(UP)
		var width := (4.27-3.57*u)*spread*rng.randf_range(0.81,1.19)
		var tip := fork+direction*width+UP*(1.12+2.36*u+rng.randf_range(-0.36,0.41))
		var bent := fork.lerp(tip,0.54)+cross*0.32+UP*0.26
		var low := knee.lerp(fork,0.48+0.43*u)
		tube(low,bent,0.151,0.085,4 if simple else 6,c,0,false)
		tube(bent,tip,0.09,0.028,4 if simple else 6,c,0,false)
		for branch in 3:
			var sign_side := float(branch-1)
			var leaf := tip-direction*absf(sign_side)*1.08+cross*sign_side*1.14+UP*rng.randf_range(-0.34,0.48)
			var radius := rng.randf_range(1.52,2.16)
			if simple and branch != 1:
				continue
			if branch != 1:
				tube(bent,leaf+UP*0.42,0.065,0.025,4,c,0,false)
			var center := leaf-UP*0.42
			for side in 3:
				var angle := t+side*TAU/3.0
				_tuft(center,angle,radius*(1.42 if simple else 1.0),0.35+side*0.28,0.69+0.35*u)
	return finish("Árvore do cerrado %d%s" % [kind," distante" if simple else ""])
