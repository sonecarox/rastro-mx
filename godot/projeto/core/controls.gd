extends RefCounted

const ACTIONS := {
	KEY_ESCAPE:"pause", KEY_P:"pause", KEY_T:"restart", KEY_R:"reset",
	KEY_F:"assist", KEY_M:"sound", KEY_B:"toggle", KEY_ENTER:"start", KEY_KP_ENTER:"start"
}
const PAD := {
	JOY_BUTTON_START:"pause", JOY_BUTTON_X:"reset", JOY_BUTTON_BACK:"restart",
	JOY_BUTTON_LEFT_SHOULDER:"assist", JOY_BUTTON_Y:"toggle", JOY_BUTTON_A:"start"
}

static func action_for(event: InputEvent) -> String:
	if not event.is_pressed() or event.is_echo():
		return ""
	if event is InputEventKey:
		if event.alt_pressed or event.meta_pressed or event.ctrl_pressed:
			return ""
		return ACTIONS.get(event.keycode if event.keycode != KEY_NONE else event.physical_keycode,"")
	if event is InputEventJoypadButton:
		return PAD.get(event.button_index, "")
	return ""

static func read() -> Dictionary:
	var gas := Input.get_action_strength("mx_gas")
	var brake := Input.get_action_strength("mx_brake")
	var steer := Input.get_axis("mx_left","mx_right")
	var rear := Input.get_action_strength("mx_rear")
	var devices := Input.get_connected_joypads()
	if not devices.is_empty():
		var device := devices[0]
		var stick := Input.get_joy_axis(device,JOY_AXIS_LEFT_X)
		if is_zero_approx(steer) and absf(stick) > 0.1:
			steer = signf(stick) * clampf((absf(stick) - 0.1) / 0.9,0.0,1.0)
		gas = maxf(gas,Input.get_joy_axis(device,JOY_AXIS_TRIGGER_RIGHT))
		brake = maxf(brake,Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT))
	return {"gas":gas, "brake":brake, "steer":steer, "rear":rear}