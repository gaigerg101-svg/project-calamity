class_name R55AttackSets
extends RefCounted
## Run 55 lane D (GG 28 Nov 17:48: "enemy attacks ... more well thought out and more parriable at times"; docs/goal55/ATTACK_SETS.md): each route enemy's
## LEARNABLE ATTACK SET, read from data/enemies/r55/sets.json behind F2 WORLD > R55 ATTACK SETS (every call site asks R55Scope.attack_sets() first).
## "Few poses, many patterns": no new drawing; a set is order, repetition, pairing and colour over the attacks each kind already has.
##   * a STRING (kinds.<id>.string): the steps play one after another (IchorEnemy._end_attack -> chain()); a step that is not the last recovers link_f ticks
##     and the next step's tell starts at once; the LAST step is the attack's own ticks, so a gold finisher is the red attack tick for tick (RULES_E E4)
##     and comes >= 14 ticks after the blow before it (E3). The string breaks (back to its own AI) when he is farther than break_px or break_dy_px away.
##   * EVERY N (kinds.<id>.every): Run 54's count (the Nth, 2Nth .. use of the attack gold, per enemy from its spawn).
##   * a PAIR (pairs[]): a lead (the distraction: a shot) and a follow (the threat: a blow) take turns, one tell at a time among the members within
##     radius_px (SnowEnemies.claim's rule, carried to the Wasteland), gap_f ticks after a blow; with follow_gold the threat's FIRST blow inside
##     follow_window_f ticks of the lead's blow is gold (every other use of it red while it has a partner).
## A gold step sets atk "r54_gold" so Run 54's one reward (R54EnemyGold: stagger 100, open x3), the gold cues and the baked-crimson swap follow it.
## Row OFF = Run 54 exactly (nothing here runs; tests/r55_d_sets_test.gd).

const STEP_META: StringName = &"r55_step"  ## the next step of the running string (0 = a string starts)
const USES_META: StringName = &"r55_uses"  ## attack id -> uses (the every-N count)
const FOLLOW_META: StringName = &"r55_follow_gold"  ## set by may_begin: this begin is a follow's first blow after its lead's

static var data_path: String = "res://data/enemies/r55/sets.json"  ## tests may point it at a fixture
static var _data: Dictionary = {}
static var _loaded: bool = false
## Pair turns: pair id -> {"until": frame, "holder": instance id, "lead_at": frame of the lead's last blow (-1 none), "lead_spent": bool}
static var turns: Dictionary = {}


## The whole file (cached; tests call clear()).
static func sets() -> Dictionary:
	if not _loaded:
		_loaded = true
		_data = {}
		if FileAccess.file_exists(data_path):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
			if v is Dictionary:
				_data = v as Dictionary
	return _data


## Tests: forget the cache and every pair turn.
static func clear() -> void:
	_loaded = false
	_data = {}
	turns = {}


## The kind's set for this attack ({} = none: Run 54 plays).
static func set_of(e: IchorEnemy, id: StringName) -> Dictionary:
	var k: Variant = (sets().get("kinds", {}) as Dictionary).get(String(e.enemy_id), null)
	if not (k is Dictionary):
		return {}
	var d: Dictionary = k as Dictionary
	return d if StringName(String(d.get("attack", ""))) == id else {}


static func has_set(e: IchorEnemy, id: StringName) -> bool:
	return not set_of(e, id).is_empty()


## The pair this kind belongs to ({} none) and its role (&"lead" / &"follow").
static func pair_of(e: IchorEnemy) -> Array:
	for p: Variant in (sets().get("pairs", []) as Array):
		var pd: Dictionary = p as Dictionary
		if String(e.enemy_id) in (pd.get("lead", []) as Array):
			return [pd, &"lead"]
		if String(e.enemy_id) in (pd.get("follow", []) as Array):
			return [pd, &"follow"]
	return []


## The pair's other members awake near this one (alive, within radius_px / dy_px).
static func partners(e: IchorEnemy, pd: Dictionary) -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	if not e.is_inside_tree():
		return out
	var kinds: Array = (pd.get("lead", []) as Array) + (pd.get("follow", []) as Array)
	var r: float = float(pd.get("radius_px", 560))
	var dy: float = float(pd.get("dy_px", 220))
	for n: Node in e.get_tree().get_nodes_in_group(&"enemies"):
		var o: IchorEnemy = n as IchorEnemy
		if o == null or o == e or o.dead or not is_instance_valid(o) or o.is_queued_for_deletion():
			continue
		if not (String(o.enemy_id) in kinds):
			continue
		if absf(o.global_position.x - e.global_position.x) <= r and absf(o.global_position.y - e.global_position.y) <= dy:
			out.append(o)
	return out


