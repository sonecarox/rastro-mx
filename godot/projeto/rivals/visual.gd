extends Node3D
## Race-only visuals. The field owns movement, collisions and standings.
const Livery := preload("res://rivals/livery.gd")
const Tailor := preload("res://rivals/tailor.gd")
const Pilot := preload("res://rivals/pilot.gd")
const Trail := preload("res://rivals/trail.gd")
const PHASES := ["countdown", "running", "paused", "crash", "finish"]

var _track
var _pilots: Array[Pilot] = []
var _trails: Array[Trail] = []

func setup(track, entries: Array) -> void:
	_track = track
	visible = false
	var painter := Livery.new()
	var gear := Tailor.new().build()
	var shapes := Trail.resources()
	for i in entries.size():
		var pilot := Pilot.new()
		pilot.name = "Racer%d" % entries[i].number
		add_child(pilot)
		pilot.setup(i, gear, painter.make(entries[i], i))
		_pilots.append(pilot)
		var trail := Trail.new()
		trail.name = "Trail%d" % entries[i].number
		add_child(trail)
		trail.setup(shapes)
		_trails.append(trail)
		_hide(i)

func _hide(i: int) -> void:
	_pilots[i].stop()
	_pilots[i].visible = false
	_trails[i].stop()
	_trails[i].visible = false

func update_view(v: Dictionary, _t: float, dt: float) -> void:
	var enabled: bool = v.get("grid", v.get("championship", false)) and v.phase in PHASES
	if not enabled:
		if visible:
			visible = false
			for i in _pilots.size():
				_hide(i)
		return
	visible = true
	# The standings keep the last field snapshot on screen at the finish.
	var paused: bool = v.phase == "paused" or v.phase == "finish"
	var riders: Array = v.get("rivals", [])
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := to_local(camera.global_position) if camera else Vector3.ZERO
	for i in _pilots.size():
		if i >= riders.size() or not riders[i].get("active", false):
			if _pilots[i].visible:
				_hide(i)
			continue
		var r: Dictionary = riders[i]
		var p: Dictionary = _track.sample(r.s, r.d)
		var location := Vector3(p.x, r.y, p.z)
		var distance := location.distance_to(eye) if camera else 0.0
		if distance > 140.0:
			if _pilots[i].visible:
				_hide(i)
			continue
		var pilot := _pilots[i]
		pilot.visible = true
		pilot.position = location
		pilot.basis = Basis.from_euler(Vector3(r.pitch, -r.yaw, -r.lean), EULER_ORDER_YXZ)
		pilot.pose(r, 0.0 if paused else dt, distance, p.bank)
		var trail := _trails[i]
		if distance <= 53.0:
			trail.visible = true
			trail.pose(_track, r, p, distance, paused)
		elif trail.visible:
			trail.stop()
			trail.visible = false
