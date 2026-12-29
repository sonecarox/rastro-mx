extends RefCounted
## Test rider. Only produces normal controls. It never moves the bike,
## changes the race timer or alters any checkpoint.

const LATERAL := {"soil": 16.0, "gravel": 13.44, "mud": 11.68, "water": 10.08}
# Approach targets in m/s. Brake before a launch if the landing bends.
const SERRA_LIMITS := {
	78: 18.4, 218: 14.0, 437: 15.5, 565: 16.0, 589: 16.0, 636: 13.0,
	914: 13.0, 1135: 12.8, 1242: 11.7, 1392: 13.5, 1550: 16.0,
	1574: 17.0, 1780: 16.0, 1972: 18.0,
}

var _course_id := 0
var _limits: Dictionary[int, float] = {}

func _speed_limit(track, s: int) -> float:
	var index := posmod(s, int(track.length))
	if _limits.has(index):
		return _limits[index]
	var p: Dictionary = track.sample(float(index))
	var grip: float = LATERAL[p.surface]
	var cap := sqrt(grip * 0.66 / maxf(0.001, absf(p.curve)))
	if track.stage == 0:
		# Preserve the original unrounded speeds on the forest course.
		for ramp: int in SERRA_LIMITS:
			if absi(index - ramp) <= 6:
				cap = minf(cap, SERRA_LIMITS[ramp])
				break
	else:
		for ramp: Array in track.ramps:
			if absf(index - ramp[0]) <= 6.0:
				cap = minf(cap, ramp[1] / 3.6)
				break
	_limits[index] = cap * cap
	return _limits[index]


func drive(track, ride: Dictionary) -> Dictionary:
	if _course_id != track.get_instance_id():
		_course_id = track.get_instance_id()
		_limits.clear()
	var speed: float = ride.speed
	var s: float = ride.s
	# Reserve 6 m for reaction, then use 6.5 m/s² of braking until each
	# upcoming corner. Cache the local grip, never the steering response.
	var top_speed := 33.0 if track.stage == 2 else 30.0
	var target_sq := top_speed * top_speed
	var start := roundi(s)
	for distance in range(0, 69, 2):
		var cap := _speed_limit(track, start + distance)
		target_sq = minf(target_sq, cap + maxf(0.0, distance - 6.0) * 13.0)
	var target := sqrt(target_sq)
	var look := maxf(6.0, speed * 0.64)
	var p: Dictionary = track.sample(s)
	var ahead: Dictionary = track.sample(s + look)
	var heading := atan2(ahead.x - ride.x, ride.z - ahead.z)
	var error := angle_difference(ride.yaw, heading)
	var rate := minf(1.29, (LATERAL[ride.surface] + absf(p.bank) * 9.81) / maxf(1.0, speed))
	var steer := clampf(2.0 * sin(error) * speed / look / rate, -1.0, 1.0)
	return {
		"gas": clampf((target - speed) * 0.9 + 0.39, 0.0, 1.0),
		"brake": clampf((speed - target - 0.2) * 0.46, 0.0, 1.0),
		"steer": steer, "rear": 0.0,
	}
