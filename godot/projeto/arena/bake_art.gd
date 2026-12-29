extends SceneTree
## Autoria: usa a mesma moto da oficina e o logotipo do jogo para montar o atlas LED.
## Rodar com vídeo e --script res://arena/bake_art.gd. O jogo usa só o atlas salvo.
const Bike := preload("res://bike/bike.gd")
const LOGO := preload("res://ui/logo.svg")
const FACE := preload("res://ui/display.ttf")
const MONO := preload("res://ui/mono.ttf")
const INK := Color("#121821")
const VERM := Color("#fe4916")
const GOLD := Color("#ffb83c")
const IVORY := Color("#fff9e9")
var art: Control
var bike_picture: Texture2D
var atlas: SubViewport

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Bake do atlas requer renderizador 3D.")
		quit(1)
		return
	await process_frame
	var scene := SubViewport.new()
	scene.size = Vector2i(1200,900)
	scene.own_world_3d = true
	scene.transparent_bg = true
	scene.msaa_3d = Viewport.MSAA_4X
	scene.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(scene)
	var photo := Bike.studio_bike(true)
	scene.add_child(photo)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cad5ea")
	env.ambient_light_energy = 1.22
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.environment = env
	camera.set_orthogonal(1.78,.03,30.0)
	camera.look_at_from_position(Vector3(3.9,1.65,-3.0),Vector3(0,.675,.0),Vector3.UP)
	for loc: Vector3 in [Vector3(5,8,-3), Vector3(-4,3,2)]:
		var light := DirectionalLight3D.new()
		light.light_energy = 2.25 if loc.x>0 else 2.8
		light.light_color = Color("#eff9ff") if loc.x>0 else Color("#ffb780")
		scene.add_child(light)
		light.look_at_from_position(loc,Vector3.ZERO)
	for i in 3:
		await RenderingServer.frame_post_draw
	var pict := scene.get_texture().get_image()
	pict.generate_mipmaps()
	bike_picture = ImageTexture.create_from_image(pict)
	scene.queue_free()
	atlas = SubViewport.new()
	atlas.size = Vector2i(2048,2048)
	atlas.disable_3d = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(atlas)
	art = Control.new()
	art.size = atlas.size
	atlas.add_child(art)
	art.draw.connect(paint)
	art.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var printed := atlas.get_texture().get_image()
	if "--preview" in OS.get_cmdline_user_args():
		printed.save_png(ProjectSettings.globalize_path("res://../.work/copa/arena/painel.png"))
	printed.convert(Image.FORMAT_RGB8)
	printed.generate_mipmaps()
	var texture := ImageTexture.create_from_image(printed)
	var result := ResourceSaver.save(texture,"res://arena/art.res",ResourceSaver.FLAG_COMPRESS)
	print("Arena • atlas ",printed.get_size()," → ",error_string(result))
	atlas.queue_free()
	await process_frame
	quit(result)

