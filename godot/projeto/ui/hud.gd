extends Control
## Fluxo nativo de menus, navegação e instrumentos a bordo.
signal command(action: String, value: Variant)

const Season := preload("res://rivals/season.gd")
const Equipment := preload("res://ui/equipment.gd")
const RaceSkin = preload("res://ui/race_skin.gd")
const RaceButton = preload("res://ui/race_button.gd")
const RacePages = preload("res://ui/race_pages.gd")
const RaceOverlay = preload("res://ui/race_overlay.gd")
const DESIGN := Vector2(1920,1080)
const LEVELS := ["low","medium","high"]
const CAPTIONS := ["Baixa","Média","Alta"]

var _equipment: Equipment
var _selection := 0
var _mode := "quick"
var _from := "cup"
var _opened := 0.0
var _locked := false
var _shade: Control
var _jumping := false
var _hover_sound: AudioStreamPlayer
var _select_sound: AudioStreamPlayer
var _pending_stage := -1
var _paint: RaceSkin
var _pages: RacePages
var _instruments: RaceOverlay
var _surface: Control
var _drawer: Control
var _view: Dictionary
var _holders: Dictionary = {}
var _items: Dictionary = {}
var _order: Dictionary = {}
var _page := ""
var _modal := ""
var _phase := ""
var _source := ""
var _keyboard := false
var _belt := false
var _return_to_race := false
var _preferences: Array = []

func setup(track) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint = RaceSkin.new()
	_pages = RacePages.new(_paint)
	_equipment = Equipment.new(_paint,track)
	_instruments = RaceOverlay.new(_paint,track)
	theme = _paint.theme
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_surface = _layer(self,"Interface")
	_surface.draw.connect(_draw_page)
	for key: String in ["menu","race","paused","finish","cup","circuits","reset_cup","standings","quit","stage_result"]:
		_group(_surface,key)
	_drawer = _layer(_surface,"Gaveta")
	_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer.draw.connect(_draw_drawer)
	_drawer.gui_input.connect(_drawer_input)
	_drawer.hide()
	_group(_drawer,"settings")
	_group(_drawer,"assets")
	_shade = _layer(_surface,"Transicao")
	_shade.draw.connect(_paint_transition)
	_shade.hide()
	_hover_sound = _menu_sound("Navegar",preload("res://audio/sinais/hover.wav"),-16.0)
	_select_sound = _menu_sound("Confirmar",preload("res://audio/sinais/select.wav"),-12.0)
	_build_controls()
	for group: String in _order:
		_navigation(group)
	resized.connect(_fit)
	_fit()
	set_process_input(true)

func change_track(track) -> void:
	_instruments = RaceOverlay.new(_paint,track)
	_selection = track.stage
	_surface.queue_redraw()

func _layer(parent: Control,id: String) -> Control:
	var node := Control.new()
	node.name = id
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.size = DESIGN
	return node

func _group(parent: Control,key: String) -> void:
	var root := _layer(parent,key.to_pascal_case())
	root.hide()
	_holders[key] = root
	_items[key] = {}
	_order[key] = []

func _fit() -> void:
	if not is_instance_valid(_surface):
		return
	var k := minf(size.x / DESIGN.x,size.y / DESIGN.y)
	_surface.scale = Vector2.ONE * maxf(k,.001)
	_surface.position = ((size - DESIGN * k) * .5).round()

func _register(group: String,action: String,node: Control,rect: Rect2) -> void:
	node.name = action.to_pascal_case()
	_holders[group].add_child(node)
	node.position = rect.position
	node.size = rect.size
	node.set_meta("action",action)
	_items[group][action] = node
	_order[group].append(action)

func _button(group: String,action: String,rect: Rect2,style: String,icon: String,caption: String,key: String = "") -> void:
	var control := RaceButton.new()
	control.configure(_paint,style,icon,caption,key)
	_register(group,action,control,rect)
	control.mouse_entered.connect(_hover.bind(group,action))
	control.focus_entered.connect(_focused.bind(group,action))
	control.pressed.connect(_activate.bind(group,action))
	if style == "square":
		control.tooltip_text = caption + (" ("+key+")" if not key.is_empty() else "")

