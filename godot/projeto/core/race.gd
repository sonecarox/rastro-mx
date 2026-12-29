extends RefCounted
## Uma volta cronometrada. A progressão exige todos os portais em ordem.
## O tempo de recuperação de uma queda entra no resultado, a pausa não.

const IDLE := {"gas":0.0, "brake":0.0, "rear":0.0, "steer":0.0}
const ACTIVE := ["running","crash","countdown"]

var v: Dictionary
var track
var sim
var before_pause := "running"
var _lap := 0.0
var _last_split := 0.0

func _init(course, simulation) -> void:
	track = course
	sim = simulation
	v = {
		"phase":"menu", "ride":sim.state, "input":IDLE,
		"remaining":0.0, "elapsed":0.0, "best":-1.0, "split":-1.0, "splitAt":-10.0, "splits":[],
		"checkpoint":0, "distance":track.checkpoints[1], "turn":0.0, "turnDistance":0,
		"progress":0.0, "quality":"high", "detailed":true, "muted":false, "hasTripo":true,
		"newBest":false, "gamepad":false, "music":65, "effects":100, "vsync":true
	}
	menu()

func menu() -> void:
	v.phase = "menu"
	v.input = IDLE
	sim.reset(47.0)

func start() -> void:
	if v.phase == "paused":
		resume()
	elif v.phase == "menu" or v.phase == "finish":
		restart()

func restart() -> void:
	_lap = 0.0
	_last_split = 0.0
	v.merge({"phase":"countdown","remaining":3.0,"elapsed":0.0,"progress":0.0,"checkpoint":0,
		"split":-1.0,"splitAt":-10.0,"splits":[],"newBest":false,"input":IDLE}, true)
	sim.reset(0.0)
	_guide()

func pause() -> void:
	if v.phase == "paused":
		resume()
	elif v.phase in ACTIVE:
		before_pause = v.phase
		v.phase = "paused"
		v.input = IDLE

func resume() -> void:
	if v.phase == "paused":
		v.phase = before_pause

func reset() -> void:
	if v.phase not in ["running","paused","crash"]:
		return
	if v.phase == "paused" and before_pause == "countdown":
		restart()
		return
	_lap = track.checkpoints[v.checkpoint]
	sim.reset(_lap)
	v.phase = "running"
	v.remaining = 0.0
	v.input = IDLE
	_guide()

func _next_post() -> float:
	var i: int = v.checkpoint + 1
	return track.checkpoints[i] if i < track.checkpoints.size() else float(track.length)

func _fall() -> void:
	v.phase = "crash"
	v.remaining = 1.3
	v.input = IDLE

func step(dt: float, control: Dictionary) -> void:
	if v.phase not in ACTIVE or dt <= 0.0:
		return
	v.input = control
	if v.phase == "countdown":
		v.remaining -= dt
		if v.remaining < 0.0000001:
			v.phase = "running"
			v.remaining = 0.0
		return
	v.elapsed += dt
	if v.phase == "crash":
		v.remaining -= dt
		if v.remaining < 0.0000001:
			reset()
		return
	var ride: Dictionary = v.ride
	var last: float = ride.s
	sim.step(dt,control)
	if ride.crash:
		_fall()
		return
	var half: float = track.length * 0.5
	var step_s := wrapf(ride.s - last,-half,half)
	if absf(step_s) >= 2.0:
		return
	var prev := _lap
	_lap += step_s
	var post := _next_post()
	if prev < post and _lap >= post:
		if absf(ride.d) >= track.sample(post).halfWidth + 0.6:
			_fall()
			return
		# Interpolar o instante do cruzamento reduz o erro de arredondamento a 120 Hz.
		var now: float = v.elapsed - dt * clampf((_lap - post) / step_s,0.0,1.0)
		v.split = now - _last_split
		v.splitAt = now
		_last_split = now
		v.splits.append(v.split)
		if post == track.length:
			v.phase = "finish"
			v.elapsed = now
			v.input = IDLE
			v.progress = 1.0
			v.distance = 0.0
			v.newBest = v.best < 0.0 or now < v.best
			if v.newBest:
				v.best = now
			return
		v.checkpoint += 1
	_guide()

func _guide() -> void:
	v.progress = clampf(_lap / track.length, 0.0, 1.0)
	v.distance = maxf(0.0, _next_post() - _lap)
	v.turn = 0.0
	v.turnDistance = 0
	var s: float = v.ride.s
	for offset in range(0,97,4):
		var near: Dictionary = track.sample(s + offset)
		if absf(near.curve) < 0.009:
			continue
		var far: Dictionary = track.sample(s + offset + 39)
		var change := angle_difference(near.yaw,far.yaw)
		if absf(change) >= 0.245:
			v.turn = change
			v.turnDistance = offset
			break
