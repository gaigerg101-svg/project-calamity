class_name DesireMoves
extends RefCounted
## Desire's numbers (Night 02 B3): data/bosses/desire.json is the one source of frame data; each attack is turned into an AttackData
## for the MoveRunner (so the hit rects, FX frames and SFX use the same fields as the hero's moves). Every tunable number is an F2 row
## in the DESIRE tab (register_f2); the JSON holds the defaults. Same shape as GolemMoves.

const DATA_PATH: String = "res://data/bosses/desire.json"
const TAB: String = "DESIRE"
const ATTACKS: Array[StringName] = [&"tele", &"fan", &"pillars", &"columns", &"sunburst"]
## Run 13 A: the finale's own (docs/design/FINALE.md); the old arena's director never picks them.
const FINALE_ATTACKS: Array[StringName] = [&"reach", &"gift1", &"gift2", &"gift3", &"last_gift", &"dive_bomb", &"wing_sweep", &"gale", &"shard_ring", &"debris_throw", &"wing_slash", &"sky_lance", &"grab"]

## Run 15 A: the attacks rebuilt to DESIRE_FIGHT.md; each has F2 FINALE rows for its wind-up and recovery, read by build().
const FIGHT_ATTACKS: Array[StringName] = [&"reach", &"fan", &"pillars", &"tele", &"gift1", &"gift2", &"gift3", &"last_gift", &"dive_bomb", &"wing_sweep", &"columns",
		&"sunburst", &"shard_ring", &"debris_throw", &"wing_slash", &"grab", &"sky_lance"]
## Run 15 A: true while the finale's Desire is in the tree: her attacks use their "finale_frames" (DESIRE_FIGHT.md: longer tells) and the FINALE
## F2 rows; the old arena (false) keeps its own numbers.
static var finale_on: bool = false

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func attack_json(id: StringName) -> Dictionary:
	return (data().get("attacks", {}) as Dictionary).get(String(id), {})


static func stop_json() -> Dictionary:
	return data().get("stop", {})


static func shield_json() -> Dictionary:
	return data().get("shield", {})


static func phase2_json() -> Dictionary:
	return data().get("phase2", {})


static func transition_json() -> Dictionary:
	return data().get("transition", {})


## The new fight (F2 NEW FIGHT, default on): shield + two phases + director. Off = the Night 02 fight (one phase, red teleport, random picker).
static func new_fight() -> bool:
	return F2Tunables.get_b(&"desire_new_fight", true)


## The director's table from the JSON (typed copy: ids as StringName, phases as ints).
static func director_table() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e_var: Variant in (data().get("director", []) as Array):
		var e: Dictionary = e_var
		var phases: Array[int] = []
		for ph: Variant in (e.get("phases", [1, 2]) as Array):
			phases.append(int(ph))
		out.append(BossDirector.entry(StringName(String(e["id"])), float(e.get("w", 1.0)), float(e.get("min", 0.0)), float(e.get("max", 9999.0)), phases, e.get("mods", {})))
	return out


## Run 13 A: the finale's numbers.
static func finale_json() -> Dictionary:
	return data().get("finale", {})


## Run 13 A: the finale's director table (phases: 1 Chamber, 2 Ledge, 3 Fall).
static func finale_director_table() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e_var: Variant in (data().get("finale_director", []) as Array):
		var e: Dictionary = e_var
		var phases: Array[int] = []
		for ph: Variant in (e.get("phases", [1, 2, 3]) as Array):
			phases.append(int(ph))
		out.append(BossDirector.entry(StringName(String(e["id"])), float(e.get("w", 1.0)), float(e.get("min", 0.0)), float(e.get("max", 9999.0)), phases, e.get("mods", {})))
	return out


