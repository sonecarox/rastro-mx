extends Control
## Comparação offline em dois mundos sincronizados do Godot. O modelo piloto
## e o de controle usam a mesma câmera. A ficha distingue as medições originais.

signal command(action: String, value: Variant)

const RaceSkin := preload("res://ui/race_skin.gd")
const Stage := preload("res://studio/stage.gd")
const Sheet := preload("res://studio/sheet.gd")
const REFERENCE := preload("res://data/reference.png")
const PACK := "res://data/originais.zip"
const CREAM := RaceSkin.CREAM
const ORANGE := RaceSkin.ORANGE
const INK := RaceSkin.INK
const MUTED := RaceSkin.MUTED
const XS := [62.0,670.0,1278.0]
const SAVES := {
	"ref":"reference.png","prompt":"prompt.txt","tripo":"tripo-p2.glb","astra":"astra-63.glb",
	"results":"comparison-benchmark.json","credits":"creditos.txt","studio_log":"tripo-asset-log.json"
}

var spinning := true
var wire := false
var zoom := 1.0
var angle := 0.34
var pitch := 0.047
var details := false
var left := Stage.new()
var right := Stage.new()
var data: Dictionary
var skin := RaceSkin.new()
var _view: Dictionary
var _buttons: Dictionary = {}
var _slider := HSlider.new()
var _sheet := Sheet.new()
var _dialog: FileDialog
var _file_key := ""
var _moving := false
var _capture := -1
var _dirty := true
var _last_options := Vector2i(-1,-1)
var _distance := 4.84
var _toast := ""
var _toast_time := 0.0

func setup(view: Dictionary) -> void:
	_view = view
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/comparison-benchmark.json"))
	add_child(left)
	add_child(right)
	left.name = "TripoP2"
	right.name = "Astra63"
	for idx in 2:
		var bench: Stage = [left, right][idx]
		bench.position = Vector2(XS[idx+1],426)
		bench.size = Vector2(580,400)
		bench.setup(idx == 0)
		bench.gui_input.connect(_orbit_input)
	print("OFICINA • ",left.stats," / ",right.stats)
	_add_button("back","Voltar",Rect2(55,19,126,54),"",true)
	_add_button("sound","",Rect2(1355,19,55,54),"sound")
	_slider.name = "Musica"
	_slider.min_value = 0
	_slider.max_value = 100
	_slider.step = 1
	_slider.theme = skin.theme
	_slider.position = Vector2(1473,25)
	_slider.size = Vector2(129,42)
	_slider.accessibility_name = "Volume da música"
	_slider.value_changed.connect(func(db: float) -> void: command.emit("music",roundi(db)))
	_slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_slider.focus_entered.connect(queue_redraw)
	_slider.focus_exited.connect(queue_redraw)
	add_child(_slider)
	_add_button("info","Ficha técnica",Rect2(1671,19,187,54),"layers")
	_add_button("ref","Salvar imagem",Rect2(55,829,176,48),"",true)
	_add_button("prompt","Prompt",Rect2(535,829,112,48),"",true)
	_add_button("tripo","Salvar GLB",Rect2(665,829,136,48),"",true)
	_add_button("astra","Salvar GLB",Rect2(1273,829,136,48),"",true)
	_add_button("spin","Pausar giro",Rect2(612,906,191,64),"pause")
	_add_button("mesh","Malha",Rect2(816,906,148,64),"cube")
	_add_button("zoom_out","−",Rect2(1010,906,64,64))
	_add_button("zoom_in","+",Rect2(1170,906,64,64))
	_add_button("reset","",Rect2(1247,906,64,64),"refresh")
	_buttons.reset.tooltip_text = "Restaurar vista"
	_buttons.zoom_out.tooltip_text = "Afastar"
	_buttons.zoom_in.tooltip_text = "Aproximar"
	_buttons.back.text = "←   Voltar"
	for id: String in ["ref","prompt","tripo","astra"]:
		_buttons[id].text += "  ↓"
	_sheet.name = "FichaTecnica"
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.setup(skin, data, left.stats, right.stats)
	_sheet.hide()
	_add_button("close","",Rect2(1645,101,58,58),"close",false,_sheet)
	_buttons.close.tooltip_text = "Fechar ficha"
	_add_button("results","Medições JSON  ↓",Rect2(215,934,217,50),"",false,_sheet)
	_add_button("studio_log","Registro do Tripo  ↓",Rect2(453,934,250,50),"",false,_sheet)
	_add_button("credits","Créditos e licenças  ↓",Rect2(724,934,274,50),"",false,_sheet)
	_sheet.gui_input.connect(_sheet_input)
	_buttons.close.focus_neighbor_top = _buttons.close.get_path_to(_buttons.results)
	_buttons.close.focus_neighbor_bottom = _buttons.close.get_path_to(_buttons.results)
	_refresh()