func _slider(kind: String,y: float,caption: String) -> void:
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.focus_mode = Control.FOCUS_ALL
	slider.accessibility_name = caption
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_register("settings",kind,slider,Rect2(1492,y-21,280,42))
	slider.value_changed.connect(_volume.bind(kind))
	slider.focus_entered.connect(_drawer.queue_redraw)
	slider.focus_exited.connect(_drawer.queue_redraw)

func _build_controls() -> void:
	_button("menu","cup",Rect2(96,324,521,89),"main","","Campeonato")
	_button("menu","quick",Rect2(96,413,521,89),"main","","Corrida rápida")
	_button("menu","time_trial",Rect2(96,502,521,89),"main","","Contrarrelógio")
	_button("menu","compare",Rect2(99,638,356,66),"minor","","Oficina")
	_button("menu","settings",Rect2(99,704,356,66),"minor","","Ajustes")
	_button("menu","quit",Rect2(99,770,356,66),"minor","","Sair")
	_button("cup","championship",Rect2(90,662,502,85),"act","flag","Iniciar Copa")
	_button("cup","podium",Rect2(90,662,502,85),"act","trophy","Ver pódio")
	_button("cup","difficulty",Rect2(93,768,500,62),"level","","Amador")
	_button("cup","standings",Rect2(94,762,480,61),"aux","trophy","Classificação")
	_button("cup","new_cup",Rect2(94,824,461,61),"aux","refresh","Nova Copa")
	_button("cup","back",Rect2(94,886,408,61),"aux","","Voltar")
	for i in 4:
		_button("circuits","stage%d" % i,Rect2(93,324+90*i,604,90),"course","",Season.TITLES[i],"%02d" % (i+1))
	_button("circuits","difficulty",Rect2(93,752,500,64),"level","","Amador")
	_button("circuits","back",Rect2(94,845,377,63),"aux","","Voltar")
	_button("standings","back",Rect2(94,862,355,70),"act","","Voltar")
	_button("reset_cup","difficulty",Rect2(93,531,500,67),"level","","Amador")
	_button("reset_cup","cancel",Rect2(94,681,399,71),"aux","","Cancelar")
	_button("reset_cup","reset_cup",Rect2(94,757,538,71),"aux","refresh","Zerar e iniciar Copa")
	_button("quit","cancel",Rect2(94,412,414,83),"main","","Cancelar")
	_button("quit","quit",Rect2(94,501,414,82),"main","","Sair do jogo")
	_button("race","pause",Rect2(54,987,49,49),"square","pause","Pausar","Esc")
	_button("race","sound",Rect2(113,987,49,49),"square","sound","Silenciar áudio","M")
	_button("race","toggle",Rect2(172,987,161,49),"mode","","Detalhes","B")
	_button("race","assets",Rect2(335,987,49,49),"square","layers","Modelos 3D")
	_button("paused","resume",Rect2(91,358,449,84),"act","play","Retomar")
	_button("paused","reset",Rect2(98,467,485,71),"aux","pin","Voltar ao posto","R")
	_button("paused","restart",Rect2(98,538,485,71),"aux","refresh","Reiniciar prova","T")
	_button("paused","settings",Rect2(98,609,450,71),"aux","settings","Ajustes")
	_button("paused","assets",Rect2(98,680,450,71),"aux","layers","Modelos 3D")
	_button("paused","menu",Rect2(98,751,462,71),"aux","home","Menu principal")
	_button("finish","next",Rect2(91,650,535,85),"act","flag","Próxima etapa")
	_button("finish","restart",Rect2(91,650,535,85),"act","refresh","Correr de novo")
	_button("finish","standings",Rect2(98,750,490,70),"aux","trophy","Classificação geral")
	_button("finish","stage_result",Rect2(98,822,498,70),"aux","flag","Última corrida")
	_button("finish","menu",Rect2(98,822,432,70),"aux","home","Menu principal")
	_button("stage_result","back",Rect2(91,681,426,84),"act","","Voltar ao pódio")
	for i in LEVELS.size():
		_button("settings",LEVELS[i],Rect2(1320+i*184,257,174,62),"quality","",CAPTIONS[i])
	_button("settings","sound",Rect2(1320,339,542,70),"sound","sound","Áudio")
	_slider("music",455,"Volume da música")
	_slider("effects",521,"Volume dos efeitos")
	_button("settings","vsync",Rect2(1320,559,542,58),"sound","layers","VSync")
	_items.settings.vsync.tooltip_text = "Sincronizar os quadros com a frequência do monitor"
	_button("settings","assist",Rect2(1320,619,542,58),"sound","brake","Freio assistido")
	_items.settings.assist.tooltip_text = "Modula o freio na aproximação de curvas e saltos (F / LB)"
	_button("settings","close",Rect2(1811,38,56,56),"square","close","Fechar","Esc")
	_button("assets","toggle",Rect2(1320,257,542,76),"asset_toggle","cube","Detalhado","B")
	_button("assets","compare",Rect2(1320,979,521,58),"link","compare","Comparar Astra e Tripo")
	_button("assets","close",Rect2(1811,38,56,56),"square","close","Fechar","Esc")

