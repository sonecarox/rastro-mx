extends SceneTree
## Teste externo headless das pistas. Somente envia comandos a sim.gd.
## godot --headless --path projeto --script ../tools/tracados/testar.gd -- --qa 1 2 3

const Simulation := preload("res://core/sim.gd")
const Driver := preload("res://tests/driver.gd")
const Circuit := preload("res://track/circuit.gd")
const DT := 1.0 / 120.0
const IDLE := {"gas": 0.0, "steer": 0.0, "brake": 0.0, "rear": 0.0}

var sim := Simulation.new()
var driver := Driver.new()
var track
var errors := 0

func _initialize() -> void:
	await process_frame
	root.add_child(sim)
	var args := OS.get_cmdline_user_args()
	var stages: Array[int] = []
	for arg in args:
		if arg in ["0", "1", "2", "3"]:
			stages.append(arg.to_int())
	if stages.is_empty():
		stages.assign([0,1,2,3])
	for stage in stages:
		track = Circuit.new(stage)
		sim.setup(track)
		if _geometry() != true:
			errors += 1
		for interval in ([1, 4, 8, 12, 24, -12, -18, -24] if "--stress" in args else [1]):
			if _lap(interval, "--full" in args) != true:
				errors += 1
		if "--respawn" in args and _recover() != true:
			errors += 1
	sim.free()
	print("TOTAL failures=", errors)
	quit(1 if errors else 0)


func _geometry() -> bool:
	if track.checkpoints.size() != 12 or track.checkpoints[0] != 0:
		return false
	var max_step := 0.0
	var max_inv := 0.0
	var seam: Dictionary = track.sample(0.0)
	for s in track.length:
		var p: Dictionary = track.sample(s)
		var q: Dictionary = track.sample(s + 1)
		max_step = maxf(max_step, absf(1.0 - Vector2(q.x-p.x,q.z-p.z).length()))
		if track.stage != 0 and mini(s,track.length-s) <= 20:
			if p.halfWidth < 5.7 or absf(p.y-seam.y) > 0.0001 or absf(p.yaw) > 0.001:
				print("INVALID START ",s," ",p)
				return false
		for side in [-6.0,0.0,6.0]:
			var point: Dictionary = track.sample(s + 0.5, side)
			var coords: Dictionary = track.nearest(point.x, point.z, s)
			max_inv = maxf(max_inv,absf(coords.d - side))
			max_inv = maxf(max_inv,absf(coords.s - s - 0.5))
	print("GEOMETRY stage=",track.stage," step_error=",max_step," inverse_error=", max_inv)
	return max_inv<0.001 and max_step<0.001


func _recover() -> bool:
	for cp in track.checkpoints:
		sim.reset(cp)
		for i in 120:
			sim.step(DT,IDLE)
		var r: Dictionary = sim.state
		if r.speed>0.01 or absf(r.d)>0.01 or r.crash:
			print("REST FAIL stage=",track.stage," cp=",cp)
			return false
		var progress := 0.0
		for tick in 3000:
			var s: float = r.s
			sim.step(DT,driver.drive(track,r))
			progress += wrapf(r.s-s,-0.5*track.length,0.5*track.length)
			if r.crash:
				print("RECOVERY FAIL stage=",track.stage," cp=",cp," s=",r.s)
				return false
			if progress>235:
				break
		if progress<=235:
			return false
	print("RECOVERY stage=",track.stage," all gates OK")
	return true


func _lap(interval: int, verbose: bool) -> bool:
	sim.reset(0)
	var r: Dictionary = sim.state
	var d := 0.0
	var c: Dictionary = {}
	var speeds := {}
	var surfaces := {}
	var gear := {}
	var pulses := 0
	var max_speed := 0.0
	var max_d := 0.0
	var max_height := 0.0
	var at := 0.0
	var steer := 0.0
	var pedal := 0.0
	var gates := 1
	var air := false
	var leaps := []
	for tick in 24000:
		if tick % absi(interval) == 0:
			c = driver.drive(track, r)
			if interval < 0:
				steer += c.steer
				pedal += c.gas - c.brake
				c.steer = clampf(roundf(steer),-1.0,1.0)
				var button := clampf(roundf(pedal),-1.0,1.0)
				c.gas = maxf(0.0,button)
				c.brake = maxf(0.0,-button)
				steer -= c.steer
				pedal -= button
		var old: float = r.s
		sim.step(DT,c)
		d += wrapf(r.s-old,-0.5*track.length,0.5*track.length)
		var p: Dictionary = track.sample(r.s,r.d)
		if r.crash:
			print("CRASH stage=",track.stage," interval=",interval," s=",r.s," d=",r.d," y=", r.y-p.y," speed=",r.speed*3.6," ticks=",tick)
			return false
		if gates < 12 and d >= track.checkpoints[gates]:
			if absf(r.d) >= p.halfWidth+0.6:
				print("GATE MISS ", gates)
				return false
			gates += 1
		if r.airborne and not air:
			pulses += 1
			leaps.append([snappedf(r.s,0.1),0.0,0.0])
		air = r.airborne
		max_speed = maxf(max_speed, r.speed)
		if max_d < absf(r.d):
			at = r.s
			max_d = absf(r.d)
		max_height = maxf(max_height,r.y-p.y)
		if air:
			leaps[-1][1] = snappedf(r.s,0.1)
			leaps[-1][2] = snappedf(maxf(leaps[-1][2],r.y-p.y),0.01)
		surfaces[r.surface] = true
		gear[r.gear] = true
		if verbose:
			for ramp: Array in track.ramps:
				if r.s >= ramp[0] and old < ramp[0]:
					speeds[int(ramp[0])] = snappedf(3.6*r.speed,.1)
		if d>=track.length:
			print("LAP stage=%d interval=%d time=%.6f vmax=%.3f max_d=%.3f at=%.2f height=%.3f jumps=%d gears=%s gates=%d surfaces=%s" % [track.stage,interval,(tick+1)*DT,max_speed*3.6,max_d,at,max_height,pulses,gear.keys(),gates,surfaces.keys()])
			if verbose:
				print("speeds=",speeds)
				print("jumps=",leaps)
			return gates==12 and surfaces.size()==(4 if track.stage==0 else 2) and gear.size()>=4 and pulses>=10 and max_d<6
	return false
