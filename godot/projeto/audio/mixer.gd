extends Node
## Uma única reprodução da trilha atravessa as telas. O segundo barramento
## reúne motor, ambiente, pneus e sinais cronometrados da corrida.

const SCORE := preload("res://audio/serra-loop.wav")
const LOOPS := ["idle","mid","high","rain","wind","dirt","gravel","mud","skid"]
const SHOTS := ["gear","splash","crash","landing"]
const PULSES := ["exhaust","chain","grit","drops"]
const CUES := ["count","go","gate","finish","thump"]
const AMBIENCE := ["rain","valley","surf","stands"]
# Ambiências de pista editadas a partir do acervo ElevenLabs SFX v3.
const DRY_LOOPS := {
	"valley": preload("res://audio/ambientes/valley.wav"),
	"surf": preload("res://audio/ambientes/surf.wav"),
	"stands": preload("res://audio/ambientes/stands.wav")
}
const IDLE_HZ := 16.0
const MID_HZ := 32.0
const HIGH_HZ := 80.0
const TOP_SPEED := [11.8,16.9,22.8,28.5,35.1]
const MUSIC_GAIN := {
	"menu":0.88, "countdown":0.52, "running":0.74, "crash":0.32,
	"paused":0.39, "finish":0.92, "compare":0.84
}

var voices: Dictionary = {}
var score: AudioStreamPlayer
var hits: Dictionary = {}
var _music_bus: int
var _fx_bus: int
var _last_phase := ""
var _last_gear := 1
var _last_count := -1
var _last_post := 0
var _last_ground := ""
var _last_air := false
var _last_impact := 0.0
var _shift := 0.0
var _clock := 0.0
var _splash_at := -1.0
var _landed_at := -1.0
var _config := Vector3i(-1,-1,-1)
var _focused := true
var _stage := -1
var _cheers := 0.0
var _engines: Array[AudioStreamPlayer3D] = []
var _distances := PackedFloat32Array()

func setup(v: Dictionary) -> void:
	_music_bus = AudioServer.get_bus_index("Music")
	_fx_bus = AudioServer.get_bus_index("Effects")
	_volumes(v)
	score = _voice("SerraDaNeblina", SCORE, true)
	score.bus = &"Music"
	score.play()
	for key: String in LOOPS + SHOTS + PULSES + CUES:
		var base := "res://audio/sinais/" if key in PULSES or key in CUES else "res://audio/"
		var stream := load(base + key + ".wav") as AudioStreamWAV
		var looping := key in LOOPS or key in PULSES
		var voice := _voice(key,stream,looping)
		voices[key] = voice
		hits[key] = 0
		if looping and key not in ["rain","drops"]:
			voice.play()
	for key: String in DRY_LOOPS:
		voices[key] = _voice(key, DRY_LOOPS[key], true)
		hits[key] = 0
	_prepare_grid()
	update_view(v, 0.016)

func _voice(id: String, stream: AudioStreamWAV, looping: bool) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = id.capitalize().replace(" ","")
	player.bus = &"Effects"
	player.max_polyphony = 1 if looping else 4
	player.volume_db = -80.0
	player.stream = stream
	if looping:
		# O importador interpreta -1 como o último índice. A reprodução WAV usa
		# o limite exclusivo, por isso indicamos o comprimento integral do PCM.
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	add_child(player)
	return player

func focus_change(focused: bool) -> void:
	_focused = focused
	_config.z = -1

func finish() -> void:
	if score != null:
		score.stop()
	for engine in _engines:
		engine.stop()
	for voice: AudioStreamPlayer in voices.values():
		voice.stop()

