extends Node
## Run 60 F (U9): does a KEYBOARD PLAYER lose held keys while a plugged-in pad streams stick drift?
## Real key events (InputEventKey through Input.parse_input_event, as the OS sends them) are held for HOLD_TICKS while a synthetic
## drifting joypad stream (every axis of device 0, |value| 0.01-0.04, the drift Run 59 measured on this desk: left X 0.02-0.03)
## arrives several times a tick. Each tick reads Input.is_action_pressed / get_action_strength and a live InputSampler (what the
## hero reads). Cases: the key on device 0 and on device -1 (both seen from OS drivers), drift on device 0; a big-drift case
## (0.30, under the 0.35 move deadzone); and, for the record, the bots' path (Input.action_press), which Run 59 found released.
## Prints one line per case and a verdict line: "PAD_PROBE RED" if a real key hold drops on any tick, else "PAD_PROBE GREEN".
## Run: python tools/godot_slot.py --timeout 120 -- --headless --path . res://tools/r60f/pad_probe.tscn

const HOLD_TICKS: int = 120
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack_a", &"attack_b", &"dash", &"parry", &"grapple", &"interact"]
const AXES: Array[int] = [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _cases: Array[Dictionary] = []
var _ci: int = -1
var _t: int = 0
var _lost: int = 0
var _lost_strength: int = 0
var _lost_sampler: int = 0
var _first_lost: int = -1
var _sampler: InputSampler = null
var _red: bool = false
var _lines: PackedStringArray = []


func _ready() -> void:
	_rng.seed = 60
	for a: StringName in ACTIONS:
		if not InputMap.has_action(a):
			continue
		var k: InputEventKey = _key_of(a)
		if k == null:
			continue
		for dev: int in [0, -1]:
			_cases.append({"action": a, "kind": "key", "dev": dev, "drift": 0.04, "pad": 0})
	for a: StringName in [&"move_left", &"move_right", &"jump"]:
		_cases.append({"action": a, "kind": "key", "dev": 0, "drift": 0.30, "pad": 0})  # a badly drifting stick, still under every deadzone
		_cases.append({"action": a, "kind": "key", "dev": 0, "drift": 0.04, "pad": 1})  # the pad enumerated as device 1
		_cases.append({"action": a, "kind": "api", "dev": 0, "drift": 0.04, "pad": 0})  # the bots' path (for the record, not the verdict)
	print("PAD_PROBE connected pads (headless sees none; the stream is synthetic): %s" % str(Input.get_connected_joypads()))
	_next()


func _key_of(a: StringName) -> InputEventKey:
	for e: InputEvent in InputMap.action_get_events(a):
		if e is InputEventKey:
			return e as InputEventKey
	return null


func _key_event(a: StringName, pressed: bool, dev: int) -> InputEventKey:
	var src: InputEventKey = _key_of(a)
	var k: InputEventKey = InputEventKey.new()
	k.device = dev
	k.physical_keycode = src.physical_keycode
	k.keycode = src.keycode if src.keycode != KEY_NONE else src.physical_keycode
	k.pressed = pressed
	return k


func _next() -> void:
	if _ci >= 0:
		_close_case()
	_ci += 1
	if _ci >= _cases.size():
		_finish()
		return
	var c: Dictionary = _cases[_ci]
	_t = 0
	_lost = 0
	_lost_strength = 0
	_lost_sampler = 0
	_first_lost = -1
	_sampler = InputSampler.new()
	var a: StringName = c["action"]
	if String(c["kind"]) == "key":
		Input.parse_input_event(_key_event(a, true, int(c["dev"])))
	else:
		Input.action_press(a)
	Input.flush_buffered_events()


func _drift(c: Dictionary) -> void:
	var amp: float = float(c["drift"])
	for _rep: int in 3:  # a real pad sends several motion events a tick while it drifts
		for ax: int in AXES:
			var m: InputEventJoypadMotion = InputEventJoypadMotion.new()
			m.device = int(c["pad"])
			m.axis = ax as JoyAxis
			var v: float = _rng.randf_range(0.01, amp)
			if ax != JOY_AXIS_TRIGGER_LEFT and ax != JOY_AXIS_TRIGGER_RIGHT and _rng.randf() < 0.5:
				v = -v
			m.axis_value = v
			Input.parse_input_event(m)
	Input.flush_buffered_events()


func _physics_process(_delta: float) -> void:
	if _ci < 0 or _ci >= _cases.size():
		return
	var c: Dictionary = _cases[_ci]
	var a: StringName = c["action"]
	_drift(c)
	_sampler.sample()
	_t += 1
	var pressed: bool = Input.is_action_pressed(a)
	var strength: float = Input.get_action_strength(a)
	if not pressed:
		_lost += 1
		if _first_lost < 0:
			_first_lost = _t
	if strength < 0.99:
		_lost_strength += 1
	if InputSampler.ACTIONS.has(a) and not _sampler.held(a):
		_lost_sampler += 1
	if _t >= HOLD_TICKS:
		_next()


func _close_case() -> void:
	var c: Dictionary = _cases[_ci]
	var a: StringName = c["action"]
	if String(c["kind"]) == "key":
		Input.parse_input_event(_key_event(a, false, int(c["dev"])))
	else:
		Input.action_release(a)
	Input.flush_buffered_events()
	var bad: bool = _lost > 0 or _lost_strength > 0 or _lost_sampler > 0
	var verdict: String = "LOST" if bad else "held"
	if bad and String(c["kind"]) == "key":
		_red = true
	var line: String = "PAD_PROBE %-10s %-3s keydev=%2d pad=%d drift<=%.2f  ticks=%d lost_pressed=%d lost_strength=%d lost_sampler=%d first_lost=%d  %s" % [
		String(a), String(c["kind"]), int(c["dev"]), int(c["pad"]), float(c["drift"]), HOLD_TICKS, _lost, _lost_strength, _lost_sampler, _first_lost, verdict]
	print(line)
	_lines.append(line)


func _finish() -> void:
	var keys: int = 0
	var api_lost: int = 0
	for i: int in _cases.size():
		if String(_cases[i]["kind"]) == "key":
			keys += 1
	for l: String in _lines:
		if l.contains(" api ") and l.ends_with("LOST"):
			api_lost += 1
	print("PAD_PROBE bots' path (Input.action_press) released by drift in %d of 3 cases (Run 59's harness fact)" % api_lost)
	print("PAD_PROBE %s: real key holds through a drifting pad: %d cases, %s" % ["RED" if _red else "GREEN", keys, "a hold dropped" if _red else "no hold dropped on any tick"])
	get_tree().quit(1 if _red else 0)