## begin_attack asks first: may this enemy start a tell now? (A pair member waits while another member holds the turn.) True also takes the turn.
static func may_begin(e: IchorEnemy, id: StringName) -> bool:
	e.set_meta(FOLLOW_META, false)
	if int(e.get_meta(STEP_META, 0)) > 0:
		return true  # a string's next step: the string holds the turn
	var pr: Array = pair_of(e)
	if pr.is_empty():
		return true
	var pd: Dictionary = pr[0] as Dictionary
	if partners(e, pd).is_empty():
		return true  # alone: no pair rule
	var show_x: Variant = e.get(&"show_lob_x")
	if id == &"heat_lob" and show_x != null and float(show_x) > 0.0:
		return true  # the Grenadier's one-off show lob (Run 44) is never held back (it would wait forever)
	var pid: String = String(pd.get("id", "pair"))
	var t: Dictionary = turns.get(pid, {"until": 0, "holder": 0, "lead_at": -1, "lead_spent": true}) as Dictionary
	var now: int = Engine.get_physics_frames()
	if now < int(t["until"]) and int(t["holder"]) != e.get_instance_id():
		return false
	var a: Dictionary = e.attack_data(id)
	var blow_at: int = now + maxi(int(a.get("tell_f", IchorEnemy.MIN_TELL_F)), e.min_tell())
	t["until"] = blow_at + int(a.get("active_f", 6)) + int(pd.get("lead_gap_f" if pr[1] == &"lead" else "gap_f", 24))
	t["holder"] = e.get_instance_id()
	if pr[1] == &"lead":
		t["lead_at"] = blow_at
		t["lead_spent"] = false
	else:
		var lead_at: int = int(t["lead_at"])
		if lead_at >= 0 and not bool(t["lead_spent"]) and now - lead_at <= int(pd.get("follow_window_f", 120)):
			t["lead_spent"] = true
			var ks: Dictionary = set_of(e, id)
			if bool(ks.get("follow_gold", false)):
				e.set_meta(FOLLOW_META, true)
	turns[pid] = t
	return true


## begin_attack, after Run 54's hook: the atk this use plays (a copy). A kind with no set for this attack: atk unchanged (Run 54).
static func apply(e: IchorEnemy, id: StringName, atk: Dictionary) -> Dictionary:
	atk = first_tell(e, id, atk)
	var s: Dictionary = set_of(e, id)
	if s.is_empty():
		return atk
	var a: Dictionary = e.attack_data(id).duplicate()  # fresh: Run 54's every-2nd gold does not apply to a kind with a set
	a["tell"] = "red"
	var single: bool = false
	if s.has("string") and s.has("string_every") and int(e.get_meta(STEP_META, 0)) == 0:
		var uses0: Dictionary = e.get_meta(USES_META, {}) as Dictionary
		var u0: int = int(uses0.get(String(id), 0)) + 1
		uses0[String(id)] = u0
		e.set_meta(USES_META, uses0)
		single = u0 % maxi(1, int(s["string_every"])) != 0  # string_every N: only the Nth, 2Nth .. use plays the string; the others are one plain red blow
	if s.has("string") and not single:
		var steps: Array = s["string"] as Array
		var step: int = clampi(int(e.get_meta(STEP_META, 0)), 0, steps.size() - 1)
		var st: Dictionary = steps[step] as Dictionary
		a["tell"] = String(st.get("tell", "red"))
		if st.has("tell_f"):
			a["tell_f"] = int(st["tell_f"])
		a["r55_string"] = true
		a["r55_step"] = step
		if step < steps.size() - 1:
			a["recover_f"] = int(s.get("link_f", 14))
			a["r55_next"] = true
			e.set_meta(STEP_META, step + 1)
		else:
			e.set_meta(STEP_META, 0)
		if step == 0 and String(e.enemy_id).begins_with("snow_"):
			SnowEnemies.claim(string_ticks(e, id))  # the Snow's one-tell-at-a-time rule: the whole string is this enemy's turn
	elif single:
		pass  # one plain red blow (the attack's own ticks)
	else:
		var n: int = int(s.get("every", 0))
		var follow: bool = bool(e.get_meta(FOLLOW_META, false))
		var paired: bool = bool(s.get("follow_gold", false)) and not pair_of(e).is_empty() and not partners(e, pair_of(e)[0] as Dictionary).is_empty()
		if paired:
			a["tell"] = "gold" if follow else "red"
		elif n > 0:
			var uses: Dictionary = e.get_meta(USES_META, {}) as Dictionary
			var u: int = int(uses.get(String(id), 0)) + 1
			uses[String(id)] = u
			e.set_meta(USES_META, uses)
			if u % n == 0:
				a["tell"] = "gold"
	if String(a["tell"]) == "gold":
		a["r54_gold"] = true  # Run 54's reward, cues and colour swap read this key
	a["r55_set"] = true
	return a


## RULES R7 (CLAUDE.md: a first-met tell is never under 30 ticks): sets.json "first_tell" {<kind>: {<attack>: ticks}}: this enemy's FIRST use of that attack tells at least
## that long (a copy of atk); every later use keeps its own quick tell (the Trials' pace is in the follow-ups, never in the first meeting).
static func first_tell(e: IchorEnemy, id: StringName, atk: Dictionary) -> Dictionary:
	var ft: Dictionary = ((sets().get("first_tell", {}) as Dictionary).get(String(e.enemy_id), {})) as Dictionary
	if not ft.has(String(id)):
		return atk
	var seen: Dictionary = e.get_meta(&"r55_first_seen", {}) as Dictionary
	if seen.has(String(id)):
		return atk
	seen[String(id)] = true
	e.set_meta(&"r55_first_seen", seen)
	var a: Dictionary = atk.duplicate()
	a["tell_f"] = maxi(int(a.get("tell_f", IchorEnemy.MIN_TELL_F)), int(ft[String(id)]))
	a["r55_first"] = true
	return a


