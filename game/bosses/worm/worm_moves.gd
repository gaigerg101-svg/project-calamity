class_name WormMoves
extends RefCounted
## The Veinwyrm's numbers (Run 03 B4): data/bosses/worm.json is the one source of frame data; each move becomes an AttackData for the
## BossRunner (the one frame counter of the fight: its `frame` runs the mark, the rise, the hold, the dive). Every tunable number is an
## F2 row in the WORM tab (register_f2); the JSON holds the defaults.

const DATA_PATH: String = "res://data/bosses/worm.json"
const TAB: String = "WORM"
const ATTACKS: Array[StringName] = [&"root_wave", &"thorns", &"vine_whip", &"arch", &"rear_spit", &"spore_burst", &"burst", &"tornado", &"nudge"]
const GROUND: Array[StringName] = [&"root_wave", &"thorns", &"vine_whip"]  ## dodge moves: the body stays under the floor

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func attack_json(id: StringName) -> Dictionary:
	return (data().get("attacks", {}) as Dictionary).get(String(id), {})


static func register_f2() -> void:
	var d: Dictionary = data()
	var gap: Array = d.get("gap_f", [34, 70])
	var m: Dictionary = d.get("mult", {})
	F2Tunables.add_number(TAB, &"worm_hp", "HP", "the Veinwyrm's hit points (a new fight reads it; changing it in the fight scales the rest)", 60.0, 1500.0, 20.0, float(d.get("hp", 300)))
	F2Tunables.add_number(TAB, &"worm_segments", "SEGMENTS", "body segments between the head and the tail (read when the fight starts)", 6.0, 14.0, 1.0, float(d.get("segments", 12)))
	# the four styles of play and what they are worth (the report's table): a multiplier on the blow's damage
	F2Tunables.add_number(TAB, &"worm_mult_pogo", "POGO LIT SEGMENT x", "melee: a down-attack in the air on a glowing (ripe) segment: damage multiplier (it also bounces you and cracks the crystal)", 1.0, 6.0, 0.25, float(m.get("pogo", 4.0)))
	F2Tunables.add_number(TAB, &"worm_mult_blink", "DAGGER BLINK x", "daggers: each segment a blink cuts through takes this multiplier (a row of segments is many cuts in one blink)", 1.0, 6.0, 0.25, float(m.get("blink", 2.0)))
	F2Tunables.add_number(TAB, &"worm_mult_eye_ranged", "EYE (BOW / MAGIC) x", "bow or magic: a hit on the eye while the jaw is open", 1.0, 8.0, 0.25, float(m.get("eye_ranged", 3.0)))
	F2Tunables.add_number(TAB, &"worm_mult_eye_melee", "EYE (MELEE) x", "melee: a hit on the eye while the jaw is open (it is high up: this is the lesser reward)", 1.0, 6.0, 0.25, float(m.get("eye_melee", 1.5)))
	F2Tunables.add_number(TAB, &"worm_mult_ride", "RIDE ITS BACK x", "grapple: every hit you land while you hang from a ring segment is worth this much more (and the body cannot hurt you there)", 1.0, 6.0, 0.25, float(m.get("ride", 2.0)))
	F2Tunables.add_number(TAB, &"worm_mult_plain", "PLAIN HIT x", "any other hit on a body segment", 0.25, 2.0, 0.05, float(m.get("plain", 1.0)))
	F2Tunables.add_number(TAB, &"worm_mult_lit_guard", "LIT SEGMENT, NOT POGO x", "a glowing segment hit any way but a pogo: it is hard (the crystal says: pogo me)", 0.0, 1.0, 0.05, float(m.get("lit_guard", 0.25)))
	F2Tunables.add_number(TAB, &"worm_mult_p2_body", "PHASE 2 PLAIN BODY x", "phase 2: plain hits on the body (the styles keep their full worth: that is the point)", 0.25, 1.5, 0.05, float(m.get("p2_body", 0.6)))
	F2Tunables.add_number(TAB, &"worm_mult_head", "HEAD x", "plain hits on the head (not the eye)", 0.5, 4.0, 0.05, float(m.get("head", 1.25)))
	F2Tunables.add_number(TAB, &"worm_lit_f", "RIPE TIME (frames)", "how long a segment stays lit (ripe for a pogo) after the arch passes its top", 30.0, 400.0, 10.0, float(d.get("lit_f", 150)))
	F2Tunables.add_number(TAB, &"worm_crack_f", "CRACKED TIME (frames)", "how long a segment stays dark after its crystal cracked", 30.0, 400.0, 10.0, float(d.get("crack_f", 180)))
	F2Tunables.add_number(TAB, &"worm_rear_h", "REAR HEIGHT (px)", "how high the head rises above the floor when it rears (a jump reaches 80, a double jump 140: the grapple and ranged blows reach it)", 60.0, 200.0, 10.0, float(d.get("rear_h", 140)))
	F2Tunables.add_number(TAB, &"worm_rear_h_p2", "PHASE 2 REAR HEIGHT (px)", "phase 2: how high the head rears", 60.0, 200.0, 10.0, float(d.get("rear_h_p2", 118)))
	F2Tunables.add_number(TAB, &"worm_roots", "ROOT WAVE LENGTH", "roots in a wave along the floor (each one is marked 24 frames before it comes)", 3.0, 10.0, 1.0, float((d.get("attacks", {}) as Dictionary).get("root_wave", {}).get("roots", 6)))
	F2Tunables.add_number(TAB, &"worm_pool_s", "POOL LIFE (s)", "seconds a puddle of its spit stays on the ground (the safe ground shrinks)", 2.0, 20.0, 1.0, float(d.get("pool_s", 8)))
	F2Tunables.add_number(TAB, &"worm_cloud_s", "CLOUD LIFE (s)", "seconds a spore cloud stays (a wide zone you cannot stand in)", 2.0, 20.0, 1.0, float(d.get("cloud_s", 7)))
	F2Tunables.add_number(TAB, &"worm_dmg_root", "ROOT / THORN / VINE DAMAGE", "the blows out of the floor (red: dodge them)", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"worm_dmg_body", "BODY DAMAGE", "touching the worm's head while it is out (a bite) or its body while it bursts", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"worm_dmg_spit", "SPIT / POOL / CLOUD DAMAGE", "the spit, the pod and the pool or cloud they leave", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"worm_dmg_sand", "SAND TORNADO DAMAGE", "phase 2: the gold sand tornado", 0.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"worm_gap_min", "GAP MIN (frames)", "pause between two moves, shortest", 10.0, 240.0, 6.0, float(gap[0]))
	F2Tunables.add_number(TAB, &"worm_gap_max", "GAP MAX (frames)", "pause between two moves, longest (phase 2 takes 70% of both)", 10.0, 300.0, 6.0, float(gap[1]))
	F2Tunables.add_number(TAB, &"worm_phase2_pct", "PHASE 2 AT (%)", "health left when it breaks out and roars (the body hardens: plain hits count less)", 20.0, 90.0, 5.0, roundf(float(d.get("phase2_at", 0.45)) * 100.0))
	F2Tunables.add_number(TAB, &"worm_plea_pct", "PLEA AT (%)", "health left when it rests its chin on the ledge and pleads", 5.0, 40.0, 1.0, roundf(float(d.get("plea_at", 0.15)) * 100.0))
	F2Tunables.add_number(TAB, &"worm_hold_kill_s", "HOLD TO KILL (s)", "how long attack must be held in the plea to kill", 0.2, 2.0, 0.1, float(d.get("hold_kill_s", 0.5)))
	F2Tunables.add_number(TAB, &"worm_swats", "NUDGES TO SPARE", "gentle nudges to live through to spare it", 1.0, 6.0, 1.0, float(d.get("swats", 3)))
	F2Tunables.add_toggle(TAB, &"worm_ai", "ATTACKS ON", "off: the worm lurks under the floor and never attacks (to look at it)", true)
	F2Tunables.add_toggle(TAB, &"worm_slither", "SLITHER", "the small sine wave and spring lag along the body (off: a plain chain)", true)
	for id: StringName in [&"worm_hold_kill_s", &"worm_swats", &"worm_dmg_root", &"worm_dmg_body", &"worm_dmg_spit", &"worm_dmg_sand", &"worm_gap_min", &"worm_gap_max", &"worm_mult_plain", &"worm_mult_head", &"worm_mult_lit_guard", &"worm_crack_f", &"worm_cloud_s", &"worm_slither"]:
		F2Tunables.mark_advanced(id)