func _prepare_grid() -> void:
	for i in 5:
		var engine := AudioStreamPlayer3D.new()
		engine.name = "Rival%d" % (i+1)
		engine.bus = &"Effects"
		engine.stream = voices.mid.stream
		# A câmera faz a panorâmica. O ganho e a frequência são calculados
		# relativamente ao piloto, sem Doppler duplicado ao virar a cabeça.
		engine.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		engine.panning_strength = 1.46
		engine.attenuation_filter_db = 0.0
		engine.volume_db = -80.0
		add_child(engine)
		_engines.append(engine)
		_distances.append(-1.0)

func _grid(v: Dictionary, dt: float, alive: bool) -> void:
	var present := 0
	if alive and v.get("grid", false):
		var bike: Dictionary = v.ride
		var ear := Vector3(bike.x,bike.y + 1.38,bike.z)
		for rival: Dictionary in v.get("rivals", []):
			var slot := int(rival.id) - 1
			if not rival.active or slot < 0 or slot >= _engines.size():
				continue
			var point := Vector3(rival.x,rival.y + 0.64,rival.z)
			var dist := point.distance_to(ear)
			if dist >= 74.0:
				continue
			present |= 1 << slot
			var engine := _engines[slot]
			engine.global_position = point
			var radial := 0.0
			if _distances[slot] > 0.0 and dt > 0.0001:
				radial = clampf((dist - _distances[slot]) / dt,-31.0,31.0)
			_distances[slot] = dist
			var speed := maxf(0.0,rival.speed)
			var gear := 0
			while gear + 1 < TOP_SPEED.size() and speed > TOP_SPEED[gear]:
				gear += 1
			var rpm := lerpf(2160.0,11400.0,clampf(speed/TOP_SPEED[gear],0.0,1.0))
			var pitch := (rpm / (120.0 * MID_HZ)) * (0.963 + 0.018 * slot) * (343.0 / (343.0 + radial))
			var volume := (0.073 + 0.042 * smoothstep(0.0,13.0,speed)) / (1.0 + pow(dist / 8.0,1.62))
			volume *= (1.0 - smoothstep(54.0,74.0,dist)) * (0.68 if rival.air else 1.0)
			if not engine.playing:
				engine.pitch_scale = pitch
				engine.volume_db = -80.0
				engine.play(0.263 * slot)
			var alpha := 1.0 - exp(-dt * 22.0)
			engine.pitch_scale = lerpf(engine.pitch_scale,pitch,alpha)
			engine.volume_db = linear_to_db(maxf(0.0001,lerpf(db_to_linear(engine.volume_db),volume,alpha)))
	for slot in _engines.size():
		if (present & (1 << slot)) == 0 and _distances[slot] >= 0.0:
			_engines[slot].stop()
			_distances[slot] = -1.0

func _choose_stage(stage: int) -> void:
	_stage = stage
	_cheers = 0.0
	_last_ground = ""
	_last_air = false
	_shift = 0.0
	for key: String in AMBIENCE + ["drops"]:
		var voice: AudioStreamPlayer = voices[key]
		voice.volume_db = -80.0
		if key == AMBIENCE[stage] or (stage == 0 and key == "drops"):
			voice.play()
		else:
			voice.stop()
	if stage != 0:
		voices.splash.stop()

func _atmosphere(v: Dictionary, alive: bool, speed: float, dt: float) -> void:
	var paused: bool = v.phase == "paused"
	var wind := 0.294 * pow(speed,1.28) if v.phase == "running" else 0.0
	match _stage:
		0:
			_blend("rain",0.068 if paused else (0.132 if alive else 0.185),1.0,dt,0.15)
			_blend("drops",0.142 if alive else 0.064,1.0,dt,0.16)
		1:
			_blend("valley",0.044 if paused else (0.117 if alive else 0.172),1.0,dt,0.34)
			wind += 0.023 if not paused else 0.0
		2:
			var coast := clampf(v.get("coast",0.0),0.0,1.0)
			var strength := 0.043 if paused else (0.183 if alive else 0.225)
			_blend("surf",strength * lerpf(0.14,1.0,coast),1.0,dt,0.39)
			wind += (0.044 + 0.026 * coast) if not paused else 0.0
		3:
			_cheers = maxf(0.0,_cheers-dt*0.53)
			var crowd := 0.148 + 0.146 * _cheers if alive else 0.13
			if v.phase == "finish":
				crowd = 0.20 + 0.18 * _cheers
			_blend("stands",0.039 if paused else crowd,1.0,dt,0.19)
			wind *= 0.76
	_blend("wind",wind,0.78+0.35*speed,dt,0.088)

