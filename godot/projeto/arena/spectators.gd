extends RefCounted
## Torcedores de pé. Unidades de corpo, braço e cabeça em escala métrica.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var tags := PackedVector2Array()
var indices := PackedInt32Array()

func _silhouette(a: Vector3,b: Vector3,r: float,s: float,part: int,weight: float=.0) -> void:
	var shift:=Vector3(b.y-a.y,a.x-b.x,0.).normalized()
	var base:=verts.size()
	verts.append_array(PackedVector3Array([a-shift*r,a+shift*r,b+shift*s,b-shift*s]))
	for i in 4:
		norms.append(Z)
		tags.append(Vector2(part,weight*float(i/2)))
	indices.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))

func _distance_pose(pose: int) -> void:
	for dir in [-1,1]:
		_silhouette(Vector3(dir*.116,.0,.0),Vector3(dir*.094,.88,.0),.073,.117,0)
		var shoulder:=Vector3(dir*.18,1.279,0)
		var raised: bool=pose==1 or pose==3 or (pose==2 and dir>0)
		var elbow:=Vector3(dir*.31,1.59 if raised else 1.069,.069)
		var hand:=Vector3(dir*.35,1.95 if raised else 1.18,.11)
		_silhouette(shoulder,elbow,.091,.065,1)
		_silhouette(elbow,hand,.063,.048,2,.74 if raised else .25)
	_silhouette(Y*.719,Y*1.352,.191,.236,1)
	_silhouette(Y*1.33,Y*1.471,.241,.092,1)
	_silhouette(Y*1.46,Y*1.66,.083,.117,2)
	_silhouette(Y*1.65,Y*1.737,.122,.089,4)
	if pose==3:
		_silhouette(Vector3(-.36,1.92,.12),Vector3(.36,1.92,.12),.082,.082,1,.62)
	# Volume lateral da camisa e da cabeça quando visto no eixo da bancada.
	var base:=verts.size()
	for pos: Vector3 in [Vector3(.0,.72,-.135),Vector3(.0,.72,.133),Vector3(.0,1.376,.15),
			Vector3(.0,1.376,-.156),Vector3(.0,1.48,-.098),Vector3(.0,1.48,.093),
			Vector3(.0,1.71,.127),Vector3(.0,1.71,-.112)]:
		verts.append(pos)
		norms.append(X)
		tags.append(Vector2(2 if pos.y>1.44 else 1,0))
	for i in [base,base+4]:
		indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))

func section(a: Vector3,b: Vector3,r: float,s: float,part: int,sides: int=5,depth: float=1.,blend: float=0.,delta: float=0.) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(X if absf(axis.y)<.98 and absf(axis.x)<.8 else Z).normalized()
	var z := x.cross(axis).normalized()
	var base := verts.size()
	for i in sides:
		var angle := TAU*(i+.5)/sides
		var rel := x*cos(angle)+z*sin(angle)*depth
		var normal := (rel+axis*((r-s)/a.distance_to(b))).normalized()
		verts.append(a+r*rel)
		verts.append(b+s*rel)
		norms.append(normal)
		norms.append(normal)
		tags.append(Vector2(part,blend))
		tags.append(Vector2(part,blend+delta))
		var j := i*2+base
		var k := base+((i+1)%sides)*2
		indices.append_array(PackedInt32Array([j,k,j+1,k,k+1,j+1]))
	for i in range(1,sides-1):
		indices.append_array(PackedInt32Array([base,base+2*i+2,base+2*i,base+1,base+2*i+1,base+2*i+3]))

func mesh(pose: int) -> ArrayMesh:
	for dir: int in [-1,1]:
		var foot := Vector3(dir*.123,.052,.018)
		var knee := Vector3(dir*.098,.452,.039)
		section(foot,knee,.067,.097,0,4)
		section(knee,Vector3(dir*.088,.854,0),.092,.118,0,4)
		section(foot-Z*.07,foot+Z*.148,.081,.07,4,4)
	section(Y*.747,Y*1.012,.212,.194,1,6,.74)
	section(Y*1.008,Y*1.335,.194,.252,1,6,.70)
	section(Y*1.326,Y*1.43,.253,.105,1,6,.70)
	section(Y*1.377,Y*1.537,.078,.071,2,5)
	section(Y*1.472+Z*.008,Y*1.621+Z*.018,.079,.133,2,6,.93)
	section(Y*1.612+Z*.018,Y*1.71,.135,.108,2,6,.94)
	section(Y*1.631-Z*.008,Y*1.75,.135,.096,3 if pose==0 else 4,6)
	if pose in [1,3]:
		section(Vector3(-.092,1.666,.135),Vector3(.092,1.666,.135),.079,.079,4,4,.21)
	if pose==0:
		section(Y*1.608+Z*.116,Y*1.64+Z*.114,.119,.117,4,5,.17)
	if pose!=1:
		section(Y*1.206+Z*.129,Y*1.267+Z*.126,.125,.127,5,4,.20)
	for dir: int in [-1,1]:
		var shoulder := Vector3(dir*.188,1.318,0)
		var elbow := Vector3(dir*.287,1.063,.05)
		var wrist := Vector3(dir*.228,1.168,.317)
		var reach := 0.2
		if pose==1 or pose==2 and dir>0 or pose==3:
			elbow = Vector3(dir*.326,1.59,.12)
			wrist = Vector3(dir*.244,1.92,.14)
			if pose==1:
				wrist = Vector3(dir*.398,1.88,.175)
			reach = 1.
		section(shoulder,elbow,.101,.072,1,5,1.,0.,reach*.38)
		section(elbow,wrist,.066,.044,2,4,1.,reach*.38,reach*.62)
		section(wrist-Y*.046,wrist+Y*.071,.052,.047,2,5,1.,reach)
		if pose==2 and dir>0:
			section(wrist+Z*.043,wrist+Z*.043+Y*.154,.062,.061,4,4,.26,reach)
			section(wrist+Z*.079+Y*.09,wrist+Z*.079+Y*.144,.04,.037,6,4,.18,reach)
	if pose==3:
		section(Vector3(-.37,1.944,.161),Vector3(.37,1.944,.161),.109,.104,1,4,.65,1.)
	# Ao longe o torcedor ocupa poucos pixels. O renderer escolhe o índice de
	# silhueta pelo tamanho projetado, conservando os mesmos tons e a animação.
	var close:=indices
	indices=PackedInt32Array()
	_distance_pose(pose)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = tags
	arrays[Mesh.ARRAY_INDEX] = close
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.085:indices})
	return out
