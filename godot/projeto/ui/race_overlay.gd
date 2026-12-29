extends RefCounted
## Speed, race time and route. Track data is sampled once, the marker uses the real pose.
const RaceSkin = preload("res://ui/race_skin.gd")
const SURFACES = {"soil":"TERRA","gravel":"CASCALHO","mud":"LAMA","water":"POÇA"}
const Season := preload("res://rivals/season.gd")
var ramps: Array
const MILK = RaceSkin.CREAM
const POP = RaceSkin.ORANGE
const INK = RaceSkin.INK
var p: RaceSkin
var _track_points := PackedVector2Array()
var _markers := PackedVector2Array()
var _segments := PackedFloat32Array()
var _map_center := Vector2.ZERO
var _scale := 1.0
var _count := ""
var _count_age := 0.0
var _fade := 0.0
var _first := 0.0
var _mode := ""
var _turns := 0

func _init(paint: RaceSkin,track) -> void:
	p = paint
	ramps = track.ramps
	var n := int(track.length)
	var bounds := Rect2(Vector2.ZERO,Vector2.ZERO)
	for s in range(0,n,4):
		var sample: Dictionary = track.sample(float(s))
		var pos := Vector2(sample.x,sample.z)
		if _track_points.is_empty():
			bounds.position = pos
		bounds = bounds.expand(pos)
		_track_points.append(pos)
	_scale = minf(180 / maxf(bounds.size.x,.001),170 / maxf(bounds.size.y,.001))
	_map_center = bounds.get_center()
	for i in _track_points.size():
		_track_points[i] = _project(_track_points[i])
	_track_points.append(_track_points[0])
	for marker in track.checkpoints:
		var sample: Dictionary = track.sample(float(marker))
		_markers.append(_project(Vector2(sample.x,sample.z)))
		_segments.append(float(marker)/n)
	_turns = _markers.size()

func _project(point: Vector2) -> Vector2:
	return Vector2(1766,138) + (point - _map_center) * _scale

func update(v: Dictionary, dt: float) -> void:
	var next := ""
	if v.phase == "countdown":
		next = str(maxi(1, ceili(float(v.remaining))))
	elif v.phase == "running" and v.elapsed < .75:
		next = "VAI!"
	if next != _count:
		_count = next
		_count_age = 0.0
	else:
		_count_age += dt
	if v.phase == "crash" and _mode != "crash":
		_first = maxf(.02,float(v.remaining))
	_mode = v.phase
	if v.phase == "crash" and v.remaining < .22:
		_fade = move_toward(_fade,1,dt*5.3)
	else:
		_fade = move_toward(_fade,0,dt*4.4)

func telemetry(v: Dictionary) -> Dictionary:
	var r: Dictionary = v.ride
	return {
		"speed":roundi(absf(float(r.speed))*3.6),"gear":int(r.gear),"rpm":roundi(float(r.rpm)),
		"checkpoint":mini(v.checkpoint+1,_turns),"elapsed":RaceSkin.clock(v.elapsed),
		"total":RaceSkin.clock(v.elapsed),"best":RaceSkin.clock(v.best),
		"progress":clampf(v.progress,0,1),
		"position":v.get("position",1), "stage":v.get("stage",0),
	}

func render(c: CanvasItem,v: Dictionary) -> void:
	var info := telemetry(v)
	# The outer corners get local shading only. The centre stays open for the road.
	RaceSkin.gradient(c,Rect2(0,0,1920,245),Color("#03081054"),Color("#03081000"),false)
	RaceSkin.gradient(c,Rect2(0,878,1920,202),Color("#080a0d00"),Color("#080a0d50"),false)
	if v.phase == "crash":
		c.draw_rect(Rect2(0,0,1920,1080),Color("#51190963"))
	if _fade > 0:
		c.draw_rect(Rect2(0,0,1920,1080),Color(.04,.05,.06,.88 * _fade))
	if v.get("grid",false):
		_grid_info(c,v,info)
	else:
		_time_box(c,v,info)
	_route(c,v)
	_speed(c,v,info)
	if v.phase != "crash":
		_guidance(c,v)
	else:
		_recover(c,v)
	if not _count.is_empty():
		_countdown(c)
	_hints(c,v)

