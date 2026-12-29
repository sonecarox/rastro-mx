@tool
extends RefCounted
## Pequena oficina de sólidos em escala métrica. Uma superfície indexada
## reúne os componentes de cada construção ou setor de cerca.

const STUCCO := 0
const TIMBER := 1
const TIN := 2
const STEEL := 3
const GLASS := 4
const LENS := 5
const STRAW := 6
const ROCK := 7
const TILE := 8
const CLOTH := 9

var pos := PackedVector3Array()
var normal := PackedVector3Array()
var uv := PackedVector2Array()
var shade := PackedColorArray()
var idx := PackedInt32Array()

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,pigment: Color,kind := 0,offset := Vector2.ZERO, scale_uv := Vector2.ONE) -> void:
	var i := pos.size()
	var n := (b-a).cross(d-a).normalized()
	var paint := Color(pigment.r,pigment.g,pigment.b,kind / 12.0)
	var u := Vector2(a.distance_to(b) * scale_uv.x,0.0)
	var v := Vector2(0.0,a.distance_to(d) * scale_uv.y)
	pos.append_array([a,b,c,d])
	normal.append_array([n,n,n,n])
	uv.append_array([offset,offset+u,offset+u+v,offset+v])
	shade.append_array([paint,paint,paint,paint])
	idx.append_array([i,i+2,i+1,i,i+3,i+2])

func triangle(a: Vector3,b: Vector3,c: Vector3,pigment: Color,kind := 0) -> void:
	var i := pos.size()
	var n := (b-a).cross(c-a).normalized()
	var paint := Color(pigment.r,pigment.g,pigment.b,kind / 12.0)
	pos.append_array([a,b,c])
	normal.append_array([n,n,n])
	uv.append_array([Vector2.ZERO,Vector2(a.distance_to(b),0.0),Vector2(a.distance_to(b)*0.5,a.distance_to(c))])
	shade.append_array([paint,paint,paint])
	idx.append_array([i,i+2,i+1])

func box(p: Vector3,size: Vector3,pigment: Color,kind := 0,basis := Basis.IDENTITY) -> void:
	var x := basis.x * size.x * 0.5
	var y := basis.y * size.y * 0.5
	var z := basis.z * size.z * 0.5
	quad(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,pigment,kind)
	quad(p+x-y-z,p-x-y-z,p-x+y-z,p+x+y-z,pigment,kind)
	quad(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,pigment,kind)
	quad(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,pigment,kind)
	quad(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,pigment,kind)
	quad(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,pigment,kind)

func _frame(a: Vector3,b: Vector3) -> Basis:
	var y := (b-a).normalized()
	var other := Vector3.RIGHT if absf(y.dot(Vector3.BACK)) > 0.95 else Vector3.BACK
	var x := y.cross(other).normalized()
	return Basis(x,y,x.cross(y))

func beam(a: Vector3,b: Vector3,width: float,thickness: float,pigment: Color,kind := 1) -> void:
	box((a+b)*0.5,Vector3(width,a.distance_to(b),thickness),pigment,kind,_frame(a,b))

func tube(a: Vector3,b: Vector3,r0: float,r1: float,sides: int,pigment: Color,kind := 0,caps := true) -> void:
	var frame := _frame(a,b)
	var w := 2.0 * sin(PI/sides) * r0
	var offset := 0.0
	for i in sides:
		var angle := TAU * i / sides
		var next := TAU * (i+1) / sides
		var u := frame.x * cos(angle) - frame.z * sin(angle)
		var v := frame.x * cos(next) - frame.z * sin(next)
		var p := a + r0 * u
		var q := a + r0 * v
		var r := b + r1 * v
		var s := b + r1 * u
		quad(p,q,r,s,pigment,kind,Vector2(offset,0))
		offset += w
		if caps:
			triangle(a,q,p,pigment,kind)
			triangle(b,s,r,pigment,kind)

func pillar(y: float,top: float,radius: float,radius_top: float,sides: int,col: Color,kind := 0,caps := true) -> void:
	tube(Vector3.UP*y,Vector3.UP*top,radius,radius_top,sides,col,kind,caps)

func hoop(y: float,r: float,thick: float,n: int,c: Color) -> void:
	for i in n:
		var t := TAU * i / n
		var s := TAU * (i+1) / n
		beam(Vector3(r*cos(t),y,r*sin(t)),Vector3(r*cos(s),y,r*sin(s)),thick,thick,c,STEEL)

func finish(label: String) -> ArrayMesh:
	if pos.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = normal
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = shade
	arrays[Mesh.ARRAY_INDEX] = idx
	var result := ArrayMesh.new()
	result.resource_name = label
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