static func register_f2() -> void:
	var d: Dictionary = data()
	var gap: Array = d.get("gap_f", [44, 84])
	var st: Dictionary = stop_json()
	var sh: Dictionary = shield_json()
	var p2: Dictionary = phase2_json()
	F2Tunables.add_toggle(TAB, &"desire_new_fight", "NEW FIGHT", "on: shield phase on the ground, then the air phase (Run 03). off: the Night 02 fight (one phase, no shield)", true)
	F2Tunables.add_number(TAB, &"desire_shield_cracks", "SHIELD CRACKS", "perfect parries (or reflected feathers) that break her phase-1 shield", 1.0, 6.0, 1.0, float(sh.get("cracks", 3)))
	F2Tunables.add_number(TAB, &"desire_window_s", "DAMAGE WINDOW (s)", "how long she is open after the shield breaks, then the shield comes back", 1.0, 10.0, 0.5, float(sh.get("window_s", 4.0)))
	F2Tunables.add_number(TAB, &"desire_phase2_pct", "PHASE 2 AT (% HP)", "she stops time and rises into the air when her health falls to this share", 10.0, 90.0, 5.0, float(p2.get("hp_pct", 50)))
	F2Tunables.add_number(TAB, &"desire_ranged_pct", "RANGED DAMAGE (%)", "phase 2: damage of bolts, arrows and beams on her (melee is 100)", 10.0, 100.0, 10.0, float(p2.get("ranged_mult", 0.5)) * 100.0)
	F2Tunables.add_number(TAB, &"desire_stagger_f", "STAGGER (frames)", "phase 2: a close melee hit knocks her to the floor for this long (0 = never)", 0.0, 240.0, 12.0, float(p2.get("stagger_f", 72)))
	F2Tunables.add_number(TAB, &"desire_hover_px", "HOVER HEIGHT (px)", "phase 2: how high her feet float over the floor", 60.0, 180.0, 8.0, float(p2.get("hover_px", 124)))
	F2Tunables.mark_advanced(&"desire_hover_px")
	F2Tunables.add_toggle(TAB, &"desire_start_p2", "START IN PHASE 2", "a new fight starts in the air phase (skips the shield and the transition: to try the air fight)", false)
	F2Tunables.mark_advanced(&"desire_start_p2")
	F2Tunables.add_number(TAB, &"desire_hp", "HP", "Desire's hit points (a new fight reads it; changing it in the fight scales the rest)", 40.0, 1000.0, 10.0, float(d.get("hp", 240)))
	F2Tunables.add_number(TAB, &"desire_dmg_tele", "TELEPORT STRIKE DAMAGE", "the palm strike after she blinks next to you (gold in the new fight: parry it to crack her shield)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"desire_dmg_fan", "FEATHER DAMAGE", "each feather of the fan (gold: parry it and it flies back at her)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"desire_dmg_pillars", "PILLAR DAMAGE", "each pillar of light (red: step out of the ring)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"desire_dmg_columns", "COLUMN DAMAGE", "phase 2: each low column of light on the floor (red: jump or leave)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"desire_dmg_sunburst", "SUNBURST DAMAGE", "phase 2: each pulse of the sunburst sweep (red: jump it)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"desire_dmg_sigil", "SIGIL DAMAGE", "each sigil that goes off after the time stop (red: leave the circle)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"desire_gap_min", "GAP MIN (frames)", "pause between two attacks, shortest", 10.0, 240.0, 6.0, float(gap[0]))
	F2Tunables.add_number(TAB, &"desire_gap_max", "GAP MAX (frames)", "pause between two attacks, longest", 10.0, 300.0, 6.0, float(gap[1]))
	F2Tunables.add_number(TAB, &"desire_feather_speed", "FEATHER SPEED", "px per frame of a feather", 1.0, 6.0, 0.25, float((attack_json(&"fan").get("feathers", {}) as Dictionary).get("speed_px_f", 2.5)))
	F2Tunables.add_number(TAB, &"desire_feather_count", "FEATHERS", "feathers in the fan (odd numbers fan evenly)", 1.0, 9.0, 1.0, float((attack_json(&"fan").get("feathers", {}) as Dictionary).get("count", 5)))
	F2Tunables.add_number(TAB, &"desire_reflect_damage", "REFLECT DAMAGE", "what a parried feather does to her when it comes back", 1.0, 60.0, 1.0, float((attack_json(&"fan").get("feathers", {}) as Dictionary).get("reflect_damage", 16)))
	F2Tunables.add_number(TAB, &"desire_pillar_tell", "PILLAR TELL (frames)", "how long the red ring shows on the floor before a pillar stands", 12.0, 90.0, 6.0, float((attack_json(&"pillars").get("pillars", {}) as Dictionary).get("tell_f", 36)))
	F2Tunables.add_toggle(TAB, &"desire_stop_on", "TIME STOP ON", "off: she never stops time", true)
	F2Tunables.add_number(TAB, &"desire_stop_every_s", "TIME STOP EVERY (s)", "the shortest time between two time stops", 5.0, 90.0, 1.0, roundf(float(st.get("every_f", 1500)) / 60.0))
	F2Tunables.add_number(TAB, &"desire_stop_free_s", "FREE MOVE (s)", "how long time stays stopped if you neither attack nor dash", 0.5, 4.0, 0.25, float(st.get("free_max_f", 90)) / 60.0)
	F2Tunables.add_number(TAB, &"desire_sigil_tell", "SIGIL TELL (frames)", "how long the sigils glow before they go off after time runs again", 20.0, 120.0, 6.0, float(st.get("sigil_tell_f", 54)))
	F2Tunables.add_number(TAB, &"desire_stop_wait", "AFTER-STOP WAIT (frames)", "extra frames, after the sigil tell, before her next blow (so it never lands on the sigils' floor)", 0.0, 90.0, 6.0, 30.0)
	F2Tunables.add_toggle(TAB, &"desire_shield_blocks", "SHIELD BLOCKS HITS", "OFF (Run 14, GG): your hits always hurt her, in every Desire fight; parries still crack the shield and open her. ON: the old rule, hits clink off the shield until parries break it", bool(shield_json().get("blocks_damage", false)))
	F2Tunables.add_number(TAB, &"desire_attack_pace", "ATTACK PACE %", "Run 14 (GG: attacks are way too fast): the pause between her attacks, as a share of the data. 150 = half as long again (the default); 100 = Run 13's pace. All three phases and the old arena", 60.0, 300.0, 10.0, 150.0)
	F2Tunables.add_toggle(TAB, &"desire_ai", "ATTACKS ON", "off: Desire stands still and never attacks (to look at her)", true)
	for id: StringName in [&"desire_gap_min", &"desire_gap_max", &"desire_feather_speed", &"desire_feather_count", &"desire_reflect_damage", &"desire_pillar_tell", &"desire_stop_on", &"desire_stop_every_s", &"desire_stop_free_s", &"desire_sigil_tell", &"desire_stop_wait", &"desire_dmg_sigil", &"desire_dmg_pillars", &"desire_dmg_columns", &"desire_dmg_sunburst", &"desire_ai"]:
		F2Tunables.mark_advanced(id)