func _hints(c: CanvasItem,v: Dictionary) -> void:
	if v.phase == "countdown" or (v.phase == "running" and v.elapsed<10. and v.ride.speed<.15):
		var labels := [["RT","Acelerar"],["LT","Frear"],["LS","Virar"]] if v.gamepad else [["W","Acelerar"],["S","Frear"],["A D","Virar"]]
		var x := 649.
		p.plate(c,Rect2(618.,965.,685.,72.),Color("#08090ac2"),13.)
		for hint: Array in labels:
			x += p.keycap(c,Vector2(x,1000.),hint[0],false,17)+10.
			p.write(c,Vector2(x,1000.),hint[1],p.bold,23)
			x += p.width(hint[1],p.bold,23)+30.
		p.symbol(c,"brake",Vector2(x+14.,1000.),26.,RaceSkin.BRIGHT if v.get("assist",false) else MILK)
		p.write(c,Vector2(x+39.,1000.),"Assistido" if v.get("assist",false) else "Manual",p.bold,21)
	elif v.phase=="running" and (v.get("assist_note",0.)>0. or v.get("braking",false)):
		var on: bool = v.get("assist",false)
		p.plate(c,Rect2(1533.,815.,343.,53.),Color("#111317e2"),10.)
		p.symbol(c,"brake",Vector2(1568.,842.),26.,POP)
		p.write(c,Vector2(1593.,841.),"FREIO ASSISTIDO" if on else "FREIO MANUAL",p.tracking,17)

func _grid_info(c: CanvasItem,v: Dictionary,info: Dictionary) -> void:
	var shade := Color("#08070688")
	var corners := PackedVector2Array([Vector2.ZERO,Vector2(780,0),Vector2(780,474),Vector2(0,474)])
	c.draw_polygon(corners,PackedColorArray([shade,Color.TRANSPARENT,Color.TRANSPARENT,Color.TRANSPARENT]))
	p.strip(c,Rect2(41,28,183,121))
	p.write(c,Vector2(76,86),str(info.position),p.display,89,INK,0,false)
	p.write(c,Vector2(133,99),"/ 6",p.display,37,INK,0,false)
	var label := "ETAPA  %02d / 04" % [v.stage+1] if v.championship else "CORRIDA RÁPIDA"
	p.write(c,Vector2(224,59),label,p.tracking,16,MILK)
	p.write(c,Vector2(220,104),info.elapsed,p.display,54)
	c.draw_rect(Rect2(55,160,370,8),Color("#f9f8ef8f"))
	c.draw_rect(Rect2(55,160,370.*info.progress,8),POP)
	for i in range(1,_segments.size()):
		var ax := 55.+_segments[i]*370.
		c.draw_line(Vector2(ax+1.,160.),Vector2(ax-1.,168.),INK,2.9,true)
	var final_gate: bool = info.checkpoint == _turns
	var post := "CHEGADA" if final_gate else "POSTO  %02d / %02d" % [info.checkpoint,_turns]
	p.write(c,Vector2(55,198),post,p.mono,20)
	p.write(c,Vector2(424,198),"%d m" % maxi(0,roundi(v.distance)),p.mono,20,MILK,1.)
	if v.phase=="running" and v.split>0 and v.elapsed-v.splitAt<2.48:
		p.plate(c,Rect2(48.,220.,333.,48.),Color("#090d10ed"),9.)
		p.write(c,Vector2(65,244),"SETOR %02d    %s" % [v.checkpoint,RaceSkin.clock(v.split)],p.mono,19,Color("#ffd692"))
	elif v.phase=="countdown":
		p.write(c,Vector2(54,243),Season.TITLES[v.stage].to_upper(),p.display,32,MILK)

