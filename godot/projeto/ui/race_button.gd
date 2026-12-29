extends Button
## Cada área de ação continua sendo um botão nativo com foco e acessibilidade.
## As transições deslocam só a tinta e as letras. A área de clique fica parada.
const RaceSkin = preload("res://ui/race_skin.gd")

var palette: RaceSkin
var role := ""
var visual := ""
var caption := ""
var key := ""
var selected := false
var highlight_focus := false
var _amount := 0.0
var _pressed := 0.0
var _cached := false
var _held := false
const ROWS := ["main","minor","course","act","aux","level"]

func configure(paint: RaceSkin, style: String, glyph: String, title: String, shortcut_name: String = "") -> void:
	palette = paint
	role = style
	visual = glyph
	key = shortcut_name
	caption = title
	text = title
	accessibility_name = title
	clip_text = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_STOP
	flat = true
	set_process(role in ROWS)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func update_caption(title: String, glyph: String, shortcut_name: String, active: bool = false) -> void:
	if caption == title and visual == glyph and selected == active and key == shortcut_name:
		return
	caption = title
	text = title
	accessibility_name = title
	visual = glyph
	key = shortcut_name
	selected = active
	queue_redraw()

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		_cached = false
		return
	var active := has_focus() and not disabled
	var target := 1.0 if active else 0.0
	var press := 1.0 if is_pressed() else 0.0
	if _cached and is_equal_approx(_amount,target) and is_equal_approx(_pressed,press):
		return
	_amount = move_toward(_amount,target,dt*8.4) if _cached else target
	_pressed = move_toward(_pressed,press,dt*16.)
	_cached = true
	queue_redraw()

func _row() -> void:
	var p := palette
	var cy := size.y*.5
	var k := 1.-pow(1.-_amount,3.)
	var left := 21.+k*16.+_pressed*7.
	var strong := role == "main" or role == "course"
	var dim := role == "minor" or role == "aux"
	var active := has_focus() and not disabled
	var ink := RaceSkin.CREAM if not dim else Color("#f1efe8")
	var px := 55 if strong else 39
	if role == "act":
		left = 43.+_pressed*7.
		px = 44
		ink = RaceSkin.CREAM
	if role == "level":
		px = 34
		ink = RaceSkin.CREAM
	if role == "course":
		px = 49
	if k>.001:
		var w := minf(size.x+96.,p.width(caption.to_upper(),p.display,px)*1.28 + (276. if role=="course" else 209.))
		if role == "level" or role == "act" or role == "main":
			w = size.x+86.
		var h := size.y*(1.19 if dim else 1.23)
		var stroke := Rect2(-14.-(1.-k)*34.,cy-h*.5,w*(.87+.13*k),h)
		var color := RaceSkin.ORANGE if role!="act" or not active else Color("#ff7129")
		if role == "act" and active and is_hovered():
			color = Color("#ff8a43")
		p.strip(self,Rect2(stroke.position+Vector2(1,4),stroke.size),Color("#030405").lerp(Color.TRANSPARENT,1.-.48*k))
		p.strip(self,stroke,Color(color,k))
		ink = ink.lerp(RaceSkin.INK,clampf((k-.21)*1.38,0.,1.))
	if role == "course":
		p.write(self,Vector2(left,cy),key,p.mono,21,ink,0,k<.5)
		left += 56.
	elif role == "act" and not visual.is_empty():
		p.symbol(self,visual,Vector2(left+13.,cy),33,ink)
		left += 55.
	elif role == "level":
		p.write(self,Vector2(left,cy),"NÍVEL",p.mono,18,ink,0,k<.5)
		var mx := size.x-49.
		p.symbol(self,"arrow",Vector2(mx,cy),27,ink)
		p.symbol(self,"arrow",Vector2(left+103.,cy),27,ink,true)
		left += 141.
	if role == "aux" and not visual.is_empty():
		p.symbol(self,visual,Vector2(left+11.,cy),26,ink)
		left += 41.
	if role == "act":
		px = mini(px,floori(px*(size.x-left-39.)/maxf(1.,p.width(caption.to_upper(),p.display,px))))
	p.write(self,Vector2(left,cy-2.),caption.to_upper(),p.display,px,ink,0,k<.49)
	if role == "main" and active:
		p.symbol(self,"race",Vector2(size.x-68.+k*9.,cy),32,ink)
	if role == "aux" and not key.is_empty():
		p.write(self,Vector2(size.x-21.,cy),key,p.mono,17,ink,1,k<.49)

