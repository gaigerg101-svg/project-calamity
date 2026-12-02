class_name DesireBrain
extends RefCounted
## Run 16 lane A: how Desire decides (docs/design/DESIRE_FIGHT.md v2, section 2). It has no body: DesireFinale asks it what to do and does it.
##   plan    it picks the next move (or a string) BEFORE it moves: weighted, never the same move more than twice in a row (F7), a move passed
##           over `miss_cap` times is forced, a second denial move never starts while hazards stand (F4)
##   place   DesireFinale takes it to the move's start band (stalk, or the Veil when that is too far or out of the frame)
##   go      the tell starts only in the frame (F8); Events.boss_move_started
##   tempo   a flurry of 1-3 plans, then a breath. The aggression meter (0-1) rises as he hurts it and falls when he is hit: it sets the breath,
##           the link between plans, the stalk speed, the string chance and whether fast variants and the feint are allowed
## Numbers: data/bosses/desire.json > finale.brain; every one is an F2 FINALE row. It reads only what a player could see it react to: where
## he is, where he was, what landed.

const TAB: String = "FINALE"
const CAMP_RADIUS: float = 44.0

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var phase: StringName = &"chamber"
var aggr: float = 0.3
var plan: Array[Dictionary] = []  ## what it has decided to do next: [{move, link}] (link = ticks to wait before that step)
var flurry_left: int = 1
var history: Array[StringName] = []  ## base ids of the moves it picked, oldest first (the last 4)
var misses: Dictionary[StringName, int] = {}  ## picks since each move was last chosen
var picks: Dictionary[StringName, int] = {}
var place_f: int = 0  ## ticks spent getting to the planned move's start band
var since_feint: int = 99  ## real moves of the feint's kind since the last feint
var last_was_feint: bool = false
var feints: int = 0
var hazards_alive: bool = false  ## DesireFinale sets it: something it left in the world still stands
var tick_n: int = 0
var hero_hit_tick: int = -100000
var camp_x: float = 0.0
var camp_f: int = 0
var far_f: int = 0
var away_f: int = 0
var _last_gap: float = 0.0
var breaths: int = 0
var hero_vx: float = 0.0  ## his speed across, px a tick, as it sees it (the Stoop leads him by it)
var _last_hero_x: float = 0.0
var strings: int = 0
var shots: Array[int] = []  ## the ticks of his recent ranged hits
var answer_tick: int = -100000
var last_answer: StringName = &""
var hops: int = 0
var counters: int = 0


static func cfg() -> Dictionary:
	return DesireMoves.brain_json()


static func on() -> bool:
	return F2Tunables.get_b(&"r16_brain", bool(cfg().get("on", true)))


