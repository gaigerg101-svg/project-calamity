extends SceneTree
## Writes the game's input actions into project.godot.
## Run: godot --headless --path . --script res://tools/setup_input.gd
## Keyboard: WASD/arrows move, Space jump, J attack A, K attack B, L/Shift dash,
## E grapple, F parry, Q interact, R vial, Esc pause. Mouse: left attack A, right attack B, middle grapple (aims at the cursor).
## Gamepad: A jump, X attack A, Y attack B, B dash, RT grapple, LB parry, RB interact, LT vial, Start pause,
## left stick + d-pad move. (Day 01, GG: grapple E and parry F; interact moved from E to Q, nothing reads it yet.)
## Run 11 lane D (GG plays on a trackpad; brief: specials on a key and the mouse side buttons, the pad's bumpers cycle specials, the
## d-pad switches weapons): attack_b also on C and both mouse side buttons; special_next / special_prev on RB / LB (HeroCombat.cycle_special);
## parry moved to LT, interact to d-pad down, the Grimoire (skills) to Back, vial to L3; the d-pad left / up / right pick weapon 1 / 2 / 3
## (the left stick moves); R3 still steps to the next weapon.


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = code
	return e


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e


func _axis(axis: JoyAxis, dir: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = dir
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = -1
	e.button_index = button
	return e


func _init() -> void:
	var actions: Dictionary[String, Array] = {
		"move_left": [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)],
		"move_right": [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)],
		"move_up": [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)],
		"move_down": [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)],
		"jump": [_key(KEY_SPACE), _pad(JOY_BUTTON_A)],
		"attack_a": [_key(KEY_J), _mouse(MOUSE_BUTTON_LEFT), _pad(JOY_BUTTON_X)],
		"attack_b": [_key(KEY_K), _key(KEY_C), _mouse(MOUSE_BUTTON_RIGHT), _mouse(MOUSE_BUTTON_XBUTTON1), _mouse(MOUSE_BUTTON_XBUTTON2), _pad(JOY_BUTTON_Y)],
		"dash": [_key(KEY_L), _key(KEY_SHIFT), _pad(JOY_BUTTON_B)],
		"parry": [_key(KEY_F), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"interact": [_key(KEY_Q), _pad(JOY_BUTTON_DPAD_DOWN)],
		"vial": [_key(KEY_R), _pad(JOY_BUTTON_LEFT_STICK)],
		"grapple": [_key(KEY_E), _mouse(MOUSE_BUTTON_MIDDLE), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],
		"pause": [_key(KEY_ESCAPE), _pad(JOY_BUTTON_START)],
		# Night 02 A2: keys 1-4 pick the weapon (1 Ferrum, 2 Arcanum, 3 Sagitta, 4 Umbra; the mouse wheel is read by HeroCombat),
		# the pad sticks' clicks step through them, Tab opens the skill tree
		"weapon_1": [_key(KEY_1), _pad(JOY_BUTTON_DPAD_LEFT)], "weapon_2": [_key(KEY_2), _pad(JOY_BUTTON_DPAD_UP)],
		"weapon_3": [_key(KEY_3), _pad(JOY_BUTTON_DPAD_RIGHT)], "weapon_4": [_key(KEY_4)],
		"weapon_next": [_pad(JOY_BUTTON_RIGHT_STICK)], "weapon_prev": [],
		"special_next": [_pad(JOY_BUTTON_RIGHT_SHOULDER)], "special_prev": [_pad(JOY_BUTTON_LEFT_SHOULDER)],
		"skills": [_key(KEY_TAB), _pad(JOY_BUTTON_BACK)],
	}
	for action: String in actions:
		var deadzone: float = 0.35 if action.begins_with("move_") else 0.5
		ProjectSettings.set_setting("input/" + action, {"deadzone": deadzone, "events": actions[action]})
	var err: Error = ProjectSettings.save()
	print("setup_input: saved %d actions, err=%d" % [actions.size(), err])
	quit(0 if err == OK else 1)