# ------------------------------------------------------------------ Run 16 A: the moves contract (data/bosses/desire_moves.json)
const MOVES_PATH: String = "res://data/bosses/desire_moves.json"
const MTAB: String = "FINALE"
const MIN_TELL: int = 30  ## fairness rule F1: no stand-alone tell under this (docs/design/DESIRE_FIGHT.md section 4)
const MIN_FOLLOW_TELL: int = 20  ## a later hit of an authored string

static var _moves: Dictionary[StringName, Dictionary] = {}  ## base id -> its entry
static var _variant_of: Dictionary[StringName, StringName] = {}  ## variant id -> base id
static var _moves_raw: Dictionary = {}


static func moves_raw() -> Dictionary:
	if _moves_raw.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVES_PATH))
		_moves_raw = parsed if parsed is Dictionary else {}
		for m_var: Variant in (_moves_raw.get("moves", []) as Array):
			var m: Dictionary = m_var
			var id: StringName = StringName(String(m.get("id", "")))
			_moves[id] = m
			_variant_of[id] = id
			for v_var: Variant in (m.get("variants", []) as Array):
				_variant_of[StringName(String((v_var as Dictionary).get("id", "")))] = id
	return _moves_raw


## Every base move of the contract, by id.
static func moves() -> Dictionary[StringName, Dictionary]:
	moves_raw()
	return _moves


static func has_move(id: StringName) -> bool:
	moves_raw()
	return _variant_of.has(id)