static func register_f2() -> void:
	if F2Tunables.has(&"r16_brain"):
		return
	var c: Dictionary = cfg()
	F2Tunables.add_toggle(TAB, &"r16_brain", "NEW BRAIN (R16)", "ON (Run 16): it plans a move, goes to its spot, attacks in flurries and breathes; the Snatch replaces the Palm Reach. OFF: Run 15's picker", bool(c.get("on", true)))
	F2Tunables.add_number(TAB, &"brain_aggr_dmg", "AGGR PER DAMAGE", "Run 16: how much each point of damage you deal raises its aggression (0-1 meter), in thousandths", 0.0, 20.0, 0.5, float(c.get("aggr_per_damage", 0.0025)) * 1000.0)
	F2Tunables.add_number(TAB, &"brain_aggr_parry", "AGGR PER PARRY %", "Run 16: what a parry adds to its aggression", 0.0, 30.0, 1.0, float(c.get("aggr_per_parry", 0.06)) * 100.0)
	F2Tunables.add_number(TAB, &"brain_aggr_hit", "AGGR WHEN HE IS HIT %", "Run 16: what its aggression loses when it hits you (a hit buys you air)", 0.0, 60.0, 5.0, float(c.get("aggr_when_hit", 0.25)) * 100.0)
	F2Tunables.add_number(TAB, &"brain_mercy_f", "MERCY (ticks)", "Run 16: after it hits you, no new tell starts for this long", 0.0, 120.0, 5.0, float(c.get("mercy_f", 45)))
	F2Tunables.add_number(TAB, &"brain_frame_px", "TELL FRAME (px)", "Run 16: a tell starts only when it is this close across and inside the camera frame; else it stalks or veils in first", 200.0, 640.0, 20.0, float(c.get("frame_px", 500)))
	F2Tunables.add_number(TAB, &"brain_veil_px", "VEIL BEYOND (px)", "Run 16: further than this from its start spot it teleports (the Veil) instead of stalking", 160.0, 900.0, 20.0, float(c.get("veil_px", 360)))
	var ha: Dictionary = c.get("hit_answer", {}) as Dictionary
	F2Tunables.add_number(TAB, &"brain_hop_pct", "HIT ANSWER: HOP BACK %", "Run 16: hit while it is not attacking, the chance it hops back out of reach (never twice running)", 0.0, 100.0, 5.0, float(ha.get("hop_pct", 25)))
	F2Tunables.add_number(TAB, &"brain_counter_pct", "HIT ANSWER: COUNTER %", "Run 16: hit while it is not attacking, the chance it answers with its close move (full tell)", 0.0, 100.0, 5.0, float(ha.get("counter_pct", 20)))
	F2Tunables.add_number(TAB, &"brain_feint_one_in", "FEINT ONE IN", "Run 16: at most one feint in this many Snatches (0 = never)", 0.0, 12.0, 1.0, float(c.get("feint_one_in", 6)))
	for ph: String in ["chamber", "ledge", "fall"]:
		var b: Array = (c.get("breath_f", {}) as Dictionary).get(ph, [80, 40]) as Array
		F2Tunables.add_number(TAB, StringName("brain_breath_max_%s" % ph), "%s BREATH, CALM (ticks)" % ph.to_upper(), "Run 16: its rest after a flurry at low aggression", 10.0, 240.0, 2.0, float(b[0]))
		F2Tunables.add_number(TAB, StringName("brain_breath_min_%s" % ph), "%s BREATH, HUNGRY (ticks)" % ph.to_upper(), "Run 16: its rest after a flurry at full aggression", 6.0, 240.0, 2.0, float(b[1]))
		F2Tunables.add_number(TAB, StringName("brain_aggr_base_%s" % ph), "%s AGGRESSION %%" % ph.to_upper(), "Run 16: where its aggression starts and drifts back to in this phase", 0.0, 100.0, 5.0, float((c.get("aggr_base", {}) as Dictionary).get(ph, 0.3)) * 100.0)
	var lk: Array = c.get("link_f", [30, 20]) as Array
	F2Tunables.add_number(TAB, &"brain_link_max", "LINK, CALM (ticks)", "Run 16: the pause between two attacks of one flurry at low aggression", 6.0, 120.0, 2.0, float(lk[0]))
	F2Tunables.add_number(TAB, &"brain_link_min", "LINK, HUNGRY (ticks)", "Run 16: the pause between two attacks of one flurry at full aggression", 4.0, 120.0, 2.0, float(lk[1]))
	var sp: Array = c.get("stalk_px_f", [1.4, 2.6]) as Array
	F2Tunables.add_number(TAB, &"brain_stalk_min", "STALK SPEED, CALM", "Run 16: px a tick it closes on its start spot at low aggression", 0.5, 6.0, 0.1, float(sp[0]))
	F2Tunables.add_number(TAB, &"brain_stalk_max", "STALK SPEED, HUNGRY", "Run 16: px a tick at full aggression", 0.5, 6.0, 0.1, float(sp[1]))
	var fl: Array = c.get("flurry", [1, 3]) as Array
	F2Tunables.add_number(TAB, &"brain_flurry_max", "FLURRY (attacks)", "Run 16: attacks in a row before it breathes, at full aggression (1 at none)", 1.0, 5.0, 1.0, float(fl[1]))


func begin_phase(p: StringName) -> void:
	phase = p
	aggr = base()
	plan.clear()
	history.clear()
	misses.clear()
	place_f = 0
	flurry_left = flurry_n()
	since_feint = 99
	last_was_feint = false
	camp_f = 0
	far_f = 0
	away_f = 0
	shots.clear()


