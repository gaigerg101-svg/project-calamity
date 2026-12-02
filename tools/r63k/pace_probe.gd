extends Node
## Run 63 K (C1's attack pace, for the locked row "Sword pace"): the real hero in MoveKit's flat arena holds ATTACK for 150 ticks with each weapon; every
## move's start tick and its first active (blow) tick are printed, FEEL > R63 COMBAT --row=on|off. Capture-free, headless.
##   python tools/godot_slot.py --timeout 60 -- --headless --fixed-fps 60 --audio-driver Dummy --path . res://tools/r63k/pace_probe.tscn -- --row=on
## Prints "R63K PACE row=.. weapon=.. moves=[id@start+blow, ...] blows_in_150=N".

var row_on: bool = true
var _hero: Hero = null
var _t: int = 0
var _wi: int = 0
var _moves: PackedStringArray = PackedStringArray()
var _cur: StringName = &""
var _start_t: int = 0
var _blow_seen: bool = false
var _blows: int = 0
var _last_frame: int = -1
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]
const HOLD_F: int = 150


func _ready() -> void:
	var pace: float = -1.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--row="):
			row_on = a.substr(6) == "on"
		elif a.begins_with("--pace="):
			pace = float(a.substr(7))
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	F2Tunables.persist = false
	HeroHud.enabled = false
	F2Tunables.set_value(R63Scope.ROW_COMBAT, row_on)
	if pace > 0.0:
		R63Combat.register_f2()
		F2Tunables.set_value(R63Combat.PACE_ROW, pace)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.combat.mana = 9999.0


func _physics_process(_d: float) -> void:
	if _hero == null:
		return
	_t += 1
	if _t == 10:
		_hero.combat.set_slot(&"a", WEAPONS[_wi])
	if _t < 20:
		return
	var local: int = _t - 20
	if local < HOLD_F:
		Input.action_press(&"attack_a")
	else:
		Input.action_release(&"attack_a")
	var r: MoveRunner = _hero.combat.runner
	if r.running and r.data != null:
		if r.data.id != _cur or r.frame < _last_frame:  # a new move (a repeat of the same id restarts its frame)
			_cur = r.data.id
			_start_t = local
			_blow_seen = false
		_last_frame = r.frame
		if not _blow_seen and r.in_active():
			_blow_seen = true
			_blows += 1
			_moves.append("%s@%d+%d" % [String(_cur), _start_t, local - _start_t])
	else:
		_cur = &""
		_last_frame = -1
	if local == HOLD_F + 40:
		print("R63K PACE row=%s weapon=%s blows_in_%d=%d moves=[%s]" % ["on" if row_on else "off", String(WEAPONS[_wi]), HOLD_F, _blows, ", ".join(_moves)])
		_wi += 1
		_moves.clear()
		_blows = 0
		_cur = &""
		_t = 0
		if _wi >= WEAPONS.size():
			get_tree().quit(0)
