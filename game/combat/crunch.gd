class_name Crunch
extends RefCounted
## Run 28 lane F (docs/goal28/CRUNCH.md; GG: "the hits feel soft"): F2 FEEL > R28 CRUNCH. Measured before: a light hit froze both sides 3
## ticks (imp_hs_light), the hero did not freeze at all running, in the air or on a special, nothing below a crit finisher shook, a light
## hit pushed the target 0 px and nothing squashed. ON, every hero blow that lands:
##   * freezes BOTH the hero and the target the same whole ticks: light 5, finisher / special / kick 8, punch 4, air kick 6, a kill or a
##     big blow on a boss 10 (a shot freezes only its target: bolt 3). The hero freezes running, in the air and on specials too; a dash
##     attack never (the dash cuts through). His velocity is kept through the freeze and presses made in it are kept (Hero.sample_frozen);
##   * the target flashes white 2 ticks (HitFeedback, unchanged) and squashes 1 tick (a 1 px whole-pixel drop of its drawing: never a
##     Godot scale), without the old +/-1 px jitter;
##   * then, the tick after its freeze ends, it is pushed a readable distance in whole pixels (light 10, heavy 24, kill 40; a boss 0,
##     a heavy-weight enemy half), easing out over 6 ticks;
##   * heavies shake the screen 1 px x 4 ticks and kills 2 px x 6, whole pixels; light hits never shake;
##   * a pixelfx spark (the fx pick `spark`) at the contact, and the hit-sound candidate chosen on F2 (0 = none: today's sound alone).
## Numbers: data/combat/crunch.json (F2 rows default from it). OFF = Run 27 exactly (Impact tiers, KillStop, Juice, the enemy's own knockback).

const TAB: String = "FEEL"
const ROW: StringName = &"r28_crunch"
const PATH: String = "res://data/combat/crunch.json"
const SOUND_ROW: StringName = &"r28_crunch_sound"
const SPARK_ROW: StringName = &"r28_crunch_spark"
const MOVING_ROW: StringName = &"r28_crunch_moving"
const ROWS_F: Dictionary[StringName, Array] = {  # row id -> [json key in "freeze", label, description]
	&"r28_cr_light": ["light", "CRUNCH LIGHT (F)", "both you and the target freeze this many ticks on a light hit (sword 1 and 2, bow, magic melee)"],
	&"r28_cr_heavy": ["finisher", "CRUNCH FINISHER / HEAVY (F)", "both freeze on a combo's last hit, a special or a kick"],
	&"r28_cr_kill": ["kill", "CRUNCH KILL / BIG BOSS HIT (F)", "both freeze on a killing blow or a finisher / special on a boss"],
}

static var _cfg: Dictionary = {}
static var _loaded: bool = false
static var log: Array[Dictionary] = []  ## {victim, kind, freeze, hero_f, push, shake, sound, tick}: tests and the after log
const LOG_MAX: int = 120


static func cfg() -> Dictionary:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(PATH):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if v is Dictionary:
				_cfg = v
	return _cfg


static func _num(section: String, key: String, fallback: float) -> float:
	var s: Variant = cfg().get(section, {})
	if s is Dictionary and (s as Dictionary).has(key):
		return float((s as Dictionary)[key])
	return fallback


