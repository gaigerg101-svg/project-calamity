class_name Feel
extends RefCounted
## Run 05 lane B (B1): the six mechanics of docs/design/calamity-animation-plan.md section 1, each behind its own F2 row in the tab FEEL
## (default ON, the default value comes from data/config.json through CombatConfig).
##   M1 rooted finisher   the last hit's finisher fires only when the hero stands on the ground
##   M2 air cap           at most `m2_air_hits` melee hits per jump (hangtime on each), refilled by a pogo hit, a double jump or the ground
##   M3 slam to root      a down-air that reaches the floor fires fin_earth_spike in the weapon colour
##   M4 cancel windows    on a hit: dash, jump or parry at once; on a miss: from half the recovery; air attacks end on landing
##   M5 input buffer      attack and parry presses (and a jump/dash tapped inside a swing) are kept 8 frames
##   M6 ground step       a ground swing steps forward 4-8 px (never backwards, never slower than the hero already is), facing may flip between hits
## Nothing here moves the hero back or stops him (GG, Day 01).

const TAB: String = "FEEL"
const ROWS: Array[Dictionary] = [
	{"id": &"feel_m1", "key": "m1_rooted_finisher", "label": "M1 ROOTED FINISHER", "desc": "the last hit's nature finisher fires only when you stand on the ground; in the air the same hit is a plain hit"},
	{"id": &"feel_m2", "key": "m2_air_cap", "label": "M2 AIR CAP", "desc": "at most the number below of melee hits per jump (each hangs you a moment); a pogo hit or a double jump gives them back"},
	{"id": &"feel_m3", "key": "m3_slam_to_root", "label": "M3 SLAM TO ROOT", "desc": "a down-air that reaches the floor (no bounce first) fires an earth spike in your weapon colour"},
	{"id": &"feel_m4", "key": "m4_cancel_windows", "label": "M4 CANCEL WINDOWS", "desc": "on a hit you can dash, jump or parry at once; on a miss from half the recovery; air swings end on landing"},
	{"id": &"feel_m5", "key": "m5_input_buffer", "label": "M5 INPUT BUFFER", "desc": "attack and parry presses are remembered for the number of frames below (a press made inside a swing is kept too)"},
	{"id": &"feel_b3", "key": "b3_base_finishers", "label": "B3 BASE FINISHERS", "desc": "daggers: the third cut's vine whip pulls what it hits in; magic: every third hit bursts spores; bow: every third arrow snares the roots. The sword's thorns are M1. OFF: only the sword's finisher"},
	{"id": &"feel_m6", "key": "m6_ground_step", "label": "M6 GROUND STEP", "desc": "a ground swing steps you forward a few px (never back, never slower than you already run)"},
]


static func register_f2() -> void:
	for r: Dictionary in ROWS:
		F2Tunables.add_toggle(TAB, r["id"], String(r["label"]), String(r["desc"]), CombatConfig.get_b("feel", String(r["key"]), true))
	F2Tunables.add_number(TAB, &"feel_m2_hits", "M2 AIR HITS PER JUMP", "melee hits allowed in the air before you must land, pogo or double jump", 1.0, 6.0, 1.0, float(CombatConfig.get_i("feel", "m2_air_hits", 2)))
	F2Tunables.add_number(TAB, &"feel_m4_miss_pct", "M4 MISS CANCEL FROM (% OF RECOVERY)", "a swing that hit nothing can be cancelled this far into its recovery (50 = half)", 0.0, 100.0, 10.0, CombatConfig.get_f("feel", "m4_miss_recovery_frac", 0.5) * 100.0)
	F2Tunables.add_number(TAB, &"feel_m5_frames", "M5 BUFFER (F)", "how many frames a press is remembered (8 = 133 ms)", 4.0, 16.0, 1.0, float(CombatConfig.get_i("feel", "m5_buffer_f", 8)))
	F2Tunables.add_number(TAB, &"feel_m6_px", "M6 STEP (PX)", "how far a ground swing steps you forward (4 to 8)", 0.0, 12.0, 1.0, CombatConfig.get_f("feel", "m6_step_px", 6.0))
	F2Tunables.add_toggle(TAB, &"feel_m6_flip", "M6 FACING FLIPS BETWEEN HITS", "the next hit of a combo faces the mouse side even if the last one faced the other way", CombatConfig.get_b("feel", "m6_flip_facing", true))
	F2Tunables.add_number("ARCS", &"arcs_grow_pct", "ARC HIT BOX GROWTH (%)", "how much bigger than the arc's own pixels the hit box is (25 = a quarter)", 0.0, 60.0, 5.0, CombatConfig.get_f("arcs", "hit_grow", 0.25) * 100.0)
	for id: StringName in [&"feel_m4_miss_pct", &"feel_m2_hits"]:
		F2Tunables.mark_advanced(id)


static func on(id: StringName) -> bool:
	return F2Tunables.get_b(id, true)


static func m1() -> bool:
	return on(&"feel_m1")


static func m2() -> bool:
	return on(&"feel_m2")


static func b3() -> bool:
	return on(&"feel_b3")


static func m3() -> bool:
	return on(&"feel_m3")


static func m4() -> bool:
	return on(&"feel_m4")


static func m5() -> bool:
	return on(&"feel_m5")


static func m6() -> bool:
	return on(&"feel_m6")


## Air melee hits allowed per jump (M2).
static func air_hits() -> int:
	return roundi(F2Tunables.get_f(&"feel_m2_hits", float(CombatConfig.get_i("feel", "m2_air_hits", 2))))


## The buffer, in frames, for a combat press: `base` (the tuning's 6) or the M5 number, whichever is longer.
static func buffer_f(base: int) -> int:
	if not m5():
		return base
	return maxi(base, roundi(F2Tunables.get_f(&"feel_m5_frames", float(CombatConfig.get_i("feel", "m5_buffer_f", 8)))))


## M6: forward px of the ground step, and the frames it is spread over.
static func step_px() -> float:
	return F2Tunables.get_f(&"feel_m6_px", CombatConfig.get_f("feel", "m6_step_px", 6.0)) if m6() else 0.0


static func step_frames() -> int:
	return maxi(CombatConfig.get_i("feel", "m6_step_frames", 4), 1)


## M4: the first recovery frame a MISSED swing may be cancelled on (frame number counted from the swing's frame 0).
static func miss_cancel_frame(d: AttackData) -> int:
	var frac: float = F2Tunables.get_f(&"feel_m4_miss_pct", CombatConfig.get_f("feel", "m4_miss_recovery_frac", 0.5) * 100.0) / 100.0
	return d.startup_f + d.active_f + roundi(float(d.recovery_f) * frac)
