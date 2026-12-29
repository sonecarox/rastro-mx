@tool
extends RefCounted
## Perfis métricos de rocha, de duna e do costão do farol. A erosão é
## coerente entre os anéis para manter os frisos visíveis à distância.

enum Form { MESA, SPLINTER, DUNE, HEADLAND, BOULDER }
const PROFILES := [
	[[1.0,0.0],[0.90,0.39],[0.74,0.52],[0.68,0.54],[0.64,0.55],[0.60,0.76],
	 [0.59,0.79],[0.61,0.81],[0.57,0.94],[0.55,0.968],[0.52,0.99],[0.44,1.0],[0.26,1.014]],
	[[1.0,0.0],[0.95,0.31],[0.74,0.58],[0.64,0.62],[0.63,0.71],[0.67,0.75],
	 [0.62,0.84],[0.51,0.91],[0.42,0.92],[0.29,0.985],[0.22,1.0]],
	[[1.0,0.0],[0.88,0.093],[0.77,0.225],[0.63,0.415],[0.50,0.598],[0.34,0.798],
	 [0.215,0.917],[0.12,0.978],[0.055,0.996]],
	[[1.0,0.0],[0.84,0.35],[0.79,0.52],[0.74,0.54],[0.68,0.88],[0.63,0.95],
	 [0.58,0.992],[0.455,1.0],[0.25,1.0]],
	[[1.0,0.0],[0.97,0.36],[0.83,0.74],[0.73,0.88],[0.46,0.985],[0.21,1.0]]
]

static func create(shape: int, variant: int, columns: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9132 + variant * 41 + shape * 219
	var profile: Array = PROFILES[shape]
	var wave := rng.randf_range(-2.4,2.4)
	var phase := rng.randf_range(0.0,TAU)
	var drift := rng.randf_range(0.08,0.18)
	if shape == Form.HEADLAND:
		drift = 0.0
	elif shape == Form.DUNE:
		drift = rng.randf_range(0.22,0.36)
	var pos := PackedVector3Array()
	var normals := PackedVector3Array()
	var color := PackedColorArray()
	var index := PackedInt32Array()
	var ridges := PackedFloat32Array()
	for j in columns:
		ridges.append(rng.randf_range(-0.053,0.045))
	for i in profile.size():
		var r: float = profile[i][0]
		var h: float = profile[i][1]
		for j in columns:
			var t := TAU * j / columns
			var angle := t + 0.048 * h * sin(3.0*t+phase)
			var v := 0.064*cos(3.0*t-wave) + 0.067*sin(5.0*t+phase)
			var k := 0.053*sin(2.0*t+wave) + 0.028*cos(4.0*t+phase) + 0.017*sin(11.0*t+h)
			var rise := h * (1.0 + k * minf(1.0,r*1.85))
			var radius := r * (1.0 + v)
			if shape == Form.DUNE:
				rise = h * (1.0 + k*r*0.57)
			else:
				radius += r*(ridges[j]+rng.randf_range(-0.014,0.014))
				rise += h * ridges[j]*0.29
				if shape == Form.HEADLAND:
					rise = lerpf(rise,h,smoothstep(0.935,0.99,h))
			var bend := drift*h
			var p := Vector3(cos(angle)*radius+bend, rise, -sin(angle)*radius+0.42*bend)
			pos.append(p)
			normals.append(Vector3.ZERO)
			var occlusion := clampf(0.62+0.37*h+ridges[j]*1.37,0.46,1.0)
			color.append(Color(occlusion,h,0.0))
			if i > 0:
				var a := j + (i-1)*columns
				var b := (j+1)%columns + (i-1)*columns
				index.append_array([a,b+columns,b, a,a+columns,b+columns])
	var end := pos.size()
	pos.append(Vector3(drift,1.0,0.42*drift))
	normals.append(Vector3.ZERO)
	color.append(Color(1.0,1.0,0.0))
	for j in columns:
		index.append_array([end-columns+j,end,end-columns+(j+1)%columns])
	for i in range(0,index.size(),3):
		var a := index[i]
		var b := index[i+1]
		var c := index[i+2]
		var n := (pos[c]-pos[a]).cross(pos[b]-pos[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for j in normals.size():
		normals[j] = normals[j].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = color
	arrays[Mesh.ARRAY_INDEX] = index
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.resource_name = ["Chapada","Afloramento","Duna","Costão","Matacão"][shape] + " %d" % variant
	return result