func _time_box(c: CanvasItem,v: Dictionary,info: Dictionary) -> void:
	p.plate(c,Rect2(49,45,64,56),POP,12)
	p.symbol(c,"timer",Vector2(81,73),35,INK)
	p.write(c,Vector2(111,73),info.elapsed,p.display,61)
	var top := 123.0
	if v.best > 0:
		p.write(c,Vector2(113,122),"RECORDE  " + info.best,p.mono,16)
		top += 28
	var line := Rect2(54,top,316,8)
	c.draw_rect(line,Color("#f9f8ef8f"))
	c.draw_rect(Rect2(line.position, Vector2(line.size.x*info.progress,8)),POP)
	for i in range(1,_segments.size()):
		var ax := 54.0 + _segments[i]*316
		c.draw_line(Vector2(ax+1,top),Vector2(ax-1,top+8),INK,3,true)
	var final_gate: bool = info.checkpoint == _turns
	var offset := 151 if final_gate else 121
	p.write(c,Vector2(54,top+31),"CHEGADA" if final_gate else "POSTO",p.mono,18)
	p.write(c,Vector2(offset,top+31),"%02d" % info.checkpoint,p.mono,20,RaceSkin.BRIGHT)
	p.write(c,Vector2(offset+25,top+31),"/%02d" % _turns,p.mono,18)
	p.write(c,Vector2(370,top+31),"%d m" % maxi(0,roundi(v.distance)),p.mono,19,MILK,1)
	if v.phase == "running" and v.split >= 0 and v.elapsed - v.splitAt <= 3.0:
		p.plate(c,Rect2(52,top+58,281,45),RaceSkin.STONE,9)
		p.plate(c,Rect2(52,top+58,15,45),POP,9)
		p.symbol(c,"check",Vector2(90,top+80),23,RaceSkin.BRIGHT)
		p.write(c,Vector2(110,top+80),"SETOR %02d  %s" % [v.checkpoint,RaceSkin.clock(v.split)],p.mono,17)

func _speed(c: CanvasItem,v: Dictionary,info: Dictionary) -> void:
	p.plate(c,Rect2(1540,895,89,83),POP,17)
	p.write(c,Vector2(1586,924),str(info.gear) if info.gear else "N",p.display,60,INK,.5,false)
	p.write(c,Vector2(1581,964),"MARCHA",p.bold,13,INK,.5,false)
	p.write(c,Vector2(1802,936),str(info.speed),p.display,104,MILK,1)
	p.write(c,Vector2(1866,960),"km/h",p.display,27,MILK,1)
	var revs: float = clampf(info.rpm / 13200.0,0,1)
	for i in 20:
		var left: float = 1548 + 15.88 * i
		var block := Rect2(left,990,17.2,14)
		p.plate(c,block,Color("#fff9e977"),3.6)
		var f := clampf(revs * 20 - i,0,1)
		if f > 0:
			block.size.x = maxf(4.0,17.2 * f)
			p.plate(c,block,Color("#ff3520") if info.rpm > 11600 else POP,3.6)
	var r: Dictionary = v.ride
	p.symbol(c,"jump" if r.airborne else "wheels",Vector2(1559,1025),20)
	var floor_label: String = SURFACES.get(r.surface,"TERRA")
	if r.surface=="soil" and v.get("stage",0)==2:
		floor_label="AREIA"
	p.write(c,Vector2(1580,1025),"NO AR" if r.airborne else floor_label,p.mono,17)
	p.write(c,Vector2(1866,1025),"%d RPM" % info.rpm,p.mono,17,MILK,1)

func _guidance(c: CanvasItem,v: Dictionary) -> void:
	var last: bool = v.checkpoint+1 >= _turns and (v.distance < v.turnDistance or v.distance <= 55)
	var direction := "flag" if last else ("straight" if absf(v.turn) < .09 else "corner")
	var distance := roundi(v.distance if last else v.turnDistance)
	var label := "%d m" % distance if distance > 0 or last else ("Siga" if direction == "straight" else "Agora")
	p.plate(c,Rect2(862,44,196,59),Color("#101518e9"),11)
	p.plate(c,Rect2(862,44,77,59),POP,11)
	p.symbol(c,direction,Vector2(900,73),35,INK,direction=="corner" and v.turn < 0)
	p.write(c,Vector2(992,73),label,p.display,34,MILK,.5,false)
	if v.phase != "running":
		return
	for zone: Array in ramps:
		var ahead: float = zone[0] - v.ride.s
		if ahead < 0 or ahead > 48:
			continue
		var too_fast: bool = v.ride.speed*3.6 > zone[1] + 2
		var color := INK if too_fast else MILK
		p.plate(c,Rect2(887,111,146,40),Color("#ffc355") if too_fast else RaceSkin.STONE,7)
		p.symbol(c,"jump",Vector2(916,131),23,color)
		p.write(c,Vector2(941,131),"%d km/h" % zone[1],p.mono,17,color,0,false)
		break

