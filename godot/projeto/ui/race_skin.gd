extends RefCounted
## Shared type, texture and canvas primitives for the in-game menus and HUD.
const Icons = preload("res://ui/race_icons.gd")
const CREAM = Color("#fff9e9")
const ORANGE = Color("#ff581b")
const BRIGHT = Color("#ff773c")
const INK = Color("#111518")
const MUTED = Color("#c4cbcb")
const RULE = Color("#f7f4ef36")
const STONE = Color("#152024e9")
const SHADE = Color("#010509d0")

var display: Font
var body: Font
var bold: Font
var mono: Font
var tracking: FontVariation
var logo: Texture2D
var brush: Texture2D = preload("res://ui/tinta.png")
var icons: Dictionary
var rubber: Texture2D
var theme := Theme.new()
var glass: StyleBoxFlat
var key_outline: StyleBoxFlat
var key_fill: StyleBoxFlat
var highlight: StyleBoxFlat

func _init() -> void:
	display = load("res://ui/display.ttf")
	body = load("res://ui/body.ttf")
	bold = load("res://ui/bold.ttf")
	mono = load("res://ui/mono.ttf")
	logo = _ink_logo(load("res://ui/logo.svg"))
	icons = Icons.build()
	tracking = FontVariation.new()
	tracking.base_font = mono
	tracking.spacing_glyph = 2
	glass = box(Color("#101618dd"), RULE, 1, 4)
	key_outline = box(Color("#090e15bb"), Color("#fff9e9b3"), 1, 4)
	key_fill = box(Color("#eff2e9"), INK, 1, 4)
	highlight = box(Color.TRANSPARENT, CREAM, 2, 4)
	rubber = _paint()
	theme.default_font = bold
	theme.default_font_size = 20
	for style: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		theme.set_stylebox(style, "Button", StyleBoxEmpty.new())
	for property: String in ["font_color", "font_hover_color", "font_hover_pressed_color", "font_disabled_color", "font_focus_color", "font_pressed_color"]:
		theme.set_color(property, "Button", Color.TRANSPARENT)
	theme.set_stylebox("slider", "HSlider", box(Color("#e9ebf03c"), Color.TRANSPARENT, 0, 2, 4))
	theme.set_stylebox("grabber_area", "HSlider", box(ORANGE, Color.TRANSPARENT, 0, 2, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(BRIGHT, Color.TRANSPARENT, 0, 2, 4))
	theme.set_icon("grabber", "HSlider", _handle(CREAM))
	theme.set_icon("grabber_highlight", "HSlider", _handle(ORANGE))
	theme.set_color("font_color","TooltipLabel",CREAM)
	theme.set_stylebox("panel","TooltipPanel",box(INK,RULE,1,3,8))

static func box(bg: Color, rim: Color, line: int, corners: int, margin: float = 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = rim
	style.set_border_width_all(line)
	style.set_corner_radius_all(corners)
	style.set_content_margin_all(margin)
	return style

static func _handle(color: Color) -> ImageTexture:
	var image := Image.create(15, 25, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)

static func _ink_logo(source: Texture2D) -> Texture2D:
	# Worn ink, matching the alpha mask applied to the web edition's wordmark.
	if DisplayServer.get_name() == "headless":
		return source
	var image := source.get_image()
	if image == null or image.is_empty():
		return source
	if image.is_compressed() and image.decompress() != OK:
		return source
	var ink := RandomNumberGenerator.new()
	ink.seed = 27
	var size := image.get_size()
	for i in roundi(size.x * size.y * .022):
		var x := ink.randi_range(1,size.x - 2)
		var y := ink.randi_range(1,size.y - 2)
		for j in (2 if ink.randf() < .45 else 1):
			var pixel := image.get_pixel(x,y+j)
			pixel.a *= ink.randf_range(.03,.83)
			image.set_pixel(x,y+j,pixel)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _paint() -> ImageTexture:
	# Light speckling and transfer marks in the same direction as the skewed plates.
	var texture := Image.create(416, 96, false, Image.FORMAT_RGBA8)
	var ink := RandomNumberGenerator.new()
	ink.seed = 27
	for y in 96:
		for x in 416:
			var v := 1.0 - .07 * y / 96.0
			if (x + y / 5) % 8 < 2:
				v -= maxf(0.0, (x - 205) / 245.0) * .08
			if ink.randf() < .03:
				v -= ink.randf_range(.07,.5)
			texture.set_pixel(x,y,Color(v,v,v))
	texture.generate_mipmaps()
	return ImageTexture.create_from_image(texture)

func symbol(c: CanvasItem, key: String, center: Vector2, side: float, color: Color = CREAM, mirror: bool = false) -> void:
	if not icons.has(key):
		return
	var extent := Vector2(side, side)
	if mirror:
		c.draw_set_transform(center, 0.0, Vector2(-1,1))
		c.draw_texture_rect(icons[key], Rect2(-extent * .5, extent), false, color)
		c.draw_set_transform(Vector2.ZERO)
	else:
		c.draw_texture_rect(icons[key], Rect2(center - extent * .5, extent), false, color)

func width(value: String, font: Font, px: int) -> float:
	return font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

# The anchor is the centre of capital letters. Align 0 = left, 0.5 = middle, 1 = right.
func write(c: CanvasItem, at: Vector2, value: String, font: Font, px: int, color: Color = CREAM, align: float = 0.0, shadow: bool = true) -> void:
	var p := at
	if align != 0.0:
		p.x -= width(value,font,px) * align
	p.y += px * (.344 if font != mono and font != tracking else .35)
	p = p.round()
	if shadow:
		c.draw_string(font,p + Vector2(0,2),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,SHADE)
	c.draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func paragraph(c: CanvasItem, at: Vector2, value: String, max_width: float, px: int = 22) -> void:
	var line := ""
	var y := at.y
	for word: String in value.split(" ", false):
		var joined := word if line.is_empty() else line + " " + word
		if not line.is_empty() and width(joined,body,px) > max_width:
			write(c,Vector2(at.x,y),line,body,px,MUTED,0,false)
			y += px * 1.38
			line = word
		else:
			line = joined
	if not line.is_empty():
		write(c,Vector2(at.x,y),line,body,px,MUTED,0,false)

func plate(c: CanvasItem, rect: Rect2, ink: Color, slant: float = 11.0, painted: bool = false) -> void:
	var corners := PackedVector2Array([
		rect.position + Vector2(slant,0), Vector2(rect.end.x,rect.position.y),
		rect.end - Vector2(slant,0), Vector2(rect.position.x,rect.end.y)])
	if painted:
		c.draw_colored_polygon(corners, ink, PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]), rubber)
	else:
		c.draw_colored_polygon(corners,ink)