## The move a variant belongs to ("lunge_fast" -> "lunge"); the id itself for a base move.
static func base_of(id: StringName) -> StringName:
	moves_raw()
	return _variant_of.get(id, id)


static func move_json(id: StringName) -> Dictionary:
	moves_raw()
	return _moves.get(base_of(id), {})


static func brain_json() -> Dictionary:
	return finale_json().get("brain", {})


## True when this contract move (or variant) is built into the game (desire.json > finale.brain.built).
static func built(id: StringName) -> bool:
	return (brain_json().get("built", []) as Array).has(String(id))


static func variant_json(id: StringName) -> Dictionary:
	for v_var: Variant in (move_json(id).get("variants", []) as Array):
		if StringName(String((v_var as Dictionary).get("id", ""))) == id:
			return v_var
	return {}


static func is_feint(id: StringName) -> bool:
	var v: Dictionary = variant_json(id)
	return not v.is_empty() and int(v.get("strike", 1)) == 0


## The shortest wind-up the F2 row of this move may be set to (F1).
static func min_tell(id: StringName) -> int:
	if is_feint(id):
		return 12  # a feint has no blow: this is only how long it pretends
	if StringName(String(move_json(id).get("kind", "red"))) == &"none":
		return 1  # no blow (the Veil)
	if bool(move_json(id).get("follow_up", false)):
		return MIN_FOLLOW_TELL
	return MIN_TELL


## F2 FINALE rows for every built move and variant: its wind-up and its recovery (GG: a longer tell, never a nerf; the wind-up row cannot go under 30).
static func register_moves_f2() -> void:
	for id_var: Variant in (brain_json().get("built", []) as Array):
		var id: StringName = StringName(String(id_var))
		if not has_move(id) or F2Tunables.has(StringName("mv_%s_windup" % String(id))):
			continue
		var m: Dictionary = move_json(id)
		var v: Dictionary = variant_json(id)
		var fr: Dictionary = m.get("frames", {}) as Dictionary
		var w: int = int(v.get("windup", (fr.get("windup", {}) as Dictionary).get("ticks", 40)))
		var r: int = int(v.get("recovery", (fr.get("recovery", {}) as Dictionary).get("ticks", 40)))
		var nm: String = String(id).to_upper().replace("_", " ")
		F2Tunables.add_number(MTAB, StringName("mv_%s_windup" % String(id)), nm + " WIND-UP (ticks)", "Run 16: its body's tell before the blow. Never under %d: speed comes from shorter gaps and strings" % min_tell(id), float(min_tell(id)), 160.0, 2.0, float(w))
		F2Tunables.add_number(MTAB, StringName("mv_%s_recover" % String(id)), nm + " RECOVERY (ticks)", "Run 16: how long it is open after the blow (the punish window)", 10.0, 160.0, 2.0, float(r))
	if not F2Tunables.has(&"mv_lunge_overshoot"):
		var mo: Dictionary = move_json(&"lunge").get("motion", {}) as Dictionary
		F2Tunables.add_number(MTAB, &"mv_lunge_overshoot", "SNATCH OVERSHOOT (px)", "Run 16: how far past where he stood the Snatch lands", 0.0, 120.0, 2.0, float(mo.get("overshoot_px", 34)))
		F2Tunables.add_number(MTAB, &"mv_volley_speed", "VOLLEY FEATHER SPEED", "Run 16: px a tick of each feather of the Volley", 1.0, 10.0, 0.2, float(((move_json(&"volley").get("hazards", [{}]) as Array)[0] as Dictionary).get("speed_px_t", 2.4)))
		F2Tunables.add_number(MTAB, &"mv_lunge_max_travel", "SNATCH REACH (px)", "Run 16: the furthest the Snatch can carry it", 120.0, 600.0, 10.0, float(mo.get("max_travel_px", 320)))