## The multiplier of a style of play (F2 row worm_mult_<id>; the JSON holds the default).
static func mult(id: StringName) -> float:
	return F2Tunables.get_f(StringName("worm_mult_" + String(id)), float((data().get("mult", {}) as Dictionary).get(String(id), 1.0)))


static func director_table() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e_var: Variant in (data().get("director", []) as Array):
		var e: Dictionary = e_var
		var phases: Array[int] = []
		for ph: Variant in (e.get("phases", [1, 2]) as Array):
			phases.append(int(ph))
		out.append(BossDirector.entry(StringName(String(e["id"])), float(e.get("w", 1.0)), float(e.get("min", 0.0)), float(e.get("max", 9999.0)), phases, (e.get("mods", {}) as Dictionary).duplicate()))
	return out


## The F2 damage of a blow kind: shard, body, spit, sand (the JSON has no damage of its own for hazards).
static func damage_of(kind: StringName) -> int:
	return int(F2Tunables.get_f(StringName("worm_dmg_" + String(kind)), 1.0))


## An AttackData for the BossRunner from the JSON (fresh each call, so F2 changes show on the next move).
static func build(id: StringName) -> AttackData:
	var j: Dictionary = attack_json(id)
	var a: AttackData = AttackData.new()
	a.id = StringName("worm_" + String(id))
	a.source = "data/bosses/worm.json (%s)" % String(j.get("pixelfx", ""))
	a.type = &"worm"
	a.input_kind = &"attack"
	a.startup_f = int(j.get("startup_f", 40))
	a.active_f = int(j.get("active_f", 60))
	a.recovery_f = int(j.get("recovery_f", 30))
	a.damage = int(j.get("damage", 1))
	a.parryable = bool(j.get("parryable", false))
	a.hitstop_tier = 3
	var kb: Array = j.get("knockback", [140, -120])
	a.knockback_px_s = Vector2(float(kb[0]), float(kb[1]))
	var rects: Array[Rect2] = []
	for r_var: Variant in (j.get("hit_rects", []) as Array):
		var r: Array = r_var
		rects.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	a.hit_rects = rects
	a.sprite_anim = &""
	a.move_mode = &"none"
	a.sfx_hit = &"sfx_hit_medium_01"
	a.set_meta(&"kind", StringName(String(j.get("kind", "red"))))
	return a