func text(msg: String, pos: Vector2, px: int, color: Color, font: Font=FACE, center: bool=false) -> void:
	if center:
		pos.x -= font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	art.draw_string(font,pos,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func plate(x: float,y: float,w: float,h: float,col: Color,lean: float=22) -> void:
	art.draw_colored_polygon(PackedVector2Array([Vector2(x+lean,y),Vector2(x+w,y),Vector2(x+w-lean,y+h),Vector2(x,y+h)]),col)

func patch(x: float,y: float,w: float,h: float,col: Color) -> void:
	art.draw_rect(Rect2(x,y,w,h),col)

func checks(x: float,y: float,w: float,h: float,n: int, color: Color) -> void:
	var step := h/n
	for j in n:
		for i in int(w/step):
			if (i+j)%2==0:
				patch(x+i*step,y+j*step,step,step,color)

func wordmark(x: float,y: float,w: float,dark: bool=false) -> void:
	art.draw_texture_rect(LOGO,Rect2(x,y,w,w*.151),false,INK if dark else Color.WHITE)

func backdrop(idx: int) -> void:
	art.draw_set_transform(Vector2(1024*(idx%2),512*(idx/2)))
	patch(0,0,1024,512,INK)
	for i in 21:
		plate(18+i*42,0,135,512,Color("#ffffff06"),119)
	patch(0,500,1024,12,VERM)

func paint() -> void:
	backdrop(0)
	plate(478,0,543,512,VERM,151)
	plate(400,0,202,512,GOLD,154)
	checks(736,0,288,512,16,Color("#100d2450"))
	wordmark(57,48,347)
	text("GRANDE",Vector2(61,215),132,IVORY)
	text("FINAL",Vector2(42,399),209,IVORY)
	text("04 / 04    SUPERCROSS",Vector2(63,462),27,GOLD,MONO)
	art.draw_texture_rect(bike_picture,Rect2(437,21,606,456),false)
	backdrop(1)
	for row in 4:
		var points := PackedVector2Array([Vector2(0,512)])
		for j in 17:
			points.append(Vector2(64*j,158+76*row+42*sin(j*1.62+row)+44*sin(j*.78+.48*row)))
		points.append(Vector2(1024,512))
		art.draw_colored_polygon(points,[Color("#5c3525"),Color("#772d1b"),Color("#aa3813"),Color("#d84708")][row])
	checks(0,0,128,512,16,Color("#0000002f"))
	checks(896,0,128,512,16,Color("#0000002f"))
	wordmark(339,45,346)
	text("ARENA DA",Vector2(512,232),137,GOLD,FACE,true)
	text("PEDREIRA",Vector2(498,404),230,IVORY,FACE,true)
	text("COPA   /   1,4 KM   /   19 SALTOS",Vector2(512,467),26,IVORY,MONO,true)
	backdrop(2)
	plate(0,0,466,512,VERM,125)
	checks(0,0,160,512,16,Color("#00000030"))
	text("27",Vector2(49,396),411,IVORY)
	wordmark(482,54,416)
	text("SUPER",Vector2(461,263),182,IVORY)
	text("CROSS",Vector2(443,419),212,GOLD)
	text("F I N A L    /    A R E N A",Vector2(460,466),23,IVORY,MONO)
	backdrop(3)
	patch(0,0,1024,512,VERM)
	for i in 24:
		plate(i*35,0,155,512,Color("#1c180d24"),134)
	plate(17,79,990,332,INK,87)
	wordmark(125,176,783)
	text("C O P A   •   E T A P A   0 4",Vector2(512,365),26,IVORY,MONO,true)
	checks(0,456,1024,56,2,Color("#00000077"))
	for i in 12:
		art.draw_set_transform(Vector2(1024*(i%2),1024+128*(i/2)))
		patch(0,0,1024,128,INK if i%2==0 else VERM)
		match i:
			0,1:
				for j in 4:
					var color := VERM if i==0 else INK
					plate(16+j*41,0,66,128,color,36)
					plate(820+j*41,0,66,128,color,36)
				wordmark(220,18,581,i==1)
			2,3,4,5,6,7,8,9,10,11:
				var captions := ["ARENA DA PEDREIRA","SUPERCROSS","GRANDE FINAL","COPA RASTRO MX","PARQUE FECHADO","EQUIPE  27","SALA DE IMPRENSA","MINERAÇÃO  27","R A S T R O   /   M X","BOXES   »"]
				var hue := IVORY if i%2==0 else INK
				checks(0,0,128,128,4,Color(hue,.45))
				checks(896,0,128,128,4,Color(hue,.45))
				var msg: String = captions[i-2]
				var px := mini(128,int(718*100/FACE.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x))
				text(msg,Vector2(510,63+.346*px),px,hue,FACE,true)
	for i in 8:
		art.draw_set_transform(Vector2(i*256,1792))
		patch(0,0,256,256,INK if i%2==0 else VERM)
		var s: String = ["A","B","C","D","27","04","MX","SX"][i]
		text(s,Vector2(124,187),212,IVORY if i%2==0 else INK,FACE,true)
		patch(31,214,191,11,VERM if i%2==0 else INK)
	art.draw_set_transform(Vector2.ZERO)