func base() -> float:
	return F2Tunables.get_f(StringName("brain_aggr_base_%s" % String(phase)), float((cfg().get("aggr_base", {}) as Dictionary).get(String(phase), 0.3)) * 100.0) / 100.0


# ------------------------------------------------------------------ what it sees
## Every tick of the fight: how long he has stood on one spot, how long he has kept away, and the meter's slow drift home.
func observe(hero_x: float, boss_x: float) -> void:
	tick_n += 1
	hero_vx = hero_x - _last_hero_x  # what it can see: how far he moved this tick
	_last_hero_x = hero_x
	if absf(hero_x - camp_x) <= CAMP_RADIUS:
		camp_f += 1
	else:
		camp_x = hero_x
		camp_f = 0
	var gap: float = absf(hero_x - boss_x)
	far_f = far_f + 1 if gap > float(cfg().get("run_px", 260)) else 0
	away_f = clampi(away_f + (1 if gap > _last_gap + 0.5 else -1), 0, 90)
	_last_gap = gap
	aggr = move_toward(aggr, base(), float(cfg().get("aggr_drift_s", 0.01)) / 60.0)


func on_damage(dmg: int) -> void:
	aggr = clampf(aggr + float(dmg) * F2Tunables.get_f(&"brain_aggr_dmg", 2.5) / 1000.0, 0.0, 1.0)


func on_parry() -> void:
	aggr = clampf(aggr + F2Tunables.get_f(&"brain_aggr_parry", 6.0) / 100.0, 0.0, 1.0)


func on_hero_hit() -> void:
	hero_hit_tick = tick_n
	aggr = clampf(aggr - F2Tunables.get_f(&"brain_aggr_hit", 25.0) / 100.0, 0.0, 1.0)


## F12: after he is hit no tell starts for the mercy ticks.
func mercy() -> bool:
	return tick_n - hero_hit_tick < int(F2Tunables.get_f(&"brain_mercy_f", 45.0))


func camping() -> bool:
	return camp_f >= int(cfg().get("camp_f", 150))


func running() -> bool:
	return far_f >= int(cfg().get("run_f", 120)) or away_f >= 63  # moving away on 70% of the last 90 ticks


## What he is doing, as the table's mods name it. `wall_px` = his distance to the nearest wall.
func situation(dist: float, dy: float, wall_px: float) -> Dictionary:
	return {"camp": camping(), "run": running(), "above": dy < -60.0, "hug": dist < 90.0, "cornered": wall_px < 80.0, "shot": shot_at()}


# ------------------------------------------------------------------ tempo
func _lerp(lo: float, hi: float) -> float:
	return lerpf(lo, hi, aggr)


func breath_f() -> int:
	var p: String = String(phase)
	return roundi(_lerp(F2Tunables.get_f(StringName("brain_breath_max_%s" % p), 90.0), F2Tunables.get_f(StringName("brain_breath_min_%s" % p), 44.0)))


func link_f() -> int:
	return roundi(_lerp(F2Tunables.get_f(&"brain_link_max", 30.0), F2Tunables.get_f(&"brain_link_min", 20.0)))


func stalk_px() -> float:
	return _lerp(F2Tunables.get_f(&"brain_stalk_min", 1.4), F2Tunables.get_f(&"brain_stalk_max", 2.6))


func flurry_n() -> int:
	return clampi(1 + floori(aggr * F2Tunables.get_f(&"brain_flurry_max", 3.0)), 1, int(F2Tunables.get_f(&"brain_flurry_max", 3.0)))


## A move ended. The wait before the next step: none inside a string (the hit's own cut recovery was the link), a short link inside a flurry, or a
## breath when the flurry is spent.
func after_move() -> int:
	if not plan.is_empty():
		return 0 if bool(plan[0].get("in_string", false)) else int(plan[0].get("link", 8))
	flurry_left -= 1
	if flurry_left > 0:
		return link_f()
	flurry_left = flurry_n()
	breaths += 1
	return breath_f()


# ------------------------------------------------------------------ picking
func table() -> Array:
	return (cfg().get("table", {}) as Dictionary).get(String(phase), []) as Array