func _route(c: CanvasItem,v: Dictionary) -> void:
	c.draw_polyline(_track_points,Color("#060a0fd8"),9,true)
	c.draw_polyline(_track_points,MILK,3.7,true)
	var cut := clampi(roundi(v.progress * (_track_points.size()-1)),0,_track_points.size()-1)
	if cut > 0:
		c.draw_polyline(_track_points.slice(0,cut+1),POP,5.8,true)
	for i in _markers.size():
		var next: bool = (v.checkpoint + 1) % _turns == i
		var done: bool = i > 0 and i <= v.checkpoint
		var pos := _markers[i]
		c.draw_circle(pos,7 if next else 5,MILK if next else INK,true,-1,true)
		c.draw_circle(pos,5 if next else 3,POP if next or done else MILK,true,-1,true)
	var start := _markers[0]
	c.draw_line(start-Vector2(0,6),start-Vector2(0,23),MILK,2,true)
	c.draw_rect(Rect2(start-Vector2(0,23),Vector2(16,12)),INK)
	c.draw_rect(Rect2(start-Vector2(0,23),Vector2(8,6)),MILK)
	c.draw_rect(Rect2(start+Vector2(8,-17),Vector2(8,6)),MILK)
	c.draw_rect(Rect2(start-Vector2(0,23),Vector2(16,12)),MILK,false,1)
	var r: Dictionary = v.ride
	if v.get("grid",false):
		for rider: Dictionary in v.rivals:
			if rider.time>=0. or not rider.active:
				continue
			var competitor := _project(Vector2(rider.x,rider.z))
			c.draw_circle(competitor,6.8,INK,true,-1,true)
			c.draw_circle(competitor,4.8,rider.color,true,-1,true)
	var player := _project(Vector2(r.x,r.z))
	c.draw_set_transform(player,float(r.yaw))
	var arrow := PackedVector2Array([Vector2(0,-12),Vector2(9,9),Vector2(0,6),Vector2(-9,9),Vector2(0,-12)])
	c.draw_polyline(arrow,INK,5,true)
	c.draw_colored_polygon(arrow.slice(0,4),POP)
	c.draw_polyline(arrow,MILK,2.4,true)
	c.draw_set_transform(Vector2.ZERO)

func _recover(c: CanvasItem,v: Dictionary) -> void:
	p.symbol(c,"alert",Vector2(786,409),90,POP)
	p.write(c,Vector2(861,402),"QUEDA",p.display,132)
	var line := "VOLTANDO AO POSTO %02d" % v.checkpoint if v.checkpoint else "VOLTANDO À LARGADA"
	p.write(c,Vector2(960,504),line,p.tracking,20,MILK,.5)
	c.draw_rect(Rect2(814,538,292,5),Color("#fff8ed61"))
	c.draw_rect(Rect2(814,538,292*clampf(1-v.remaining/_first,0,1),5),POP)

func _countdown(c: CanvasItem) -> void:
	var ready := _count == "VAI!"
	var pulse: float = 1.0 + .27 * pow(1.0-clampf(_count_age/.185,0,1),3)
	var px := roundi((156 if ready else 204) * pulse)
	var color := POP if ready else MILK
	var centre := Vector2(960,418)
	var pos := centre + Vector2(-p.width(_count,p.display,px)*.5,px*.344)
	c.draw_string_outline(p.display,pos,_count,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("#0710168f"))
	p.write(c,centre,_count,p.display,px,color,.5)
	var base := p.width(_count,p.display,px) + 8
	p.plate(c,Rect2(952 - base*.5,516,base,10),MILK if ready else POP,4)