extends RefCounted
## As fotografias saem de tools/cartoes.gd. As linhas do mapa vêm dos mesmos
## metros usados pelo cronômetro, sem uma segunda versão manual dos traçados.
const Circuit := preload("res://track/circuit.gd")
const RaceSkin := preload("res://ui/race_skin.gd")
var images: Dictionary = {}
var routes: Dictionary = {}
var last := -1
var previous := -1
var age := 0.0

func select(index: int) -> void:
	if index == last:
		return
	if not images.has(index):
		var path := "res://ui/pistas/pista%d.webp" % index
		if ResourceLoader.exists(path):
			images[index] = load(path)
	if not routes.has(index):
		var track := Circuit.new(index)
		var line := PackedVector2Array()
		var bounds := Rect2(Vector2.ZERO,Vector2.ZERO)
		for i in range(0,track.length,3):
			var pt: Dictionary = track.line[i]
			var pos := Vector2(pt.x,pt.z)
			bounds = bounds.expand(pos)
			line.append(pos)
		var center := bounds.get_center()
		var scale := minf(258./bounds.size.x,195./bounds.size.y)
		for k in line.size():
			line[k] = (line[k]-center)*scale
		line.append(line[0])
		routes[index] = line
	previous = last
	last = index
	age = 0.

func background(c: CanvasItem, index: int) -> void:
	select(index)
	var frame := Rect2(0,0,1920,1080)
	var blend := smoothstep(0.,.23,age)
	if blend<1. and images.has(previous):
		c.draw_texture_rect(images[previous],frame,false)
	if images.has(last):
		var drift := 1.018+.017*sin(age*.31)
		var pos := Vector2(960,540)*(1.-drift) + Vector2(6.*sin(age*.24),2.*sin(age*.34))
		var alpha := blend if images.has(previous) else 1.
		c.draw_texture_rect(images[last],Rect2(pos,frame.size*drift),false,Color(1.,1.,1.,alpha))

func outline(c: CanvasItem, center: Vector2, index: int, factor := 1.) -> void:
	if not routes.has(index):
		select(index)
	var pts: PackedVector2Array = routes[index]
	c.draw_set_transform(center,0.,Vector2(factor,factor))
	c.draw_polyline(pts,Color("#050709a3"),12,true)
	c.draw_polyline(pts,RaceSkin.CREAM,5.7,true)
	c.draw_polyline(pts.slice(0,mini(19,pts.size())),RaceSkin.ORANGE,6.7,true)
	var post := pts[0]
	c.draw_circle(post,11.,RaceSkin.INK,true,-1,true)
	c.draw_circle(post,8.5,RaceSkin.ORANGE,true,-1,true)
	c.draw_circle(post,3.2,RaceSkin.CREAM,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)