## One contract move with its numbers resolved: the variant's lengths, the F2 rows, and every event tick moved with them. Ticks cut from (or added
## to) a wind-up come out of its HOLD drawing, so the key poses keep their order and the lock, the gold and the cue stay the same distance from the blow.
##   {id, base, kind, feint, windup, strike, recovery, total, hit_on, hit_off, gold_from, gold_to, aim_lock, punish_from, punish_to,
##    sounds: [[tick, id]], cameras: [{tick, op, px, ticks}], rects: [{from, to, rect}], segs: [{clip, ticks, base_ticks, hold_from, hold_to}], motion, events}
static func resolve(id: StringName, rec_cut: int = -1, rec_set: int = -1, extra_w: int = 0) -> Dictionary:
	var m: Dictionary = move_json(id)
	if m.is_empty() or not m.has("frames"):
		return {}
	var v: Dictionary = variant_json(id)
	var fr: Dictionary = m["frames"] as Dictionary
	var fw: Dictionary = fr.get("windup", {}) as Dictionary
	var fs: Dictionary = fr.get("strike", {}) as Dictionary
	var frc: Dictionary = fr.get("recovery", {}) as Dictionary
	var bw: int = int(fw.get("ticks", 40))
	var bs: int = int(fs.get("ticks", 6))
	var br: int = int(frc.get("ticks", 40))
	var w: int = int(v.get("windup", bw))
	var s: int = int(v.get("strike", bs))
	var r: int = int(v.get("recovery", br))
	w = maxi(min_tell(id), int(F2Tunables.get_f(StringName("mv_%s_windup" % String(id)), float(w)))) + maxi(0, extra_w)  # Run 17: a held pose a beat longer (never shorter)
	r = int(F2Tunables.get_f(StringName("mv_%s_recover" % String(id)), float(r)))
	if rec_set >= 0:
		r = rec_set  # the last hit of a sequence with its own recovery (the Falling Star's 90 ticks stuck)
	if rec_cut >= 0:
		r = rec_cut  # a hit inside a string: its recovery is cut to the link before the next hit (no punish window until the last one)
	var feint: bool = is_feint(id)
	var hold: Vector2i = _hold_range(fw, bw)
	var dw: int = 0 if feint else w - bw  # a feint plays the first ticks of the real wind-up as they are
	var ev: Dictionary = m.get("events", {}) as Dictionary
	var out: Dictionary = {"id": id, "base": base_of(id), "kind": StringName(String(m.get("kind", "red"))), "feint": feint, "windup": w, "strike": s, "recovery": r,
			"total": w + s + r, "motion": m.get("motion", {}), "events": ev}
	for k: String in ["hit_on", "hit_off", "gold_from", "gold_to", "aim_lock", "punish_from", "punish_to", "hurtbox_off", "hurtbox_on", "mark_from"]:
		out[k] = _shift(int(ev[k]), dw, hold) if ev.has(k) and not feint else -1
	if int(out["punish_to"]) >= 0:
		out["punish_to"] = w + s + r
	if rec_cut >= 0:
		out["punish_from"] = -1
		out["punish_to"] = -1
	var red: bool = StringName(String(m.get("kind", "red"))) == &"red"
	out["tint_from"] = -1 if feint else (10 if red else int(out["gold_from"]))  # F2: the colour waits for the body (tick 8 or later)
	out["tint_to"] = _shift(int(ev["gold_to"]), dw, hold) if ev.has("gold_to") and not feint else int(out["hit_off"])
	out["hazards"] = m.get("hazards", [])
	if feint:
		out["kind"] = &"none"
	var sounds: Array = []
	for sv: Variant in (ev.get("sound", []) as Array):
		var sd: Dictionary = sv
		var t: int = _shift(int(sd.get("tick", 0)), dw, hold)
		if not feint or t < w:
			sounds.append([t, StringName(String(sd.get("id", "")))])
	out["sounds"] = sounds
	var cams: Array = []
	for cv: Variant in (ev.get("camera", []) as Array):
		var cd: Dictionary = (cv as Dictionary).duplicate()
		cd["tick"] = _shift(int(cd.get("tick", 0)), dw, hold)
		if not feint:
			cams.append(cd)
	out["cameras"] = cams
	var rects: Array = []
	for hv: Variant in (m.get("hitboxes", []) as Array) if not feint else []:
		var hd: Dictionary = hv
		var ra: Array = hd.get("rect", [0, 0, 0, 0]) as Array
		rects.append({"from": _shift(int(hd.get("from", 0)), dw, hold), "to": _shift(int(hd.get("to", 0)), dw, hold), "rect": Rect2(float(ra[0]), float(ra[1]), float(ra[2]), float(ra[3]))})
	out["rects"] = rects
	var segs: Array = []
	if feint:
		var out_clip: Dictionary = {}
		for xv: Variant in (m.get("extra_clips", []) as Array):
			if String((xv as Dictionary).get("clip", "")).ends_with("_feint_out"):
				out_clip = xv
		segs.append({"clip": String(fw.get("clip", "")), "ticks": w, "base_ticks": bw, "hold_from": bw, "hold_to": bw, "cut_tail": true})
		segs.append({"clip": String(out_clip.get("clip", "")), "ticks": r, "base_ticks": int(out_clip.get("ticks", r)), "hold_from": 0, "hold_to": 0})
	else:
		segs.append({"clip": String(fw.get("clip", "")), "ticks": w, "base_ticks": bw, "hold_from": hold.x, "hold_to": hold.y})
		segs.append({"clip": String(fs.get("clip", "")), "ticks": s, "base_ticks": bs, "hold_from": bs, "hold_to": bs})
		var rh: Vector2i = _hold_range(frc, br)
		segs.append({"clip": String(frc.get("clip", "")), "ticks": r, "base_ticks": br, "hold_from": rh.x, "hold_to": rh.y, "cut_tail": rec_cut >= 0})
	out["segs"] = segs
	return out