func _add_button(id: String, caption: String, box: Rect2, glyph: String = "", link: bool = false, parent: Control = null) -> void:
	var b := Button.new()
	b.name = id.to_pascal_case()
	b.text = caption
	b.flat = link
	b.clip_text = false
	b.position = box.position
	b.size = box.size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font",skin.bold)
	b.add_theme_font_size_override("font_size", 35 if id in ["zoom_in","zoom_out"] else (19 if link else 22))
	b.add_theme_constant_override("icon_max_width",25)
	b.add_theme_constant_override("h_separation",10)
	if not glyph.is_empty():
		b.icon = skin.icons[glyph]
		if caption.is_empty():
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("focus",skin.highlight)
	_buttons[id] = b
	b.pressed.connect(act.bind(id))
	var host := self if parent == null else parent
	host.add_child(b)
	_tint(id,id == "spin")

func _tint(id: String, on: bool) -> void:
	var b: Button = _buttons[id]
	for state: String in ["normal","pressed","hover","hover_pressed"]:
		var hot := state != "normal"
		var front := CREAM
		var back := Color("212626")
		if b.flat:
			front = RaceSkin.BRIGHT if hot else CREAM
			back = Color.TRANSPARENT
		elif on:
			front = INK
			back = CREAM if hot else ORANGE
		elif hot:
			back = Color("384041")
		var border := Color.TRANSPARENT if b.flat or on else Color("ffffff45")
		var inset := 14.0 if b.icon != null and not b.text.is_empty() else 0.0
		var style := RaceSkin.box(back,border,1,4,inset)
		b.add_theme_stylebox_override(state,style)
		var suffix := "_color" if state == "normal" else "_"+state+"_color"
		b.add_theme_color_override("font"+suffix,front)
		b.add_theme_color_override("icon"+suffix,front)
		if state == "normal":
			b.add_theme_color_override("icon_normal_color",front)
	b.add_theme_color_override("font_focus_color",INK if on else CREAM)
	b.add_theme_color_override("icon_focus_color",INK if on else CREAM)

func _refresh() -> void:
	_buttons.spin.text = "Pausar giro" if spinning else "Girar"
	_buttons.spin.icon = skin.icons.pause if spinning else skin.icons.play
	_tint("mesh",wire)
	_distance = maxf(left.fit(pitch),right.fit(pitch))
	_dirty = true
	queue_redraw()

func open(v: Dictionary) -> void:
	show()
	_view = v
	angle = 0.34
	pitch = 0.047
	zoom = 1.0
	spinning = true
	_moving = false
	_capture = -1
	if wire:
		act("mesh")
	_set_details(false)
	_refresh()
	if v.gamepad:
		_buttons.spin.grab_focus()
	else:
		get_viewport().gui_release_focus()

func close() -> void:
	hide()
	left.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	right.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_moving = false

func _set_details(active: bool) -> void:
	details = active
	_sheet.visible = active
	_slider.focus_mode = FOCUS_NONE if active else FOCUS_ALL
	for b: Button in _buttons.values():
		b.focus_mode = FOCUS_ALL if (b.get_parent() == _sheet) == active else FOCUS_NONE
	if active:
		_buttons.close.grab_focus()
	else:
		_buttons.info.grab_focus()

func act(id: String) -> void:
	if details and id not in ["back","close","credits","studio_log","results","sound"]:
		return
	match id:
		"spin": spinning = not spinning
		"mesh":
			wire = not wire
			left.set_wire(wire)
			right.set_wire(wire)
		"zoom_in": zoom = minf(3.0,zoom * 1.18)
		"zoom_out": zoom = maxf(0.63,zoom / 1.18)
		"reset":
			spinning = false
			angle = 0.34
			pitch = 0.047
			zoom = 1.0
		"info": _set_details(true)
		"back","close":
			if details:
				_set_details(false)
			else:
				command.emit("back",null)
				return
		"sound": command.emit("sound",null)
		_:
			if SAVES.has(id):
				_choose_file(id)
	_refresh()

func _turn(delta: Vector2) -> void:
	if details:
		return
	spinning = false
	angle = wrapf(angle - delta.x * 0.009,-PI,PI)
	pitch = clampf(pitch + delta.y * 0.007,-0.055,1.43)
	_refresh()

func _sheet_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not Sheet.BOX.has_point(event.position):
		_sheet.accept_event()
		act("close")