func _draw() -> void:
	if palette == null:
		return
	if role in ROWS:
		_row()
		return
	var p = palette
	var middle := size * .5
	var rect := Rect2(Vector2.ZERO,size)
	var focused := has_focus() and highlight_focus
	var hot := (is_hovered() or focused) and not disabled
	var ink := RaceSkin.INK if hot else RaceSkin.CREAM
	match role:
		"cta":
			p.plate(self,Rect2(0,6,size.x,size.y),Color("#02040653"),20)
			p.plate(self,rect,RaceSkin.CREAM if hot else RaceSkin.ORANGE,20,true)
			p.symbol(self,visual,Vector2(61,middle.y),37,RaceSkin.INK)
			p.write(self,Vector2(101,middle.y),caption.to_upper(),p.display,43,RaceSkin.INK,0,false)
			p.symbol(self,"race",Vector2(size.x - (48 if hot else 59),middle.y),37,RaceSkin.INK)
		"link":
			var color := RaceSkin.BRIGHT if hot else RaceSkin.CREAM
			p.symbol(self,visual,Vector2(18,middle.y),28,color)
			p.write(self,Vector2(50,middle.y),caption,p.bold,24,color)
			if not key.is_empty():
				var w := maxf(30,p.width(key,p.mono,16)+16)
				p.keycap(self,Vector2(size.x-w-5,middle.y),key)
		"square":
			draw_style_box(p.glass,rect)
			if hot:
				draw_rect(rect,RaceSkin.ORANGE)
			p.symbol(self,visual,middle,minf(size.y * .54,30.0),ink)
		"mode":
			draw_style_box(p.glass,rect)
			if hot:
				draw_rect(rect,RaceSkin.ORANGE)
			p.keycap(self,Vector2(15,middle.y),key,true,15)
			p.write(self,Vector2(57,middle.y),caption,p.bold,20,ink,0,false)
		"quality":
			draw_rect(rect,RaceSkin.ORANGE if selected else Color("#d1e9e315"))
			draw_rect(rect,RaceSkin.CREAM if hot else RaceSkin.RULE,false,2)
			p.write(self,middle,caption,p.bold,23,RaceSkin.INK if selected else RaceSkin.CREAM,.5,false)
		"sound","asset_toggle":
			draw_line(Vector2.ZERO,Vector2(size.x,0),RaceSkin.RULE,1.5)
			draw_line(Vector2(0,size.y),size,RaceSkin.RULE,1.5)
			if hot:
				draw_rect(rect,Color("#ffffff0e"))
			p.symbol(self,visual,Vector2(19,middle.y),28,RaceSkin.BRIGHT if hot else RaceSkin.CREAM)
			p.write(self,Vector2(53,middle.y),caption,p.bold,23,RaceSkin.BRIGHT if hot else RaceSkin.CREAM,0,false)
			if role == "sound":
				var pos := Vector2(size.x-35,middle.y)
				var fill := RaceSkin.ORANGE if selected else Color("#485455")
				draw_line(pos-Vector2(14,0),pos+Vector2(14,0),fill,28)
				draw_circle(pos-Vector2(14,0),14,fill,true,-1,true)
				draw_circle(pos+Vector2(14,0),14,fill,true,-1,true)
				draw_circle(pos+Vector2(14 if selected else -14,0),10,RaceSkin.CREAM,true,-1,true)
				p.write(self,Vector2(size.x-78,middle.y),"Ligado" if selected else "Desligado",p.body,20,RaceSkin.MUTED,1,false)
			else:
				p.keycap(self,Vector2(size.x-40,middle.y),key)
	if focused and role != "cta":
		draw_style_box(p.highlight,rect.grow(3))