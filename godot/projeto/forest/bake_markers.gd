extends SceneTree
## Recria a sinalização dos três percursos adicionais. As artes são
## compartilhadas com a Serra. O traçado e os raios de curva vêm de Circuit.
const Circuit = preload("res://track/circuit.gd")
const Trail = preload("res://forest/trail.gd")
const Markers = preload("res://forest/course_data.gd")
const GATE := preload("res://assets/tripo/gate.glb")
const SPAN := 40

func _initialize() -> void:
	var gate := GATE.instantiate()
	var source := gate.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var bounds := source.mesh.get_aabb()
	gate.free()
	for stage in [1,2,3]:
		if not _bake(Circuit.new(stage), bounds):
			quit(1)
			return
	quit(0)

func _bake(track: RefCounted, bounds: AABB) -> bool:
	var data := Markers.new()
	var generator := Trail.new(track)
	for start in range(0, track.length, SPAN):
		var road := generator.course(start, mini(start + SPAN,track.length))
		road.resource_name = "Etapa %d · trecho %04d" % [track.stage,start]
		data.signs.append(road)
	for i in track.checkpoints.size():
		var s: float = track.checkpoints[i]
		var top := generator.lintel(s)
		data.plates.append(generator.arch(i,top,false))
		data.basics.append(generator.arch(i,top,true))
		data.gates.append(generator.gate(s,top,bounds))
	if data.signs.has(null) or data.basics.has(null) or data.plates.has(null):
		return false
	var file := "res://forest/course_%d.res" % track.stage
	var error := ResourceSaver.save(data,file,ResourceSaver.FLAG_COMPRESS)
	if error:
		push_error(file + " " + error_string(error))
		return false
	print("%s · %d trechos e %d arcos" % [file,data.signs.size(),data.gates.size()])
	return true
