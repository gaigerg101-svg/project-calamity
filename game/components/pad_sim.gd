class_name PadSim
extends RefCounted
## Run 35 lane U, item 8 (brief: "full controller play ... run the whole BEGIN walk once with pad input only"): presses an ACTION the way a gamepad does. The action's own pad binding in the InputMap
## (a button, or a stick axis at full tilt) is sent as a real InputEventJoypadButton / InputEventJoypadMotion through Input.parse_input_event, so everything that listens (the sampler, the menus,
## the HUD's "last device used" prompts, the tree) sees a pad. An action with no pad binding is reported (`missing`) and NOT pressed another way: a pad-only walk that needs it fails loudly.
## Used by tools/bots/walkthrough.gd --pad=1 and tests/r35_u_pad_test.gd. InputSampler.pad_aim_sim turns the bots' mouse aim into the right stick.

static var missing: Array[StringName] = []  ## actions asked for that have no pad binding
static var sent: int = 0  ## pad events sent (tests, the walk's log)


## The first joypad event bound to `action` (a button or an axis), null when it has none.
static func event_of(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return e
	return null


## Press (on) or release (off) `action` with its pad input. False when it has no pad binding.
static func set_action(action: StringName, on: bool) -> bool:
	var src: InputEvent = event_of(action)
	if src == null:
		if not missing.has(action):
			missing.append(action)
		return false
	var e: InputEvent = src.duplicate() as InputEvent
	if e is InputEventJoypadButton:
		(e as InputEventJoypadButton).pressed = on
	elif e is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = e as InputEventJoypadMotion
		m.axis_value = (1.0 if m.axis_value >= 0.0 else -1.0) if on else 0.0
	Input.parse_input_event(e)
	sent += 1
	return true


## A stick pushed to `v` (-1..1 on both axes) as the right stick: the aim.
static func right_stick(v: Vector2) -> void:
	for pair: Array in [[JOY_AXIS_RIGHT_X, v.x], [JOY_AXIS_RIGHT_Y, v.y]]:
		var m: InputEventJoypadMotion = InputEventJoypadMotion.new()
		m.axis = pair[0] as JoyAxis
		m.axis_value = float(pair[1])
		Input.parse_input_event(m)
		sent += 1


static func reset() -> void:
	missing.clear()
	sent = 0