## The ticks a clip's HOLD drawing covers: [first tick, the tick the next drawing starts]. No hold: the end of the clip.
static func _hold_range(seg: Dictionary, ticks: int) -> Vector2i:
	var starts: Array = seg.get("starts", []) as Array
	var h: int = int(seg.get("hold", -1))
	if h < 0 or h >= starts.size():
		return Vector2i(ticks, ticks)
	return Vector2i(int(starts[h]), int(starts[h + 1]) if h + 1 < starts.size() else ticks)


## Where a tick of the base timeline falls after the wind-up grew or shrank by `dw` inside its hold.
static func _shift(t: int, dw: int, hold: Vector2i) -> int:
	if t >= hold.y:
		return t + dw
	if dw < 0 and t > hold.y + dw:
		return maxi(hold.x, hold.y + dw)
	return t


## An AttackData for a contract move (resolve() first): the runner counts hit_on / hit_off as its startup and active frames, so the hitbox is on
## exactly on the contract's ticks. No new sound is played: the hooks stay silent until GG picks (LANE_RULES).
static func build_move(mv: Dictionary) -> AttackData:
	var id: StringName = mv["id"]
	var m: Dictionary = move_json(mv["base"] as StringName)
	var a: AttackData = AttackData.new()
	a.id = StringName("desire_" + String(id))
	a.source = "data/bosses/desire_moves.json"
	a.type = &"desire"
	a.input_kind = &"attack"
	var total: int = int(mv["total"])
	var rects: Array = mv["rects"] as Array
	if rects.is_empty():
		a.startup_f = total
		a.active_f = 0
		a.recovery_f = 0
	else:
		var first: Dictionary = rects[0]
		a.startup_f = int(first["from"])
		a.active_f = int(first["to"]) - int(first["from"])
		a.recovery_f = total - int(first["to"])
		var hr: Array[Rect2] = [first["rect"] as Rect2]
		a.hit_rects = hr
	a.damage = int(F2Tunables.get_f(StringName("desire_dmg_" + String(mv["base"])), float(m.get("damage", 1))))
	a.parryable = StringName(String(mv["kind"])) == &"gold"
	a.hitstop_tier = 3
	var kb: Array = m.get("knockback", [120, -80])
	a.knockback_px_s = Vector2(float(kb[0]), float(kb[1]))
	a.sprite_anim = StringName("move:" + String(id))
	a.move_mode = &"none"
	a.impact_fx_id = &"hit_impact_steel"  # Run 16 A (critic, Build 1: gold rays through his head when a blow landed): gold is the parry only. A contract move's blow on him sparks steel, the game's plain impact
	a.sfx_hit = &"sfx_hit_medium_01"
	a.set_meta(&"kind", StringName(String(mv["kind"])))
	return a