func entry(id: StringName) -> Dictionary:
	for e: Variant in table():
		if StringName(String((e as Dictionary).get("id", ""))) == DesireMoves.base_of(id):
			return e
	return {}


## The start band of a move: [min, max] px across.
func band_of(id: StringName) -> Vector2:
	var e: Dictionary = entry(id)
	var b: Array = e.get("band", []) as Array
	if b.is_empty():  # not in the table (a phase end, a forced move): the contract's own start range
		b = (DesireMoves.move_json(id).get("motion", {}) as Dictionary).get("start_range_px", [0, 9999]) as Array
	return Vector2(float(b[0]), float(b[1]))


## How many times running the last picks were `id`.
func row_of(id: StringName) -> int:
	var n: int = 0
	for i: int in range(history.size() - 1, -1, -1):
		if history[i] != id:
			break
		n += 1
	return n


func weight_of(e: Dictionary, share: float, sit: Dictionary) -> float:
	var id: StringName = StringName(String(e.get("id", "")))
	if share > float(e.get("unlock", 1.0)) + 0.0001:
		return 0.0
	if row_of(id) >= mini(int(e.get("max_row", 2)), 2):
		return 0.0  # F7: never more than twice in a row
	if hazards_alive and bool(e.get("denial", false)):
		return 0.0  # F4: no second denial move while the first still stands
	var w: float = float(e.get("w", 1.0))
	var mods: Dictionary = e.get("mods", {}) as Dictionary
	for k: Variant in mods.keys():
		if bool(sit.get(k, false)):
			w *= float(mods[k])
	return w


## The next move's base id (&"" when nothing may start), recorded.
func pick(share: float, sit: Dictionary) -> StringName:
	var ids: Array[StringName] = []
	var ws: Array[float] = []
	var total: float = 0.0
	var forced: StringName = &""
	var forced_miss: int = -1
	for e_var: Variant in table():
		var e: Dictionary = e_var
		var id: StringName = StringName(String(e.get("id", "")))
		var w: float = weight_of(e, share, sit)
		if w <= 0.0:
			continue
		ids.append(id)
		ws.append(w)
		total += w
		var missed: int = int(misses.get(id, 0))
		if missed >= int(e.get("miss_cap", 6)) and missed > forced_miss:
			forced = id
			forced_miss = missed
	if ids.is_empty():
		return &""
	var chosen: StringName = forced
	if chosen == &"":
		var r: float = rng.randf() * total
		chosen = ids[ids.size() - 1]
		for i: int in ids.size():
			r -= ws[i]
			if r <= 0.0:
				chosen = ids[i]
				break
	record(chosen, share)
	return chosen


func record(id: StringName, share: float = 1.0) -> void:
	history.append(id)
	if history.size() > 4:
		history.remove_at(0)
	picks[id] = int(picks.get(id, 0)) + 1
	for e_var: Variant in table():
		var other: StringName = StringName(String((e_var as Dictionary).get("id", "")))
		if share <= float((e_var as Dictionary).get("unlock", 1.0)) + 0.0001:
			misses[other] = 0 if other == id else int(misses.get(other, 0)) + 1


## Which variant of the picked move it uses now: the fast one below the phase's health gate, and (rarely, late, never twice running) the feint.
func variant_for(id: StringName, share: float, phase_progress: float) -> StringName:
	var c: Dictionary = cfg()
	var feint_id: StringName = StringName(String(id) + "_feint")
	var one_in: int = int(F2Tunables.get_f(&"brain_feint_one_in", float(c.get("feint_one_in", 6))))
	if DesireMoves.built(feint_id) and one_in > 0 and not last_was_feint and since_feint >= one_in - 1 and phase_progress >= 0.4 \
			and share <= float(c.get("feint_after", 0.6)) and aggr > float(c.get("feint_aggr", 0.5)) and rng.randf() < 0.5:
		since_feint = 0
		last_was_feint = true
		feints += 1
		return feint_id  # F13
	if DesireMoves.built(feint_id):
		since_feint += 1
		last_was_feint = false
	var fast_id: StringName = StringName(String(id) + "_fast")
	if DesireMoves.built(fast_id) and share <= float(c.get("fast_below", 0.5)):
		return fast_id
	var alt: Dictionary = (c.get("alts", {}) as Dictionary).get(String(id), {}) as Dictionary  # a bigger version late in the phase (grasp_wide, volley_five)
	if not alt.is_empty() and share <= float(alt.get("below", 0.0)) and DesireMoves.built(StringName(String(alt.get("id", "")))):
		return StringName(String(alt.get("id", "")))
	return id