## The ticks from a string's first tell to its last blow's end (its whole turn).
static func string_ticks(e: IchorEnemy, id: StringName) -> int:
	var s: Dictionary = set_of(e, id)
	var base: Dictionary = e.attack_data(id)
	var steps: Array = s.get("string", []) as Array
	var total: int = 0
	for i: int in steps.size():
		var st: Dictionary = steps[i] as Dictionary
		total += maxi(int(st.get("tell_f", base.get("tell_f", IchorEnemy.MIN_TELL_F))), e.min_tell()) + int(base.get("active_f", 6))
		if i < steps.size() - 1:
			total += int(s.get("link_f", 14))
	return total


## _end_attack asks first: when the blow that just recovered is not a string's last, the next step's tell starts now (true); else false (and the string is over).
static func chain(e: IchorEnemy) -> bool:
	if not bool(e.atk.get("r55_next", false)):
		reset(e)
		return false
	var s: Dictionary = set_of(e, e.atk_id)
	var h: Hero = e.hero
	if s.is_empty() or h == null or not is_instance_valid(h) or h.hp <= 0:
		reset(e)
		return false
	if absf(h.global_position.x - e.global_position.x) > float(s.get("break_px", 120)) or absf(h.global_position.y - e.global_position.y) > float(s.get("break_dy_px", 48)):
		reset(e)
		return false
	e.begin_attack(e.atk_id)
	return true


## A string's LAST tell (its finisher, step >= 1), its first close_f ticks: it slides toward him at close_px_s until he is within close_px in front (never off its ground,
## never when he is behind it, never turning). The string pursues: a hero knocked back by the blow before is not shoved at air (the lead's front probe).
static func close_in(e: IchorEnemy) -> void:
	var s: Dictionary = set_of(e, e.atk_id)
	var h: Hero = e.hero
	if s.is_empty() or not s.has("close_px") or h == null or not is_instance_valid(h) or bool(e.atk.get("r55_next", false)):
		return  # only the string's LAST tell closes in (the finisher comes to him; a middle blow that pursued too made a stand-still player eat 3 a string)
	if e.state_f >= int(s.get("close_f", 20)):
		e.velocity.x = 0.0
		return
	var dx: float = (h.global_position.x - e.global_position.x) * float(e.facing)
	if dx <= float(s["close_px"]) or not e.is_on_floor() or not SnowEnemies.ground_ahead(e, float(e.facing)):
		e.velocity.x = 0.0
		return
	e.velocity.x = float(e.facing) * float(s.get("close_px_s", 120))


## A string stops (a parry, a stagger, a death, its end): the next attack starts a new one.
static func reset(e: IchorEnemy) -> void:
	if e.has_meta(STEP_META):
		e.set_meta(STEP_META, 0)


## Tests / the doc: the step the running attack plays (-1 none).
static func step_now(e: IchorEnemy) -> int:
	return int(e.atk.get("r55_step", -1))


## RULES R5 (Run 41's P12 for every shot and every kind): a knock never throws him off his ground. The shot's knock is cut by SnowEnemies.edge_knock in the
## direction take_hit will push him (away from the source); a hero in the air is left alone (edge_knock's own rule). Row OFF: nothing changes.
static func edge_stop(hb: Hurtbox, info: HitInfo) -> void:
	if not R55Scope.attack_sets() or hb == null or info == null:
		return
	var h: Hero = hb.actor as Hero
	if h == null or not is_instance_valid(h):
		return
	var away: float = signf(h.global_position.x - info.source_pos.x)
	if away == 0.0:
		away = -float(h.facing)
	info.knockback.x = SnowEnemies.edge_knock(h, absf(info.knockback.x) * away, away)


## RULES R6: the icicle is a HAZARD (F2 R37 SNOW HAZARDS): one heart, never his last (a hazard never kills: kickoff 5.1), and its knock stops at an edge.
## On his last heart it is the hazard path (Hero._hazard_hit: 1 hp floor, the ink blink back to safe ground), as every other hazard.
static func icicle_hit(h: Hero, tip: Vector2) -> void:
	if h == null or not is_instance_valid(h):
		return
	if h.hp <= 1:
		if h.has_method(&"_hazard_hit") and not h.invulnerable and h.state != &"hurt":
			h.call(&"_hazard_hit")
		return
	var away: float = signf(h.global_position.x - tip.x)
	if away == 0.0:
		away = -float(h.facing)
	h.take_hit(1, tip, Vector2(absf(SnowEnemies.edge_knock(h, 160.0 * away, away)), -120.0))