## Registered with Impact's rows (setup, never per frame).
static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle(TAB, ROW, "R28 CRUNCH", "ON (Run 28): every hit freezes you AND the target (light 5, finisher/heavy 8, kill 10 ticks), the target flashes white and squashes a pixel, then is pushed back; heavies and kills shake 1-2 px. OFF: Run 27's hits", true)
	for id: StringName in ROWS_F:
		var r: Array = ROWS_F[id]
		F2Tunables.add_number(TAB, id, String(r[1]), String(r[2]), 0.0, 16.0, 1.0, _num("freeze", String(r[0]), 5.0))
	F2Tunables.add_number(TAB, SOUND_ROW, "CRUNCH HIT SOUND (0-3)", "a hit-sound candidate layered under every hit: 0 = none (today's sounds alone), 1-3 = the three candidates (GG picks by ear)", 0.0, 3.0, 1.0, 0.0)
	F2Tunables.add_toggle(TAB, MOVING_ROW, "CRUNCH: YOU FREEZE MOVING", "ON: you freeze with the target on every hit, running and in the air too (the brief). OFF (default, GG's locks: no normal attack stops him, no air stall): you freeze standing and on specials; running or in the air only the target freezes", false)
	F2Tunables.add_toggle(TAB, SPARK_ROW, "CRUNCH SPARK", "ON: a small impact spark at the contact on every crunch hit (it reads beside the sword's arc). OFF: the weapon's own spark only", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## Desire keeps Run 27's hits exactly (the finale is out of this run: no freeze, push, squash or shake change on it). The old freeze a
## blow was prepared with rides on the HitInfo (meta R27_HS) so its HitFeedback and Impact.land read it back.
const R27_HS: StringName = &"r27_hitstop_f"


static func excluded(victim: Node) -> bool:
	if victim == null or victim.get_script() == null:
		return false
	return String((victim.get_script() as Script).get_global_name()).begins_with("Desire")


## Run 28 F (the lead: "mashing a warded enemy must NOT cost nothing"): a blow the victim blocked, warded or guarded (IchorEnemy.on_hit
## sets meta "guarded"), or any blow that does no damage, gets no crunch: no push (it shoved a masher out of the Warded Pilgrim's reach, so
## its answer never came), no crunch freeze, shake, spark or sound; the Run 27 freeze and feedback stand.
static func no_damage(info: HitInfo) -> bool:
	return info != null and (info.has_meta(&"guarded") or info.damage <= 0)


## The crunch leaves this blow alone: Desire, or a blow that did no damage.
static func skips(info: HitInfo, victim: Node) -> bool:
	return excluded(victim) or no_damage(info)


## A blow the crunch leaves alone gets its Run 27 freeze back (called first thing in HitFeedback.apply and Impact.land).
static func restore_r27(info: HitInfo, victim: Node) -> void:
	if info != null and info.has_meta(R27_HS) and skips(info, victim):
		info.hitstop_f = int(info.get_meta(R27_HS))


static func freeze_of(key: String) -> int:
	if key == "bolt" and R35Combat.hit_on():
		return R35Combat.proj_hitstop_ticks()  # Run 35 C (rule C3): an arrow or a bolt freezes its target as long as a light blow (was 3)
	match key:
		"light", "medium":
			return roundi(F2Tunables.get_f(&"r28_cr_light", _num("freeze", "light", 5.0)))
		"finisher", "special", "kick":
			return roundi(F2Tunables.get_f(&"r28_cr_heavy", _num("freeze", "finisher", 8.0)))
		"kill", "boss_big":
			return roundi(F2Tunables.get_f(&"r28_cr_kill", _num("freeze", "kill", 10.0)))
	return roundi(_num("freeze", key, 5.0))


## The kind of a blow before it lands (Impact.prepare): the empty-handed kit by its id, a shot, else the Impact tier.
static func kind_of(info: HitInfo, d: AttackData) -> String:
	if d != null:
		var id: String = String(d.id)
		if id.begins_with("unarmed_air_kick"):
			return "air_kick"
		if id.begins_with("unarmed_kick"):
			return "kick"
		if id.begins_with("unarmed_punch"):
			return "punch"
		if d.is_projectile() and d.beam_len_px <= 0.0:
			return "bolt"
	return String(info.tier)


static func heavy(kind: String) -> bool:
	return kind in ["finisher", "special", "kick", "kill", "boss_big"]


## Impact.prepare, crunch ON: the whole ticks both sides freeze (a kill or a boss's big blow is raised in land()). Parry keeps its own.
static func prepare_freeze(info: HitInfo, d: AttackData, held: int) -> int:
	var k: String = kind_of(info, d)
	if k == "parry":
		return info.hitstop_f
	var n: int = freeze_of(k)
	var after: int = roundi(F2Tunables.get_f(&"imp_held_after", 3.0))
	if after > 0 and held > after and k in ["finisher", "medium"]:
		n = freeze_of("light")  # a held string stops being sticky after the third swing (Run 04B's rule, kept)
	return clampi(n, 0, Impact.HITSTOP_CAP)


## True when the hero freezes with this blow: what MoveRunner already asked (standing: Run 04B's both sides), a special of his own launched in
## place (a big committed move may slow him: locked, Run 12), or, with F2 CRUNCH: YOU FREEZE MOVING ON (default OFF), every melee blow of his
## own running move, running and in the air too. Default OFF because GG's locks say no normal attack stops him (Run 07) and no air stall
## (Run 09); the brief asked for both sides everywhere: listed for GG. A cut made out of a dash and a shot never stop him.
static func hero_freezes(info: HitInfo, attacker: Actor, self_freeze: bool) -> bool:
	if self_freeze:
		return true
	if not (attacker is Hero) or info.data == null:
		return false
	var d: AttackData = info.data
	var h: Hero = attacker as Hero
	if (d.input_kind == &"dash_attack" and h.state == &"dash") or (d.is_projectile() and d.beam_len_px <= 0.0):
		return false  # a cut made out of a real dash runs on through (a special launched in place, the Reaper, still freezes)
	if not (h.combat != null and h.combat.runner != null and h.combat.runner.data == d):
		return false
	if info.tier == Impact.SPECIAL:
		return h.combat.runner.hits <= 1  # a multi-hit special (the void orb's pulses) freezes him on its first blow only (R-FIGHT: first hit, never every tick)
	return F2Tunables.get_b(MOVING_ROW, false)


static func _victim_kind(info: HitInfo, hb: Hurtbox, base_kind: String) -> String:
	var v: Node = hb.actor if hb != null else null
	if KillStop.is_kill(v):
		return "kill"
	if HitFeedback.weight_of(v) == &"boss" and heavy(base_kind):
		return "boss_big"
	return base_kind


## Impact.land, crunch ON: both freezes, the squash, the push after the freeze, the shake, the spark, the sound. Returns the freeze.
static func land(tree: SceneTree, info: HitInfo, hb: Hurtbox, attacker: Actor, self_freeze: bool) -> int:
	var base_kind: String = kind_of(info, info.data)
	if base_kind == "parry":
		return info.hitstop_f
	var kind: String = _victim_kind(info, hb, base_kind)
	var frames: int = info.hitstop_f
	if kind in ["kill", "boss_big"]:
		frames = maxi(frames, freeze_of(kind))
	var victim: Actor = hb.actor as Actor if hb != null and hb.actor is Actor else null
	if victim != null and frames > 0:
		victim.add_hitstop(frames)
	var hero_f: int = 0
	if attacker != null and frames > 0 and base_kind != "bolt" and hero_freezes(info, attacker, self_freeze):
		attacker.add_hitstop(frames)
		hero_f = frames
	var push: int = 0
	if victim != null and not (victim is Hero):
		var dir: int = 1 if info.knockback.x >= 0.0 else -1  # the move's own push, mirrored by facing: a pull (the void orb) drags toward him
		if absf(info.knockback.x) < 0.5 and attacker != null and absf(victim.global_position.x - attacker.global_position.x) > 0.5:
			dir = 1 if victim.global_position.x > attacker.global_position.x else -1  # no push of its own: away from the hitter
		push = push_px(kind, victim)
		CrunchPop.start(victim, dir, push, int(cfg().get("push_ticks", 6)), int(cfg().get("squash_px", 1)))
	var shake: int = 0
	if heavy(kind) and not (victim is Hero):
		var k: bool = kind == "kill"
		shake = _shake(tree, int(_num("shake", "kill_px" if k else "heavy_px", 2.0 if k else 1.0)), int(_num("shake", "kill_f" if k else "heavy_f", 6.0 if k else 4.0)))
		# R53 begin
		if R53Scope.flow():
			shake = R53Feel.shake_after(tree, shake, kind, victim)  # Run 53 lane F: a heavy enemy's heavy blow or kill shakes more (Snow / Wasteland only)
		# R53 end
	if F2Tunables.get_b(SPARK_ROW, true) and tree != null and info.contact != Vector2.ZERO:
		var sp: StringName = R29Fx.crunch_spark(kind if kind in ["kill", "boss_big"] else base_kind, StringName(String(cfg().get("spark", "hit_spark"))))  # Run 29 F: pixelfx by tier
		if FxSpawner.has_fx(sp):
			FxSpawner.spawn_in(tree, sp, info.contact, 1 if info.knockback.x >= 0.0 else -1, 0.0)
	var snd: String = play_candidate(tree)
	log.append({"victim": String(victim.name) if victim != null else "", "kind": kind, "freeze": frames, "hero_f": hero_f, "push": push,
		"shake": shake, "sound": snd, "tick": Engine.get_physics_frames()})
	if log.size() > LOG_MAX:
		log.pop_front()
	return frames


## Whole pixels a target is pushed: light 10, heavy 24, kill 40; a boss never, a heavy-weight enemy half.
static func push_px(kind: String, victim: Node) -> int:
	var w: StringName = HitFeedback.weight_of(victim)
	if w == &"boss":
		return 0
	var key: String = "kill" if kind == "kill" else ("heavy" if heavy(kind) else "light")
	var px: int = int(_num("push_px", key, 10.0))
	# R53 begin
	if R53Scope.flow():
		return R53Feel.push(kind, victim, w, px)  # Run 53 lane F: the push by the victim's weight (ANSWERS 2's bands; Snow / Wasteland only)
	# R53 end
	if victim is IchorEnemy:  # a rooted enemy (the Mawroot) is never pushed: crunch_push_mult 0 in its data
		px = roundi(float(px) * float((victim as IchorEnemy).data.get("crunch_push_mult", 1.0)))
	return px / 2 if w == &"heavy" else px


## Straight to the camera (PixelCamera.shake): whole pixels, the player's SCREEN SHAKE setting, never Juice's power gate or the 2 px floor.
static func _shake(tree: SceneTree, px: int, frames: int) -> int:
	if tree == null or px <= 0:
		return 0
	var n: int = clampi(floori(float(px) * GameSettings.shake_strength() + 0.001), 0, 2)
	var cam: Camera2D = tree.root.get_camera_2d()
	if n <= 0 or not (cam is PixelCamera):
		return 0
	(cam as PixelCamera).shake(n, maxi(frames, 1))
	return n


## The F2 hit-sound candidate (0 = none). Returns the stem played.
static func play_candidate(tree: SceneTree) -> String:
	var i: int = roundi(F2Tunables.get_f(SOUND_ROW, 0.0))
	var list: Array = cfg().get("sounds", []) as Array
	if i <= 0 or i >= list.size() or tree == null:
		return ""
	var stem: String = String(list[i])
	if stem != "":
		MoveRunner.play_sfx(tree, StringName(stem), float(cfg().get("sound_db", -6.0)))
	return stem
