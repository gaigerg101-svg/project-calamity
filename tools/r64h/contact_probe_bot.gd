extends RefCounted
## Run 64 lane H, P5: THE CONTACT PROBES (GG 09:0x: "all the bosses need a constant active hitbox make sure it works"). Loaded by path through either
## stage's --bot= (tools/r57/boss_balance.tscn: the Iron Procession; tools/r60b/boss_balance.tscn: the Headmaster), the mode from --cheese=:
##   states : the fight is driven by direct blows on the boss's own hurtbox (2.5 % of its max HP every 90 ticks, through its hit code: chip, plates,
##            lines, kneels, the shed, the hex, the plea, the death); on the FIRST frame of every new state key (state / move / pose / phase) the hero's
##            grace is cleared and he is stepped into the body as drawn (a leg on the floor for the Procession, the robe for the Headmaster); touched =
##            the shared rule's touch count rose within 2 frames. Every 61 ticks an UNFORCED step too (no grace cleared): those show the 60-tick grace.
##   held   : no blows; he is pinned inside the body every frame for 90 s (the worst case of standing in it): touches must be >= 60 ticks apart.
##   still  : no blows; placed beside the body (touching its edge), then no input for 90 s; then he walks away from it for 120 ticks (escape px >= 60).
## Report (the stage prints it in each fight's "bot"): the state table, every touch with its tick and state, the gaps (contact and any HP loss), escape.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"interact"]

var hero: Hero = null
var boss: Node2D = null
var reader: RefCounted = null
var cheese: String = "states"
var choice: String = "kill"
var last_act: String = ""
var t: int = 0
var table: Dictionary = {}  ## key -> {"seen", "tests", "touched", "exempt", "first_touch_t"}
var touches: Array[Dictionary] = []  ## {t, key, forced}
var losses: Array[int] = []  ## ticks his HP fell (any source)
var _hp_prev: int = -1
var _pending: Dictionary = {}  ## {"at", "key", "n0", "forced"}
var _last_key: String = ""
var _last_test: int = -999
var _blow_every: int = 90
var _escape_from: float = INF
var escape_px: float = -1.0
var still_at: Vector2 = Vector2.INF
var _tc_prev: int = 0


func setup(h: Hero, b: Node2D, r: RefCounted, _seed_v: int, _span: Vector2) -> void:
	hero = h
	boss = b
	reader = r


func release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func _contact() -> R64Contact:
	return boss.get(&"r64_contact") as R64Contact if is_instance_valid(boss) and &"r64_contact" in boss else null


func _key() -> String:
	var mv: String = String(boss.get(&"move_id")) if boss.get(&"move_id") != null else ""
	var pose: String = String(boss.get(&"pose_id")) if boss.get(&"pose_id") != null else ""
	var ph: int = int(boss.get(&"phase")) if boss.get(&"phase") != null else 0
	var gone: bool = bool(boss.get(&"_gone")) if boss.get(&"_gone") != null else false
	return "p%d %s/%s/%s%s" % [ph, String(boss.get(&"state")), mv, pose, " GONE" if gone else ""]


## A spot inside the body as drawn: a part that reaches the floor (a leg, the robe), its middle, his feet on the floor.
func _inside() -> Vector2:
	var parts: Array = boss.call(&"r64_body_parts") as Array
	var fy: float = boss.global_position.y
	var best: Rect2 = Rect2()
	var found: bool = false
	for v: Variant in parts:
		var r: Rect2 = v as Rect2
		if r.end.y > fy - 30.0 and (not found or r.size.x > best.size.x):
			best = r
			found = true
	if not found and not parts.is_empty():
		best = parts[0] as Rect2
		return Vector2(best.get_center().x, minf(fy, best.end.y + 30.0))
	return Vector2(best.get_center().x, fy) if found else Vector2.INF


func _place(p: Vector2) -> void:
	if p == Vector2.INF:
		return
	hero.global_position = p
	hero.velocity = Vector2.ZERO


func _blow() -> void:
	var hb: Hurtbox = null
	for nm: StringName in [&"hull_box", &"body_box"]:
		if nm in boss:
			hb = boss.get(nm) as Hurtbox
			break
	if hb == null or not hb.enabled or hb.on_hit.is_null():
		return
	var info: HitInfo = HitInfo.new()
	info.attacker = hero
	info.team = &"hero"
	var mx: int = int((boss.get(&"health") as Health).max_hp)
	info.damage = maxi(1, roundi(float(mx) * 0.025))
	info.source_pos = hero.global_position
	info.contact = hb.global_rect().get_center()
	info.hitstop_f = 4
	hb.on_hit.call(info)


