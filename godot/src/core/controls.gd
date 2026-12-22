class_name Controls
extends RefCounted
## Registers every input action, for keyboard, mouse and gamepad.

const KEYS := {
	&"forward": KEY_W, &"back": KEY_S, &"left": KEY_A, &"right": KEY_D,
	&"turn": KEY_R, &"glue": KEY_G, &"wind": KEY_E, &"stamp": KEY_F, &"free_mouse": KEY_ESCAPE,
}
const MOUSE := {&"use": MOUSE_BUTTON_LEFT, &"throw": MOUSE_BUTTON_RIGHT, &"farther": MOUSE_BUTTON_WHEEL_UP, &"nearer": MOUSE_BUTTON_WHEEL_DOWN}
const PAD := {
	&"use": JOY_BUTTON_A, &"throw": JOY_BUTTON_RIGHT_SHOULDER, &"turn": JOY_BUTTON_LEFT_SHOULDER, &"glue": JOY_BUTTON_X,
	&"wind": JOY_BUTTON_Y, &"stamp": JOY_BUTTON_B, &"farther": JOY_BUTTON_DPAD_UP, &"nearer": JOY_BUTTON_DPAD_DOWN, &"free_mouse": JOY_BUTTON_START,
}
const STICKS := {
	&"left": [JOY_AXIS_LEFT_X, -1.0], &"right": [JOY_AXIS_LEFT_X, 1.0], &"forward": [JOY_AXIS_LEFT_Y, -1.0], &"back": [JOY_AXIS_LEFT_Y, 1.0],
	&"look_left": [JOY_AXIS_RIGHT_X, -1.0], &"look_right": [JOY_AXIS_RIGHT_X, 1.0], &"look_up": [JOY_AXIS_RIGHT_Y, -1.0], &"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
}


static func register() -> void:
	for a: StringName in KEYS:
		var k := InputEventKey.new()
		k.physical_keycode = KEYS[a]
		_add(a, k)
	for a: StringName in MOUSE:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE[a]
		_add(a, m)
	for a: StringName in PAD:
		var b := InputEventJoypadButton.new()
		b.button_index = PAD[a]
		_add(a, b)
	for a: StringName in STICKS:
		var s := InputEventJoypadMotion.new()
		s.axis = STICKS[a][0]
		s.axis_value = STICKS[a][1]
		_add(a, s)


static func _add(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	InputMap.action_add_event(action, event)
