extends Node
## Run 63 K (C5's probe, capture-free): the real hero in MoveKit's flat arena holds RIGHT at full run; a blow lands (take_hit 1 from behind); his x speed is
## printed every tick from the hit to 70 ticks after it, with FEEL > R63 COMBAT --row=on|off. A person's input: RIGHT held the whole time.
##   python tools/godot_slot.py --timeout 60 -- --headless --fixed-fps 60 --audio-driver Dummy --path . res://tools/r63k/slow_probe.tscn -- --row=on
## Prints "R63K SLOW row=.. t=.. vx=.." and a summary: run px/tick before, the ticks at <= 0.9 x run after control is back, the lowest vx then.

var row_on: bool = true
var _hero: Hero = null
var _t: int = 0
var _hit_t: int = -1
var _run_vx: float = 0.0
var _rows: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--row="):
			row_on = a.substr(6) == "on"
	await get_tree().process_frame
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	F2Tunables.persist = false
	HeroHud.enabled = false
	F2Tunables.set_value(R63Scope.ROW_COMBAT, row_on)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.max_hp = 50
	_hero.hp = 50


func _physics_process(_d: float) -> void:
	if _hero == null:
		return
	_t += 1
	Input.action_press(&"move_right")
	if _t == 90:
		_run_vx = absf(_hero.velocity.x)
		_hit_t = _t
		_hero.take_hit(1, _hero.global_position + Vector2(-20.0, 0.0), Vector2(0.0, -40.0))
	if _hit_t > 0 and _t <= _hit_t + 75:
		_rows.append("%d %.1f %s" % [_t - _hit_t, _hero.velocity.x, String(_hero.state)])
	if _hit_t > 0 and _t == _hit_t + 76:
		var slow: int = 0
		var low: float = INF
		for r: String in _rows:
			var p: PackedStringArray = r.split(" ")
			var dt: int = int(p[0])
			var vx: float = float(p[1])
			if dt > 22 and p[2] != "stagger":
				low = minf(low, vx)
				if vx <= _run_vx * 0.9:
					slow += 1
		print("R63K SLOW row=%s run_vx=%.1f px/s ticks_slow_after_control=%d lowest_vx_after_control=%.1f (x%.2f)" % ["on" if row_on else "off", _run_vx, slow, low, low / maxf(_run_vx, 1.0)])
		print("R63K SLOW rows " + " | ".join(_rows))
		Input.action_release(&"move_right")
		get_tree().quit(0)