## A move with no blow made of one clip (its hop back, its turn, its scream at a stage line): the same shape resolve() gives, so the runner, the
## drawings and the events treat it like any other move.
static func simple(id: StringName, clip: StringName, ticks: int) -> Dictionary:
	return {"id": id, "base": id, "kind": &"none", "feint": false, "windup": ticks, "strike": 0, "recovery": 0, "total": ticks, "motion": {}, "events": {},
			"hit_on": -1, "hit_off": -1, "gold_from": -1, "gold_to": -1, "aim_lock": -1, "punish_from": -1, "punish_to": -1, "hurtbox_off": -1, "hurtbox_on": -1,
			"tint_from": -1, "tint_to": -1, "hazards": [], "sounds": [], "cameras": [], "rects": [],
			"segs": [{"clip": String(clip), "ticks": ticks, "base_ticks": ticks, "hold_from": ticks, "hold_to": ticks}]}


## One pass of the Feast (n = 1, 2, 3 ...; `last` = it crashes after this one): the set-piece is a chain of single-blow moves, so each swoop has its own
## tell, its own hit window and its own parry. Pass 1 uses the long wind-up; later passes the 26-tick coil (a follow-up tell inside a set-piece).
static func resolve_pass(n: int, high: bool, last: bool, crash_ticks: int = -1, prefix: String = "feast", coil_ticks: int = -1) -> Dictionary:
	var m: Dictionary = move_json(&"feast")
	var fr: Dictionary = m.get("frames", {}) as Dictionary
	var fw: Dictionary = fr.get("windup", {}) as Dictionary
	var fs: Dictionary = fr.get("strike", {}) as Dictionary
	var frc: Dictionary = fr.get("recovery", {}) as Dictionary
	var coil: Dictionary = {}
	for xv: Variant in (m.get("extra_clips", []) as Array):
		if String((xv as Dictionary).get("clip", "")) == "swoop_coil":
			coil = xv
	var w: int = int(fw.get("ticks", 60)) if n == 1 else (coil_ticks if coil_ticks > 0 else int(coil.get("ticks", 26)))
	if n == 1 and prefix == "starve":
		w = int(move_json(&"starve").get("first_ticks", w))  # Build 4: Starving's first swoop landed 56% on a first try: a longer lift (72 ticks) before it
	var s: int = int(fs.get("ticks", 18))
	var r: int = (crash_ticks if crash_ticks > 0 else int(frc.get("ticks", 70))) if last else 0
	var hb: Array = ((m.get("hitboxes", [{}]) as Array)[0] as Dictionary).get("rect", [16, -50, 56, 42]) as Array
	var id: StringName = StringName(prefix) if n == 1 else StringName("%s_%d" % [prefix, n])  # each swoop is announced under its own id (feast, feast_2 ...; starve, starve_2 ...)
	var out: Dictionary = simple(id, &"", w + s + r)
	out["base"] = &"feast"
	out["kind"] = &"gold"
	out["windup"] = w
	out["strike"] = s
	out["recovery"] = r
	out["hit_on"] = w
	out["hit_off"] = w + s
	out["aim_lock"] = w - 10
	out["tint_from"] = 18 if n == 1 else 8
	out["tint_to"] = w + s
	out["punish_from"] = w + s + 4 if last else -1
	out["punish_to"] = w + s + r if last else -1
	out["high"] = high
	out["last"] = last
	out["pass"] = n
	out["motion"] = m.get("motion", {})
	out["sounds"] = [[0, &"dsr_feast_windup" if n == 1 else &"dsr_swoop_coil"], [w, &"dsr_swoop"]]
	if last:
		(out["sounds"] as Array).append([w + s, &"dsr_feast_crash"])
		out["cameras"] = [{"tick": w + s, "op": "shake", "px": 3, "ticks": 10}]
	out["rects"] = [{"from": w, "to": w + s, "rect": Rect2(float(hb[0]), float(hb[1]), float(hb[2]), float(hb[3]))}]
	var wseg: Dictionary = fw if n == 1 else coil.duplicate()
	if n > 1:  # the coil points down the line it will fly: lane B draws a high and a low one (critic, Build 2); until then the one coil
		var named: String = "swoop_coil_high" if high else "swoop_coil_low"
		if (DesireVisual.meta().get("animations", {}) as Dictionary).has(named):
			wseg["clip"] = named
	var wh: Vector2i = _hold_range(wseg, w)
	var segs: Array = [{"clip": String(wseg.get("clip", "")), "ticks": w, "base_ticks": int(wseg.get("ticks", w)), "hold_from": wh.x, "hold_to": wh.y},
			{"clip": String(fs.get("clip", "")), "ticks": s, "base_ticks": s, "hold_from": s, "hold_to": s}]
	if last:
		var rh: Vector2i = _hold_range(frc, int(frc.get("ticks", 70)))
		segs.append({"clip": String(frc.get("clip", "")), "ticks": r, "base_ticks": int(frc.get("ticks", 70)), "hold_from": rh.x, "hold_to": rh.y})
	out["segs"] = segs
	return out


