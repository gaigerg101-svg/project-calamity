class_name InputPrompts
extends RefCounted
## Run 11 lane D (brief: "button prompts follow the last device used"). The HUD sees every input event (HeroHud._input) and notes the
## device here: a pad button or a stick / trigger pushed past half = &"pad"; a key, a mouse click or a real mouse move = &"key".
## The key card, the door prompt (UiStyle.prompt), the F2 KEYS rows and the pause menu's footer ask `pad()` and `cap(...)`.

static var last: StringName = &"key"  ## &"key" (keyboard and mouse) or &"pad"
static var changes: int = 0  ## device switches seen (tests)


static func note(e: InputEvent) -> void:
	var to: StringName = last
	if e is InputEventJoypadButton:
		if (e as InputEventJoypadButton).pressed:
			to = &"pad"
	elif e is InputEventJoypadMotion:
		if absf((e as InputEventJoypadMotion).axis_value) > 0.5:
			to = &"pad"
	elif e is InputEventKey:
		if (e as InputEventKey).pressed:
			to = &"key"
	elif e is InputEventMouseButton:
		if (e as InputEventMouseButton).pressed:
			to = &"key"
	elif e is InputEventMouseMotion:
		if (e as InputEventMouseMotion).relative.length() > 2.0:
			to = &"key"
	if to != last:
		last = to
		changes += 1


static func pad() -> bool:
	return last == &"pad"


## The pad's short name for an action's first pad input ("A", "RB", "LT", "DPAD DOWN"), "" when it has none.
static func pad_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for e: InputEvent in InputMap.action_get_events(action):
		if GameSettings.device_kind(e) == &"pad":
			return InputNames.short(e).trim_prefix("PAD ")
	return ""


## A keyboard key cap ("Q") as the device in use shows it: on a pad, the pad input of the action whose first key that is ("DPAD DOWN").
## The cap is looked up by the action whose DEFAULT key it is, so a rebound key shows too (a door written with "Q" shows the new key).
static func cap(key: String) -> String:
	for a: StringName in GameSettings.REBIND_ACTIONS:
		var dflt: bool = false
		for e: InputEvent in GameSettings.default_events(a):
			if e is InputEventKey and InputNames.short(e) == key:
				dflt = true
				break
		if not dflt:
			continue
		if pad():
			var p: String = pad_label(a)
			return p if p != "" else key
		var now: String = GameSettings.binding_text(a, &"key")
		return now if now != "-" else key
	return key
