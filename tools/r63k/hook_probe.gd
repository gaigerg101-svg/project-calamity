extends Node
## Run 63 K (the grapple's refinements, FEEL > R63 COMBAT --row=on|off): a person-paced probe in MoveKit's flat arena, capture-free.
##   EARLY: he runs right (RIGHT held) toward a ring 60 px above his chest; E is pressed k ticks BEFORE the ring comes into the hook's 300 px reach
##          (k = 4..8, four tries each = 20), aimed at the ring (the mouse on it); a try counts when the hook holds the RING within 70 ticks.
##   CANCEL: he hooks a ring 260 px ahead and Jump is pressed 8 ticks into the pull, LEFT held from then on; printed: the ticks from the jump until
##          his x speed first moves toward LEFT (control back), and Grapple.keep_until - tick at the release.
##   python tools/godot_slot.py --timeout 120 -- --headless --fixed-fps 60 --audio-driver Dummy --path . res://tools/r63k/hook_probe.tscn -- --row=on
## Prints "R63K HOOK ..." lines.

const RING_UP: float = 60.0
const RUN_LEAD_PX: float = 140.0

var row_on: bool = true
var _hero: Hero = null
var _ring: GrappleRing = null
var _t: int = 0
var _trial: int = 0
var _k: int = 4
var _phase: StringName = &"setup"
var _f: int = 0
var _pressed: bool = false
var _press_t: int = -1
var _hits: Dictionary = {}  ## k -> hooked count
var _tries: Dictionary = {}
var _cancel_rows: PackedStringArray = PackedStringArray()
var _cancel_i: int = 0
var _jump_t: int = -1
var _vx0: float = 0.0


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
	R61Scope.register_f2()
	R62Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_COMBAT, row_on)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	_hero.max_hp = 99
	_hero.hp = 99
	_ring = GrappleRing.new()
	_hero.get_parent().add_child(_ring)
	_phase = &"early_reset"


func _release_all() -> void:
	for a: StringName in [&"move_right", &"move_left", &"grapple", &"jump"]:
		Input.action_release(a)


func _reset_hero(x: float) -> void:
	_hero.grapple.cancel(&"probe")
	_hero.grapple.r63k_pend = 0
	_hero.global_position = Vector2(x, MoveKit.FLOOR_Y)
	_hero.velocity = Vector2.ZERO
	if _hero.state == &"grapple":
		_hero.set_state(&"idle")


func _dist() -> float:
	return _hero.grapple.pull_point().distance_to(_ring.global_position)


func _physics_process(_d: float) -> void:
	if _hero == null:
		return
	_t += 1
	_f += 1
	match _phase:
		&"early_reset":
			_release_all()
			var rx: float = 2500.0  # MoveKit's floor runs x -2000..4000: every try from the same spot
			_ring.global_position = Vector2(rx, MoveKit.FLOOR_Y - 30.0 - RING_UP)
			var reach_dx: float = sqrt(300.0 * 300.0 - RING_UP * RING_UP)
			_reset_hero(rx - reach_dx - RUN_LEAD_PX)
			_k = 4 + (_trial % 5)
			_pressed = false
			_press_t = -1
			_f = 0
			_phase = &"early_run"
		&"early_run":
			Input.action_press(&"move_right")
			_hero.grapple.aim_point = _ring.global_position
			var v: float = maxf(absf(_hero.velocity.x) / 60.0, 1.0)
			if not _pressed and _f > 20 and _dist() <= 300.0 + v * float(_k) and _dist() > 300.0:
				Input.action_press(&"grapple")
				_pressed = true
				_press_t = _t
			elif _pressed and _t == _press_t + 2:
				Input.action_release(&"grapple")
			var held: bool = _hero.grapple.anchor_kind == &"ring" and _hero.grapple.attached()
			if _pressed and (held or _t - _press_t > 70):
				_tries[_k] = int(_tries.get(_k, 0)) + 1
				if held:
					_hits[_k] = int(_hits.get(_k, 0)) + 1
				_trial += 1
				_phase = &"early_reset" if _trial < 20 else &"cancel_reset"
			elif _f > 400:
				_tries[_k] = int(_tries.get(_k, 0)) + 1
				_trial += 1
				_phase = &"early_reset" if _trial < 20 else &"cancel_reset"
		&"cancel_reset":
			_release_all()
			var cx: float = -1500.0
			_reset_hero(cx)
			_ring.global_position = Vector2(cx + 260.0, MoveKit.FLOOR_Y - 30.0 - 40.0)
			_hero.grapple.aim_point = _ring.global_position
			_f = 0
			_jump_t = -1
			_phase = &"cancel_hook"
		&"cancel_hook":
			if _f == 6:
				Input.action_press(&"grapple")
			elif _f == 8:
				Input.action_release(&"grapple")
			if _hero.grapple.phase == Grapple.PHASE_PULL and _hero.grapple._pulled == 8 and _jump_t < 0:
				Input.action_press(&"jump")
				Input.action_press(&"move_left")
				_jump_t = _t
				_vx0 = _hero.velocity.x
			if _jump_t > 0 and _t == _jump_t + 1:
				_cancel_rows.append("keep_left=%d" % (_hero.grapple.keep_until - _hero.tick))
			if _jump_t > 0 and _t > _jump_t + 1 and _hero.velocity.x < _vx0 - 0.5:
				_cancel_rows.append("control_after=%d ticks (vx %.0f -> %.0f) phase=%s" % [_t - _jump_t, _vx0, _hero.velocity.x, String(_hero.grapple.phase)])
				_next_cancel()
			elif _jump_t > 0 and _t > _jump_t + 60:
				_cancel_rows.append("control_after=>60 ticks")
				_next_cancel()
			elif _f > 200:
				_cancel_rows.append("never pulled")
				_next_cancel()


func _next_cancel() -> void:
	_release_all()
	_cancel_i += 1
	if _cancel_i < 5:
		_phase = &"cancel_reset"
		return
	var parts: PackedStringArray = PackedStringArray()
	var tot: int = 0
	var hit: int = 0
	for k: int in range(4, 9):
		parts.append("k%d %d/%d" % [k, int(_hits.get(k, 0)), int(_tries.get(k, 0))])
		tot += int(_tries.get(k, 0))
		hit += int(_hits.get(k, 0))
	print("R63K HOOK row=%s EARLY hooked %d of %d (%s) buffered_throws=%d" % ["on" if row_on else "off", hit, tot, ", ".join(parts), R63Grapple.buffered_throws])
	print("R63K HOOK row=%s CANCEL %s" % ["on" if row_on else "off", " | ".join(_cancel_rows)])
	get_tree().quit(0)