func _volumes(v: Dictionary) -> void:
	var cfg := Vector3i(int(v.music), int(v.effects),int(v.muted or not _focused) + 2 * int(v.phase == "compare"))
	if cfg == _config:
		return
	_config = cfg
	AudioServer.set_bus_mute(_music_bus, cfg.x == 0 or (cfg.z & 1) != 0)
	AudioServer.set_bus_mute(_fx_bus, cfg.y == 0 or cfg.z != 0)
	AudioServer.set_bus_volume_linear(_music_bus, maxf(0.0001, cfg.x * 0.01))
	# +2 dB em relação à edição web para manter o escapamento audível sobre a trilha.
	AudioServer.set_bus_volume_linear(_fx_bus, maxf(0.0001, cfg.y * 0.00856))

func _play(id: String, gain: float, speed: float = 1.0) -> void:
	var player: AudioStreamPlayer = voices[id]
	player.volume_linear = maxf(gain,0.0001)
	player.pitch_scale = speed
	player.play()
	hits[id] += 1

func _blend(id: String, gain: float, speed: float, dt: float, duration: float) -> void:
	var player: AudioStreamPlayer = voices[id]
	var alpha := 1.0 - exp(-dt / duration)
	player.volume_linear = maxf(0.0001, lerpf(player.volume_linear, gain, alpha))
	if speed > 0.0:
		var slew := 0.023 if id in ["idle","mid","high","exhaust","chain"] else 0.06
		player.pitch_scale = lerpf(player.pitch_scale, speed, 1.0 - exp(-dt / slew))

func _events(v: Dictionary, changed: bool, speed: float) -> void:
	var r: Dictionary = v.ride
	if v.phase == "countdown":
		var count := ceili(v.remaining)
		if count != _last_count or (changed and _last_phase != "paused"):
			_play("count", 0.19)
		_last_count = count
	elif v.phase == "running" and _last_phase == "countdown":
		_play("go", 0.22)
		_cheers = 1.0
	if changed and v.phase == "crash" and _last_phase != "paused":
		_play("crash", 0.86, 0.96)
		_play("thump", 0.54, 0.86)
	if v.phase == "running" and not changed:
		if r.gear != _last_gear:
			_shift = 0.065
			_play("gear", 0.52, (1.01 if r.gear > _last_gear else 0.89) + r.gear * 0.017)
			_play("thump", 0.13, 1.59)
		if _stage == 0 and r.surface == "water" and (_last_ground != "water" or _last_air) and not r.airborne and speed > 0.025 and _clock - _splash_at > 0.20:
			_play("splash", 0.36 + speed * 0.69, 0.84 + speed * 0.34)
			_splash_at = _clock
		if not r.airborne and ((r.impact > 0.22 and _last_impact <= 0.22) or _last_air) and _clock - _landed_at > 0.16:
			var force := clampf(0.14 + r.impact, 0.0, 1.0)
			_play("landing", 0.23 + 0.55 * force, 1.07 - 0.18 * force)
			_play("thump", 0.31 * force)
			_landed_at = _clock
		if v.checkpoint > _last_post:
			_play("gate", 0.12)
			_cheers = 0.89
		if r.airborne and not _last_air:
			_cheers = maxf(_cheers,0.61)
	if changed and v.phase == "finish":
		_play("finish", 0.22)
		_cheers = 1.0
	_last_phase = v.phase
	_last_gear = r.gear
	_last_ground = r.surface
	_last_post = v.checkpoint
	_last_air = r.airborne
	_last_impact = r.impact

