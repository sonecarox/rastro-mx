extends RefCounted
## Corrida dos adversários. O traçado fornece a curvatura por metro e a
## aproximação das rampas. O ritmo não depende da posição do jogador.
const Season := preload("res://rivals/season.gd")
const START_X := [-1.74,1.82,-3.42,3.5,-.43]
const START_S := [3.55,3.1,-.54,-1.17,-3.63]
const PACE := [.738,.884,1.025]
const SKILL := [
	[1.015,.958,.992,.938,.896],
	[.956,1.024,.928,.979,.913],
	[.943,.966,1.019,.917,.997],
	[.992,.94,.957,1.026,.929],
]
const GRIP := {"mud":11.68,"soil":16.0,"gravel":13.44,"water":10.08}
var track
var riders: Array = []
var _target := PackedFloat32Array()
var _level := 0
var _clock := 0.0

func setup(course, v: Dictionary) -> void:
	if track != course:
		track = course
		_profile()
	_level = v.cup.difficulty if v.championship else v.difficulty
	_clock = 0.0
	riders = []
	v.rivals = riders
	v.position = 1
	v.results = []
	if not v.grid:
		return
	for index in 5:
		var slot := posmod(index + 2*int(track.stage),5)
		var entry := Season.driver(index+1)
		var p: Dictionary = track.sample(START_S[slot],START_X[slot])
		var pace: float = SKILL[track.stage][index]*PACE[_level]
		entry.merge({"s":START_S[slot],"d":START_X[slot],"speed":0.0,"x":p.x,"y":p.y,"z":p.z,
			"yaw":p.yaw,"pitch":p.pitch,"lean":0.0,"air":false,"active":true,"time":-1.0,
			"vy":0.0,"lateral":0.0,"pace":pace,"seed":index*1.819+track.stage*.4,
			"launch":.07+.048*posmod(index*3+track.stage,5),"path":START_X[slot],
			"lane":[-2.62,-1.24,.13,1.59,2.96][slot],"overtake":0.0})
		riders.append(entry)
		v.position += int(entry.s > 0.0)

func _profile() -> void:
	# Curva de frenagem contínua, fechada sobre a emenda do circuito.
	var n: int = track.length
	_target.resize(n)
	var top: float = [30.0,30.0,33.0,29.0][track.stage]
	for i in n:
		var p: Dictionary = track.sample(i)
		_target[i] = minf(top*top,GRIP[p.surface]*.68 / maxf(absf(p.curve),.0005))
	for ramp: Array in track.ramps:
		for x in range(int(ramp[0])-6,int(ramp[0])+7):
			var i := posmod(x,n)
			_target[i] = minf(_target[i],pow(float(ramp[1])/3.6,2))
	for k in range(n+95,-1,-1):
		var i := k%n
		_target[i] = minf(_target[i],_target[(i+1)%n]+12.5)
	for i in n:
		_target[i] = sqrt(_target[i])

func safe_speed(s: float) -> float:
	# A assistência usa a previsão de curvas e saltos com uma margem para
	# reação. Não escreve no guidão, na posição ou na velocidade da moto.
	var index := posmod(roundi(s),track.length)
	var approach := minf(_target[index],_target[(index+5)%track.length])
	return minf(27.8,.909*approach)

func _lane(a: Dictionary, player: Dictionary, ds: float, dt: float) -> float:
	var i := posmod(roundi(a.s),track.length)
	var ahead: Dictionary = track.line[(i+10)%track.length]
	var line := clampf(ahead.curve*37.,-1.26,1.26)
	var wander := sin(a.s*.043+a.seed)*.61 + sin(a.s*.028+a.seed*2.7)*.37
	var wanted := lerpf(a.path,a.lane*.83+line*.61+wander,smoothstep(4.,34.,a.s))
	var limit: float = ahead.halfWidth-1.03
	var max_speed := 38.0
	# Escolhe o lado de passagem antes do alcance. O piloto local tem prioridade.
	for other in riders:
		if other.id == a.id or not other.active:
			continue
		var gap: float = other.s-a.s
		if gap < -2.6 or gap > 13.0:
			continue
		var side: float = a.d-other.d
		var strength := 1.-smoothstep(2.9,11.6,absf(gap))
		if absf(side)<1.68 and strength>0.:
			var away := signf(side) if absf(side)>.025 else signf(a.lane-other.lane)
			wanted += away*(1.88-absf(side))*strength*1.33
			if gap > 0. and gap < 4.4 and absf(side)<1.12:
				max_speed = minf(max_speed,other.speed+1.9*(gap-2.95))
	if not player.is_empty():
		var gap: float = ds-a.s
		var side: float = a.d-player.d
		if gap > -4.1 and gap < 17.0:
			var away := signf(side)
			if absf(side)<.08:
				away = -1. if a.lane<0.0 else 1.
			if absf(player.d)>limit-1.55 and absf(side)<1.7:
				away = -signf(player.d)
			var margin := 1.54 + minf(.74,absf(player.lean))
			if absf(side)<margin or absf(wanted-player.d)<margin:
				var alt: float = player.d+away*(margin+.32)
				if (wanted-alt)*away < 0.:
					wanted = lerpf(wanted,alt,1.-smoothstep(3.,15.,absf(gap)))
				if gap>0. and gap<5. and absf(side)<1.18:
					max_speed = minf(max_speed,player.speed+2.5*(gap-3.1))
	a.overtake = clampf(wanted,-limit,limit)
	var lateral := clampf((a.overtake-a.d)*2.35,-3.3,3.3)
	if a.air:
		lateral = a.lateral
	lateral *= smoothstep(.6,5.,a.speed)
	a.lateral = move_toward(a.lateral,lateral,dt*8.6)
	a.d = clampf(a.d + dt*a.lateral,-limit,limit)
	return maxf(0.,max_speed)