static func damage_of(id: StringName) -> int:
	return int(F2Tunables.get_f(StringName("desire_dmg_" + String(id)), float(attack_json(id).get("damage", 1))))


## An AttackData for the MoveRunner from the JSON (fresh each call, so F2 changes show on the next attack).
static func build(id: StringName) -> AttackData:
	var j: Dictionary = attack_json(id)
	var a: AttackData = AttackData.new()
	a.id = StringName("desire_" + String(id))
	a.source = "data/bosses/desire.json (%s)" % String(j.get("pixelfx", ""))
	a.type = &"desire"
	a.input_kind = &"attack"
	a.startup_f = int(j.get("startup_f", 20))
	a.active_f = int(j.get("active_f", 4))
	a.recovery_f = int(j.get("recovery_f", 20))
	var ff: Dictionary = j.get("finale_frames", {}) as Dictionary
	if finale_on and not ff.is_empty():
		a.startup_f = int(ff.get("startup_f", a.startup_f))
		a.active_f = int(ff.get("active_f", a.active_f))
		a.recovery_f = int(ff.get("recovery_f", a.recovery_f))
	if id in FIGHT_ATTACKS and (finale_on or id == &"reach"):
		a.startup_f = int(F2Tunables.get_f(StringName("fin_%s_windup" % String(id)), float(a.startup_f)))
		a.recovery_f = int(F2Tunables.get_f(StringName("fin_%s_recover" % String(id)), float(a.recovery_f)))
	a.damage = damage_of(id)
	a.parryable = bool(j.get("parryable", false))
	if id == &"tele" and not new_fight():
		a.parryable = false  # the old fight: the teleport strike is red (dodge only)
	a.hitstop_tier = 3
	var kb: Array = j.get("knockback", [120, -80])
	a.knockback_px_s = Vector2(float(kb[0]), float(kb[1]))
	var rects: Array[Rect2] = []
	for r_var: Variant in (j.get("hit_rects", []) as Array):
		var r: Array = r_var
		rects.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	a.hit_rects = rects
	a.sprite_anim = StringName(String(j.get("finale_anim" if (finale_on and j.has("finale_anim")) else "anim", id)))  # Run 15 A: her pose chains in the finale
	a.move_mode = &"none"
	a.impact_fx_id = &"world_desire_smite_hit"
	a.sfx_hit = &"sfx_hit_medium_01"
	a.set_meta(&"kind", &"red" if (id == &"tele" and not new_fight()) else StringName(String(j.get("kind", "red"))))
	match id:
		&"tele":
			a.fx_id = &"world_desire_smite"
			a.fx_socket = &"palm"
			a.fx_spawn_f = a.startup_f
			a.sfx = &"sfx_swing_heavy_01"
			a.sfx_f = a.startup_f
		&"fan":
			a.sfx = &"sfx_swing_light_01"
			a.sfx_f = a.startup_f
			a.release_f = a.startup_f
		&"pillars", &"columns", &"sunburst":
			a.sfx = &"layer_body_thump_01"
			a.sfx_f = a.startup_f
		&"gift1", &"gift2", &"gift3", &"last_gift", &"grab":
			a.sfx = &"sfx_swing_heavy_01"
			a.sfx_f = a.startup_f
	return a
