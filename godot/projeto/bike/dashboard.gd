extends Node3D
## A single physical instrument for both models, rendered at 512 × 216
## into the small LCD only when one of its readings changes.

const P := preload("res://bike/parts.gd")

class Readout extends Node2D:
	const DISPLAY: Font = preload("res://ui/display.ttf")
	const BOLD: Font = preload("res://ui/bold.ttf")
	const MONO: Font = preload("res://ui/mono.ttf")
	const WARM := Color("ff661a")
	const HIGH := Color("ff3511")
	const DIGITS := Color("effee5")
	const MARKS := Color("c8d7c9")
	const DETAIL := Color("adc2b8")
	var speed := 0
	var gear := 1
	var rpm := 0

	func _draw() -> void:
		var hot := rpm > 11600
		var fill := clampf(rpm / 13200.0, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 512, 216), Color("3e1004") if hot else Color("0d1718"))
		draw_string(BOLD, Vector2(11, 35), "RPM", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, MARKS)
		for i in 32:
			var color := Color("37403d")
			if i < fill * 32.0:
				color = Color("d3f5ce")
				if i >= 28:
					color = HIGH
				elif i >= 22:
					color = Color("ffaf21")
			var h := 16.0 + i * 0.46
			draw_rect(Rect2(81 + i * 13.1, 35 - h, 10, h), color)
		draw_string(DISPLAY, Vector2(8, 174), "%02d" % speed, HORIZONTAL_ALIGNMENT_RIGHT, 202, 151, DIGITS)
		draw_string(BOLD, Vector2(221, 173), "km/h", HORIZONTAL_ALIGNMENT_RIGHT, 107, 37, DETAIL)
		draw_string(MONO, Vector2(224, 91), str(rpm), HORIZONTAL_ALIGNMENT_RIGHT, 110, 34, DETAIL)
		draw_rect(Rect2(355, 52, 139, 149), HIGH if hot else WARM)
		draw_string(DISPLAY, Vector2(350, 175), str(gear), HORIZONTAL_ALIGNMENT_CENTER, 139, 139, Color("120e0a"))
		draw_rect(Rect2(15, 192, 307, 4), Color("43504b"))
		draw_rect(Rect2(15, 192, 307 * fill, 4), WARM)

var _view := SubViewport.new()
var _readout := Readout.new()
var _stamp := -1

func _ready() -> void:
	name = "Painel"
	_view.name = "LCD"
	_view.size = Vector2i(512, 216)
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_view.add_child(_readout)
	var black := P.paint("13161b", 0.37)
	var alloy := P.paint("8d8880", 0.26, 0.87)
	P.piece(self, P.bevel(Vector3(0.19, 0.082, 0.032), 0.009), black)
	P.piece(self, P.bevel(Vector3(0.163, 0.071, 0.004), 0.0019), alloy, Vector3(0, 0, 0.016))
	var lcd := QuadMesh.new()
	lcd.size = Vector2(0.16, 0.068)
	var pixels := StandardMaterial3D.new()
	pixels.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pixels.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	pixels.albedo_texture = _view.get_texture()
	var panel := P.piece(self, lcd, pixels, Vector3(0, 0, 0.0183))
	panel.name = "Mostrador"
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in [-1, 1]:
		for h in [-1, 1]:
			var head := Vector3(0.087 * s, 0.027 * h, 0.0178)
			P.tube(self, alloy, head - Vector3.BACK * 0.003, head, 0.0035, -1.0, 6)

func show_ride(ride: Dictionary) -> void:
	var speed := roundi(ride.speed * 3.6)
	var rpm := roundi(ride.rpm)
	var gear: int = ride.gear
	var stamp := (speed * 10 + gear) * 20000 + rpm
	if stamp == _stamp:
		return
	_stamp = stamp
	_readout.speed = speed
	_readout.gear = gear
	_readout.rpm = rpm
	_readout.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