func _advance(a: Dictionary, dt: float, player: Dictionary, ds: float) -> void:
	if not a.active or _clock < a.launch:
		return
	var limit := _lane(a,player,ds,dt)
	var i := posmod(int(a.s+2.+a.speed*.12),track.length)
	var p: Dictionary = track.line[i]
	var rhythm: float = 1. + .042*sin(a.s*.027+a.seed) + .027*sin(_clock*.86+a.seed*2.14)
	var target := minf(limit,_target[i]*a.pace*rhythm)
	var drive: float = clampf(8.55-.0105*a.speed*a.speed,1.45,8.55)*(.69+.31*a.pace)
	drive -= clampf(p.pitch*6.,-1.4,2.85)
	if a.air:
		drive = .04
	var accel: float = drive if target>a.speed else (1.0 if a.air else 12.3)
	a.speed = move_toward(a.speed,target,dt*accel)
	var before: float = a.s
	a.s += a.speed*dt/clampf(1.-a.d*p.curve,.83,1.17)
	if before<track.length and a.s>=track.length:
		a.time = _clock - dt*(a.s-track.length)/maxf(.001,a.s-before)
	if a.s>track.length+63.:
		a.active = false
		return
	# Rodas sobre dois apoios e trajetória balística além da crista da rampa.
	var front: Dictionary = track.sample(a.s+.74,a.d)
	var rear: Dictionary = track.sample(a.s-.74,a.d)
	var y: float = (front.y+rear.y)*.5
	var old_y: float = a.y
	var grade := atan2(front.y-rear.y,1.48)
	var vy: float = a.vy - 9.81*dt
	var high: float = old_y+vy*dt
	a.air = high-y>.052
	a.y = maxf(high,y)
	a.vy = clampf((a.y-old_y)/dt,-12.,9.)
	var attitude := grade if not a.air else clampf(atan2(vy,maxf(a.speed,5.))*.64,-.29,.32)
	a.pitch = lerp_angle(a.pitch,attitude,1.-exp(-dt*(5. if a.air else 20.)))
	var pos: Dictionary = track.sample(a.s,a.d)
	a.x = pos.x
	a.z = pos.z
	var heading: float = pos.yaw+atan2(a.lateral,maxf(5.,a.speed))
	var lean := clampf(atan2(pos.curve*a.speed*a.speed,9.81)*.78,-.72,.72)
	a.yaw = lerp_angle(a.yaw,heading,1.-exp(-dt*18.))
	a.lean = lerpf(a.lean,lean if not a.air else 0.,1.-exp(-dt*7.))

func _nudge(a: Dictionary, amount: float) -> void:
	var limit: float = track.line[posmod(roundi(a.s),track.length)].halfWidth-.48
	var to := clampf(a.d+amount,-limit,limit)
	if absf(to-a.d)<.000001:
		return
	a.d = to
	if a.lateral*amount<0.:
		a.lateral *= .47
	var p: Dictionary = track.sample(a.s,to)
	a.x = p.x
	a.z = p.z
	if not a.air:
		a.y = maxf(p.y-.035,a.y)

func _space(player: Dictionary, ds: float) -> void:
	# Cápsulas laterais limitam o contato entre guidões. A moto local mantém
	# o comando da trajetória mesmo durante um toque ou uma reposição.
	for repeat in 3:
		var touched := false
		for a: Dictionary in riders:
			if not a.active:
				continue
			if not player.is_empty() and absf(ds-a.s)<2.58 and absf(player.d-a.d)<1.33:
				var sep := (1.22+.14*absf(player.lean))*sqrt(maxf(0.,1.-pow((ds-a.s)/2.58,2.)))
				var sign_d := signf(a.d-player.d) if absf(a.d-player.d)>.001 else signf(a.lane)
				if absf(player.d)>track.line[posmod(roundi(a.s),track.length)].halfWidth-1.6:
					sign_d = -signf(player.d)
				var difference: float = sep-(a.d-player.d)*sign_d
				if difference>0.:
					_nudge(a,difference*sign_d)
					touched = true
			for b: Dictionary in riders:
				if not b.active or a.id>=b.id or absf(a.s-b.s)>=2.43 or absf(a.d-b.d)>1.04:
					continue
				var delta := 1.03*sqrt(maxf(0.,1.-pow((a.s-b.s)/2.43,2.)))-absf(a.d-b.d)
				if delta>0.:
					var direction := signf(a.d-b.d) if absf(a.d-b.d)>.001 else signf(a.lane-b.lane)
					_nudge(a,delta*.51*direction)
					_nudge(b,-delta*.51*direction)
					touched = true
		if not touched:
			return

func step(v: Dictionary, dt: float) -> void:
	if not v.grid:
		return
	_clock += dt
	var distance: float = v.progress*track.length
	v.position = 1
	for a: Dictionary in riders:
		_advance(a,dt,v.ride,distance)
		if a.time>0.0 or a.s > distance:
			v.position += 1
	_space(v.ride,distance)

func finish(elapsed: float) -> Array:
	# Completa os metros finais dos demais pilotos sem alterar a imagem
	# congelada na bandeirada e sem sortear posições ou tempos.
	var saved := riders
	var end_clock := _clock
	riders = riders.duplicate(true)
	var times := [elapsed]
	for k in 4200:
		var done := true
		_clock += 1./30.
		for a: Dictionary in riders:
			if a.time<0.0:
				done = false
			_advance(a,1./30.,{},0.)
		_space({},0.)
		if done:
			break
	for a: Dictionary in riders:
		times.append(a.time if a.time>0. else _clock+maxf(0.,track.length-a.s)/maxf(a.speed,7.))
	riders = saved
	_clock = end_clock
	return times