func _menu_sound(label: String, clip: AudioStreamWAV, level: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	player.bus = &"Effects"
	player.stream = clip
	player.volume_db = level
	player.max_polyphony = 2
	add_child(player)
	return player

func _tick(selecting := false) -> void:
	var player := _select_sound if selecting else _hover_sound
	if player and not _view.is_empty() and not _view.muted:
		player.play()

func _hover(group: String, action: String) -> void:
	if _keyboard or _locked or group != _page or modal_open() or _page=="race":
		return
	var b := button_for(action)
	if b and b.is_visible_in_tree():
		b.grab_focus()

func _focused(group: String, action: String) -> void:
	if group=="circuits" and action.begins_with("stage"):
		_selection = action.trim_prefix("stage").to_int()
		_pages.atlas.select(_selection)
		_surface.queue_redraw()
	if _opened>.11 and not _jumping:
		_tick()

func _navigation(group: String) -> void:
	var nodes: Dictionary = _items[group]
	var keys: Array = []
	for key: String in _order[group]:
		if nodes[key].visible:
			keys.append(key)
	for i in keys.size():
		var current: Control = nodes[keys[i]]
		var previous: NodePath = current.get_path_to(nodes[keys[posmod(i-1,keys.size())]])
		var following: NodePath = current.get_path_to(nodes[keys[(i+1)%keys.size()]])
		current.focus_previous = previous
		current.focus_next = following
		current.focus_neighbor_left = previous
		current.focus_neighbor_right = following
		current.focus_neighbor_top = previous
		current.focus_neighbor_bottom = following
		if group == "settings" and keys[i] in LEVELS:
			current.focus_neighbor_top = current.get_path_to(nodes.close)
			current.focus_neighbor_bottom = current.get_path_to(nodes.sound)

func button_for(action: String) -> Button:
	var key := _page if _modal.is_empty() else _modal
	return _items.get(key,{}).get(action) as Button

func slider_for(kind: String) -> HSlider:
	return _items.settings.get(kind) as HSlider

func telemetry() -> Dictionary:
	return {} if _view.is_empty() else _instruments.telemetry(_view)

func modal_open() -> bool:
	return not _modal.is_empty()

func _default_focus(page: String) -> String:
	match page:
		"menu": return "cup"
		"cup": return "championship" if _view.cup.round<4 else "podium"
		"circuits": return "stage%d" % _selection
		"reset_cup","quit": return "cancel"
		"standings","stage_result": return "back"
		"paused": return "resume"
		"finish": return "next" if _view.championship else "restart"
		"settings": return str(_view.get("quality","high"))
		"assets": return "toggle"
		"race": return "pause"
	return ""

func _focus(key: String) -> void:
	var target := button_for(key)
	if is_instance_valid(target) and target.is_visible_in_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()

func _show_focus(enabled: bool) -> void:
	if enabled == _keyboard:
		return
	_keyboard = enabled
	for group: String in _items:
		for node in _items[group].values():
			if node is RaceButton:
				node.highlight_focus = enabled
				node.queue_redraw()

func _set_belt(active: bool) -> void:
	_belt = active
	for button: Button in _items.race.values():
		if not active and button.has_focus():
			button.release_focus()
		button.focus_mode = Control.FOCUS_ALL if active else Control.FOCUS_NONE
	if active:
		_show_focus(true)
		_focus("pause")

func _arrange() -> void:
	var cup: Dictionary = _view.cup
	var last: bool = cup.round==4
	var ongoing: bool = cup.round>0
	_items.cup.championship.visible = not last
	_items.cup.podium.visible = last
	_items.cup.championship.update_caption("Continuar Copa" if ongoing else "Iniciar Copa","flag","")
	_items.cup.difficulty.visible = not ongoing
	_items.cup.standings.visible = ongoing
	_items.cup.new_cup.visible = ongoing
	_items.cup.standings.position.y = 762.
	_items.cup.new_cup.position.y = 824.
	_items.cup.back.position.y = 886. if ongoing else 831.
	_items.circuits.difficulty.visible = _mode == "quick"
	_items.circuits.back.position.y = 842. if _mode == "quick" else 754.
	_items.finish.next.visible = _view.championship
	_items.finish.restart.visible = not _view.championship
	_items.finish.standings.visible = _view.championship
	_items.finish.menu.visible = not (_view.championship and last)
	_items.finish.menu.position.y = 822. if _view.championship else 761.
	_items.finish.stage_result.visible = _view.championship and last and _view.get("podium",false)
	_items.finish.next.update_caption("Menu principal" if last else "Próxima etapa","home" if last else "flag","")
	for group: String in ["cup","circuits","reset_cup"]:
		_items[group].difficulty.update_caption(Season.LEVELS[_view.difficulty],"","")
	_navigation(_page)

func _go(next: String,focus: String = "") -> void:
	_jumping = true
	_set_belt(false)
	if not _page.is_empty():
		_holders[_page].hide()
	_page = next
	_opened = 0.
	if _page.is_empty():
		if modal_open():
			_close(false)
		hide()
		_jumping = false
		return
	_arrange()
	show()
	_holders[_page].show()
	_surface.queue_redraw()
	if not modal_open() and _page!="race":
		_show_focus(_keyboard or _view.gamepad)
		_focus(focus if not focus.is_empty() else _default_focus(_page))
	_jumping = false

func _set_phase(phase: String) -> void:
	var old := _phase
	_phase = phase
	var next := phase if phase in ["menu","paused","finish"] else ("race" if phase in ["countdown","running","crash"] else "")
	if _page == next:
		return
	_go(next,"compare" if old=="compare" and next=="menu" else "")

func _paint_transition() -> void:
	var k := _shade.modulate.a
	if k<=0.0 or _pending_stage<0:
		return
	var idx := _pending_stage
	_pages.atlas.background(_shade,idx)
	_shade.draw_rect(Rect2(0,0,1920,1080),Color("#0a0a0b6e"))
	RaceSkin.gradient(_shade,Rect2(0,515,1920,565),Color.TRANSPARENT,Color("#080a0be0"),false)
	_paint.kicker(_shade,Vector2(111,744),"A caminho da largada",19)
	_paint.write(_shade,Vector2(98,851),Season.TITLES[idx].to_upper(),_paint.display,118)
	_paint.strip(_shade,Rect2(111,941,557,16))

func _enter(action: String, value: Variant, index: int) -> void:
	if _locked:
		return
	# As transições não atrasam os testes sem renderização.
	if DisplayServer.get_name()=="headless" or "--qa" in OS.get_cmdline_user_args() and "--transitions" not in OS.get_cmdline_user_args():
		command.emit(action,value)
		return
	_locked = true
	_pending_stage = index
	_pages.atlas.select(index)
	_pages.atlas.age = 1.
	_shade.modulate.a = 0.
	_shade.show()
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.queue_redraw()
	var intro := create_tween()
	intro.tween_property(_shade,"modulate:a",1.,.13)
	await intro.finished
	await RenderingServer.frame_post_draw
	command.emit(action,value)
	_shade.queue_redraw()
	await RenderingServer.frame_post_draw
	var reveal := create_tween()
	reveal.tween_property(_shade,"modulate:a",0.,.25)
	await reveal.finished
	_shade.hide()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locked = false
	_pending_stage = -1

func busy() -> bool:
	return _locked

func open_panel(page: String) -> void:
	if page not in ["settings","assets"] or modal_open() or _page.is_empty():
		return
	_source = page
	_return_to_race = _page == "race"
	_modal = page
	_set_belt(false)
	if _return_to_race:
		command.emit("pause",null)
	# Hide the mouse controls under the drawer from the keyboard focus chain.
	for group: String in ["menu","paused","finish"]:
		for ctl: Control in _items[group].values():
			ctl.focus_mode = Control.FOCUS_NONE
	_holders[page].show()
	_drawer.show()
	_drawer.queue_redraw()
	_focus(_default_focus(page))

func _close(resume: bool) -> void:
	if _modal.is_empty():
		return
	_holders[_modal].hide()
	_modal = ""
	_drawer.hide()
	for group: String in ["menu","paused","finish"]:
		for ctl: Control in _items[group].values():
			ctl.focus_mode = Control.FOCUS_ALL
	var restart_race := _return_to_race and resume
	_return_to_race = false
	if restart_race:
		command.emit("resume",null)
	elif resume and _page != "race":
		_focus(_source if button_for(_source) else _default_focus(_page))

func back() -> void:
	if _locked:
		return
	if modal_open():
		_close(true)
	elif _belt:
		_set_belt(false)
	else:
		match _page:
			"cup": _go("menu","cup")
			"circuits": _go("menu",_mode)
			"standings": _go(_from,"standings")
			"stage_result": _go("finish","stage_result")
			"reset_cup": _go("cup","new_cup")
			"quit": _go("menu","quit")
			"menu": _go("quit")
			"finish": command.emit("menu",null)
			"paused": command.emit("resume",null)

func _cycle(step: int) -> void:
	command.emit("difficulty",posmod(int(_view.difficulty)+step,3))
	_arrange()
	_surface.queue_redraw()

func _drawer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.position.x < 1262:
		_drawer.accept_event()
		back()

func _activate(group: String,action: String) -> void:
	if _locked or group != (_modal if modal_open() else _page):
		return
	if _page=="race":
		_set_belt(false)
	else:
		_tick(true)
	match action:
		"close","back","cancel": back()
		"cup": _go("cup")
		"quick","time_trial":
			_mode = action
			_go("circuits")
		"championship": _enter(action,null,_view.cup.round)
		"podium": command.emit("podium",null)
		"stage0","stage1","stage2","stage3":
			_selection=action.trim_prefix("stage").to_int()
			_enter(_mode,_selection,_selection)
		"standings":
			_from = _page
			_go("standings")
		"stage_result": _go("stage_result")
		"new_cup":
			command.emit("difficulty",_view.cup.difficulty)
			_go("reset_cup")
		"reset_cup": _enter("reset_cup",_view.difficulty,0)
		"next":
			if _view.cup.round<4:
				_enter(action,null,_view.cup.round)
			else:
				command.emit("next",null)
		"quit":
			if group=="quit":
				command.emit("quit",null)
			else:
				_go("quit")
		"difficulty":
			var level_button := button_for(action)
			var mouse_x := level_button.get_local_mouse_position().x
			_cycle(-1 if not _keyboard and level_button.is_hovered() and mouse_x<183. else 1)
		"settings","assets": open_panel(action)
		"low","medium","high": command.emit("quality",action)
		"compare":
			_close(false)
			command.emit("compare",null)
		_: command.emit(action,null)

func _volume(value: float,kind: String) -> void:
	command.emit(kind,roundi(value))
	_drawer.queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _view.is_empty() or _page.is_empty():
		return
	if _locked:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if event.relative.length_squared() > 4.0:
			_show_focus(false)
			var over := get_viewport().gui_get_hovered_control()
			if over is RaceButton and over.is_visible_in_tree() and is_ancestor_of(over) and _page!="race" and not modal_open():
				over.grab_focus()
		return
	if event is InputEventMouseButton:
		_show_focus(false)
		return
	var keycode: Key = KEY_NONE
	if event is InputEventKey:
		if event.alt_pressed or event.meta_pressed or event.ctrl_pressed:
			return
		keycode = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if not event.pressed:
			return
	var joy: int = -1
	if event is InputEventJoypadButton:
		if not event.pressed:
			return
		joy = event.button_index
	if _page == "race" and not modal_open():
		if joy == JOY_BUTTON_RIGHT_SHOULDER or keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			if _belt:
				var current := get_viewport().gui_get_focus_owner()
				if current != null:
					var next := current.find_next_valid_focus()
					if next != null:
						next.grab_focus()
			else:
				_set_belt(true)
			return
		if not _belt:
			return
	if not _belt and not modal_open() and _page!="race":
		if keycode == KEY_ESCAPE or joy == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			if not event.is_echo():
				_tick()
				back()
			return
		var current := get_viewport().gui_get_focus_owner()
		if keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or joy==JOY_BUTTON_A:
			_show_focus(true)
		if current!=null and current.has_meta("action") and current.get_meta("action")=="difficulty":
			if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or keycode in [KEY_A,KEY_D]:
				get_viewport().set_input_as_handled()
				_tick()
				_cycle(-1 if event.is_action_pressed("ui_left") or keycode==KEY_A else 1)
				return
		if keycode in [KEY_W,KEY_S] and current!=null:
			get_viewport().set_input_as_handled()
			var link := current.focus_neighbor_top if keycode==KEY_W else current.focus_neighbor_bottom
			if not link.is_empty():
				_show_focus(true)
				current.get_node(link).grab_focus()
			return
		if _page in ["quit","standings","circuits","reset_cup","stage_result","cup"] and (keycode in [KEY_R,KEY_T,KEY_P] or joy in [JOY_BUTTON_START,JOY_BUTTON_BACK,JOY_BUTTON_X]):
			get_viewport().set_input_as_handled()
			return
	if modal_open() or _belt:
		if joy == JOY_BUTTON_B or joy == JOY_BUTTON_START or keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			back()
			return
	if modal_open():
		# D-pad presses should change the focused slider instead of moving to the next row.
		if joy == JOY_BUTTON_DPAD_LEFT or joy == JOY_BUTTON_DPAD_RIGHT:
			var slider := get_viewport().gui_get_focus_owner() as HSlider
			if slider != null and is_ancestor_of(slider):
				get_viewport().set_input_as_handled()
				_show_focus(true)
				slider.value += 5 if joy == JOY_BUTTON_DPAD_RIGHT else -5
				return
		if _modal=="settings" and (keycode == KEY_F or joy==JOY_BUTTON_LEFT_SHOULDER):
			get_viewport().set_input_as_handled()
			if not event.is_echo():
				command.emit("assist",null)
			return
		if keycode == KEY_M:
			get_viewport().set_input_as_handled()
			if not event.is_echo():
				command.emit("sound",null)
			return
		if _modal == "assets" and (keycode == KEY_B or joy == JOY_BUTTON_Y):
			get_viewport().set_input_as_handled()
			if not event.is_echo():
				command.emit("toggle",null)
			return
		# Let native direction and focus events reach Buttons and Sliders.
		# In particular, block game-level T and R during adjustment.
		if keycode in [KEY_R,KEY_T,KEY_W,KEY_S,KEY_A,KEY_D,KEY_B,KEY_P] or joy in [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_BACK]:
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or keycode == KEY_TAB:
		_show_focus(true)
	if joy == JOY_BUTTON_A or event.is_action_pressed("ui_accept"):
		var target := get_viewport().gui_get_focus_owner()
		if target != null and is_ancestor_of(target):
			get_viewport().set_input_as_handled()
			if target is Button and not event.is_echo():
				target.pressed.emit()

func _sync(v: Dictionary) -> void:
	var values := [v.muted,v.detailed,v.hasTripo,v.gamepad,v.quality,v.music,v.effects,v.best,v.vsync,v.difficulty,v.cup.round,v.championship,v.assist]
	if _preferences == values:
		return
	_preferences = values
	var mode := ("Detalhes" if v.hasTripo else "Nativo") if v.detailed else "Blocos"
	var active := "Modelo detalhado" if v.detailed else "Modelo em blocos"
	var letter := "Y" if v.gamepad else "B"
	var sound_icon := "muted" if v.muted else "sound"
	var what := "Ativar áudio" if v.muted else "Silenciar áudio"
	for group: String in ["race"]:
		_items[group].toggle.update_caption(mode,"",letter)
		_items[group].sound.update_caption(what,sound_icon,"M")
		_items[group].sound.tooltip_text = what + " (M)"
	_items.assets.toggle.update_caption(active,"cube",letter)
	_items.settings.sound.update_caption("Áudio",sound_icon,"",not v.muted)
	_items.settings.assist.update_caption("Freio assistido","brake","",v.assist)
	_items.settings.vsync.update_caption("VSync","layers","",v.vsync)
	_items.paused.reset.update_caption("Voltar ao posto","pin","X" if v.gamepad else "R")
	_items.paused.restart.update_caption("Reiniciar prova","refresh","Back" if v.gamepad else "T")
	for i in LEVELS.size():
		_items.settings[LEVELS[i]].update_caption(CAPTIONS[i],"","",LEVELS[i] == v.quality)
	slider_for("music").set_value_no_signal(v.music)
	slider_for("effects").set_value_no_signal(v.effects)
	if _page!="":
		_arrange()
	var sound_button: Button = _items.settings.sound
	sound_button.focus_neighbor_top = sound_button.get_path_to(_items.settings[v.quality])
	_surface.queue_redraw()
	_drawer.queue_redraw()

func update_view(v: Dictionary,_t: float,dt: float) -> void:
	_view = v
	if _phase != v.phase:
		_set_phase(v.phase)
	if _page.is_empty():
		return
	_sync(v)
	_opened += dt
	if _page == "race":
		_instruments.update(v,dt)
		_surface.queue_redraw()
	elif _page in ["cup","circuits","reset_cup"]:
		_pages.atlas.age += dt
		_surface.queue_redraw()
	if _opened < .48 and _page!="race":
		var k := 1.-pow(1.-clampf(_opened/.21,0.,1.),3.)
		_holders[_page].position.x = -19.*(1.-k)
		_holders[_page].modulate.a = .38+.62*k
	else:
		_holders[_page].position.x = 0.
		_holders[_page].modulate.a = 1.

func _draw_page() -> void:
	if _view.is_empty():
		return
	if _page == "race":
		_instruments.render(_surface,_view)
	elif _page == "stage_result":
		_pages._finish(_surface,_view)
	else:
		_pages.paint_page(_surface,_view,_page,_selection,_mode)

func _draw_drawer() -> void:
	if not modal_open():
		return
	_equipment.paint_drawer(_drawer,_modal,_view)
	if _modal == "settings":
		for param: String in ["music","effects"]:
			var slider := slider_for(param)
			if slider.has_focus():
				_drawer.draw_style_box(_paint.highlight,slider.get_rect().grow(4))