func strip(c: CanvasItem, rect: Rect2, color: Color = ORANGE, reverse := false) -> void:
	if reverse:
		c.draw_set_transform(rect.get_center(), PI)
		c.draw_texture_rect(brush,Rect2(-rect.size*.5,rect.size),false,color)
		c.draw_set_transform(Vector2.ZERO)
	else:
		c.draw_texture_rect(brush,rect,false,color)

func divider(c: CanvasItem, x: float, end_x: float, y: float, alpha := .24) -> void:
	gradient(c,Rect2(x,y,end_x-x,1.5),Color(CREAM,alpha),Color(CREAM,.025))

func lettering(c: CanvasItem, pos: Vector2, wide: float, tilt: float = -.035) -> void:
	c.draw_set_transform(pos,tilt)
	var rect := Rect2(0.,0.,wide,wide*.169)
	c.draw_texture_rect(logo,Rect2(4.,6.,rect.size.x,rect.size.y),false,Color("#080908b3"))
	c.draw_texture_rect(logo,rect,false)
	c.draw_set_transform(Vector2.ZERO)

func kicker(c: CanvasItem, pos: Vector2, value: String, px: int = 20) -> void:
	plate(c,Rect2(pos.x,pos.y-10,21,20),ORANGE,5)
	plate(c,Rect2(pos.x+20,pos.y-10,16,20),ORANGE,5)
	plate(c,Rect2(pos.x+35,pos.y-10,11,20),ORANGE,5)
	write(c,pos + Vector2(60,0),value.to_upper(),tracking,px)

func keycap(c: CanvasItem, pos: Vector2, key: String, light: bool = false, px: int = 16) -> float:
	var w := maxf(30.0,width(key,mono,px) + 16)
	var h := float(px + 13)
	var rect := Rect2(pos.x,pos.y - h * .5,w,h)
	c.draw_style_box(key_fill if light else key_outline,rect)
	c.draw_line(Vector2(rect.position.x+3,rect.end.y-3),rect.end-Vector2(3,3),Color("#00000033") if light else Color("#ffffff44"),1.5)
	write(c,Vector2(pos.x + w*.5,pos.y-1),key,mono,px,INK if light else CREAM,.5,false)
	return w

static func gradient(c: CanvasItem, area: Rect2, start: Color, end: Color, horizontal: bool = true) -> void:
	var box_points := PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
	var colors := PackedColorArray([start,end if horizontal else start,end,start if horizontal else end])
	c.draw_polygon(box_points,colors)

static func clock(seconds: float) -> String:
	if seconds < 0:
		return "—"
	var ms := roundi(seconds * 1000.0)
	return "%02d:%02d.%03d" % [ms/60000, (ms/1000) % 60, ms % 1000]