func _orbit_input(event: InputEvent) -> void:
	if details:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_moving = event.pressed
				if event.double_click:
					act("reset")
					_moving = false
				elif _moving:
					spinning = false
					_refresh()
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					act("zoom_in" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "zoom_out")
	elif event is InputEventMouseMotion and _moving:
		_turn(event.relative)
	elif event is InputEventScreenTouch:
		_capture = event.index if event.pressed else -1
	elif event is InputEventScreenDrag and event.index == _capture:
		_turn(event.relative)
	elif event is InputEventMagnifyGesture:
		zoom = clampf(zoom * event.factor,0.63,3.0)
		_refresh()
	get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or (_dialog != null and _dialog.visible):
		return
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SPACE] and not _slider.has_focus() and not details:
			if handle(event):
				get_viewport().set_input_as_handled()

func handle(event: InputEvent) -> bool:
	if not event.is_pressed() or (_dialog != null and _dialog.visible):
		return false
	if event is InputEventKey:
		if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
			return false
		if event.is_echo() and event.keycode in [KEY_W,KEY_M,KEY_SPACE,KEY_ESCAPE,KEY_I]:
			return true
		match event.keycode:
			KEY_ESCAPE: act("back")
			KEY_M: act("sound")
			KEY_I: act("info")
			KEY_W: act("mesh")
			KEY_R: act("reset")
			KEY_SPACE: act("spin")
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: act("zoom_in")
			KEY_MINUS, KEY_KP_SUBTRACT: act("zoom_out")
			KEY_LEFT: _turn(Vector2(-10,0))
			KEY_RIGHT: _turn(Vector2(10,0))
			KEY_UP: _turn(Vector2(0,10))
			KEY_DOWN: _turn(Vector2(0,-10))
			_: return false
		return true
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_B, JOY_BUTTON_BACK: act("back")
			JOY_BUTTON_X: act("mesh")
			JOY_BUTTON_Y: act("spin")
			JOY_BUTTON_LEFT_SHOULDER: act("zoom_out")
			JOY_BUTTON_RIGHT_SHOULDER: act("zoom_in")
			_: return false
		return true
	return false