func update_view(v: Dictionary, dt: float) -> void:
	_volumes(v)
	var stage := clampi(int(v.get("stage",0)),0,3)
	var switched := stage != _stage
	if switched:
		_choose_stage(stage)
	_clock += dt
	var r: Dictionary = v.ride
	var active: bool = v.phase == "running"
	var alive: bool = active or v.phase == "countdown"
	var speed := clampf(absf(r.speed) / 31.0, 0.0, 1.0)
	var rev := clampf((r.rpm - 1950.0) / 11250.0, 0.0, 1.0)
	var throttle := clampf(v.input.gas, 0.0, 1.0)
	var slip := clampf(absf(r.slip) * 1.65 + v.input.rear * 0.7, 0.0, 1.0)
	_shift -= dt
	_events(v, switched or _last_phase != v.phase, speed)
	_grid(v,dt,alive)
	var fade := 0.035 if v.phase == "crash" else 0.15
	score.volume_linear = lerpf(score.volume_linear, MUSIC_GAIN[v.phase], 1.0 - exp(-dt/fade))
	# Motor monocilíndrico quatro tempos. Um pulso de combustão a cada duas voltas.
	var jitter := (sin(_clock * 27.0) + 0.4 * sin(_clock * 81.5)) * (1.0 - 0.8 * rev)
	var firing := maxf(14.0, r.rpm / 120.0) * (1.0 + 0.012 * jitter)
	var power := (0.17 if _shift > 0.0 else 1.0) if alive else (0.095 if v.phase == "menu" else 0.0)
	var load_factor := power * (0.42 + 0.58 * throttle)
	# Cruzamentos de potência constante. Os três arquivos têm a cadência
	# de um monocilíndrico a 1920, 3840 e 9600 RPM, respectivamente.
	var cross := smoothstep(20.0, 35.0, firing)
	var top := smoothstep(49.0, 76.0, firing)
	var attack := 0.009 if _shift > 0.0 else 0.028
	_blend("idle",power*(0.49+0.09*throttle)*sqrt(1.0-cross),minf(2.25,firing/IDLE_HZ),dt,attack)
	_blend("mid",load_factor*(0.51+0.065*rev)*sqrt(cross*(1.0-top)),minf(2.5,firing/MID_HZ),dt,attack)
	_blend("high",load_factor*(0.51+0.093*rev)*sqrt(top),maxf(0.55,firing/HIGH_HZ),dt,attack)
	_blend("exhaust",power*(0.135+throttle*0.113+rev*0.041),firing/MID_HZ,dt,attack)
	_blend("chain",power*(0.045+throttle*0.016+rev*0.043),firing/MID_HZ,dt,0.045)
	_atmosphere(v,alive,speed,dt)
	var rate := 0.51 + speed * 0.86
	if _stage == 2:
		rate *= 0.78
	var contact := sqrt(speed) if active and not r.airborne else 0.0
	var tread := contact * (1.0 + 0.18 * slip)
	_blend("dirt",0.245*tread if r.surface == "soil" else 0.0,rate,dt,0.034)
	_blend("gravel",0.34*tread if r.surface == "gravel" else 0.0,rate*0.96,dt,0.032)
	var soft := 0.49 if r.surface == "mud" else (0.26 if r.surface == "water" else 0.0)
	_blend("mud",soft*tread if _stage == 0 else 0.0,rate*1.31,dt,0.031)
	_blend("skid",contact*smoothstep(0.2,0.85,slip)*0.52,0.68+0.59*speed,dt,0.026)
	var debris := 0.28 if r.surface == "gravel" else (0.32 if r.surface == "water" else 0.10)
	if _stage == 2:
		debris *= 1.6
	_blend("grit",contact*(debris+0.17*slip)*0.64,0.53+speed*0.9,dt,0.055)