## Decide what comes next: one move, or (when the picked move opens this phase's string, more often the hungrier it is) the whole string, always in
## its authored order. A hit inside a string has its recovery cut to the link before the next hit (`cut`); only the last hit leaves it open.
func make_plan(share: float, sit: Dictionary) -> void:
	plan.clear()
	place_f = 0
	var id: StringName = pick(share, sit)
	if id == &"":
		return
	var st: Dictionary = (cfg().get("strings", {}) as Dictionary).get(String(phase), {}) as Dictionary
	if not st.is_empty() and StringName(String(st.get("opener", ""))) == id:
		var sj: Dictionary = DesireMoves.move_json(StringName(String(st.get("id", ""))))
		var unlock: Dictionary = sj.get("unlock", {}) as Dictionary
		var sp: Array = cfg().get("string_pct", [15, 70]) as Array
		var seq: Array = []
		if share <= float(unlock.get("full", 0.6)) + 0.0001:
			seq = sj.get("sequence", []) as Array
		elif share <= float(unlock.get("short", 0.85)) + 0.0001:
			seq = sj.get("short", []) as Array
		if not seq.is_empty() and rng.randf() * 100.0 < _lerp(float(sp[0]), float(sp[1])):
			strings += 1
			for i: int in seq.size():
				var step: Dictionary = seq[i]
				var mid: StringName = StringName(String(step.get("move", "")))
				var cut: int = int((seq[i + 1] as Dictionary).get("link", 8)) if i + 1 < seq.size() else -1
				plan.append({"move": mid, "link": int(step.get("link", 0)), "in_string": i > 0, "cut": cut})
				if i > 0:
					record(DesireMoves.base_of(mid), share)  # F7 counts a string's hits as the moves they are
			return
	plan.append({"move": variant_for(id, share, 1.0 - share), "link": 0, "in_string": false, "cut": -1})


# ------------------------------------------------------------------ answers
## He shot it: 3 ranged hits inside 180 ticks and it stops letting him (it veils in and picks something close).
func on_shot() -> void:
	shots.append(tick_n)
	var win: int = int((cfg().get("shot_at", {}) as Dictionary).get("within_f", 180))
	while not shots.is_empty() and tick_n - shots[0] > win:
		shots.pop_front()


func shot_at() -> bool:
	var c: Dictionary = cfg().get("shot_at", {}) as Dictionary
	return not shots.is_empty() and tick_n - shots[shots.size() - 1] <= int(c.get("within_f", 180)) and shots.size() >= int(c.get("hits", 3))


## He hit it while it was idle, stalking or breathing. By dice: &"hop" (it hops back; never twice running), &"counter" (the phase's close move,
## with its full tell), or &"" (it carries on). A cooldown keeps a flurry of sword blows from being a flurry of answers.
func answer_hit(dist: float) -> StringName:
	var c: Dictionary = cfg().get("hit_answer", {}) as Dictionary
	if tick_n - answer_tick < int(c.get("cooldown_f", 90)):
		return &""
	var r: float = rng.randf() * 100.0
	var hop: float = F2Tunables.get_f(&"brain_hop_pct", float(c.get("hop_pct", 25)))
	var counter: float = F2Tunables.get_f(&"brain_counter_pct", float(c.get("counter_pct", 20)))
	if r < hop and last_answer != &"hop":
		answer_tick = tick_n
		last_answer = &"hop"
		hops += 1
		return &"hop"
	if r < hop + counter and dist <= float(c.get("counter_within_px", 120)):
		answer_tick = tick_n
		last_answer = &"counter"
		counters += 1
		return &"counter"
	if r >= hop:
		last_answer = &""
	return &""