func update_view(view: Dictionary, dt: float) -> void:
	_view = view
	var current := Vector2i(int(view.music),int(view.muted))
	if _last_options != current:
		_last_options = current
		_slider.set_value_no_signal(view.music)
		_buttons.sound.icon = skin.icons.muted if view.muted else skin.icons.sound
		_buttons.sound.tooltip_text = "Ativar áudio" if view.muted else "Silenciar áudio"
		queue_redraw()
	if _toast_time > 0.0:
		_toast_time -= dt
		if _toast_time <= 0.0:
			queue_redraw()
	if details or (_dialog != null and _dialog.visible):
		return
	var devices := Input.get_connected_joypads()
	if not devices.is_empty():
		var stick := Vector2(Input.get_joy_axis(devices[0],JOY_AXIS_RIGHT_X),-Input.get_joy_axis(devices[0],JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.14:
			_turn(stick*dt*180.0)
	if spinning:
		angle = wrapf(angle+dt*0.265,-PI,PI)
		_dirty = true
	if _dirty:
		for bench: Stage in [left,right]:
			bench.pose(angle,pitch,zoom,_distance)
		_dirty = false

func _choose_file(id: String) -> void:
	_file_key = id
	if not _dialog:
		_dialog = FileDialog.new()
		_dialog.use_native_dialog = false
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		_dialog.title = "Salvar arquivo do Rastro MX"
		_dialog.file_selected.connect(_save)
		add_child(_dialog)
		_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var filename: String = SAVES[id]
	_dialog.filters = PackedStringArray(["*."+filename.get_extension()+" ; "+filename.get_extension().to_upper()])
	_dialog.current_file = filename
	_dialog.popup_centered_ratio(0.62)

func content(id: String) -> PackedByteArray:
	if not SAVES.has(id):
		return PackedByteArray()
	var filename: String = SAVES[id]
	if id == "credits":
		return FileAccess.get_file_as_bytes("res://licenses/"+filename)
	if id in ["results","studio_log"]:
		return FileAccess.get_file_as_bytes("res://data/"+filename)
	var archive := ZIPReader.new()
	if archive.open(PACK) != OK:
		return PackedByteArray()
	var bytes := archive.read_file(filename)
	archive.close()
	return bytes

func _save(path: String) -> void:
	var bytes := content(_file_key)
	var file := FileAccess.open(path, FileAccess.WRITE) if not bytes.is_empty() else null
	var ok := false
	if file:
		ok = file.store_buffer(bytes)
		file.close()
	_toast = ("Arquivo salvo  •  "+path.get_file()) if ok else "Não foi possível salvar. Selecione outra pasta."
	_toast_time = 4.0
	queue_redraw()

func _rule(a: float, b: float, y: float, tint: Color = RaceSkin.RULE, h: float = 1.0) -> void:
	draw_rect(Rect2(a,y,b-a,h),tint)

func _metric(x: float, value: String, title: String, line: bool = true) -> void:
	if line:
		draw_rect(Rect2(x-21,347,1.5,57), RaceSkin.RULE)
	skin.write(self,Vector2(x,363),value,skin.bold,25,CREAM,0,false)
	skin.write(self,Vector2(x,394),title,skin.mono,16,MUTED,0,false)

func _draw() -> void:
	if _view.is_empty():
		return
	skin.gradient(self,Rect2(0,0,1920,1080),Color("0f1415"),Color("202323"))
	draw_texture_rect(skin.rubber,Rect2(0,0,1920,1080),true,Color(0.46,0.48,0.46,0.04))
	draw_rect(Rect2(0,0,1920,91),Color("080f104a"))
	_rule(0,1920,90)
	draw_texture_rect(skin.logo,Rect2(207,31,196,29.6),false)
	skin.kicker(self,Vector2(795,46),"Oficina    MX 250   /   Nº 27",16)
	skin.symbol(self,"music",Vector2(1446,46),23,MUTED if _view.muted else CREAM)
	skin.write(self,Vector2(1654,46),str(int(_view.music))+"%",skin.mono,17,ORANGE,1,false)
	if _slider.has_focus():
		draw_style_box(skin.highlight,_slider.get_rect().grow(3.0))
	var title := "COMPARAÇÃO"
	skin.write(self,Vector2(60,171),title,skin.display,89)
	skin.write(self,Vector2(73+skin.width(title,skin.display,89),171),"3D",skin.display,89,ORANGE)
	skin.symbol(self,"compare",Vector2(1489,198),26,MUTED)
	skin.write(self,Vector2(1858,198),"CÂMERA E LUZ SINCRONIZADAS",skin.mono,21,MUTED,1,false)
	for i in 3:
		var x: float = XS[i]
		_rule(x,x+580,238,ORANGE if i==1 else Color("877f76"),3)
		skin.kicker(self,Vector2(x,266),["01  /  Referência","02  /  Tripo Studio","03  /  Controle nativo"][i],16)
		var name_text: String = ["THE PICTURE","TRIPO P2.0","ASTRA 6.3"][i]
		skin.write(self,Vector2(x,308),name_text,skin.display,44)
		if i==0:
			_metric(x,data.reference.source,"ORIGEM",false)
			_metric(x+317,"Não informado","CUSTO")
			draw_rect(Rect2(x,426,580,400),Color("c6c3bd"))
			var ratio := float(REFERENCE.get_width())/REFERENCE.get_height()
			var dims := Vector2(minf(580,400*ratio),minf(400,580/ratio))
			draw_texture_rect(REFERENCE,Rect2(Vector2(x+290,626)-dims*0.5,dims),false)
		else:
			var m: Dictionary = data.tripo if i==1 else data.native
			skin.symbol(self,"cube",Vector2(x+566,266),24,MUTED)
			if i==1:
				skin.write(self,Vector2(x+194,315),m.model,skin.mono,16,MUTED,0,false)
			_metric(x,str(int(m.credits)),"CRÉDITOS",false)
			_metric(x+176,Sheet.timing(m.elapsedMs),"PRODUÇÃO" if i==1 else "BUILD LOCAL")
			_metric(x+401,Sheet.number(m.triangles),"TRIÂNGULOS")
			skin.write(self,Vector2(x+165,853),("%.3f MB" % (m.bytes/1000000.0)).replace(".",","),skin.mono,18,CREAM,0,false)
			skin.write(self,Vector2(x+580,853),"ARQUIVO ORIGINAL",skin.mono,16,MUTED,1,false)
		_rule(x,x+580,881)
	skin.write(self,Vector2(1122,938),str(roundi(zoom*100.0))+"%",skin.mono,21,CREAM,0.5,false)
	if _toast_time > 0:
		skin.write(self,Vector2(62,1020),_toast,skin.bold,23,ORANGE)
	else:
		skin.write(self,Vector2(62,1020),"O Tripo recebeu a imagem. A moto de controle usou a mesma imagem e a descrição em texto.",skin.body,21,MUTED,0,false)
	skin.write(self,Vector2(1858,1020),"Arraste para girar  •  Use a roda para aproximar",skin.body,21,CREAM,1,false)