func tick(_fresh: Array[String]) -> void:
	t += 1
	if not is_instance_valid(boss) or not is_instance_valid(hero):
		return
	var c: R64Contact = _contact()
	if c == null:
		return
	# every HP loss (any source) and every touch that cost HP
	if _hp_prev >= 0 and hero.hp < _hp_prev:
		losses.append(t)
	_hp_prev = hero.hp
	var live: bool = bool(boss.call(&"r64_body_live"))
	var key: String = _key()
	var e: Dictionary = table.get(key, {"seen": 0, "tests": 0, "touched": 0, "exempt": not live, "first_touch_t": -1}) as Dictionary
	e["seen"] = int(e["seen"]) + 1
	table[key] = e
	var grew: bool = c.touches > _tc_prev  # a touch in the physics frames since the last tick
	var consumed: bool = false
	if not _pending.is_empty():
		if c.touches > int(_pending["n0"]):
			var pe: Dictionary = table[String(_pending["key"])] as Dictionary
			pe["touched"] = int(pe["touched"]) + 1
			if int(pe["first_touch_t"]) < 0:
				pe["first_touch_t"] = t
			touches.append({"t": t, "key": String(_pending["key"]), "forced": bool(_pending["forced"])})
			_pending = {}
			consumed = true
		elif t - int(_pending["at"]) >= 3:
			_pending = {}
	if grew and not consumed:
		touches.append({"t": t, "key": key, "forced": false})  # a touch outside a test (held / still / the boss walking onto him)
	_tc_prev = c.touches
	var n_before: int = c.touches
	match cheese:
		"held":
			if t <= 5400:
				_place(_inside())
				last_act = "held inside"
			else:
				_walk_away()
		"still":
			if t == 120:  # after his spawn grace
				var p: Vector2 = _inside()
				var parts: Array = boss.call(&"r64_body_parts") as Array
				var lo: float = INF
				var hi: float = -INF
				for v: Variant in parts:
					var r: Rect2 = v as Rect2
					if r.end.y > boss.global_position.y - 30.0:
						lo = minf(lo, r.position.x)
						hi = maxf(hi, r.end.x)
				if lo <= hi:
					p = Vector2(lo - 5.0, boss.global_position.y)  # beside the body: his right edge 1 px into its left edge
				_place(p)
				still_at = p
			if t > 5400:
				_walk_away()
			else:
				last_act = "still"
		_:
			if t % _blow_every == 0 and live:
				_blow()
			if t == 420 and boss.has_method(&"_r63_break_plate") and int(boss.get(&"phase")) == 1:
				boss.call(&"_r63_break_plate")  # a plate breaks as a PERFECT parry breaks it (the plate flies): stepped into too
			if t >= 480 and t <= 900 and boss.has_method(&"_begin_kneel") and int(boss.get(&"phase")) == 1 and String(boss.get(&"state")) == "idle" and not table.keys().any(func(k: Variant) -> bool: return String(k).contains(" kneel/")):
				boss.call(&"_begin_kneel", 90)  # the kneel a parried ram or bolt starts (blows count x2): stepped into too
			if t >= 900 and t % 300 == 0 and &"blinks" in boss and String(boss.get(&"state")) == "idle" and not table.keys().any(func(k: Variant) -> bool: return String(k).contains(" parried/")):
				boss.call(&"set_state", &"parried")  # the Headmaster's parried stagger (a parried gold seed's state) is stepped into too
			var untested: bool = int(e["touched"]) == 0 and int(e["tests"]) < 4  # a step that missed (his own stagger, a push the same frame) is tried again
			if live and _pending.is_empty() and hero.state != &"hurt" and (untested or t - _last_test >= 61):
				var forced: bool = untested
				if forced:
					hero.hurt_iframes = false  # the probe clears his grace so the new state is tested now (only on a NEW state; the 61-tick steps keep it)
					hero._hurt_safe_until = -1
				if not hero.invulnerable:
					_place(_inside())
					e["tests"] = int(e["tests"]) + 1
					_pending = {"at": t, "key": key, "n0": n_before, "forced": forced}
					_last_test = t
					last_act = "step in (%s)" % key
			_last_key = key


var _esc_dir: float = 0.0
var _esc_last: float = INF
var _esc_stuck: int = 0


## He walks away from the body; a wall at his back (no step in 20 ticks) turns him the other way, through the body on its grace.
func _walk_away() -> void:
	if _escape_from == INF:
		_escape_from = hero.global_position.x
		_esc_dir = -1.0 if hero.global_position.x < boss.global_position.x else 1.0
	if _esc_last != INF and absf(hero.global_position.x - _esc_last) < 0.2:
		_esc_stuck += 1
		if _esc_stuck >= 20:
			_esc_dir = -_esc_dir
			_esc_stuck = 0
	else:
		_esc_stuck = 0
	_esc_last = hero.global_position.x
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	Input.action_press(&"move_left" if _esc_dir < 0.0 else &"move_right")
	escape_px = maxf(escape_px, absf(hero.global_position.x - _escape_from))
	last_act = "walk away"


func _min_gap(ts: Array) -> int:
	var g: int = 999999
	for i: int in range(1, ts.size()):
		g = mini(g, int(ts[i]) - int(ts[i - 1]))
	return g


func report() -> Dictionary:
	var c: R64Contact = _contact()
	var tt: Array = []
	var unforced: Array = []
	for d: Dictionary in touches:
		tt.append(int(d["t"]))
		if not bool(d["forced"]):
			unforced.append(int(d["t"]))
	var not_touched: Array = []
	var exempt: Array = []
	for k: Variant in table.keys():
		var e: Dictionary = table[k] as Dictionary
		if bool(e["exempt"]):
			exempt.append(String(k))
		elif int(e["tests"]) > 0 and int(e["touched"]) == 0:
			not_touched.append(String(k))
	return {"mode": cheese, "ticks": t, "touches": c.touches if c != null else -1, "refused": c.refused if c != null else -1, "overlap_f": c.overlap_f if c != null else -1,
		"min_gap_unforced_contact": _min_gap(unforced), "min_gap_any_loss": _min_gap(losses), "losses": losses.size(), "escape_px": snappedf(escape_px, 0.1),
		"keys": table.size(), "keys_tested": table.values().filter(func(e: Dictionary) -> bool: return int(e["tests"]) > 0).size(),
		"keys_not_touched": not_touched, "keys_exempt": exempt, "table": table, "touch_log": touches.slice(0, 60)}
