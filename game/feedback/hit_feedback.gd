class_name HitFeedback
extends RefCounted
## Run 11 contract (docs/design/R11_CONTRACTS.md section 3), filled by lane C (spec: docs/design/FEEL_SPECS.md C11).
## ONE call per landed hit, made by the VICTIM inside its Hurtbox on_hit (after its damage is dealt, before Impact.land):
##   * the victim's hit-stop: max(the Impact tier freeze, FREEZE[weight][damage band]) x the HIT-STOP setting (cap 30). Only the
##     victim: the hero keeps the Impact rule (Impact.land, Impact.hero_freezes, unchanged), so nothing here slows his run;
##   * the flash that keeps the outline, the same tick (HitReaction + game/feedback/hit_flash.gdshader): a full unlit fill for 2 ticks,
##     then a 1 px bright rim while the flash (3 ticks for a crit, finisher, special or huge hit) or the victim's freeze lasts;
##   * a +/-1 px jitter of the victim's drawing while it is frozen (2 px on light enemies);
##   * the victim's hurt sound layer (feedback_hurt_sound(), at most one every SOUND_GAP_F ticks per victim, plus the sfx_map limits);
##   * the damage number at the contact point, moved off the hero (DamageNumbers.safe_point);
##   * Events.hit_feedback(victim, pos, damage, weight).
## Poise stays the victim's (Poise.hit in its on_hit): a break calls HitFeedback.break_moment.
## A victim may define: feedback_weight() -> StringName, feedback_flash_target() -> CanvasItem, feedback_jitter_target() -> Node2D,
## feedback_hurt_sound() -> StringName, feedback_flash(tail: int, gold: bool) (flashes itself; replaces the shader flash).
## opts: {weight, crit, no_number, no_flash, no_sound, dealt: int (damage really dealt, else info.damage), at: Vector2 (the number's
## spot, else the contact point), color: Color (the number's colour)}.
## F2 COMBAT > IMPACT > R11 HIT FEEDBACK = OFF: only the signal (Run 10: each victim did its own flash and number).

const WEIGHTS: Array[StringName] = [&"light", &"medium", &"heavy", &"boss"]
const TAB: String = "IMPACT"
const ROW: StringName = &"r11c_feedback"
## Victim freeze (ticks) per weight, by damage band: chip 1-2, normal 3-4, heavy 5-7, huge 8+ (a crit is one band up).
const FREEZE: Dictionary[StringName, Array] = {
	&"light": [2, 3, 5, 8], &"medium": [2, 3, 4, 7], &"heavy": [1, 2, 4, 6], &"boss": [1, 2, 4, 6],
}
const JITTER_PX: Dictionary[StringName, int] = {&"light": 2, &"medium": 1, &"heavy": 1, &"boss": 1}
const FLASH_TAIL_F: int = 2
const FLASH_BIG_F: int = 3
const SOUND_GAP_F: int = 20  ## one hurt sound per victim at most every 20 ticks (3 a second)
const NUMBER_UP_PX: float = 10.0
const HITSTOP_CAP: int = 30
const BREAK_FREEZE_F: int = 12
const BREAK_FLASH_F: int = 8
const PHASE_FREEZE_F: int = 18
const PHASE_FLASH_F: int = 6
const LOG_MAX: int = 120

static var log: Array[Dictionary] = []  ## {victim, damage, weight, freeze, flash, jitter, sound, number, tick}: tests and probes
static var _sound_tick: Dictionary = {}  ## victim instance id -> physics tick of its last hurt sound


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle(TAB, ROW, "R11 HIT FEEDBACK", "ON (Run 11): every hit flashes the target white keeping its outline, shakes it 1 px while it is frozen, freezes it by damage and weight, plays a boss's hurt sound and keeps damage numbers off you. OFF: the Run 10 hits", true)
	F2Tunables.add_toggle(TAB, &"r12c_break_white", "BREAK FLASH WHITE", "ON (Run 12, GG: gold only ever means parry): a poise break flashes the target white. OFF: white and gold every 2 ticks (Run 11)", true)


## Run 12 C8 (GG answer 2): the poise-break flash is white; gold is kept for the parry alone.
static func break_gold() -> bool:
	return not F2Tunables.get_b(&"r12c_break_white", true)


static func on() -> bool:
	register_f2()
	return F2Tunables.get_b(ROW, true)


## The victim's weight class: its own feedback_weight() if it has one, else medium.
static func weight_of(victim: Node) -> StringName:
	if victim != null and victim.has_method(&"feedback_weight"):
		var w: StringName = victim.call(&"feedback_weight") as StringName
		if w in WEIGHTS:
			return w
	return &"medium"


## 0 chip (1-2), 1 normal (3-4), 2 heavy (5-7), 3 huge (8+); a crit is one band up.
static func band(damage: int, crit: bool = false) -> int:
	var b: int = 0
	if damage >= 8:
		b = 3
	elif damage >= 5:
		b = 2
	elif damage >= 3:
		b = 1
	return mini(b + (1 if crit else 0), 3)


## The victim's freeze in ticks: the larger of the blow's own (Impact tier) freeze and the weight table, times the HIT-STOP setting.
static func victim_freeze(damage: int, weight: StringName, crit: bool, tier_f: int) -> int:
	var row: Array = FREEZE.get(weight, FREEZE[&"medium"]) as Array
	var table_f: int = int(row[band(damage, crit)])
	var scaled: int = roundi(float(table_f) * GameSettings.hitstop_strength())
	return clampi(maxi(tier_f, scaled), 0, HITSTOP_CAP)


## One call per landed hit (see the top of the file).
static func apply(tree: SceneTree, victim: Node, info: HitInfo, opts: Dictionary = {}) -> void:
	if victim == null or info == null:
		return
	var w: StringName = StringName(str(_opt(opts, &"weight", weight_of(victim))))  # a String from JSON works too
	if w not in WEIGHTS:
		w = &"medium"
	var pos: Vector2 = info.contact if info.contact != Vector2.ZERO else (victim as Node2D).global_position if victim is Node2D else Vector2.ZERO
	var dealt: int = int(_opt(opts, &"dealt", info.damage))
	var crit: bool = bool(_opt(opts, &"crit", info.crit))
	var row: Dictionary = {"victim": String(victim.name), "damage": dealt, "weight": w, "freeze": 0, "flash": 0, "jitter": 0,
		"sound": &"", "number": false, "tick": Engine.get_physics_frames(), "tier": info.tier}
	if on() and victim.is_inside_tree():
		Crunch.restore_r27(info, victim)
		var f: int = victim_freeze(dealt, w, crit, info.hitstop_f)
		var crunch: bool = Crunch.on() and info.team == &"hero" and not Crunch.skips(info, victim)
		if crunch:
			f = info.hitstop_f  # Run 28 F: the crunch's number on both sides, no weight table (Crunch.land raises a kill / big boss blow)
		# R53 begin
		if R53Scope.flow() and info.team == &"hero":
			f = R53Feel.freeze(f, dealt, w, info, victim)  # Run 53 lane F: the victim's hit stop per weight in the Snow (REDTEAM 1); Run 52 elsewhere
		# R53 end
		if victim is Actor and f > 0:
			(victim as Actor).add_hitstop(f)
		row["freeze"] = f
		var big: bool = crit or band(dealt, crit) >= 3 or info.tier == Impact.FINISHER or info.tier == Impact.SPECIAL
		var tail: int = FLASH_BIG_F if big else FLASH_TAIL_F
		if not bool(_opt(opts, &"no_flash", false)) and flash(victim, tail, false):
			row["flash"] = tail
		if f > 0 and not crunch and jitter(victim, int(JITTER_PX.get(w, 1))):  # crunch: a 1-tick squash, then the push (CrunchPop)
			row["jitter"] = int(JITTER_PX.get(w, 1))
		if not bool(_opt(opts, &"no_sound", false)):
			row["sound"] = hurt_sound(tree, victim)
			# R53 begin
			if R53Scope.audio():
				R53Sound.on_hit(tree, victim, info, row)  # Run 53 lane A: the material layer under Run 52's hurt sound (REDTEAM 2)
			# R53 end
		# (F2 HITS > DAMAGE NUMBERS is the training dummy's row, as before: boss numbers never read it)
		if not bool(_opt(opts, &"no_number", false)) and dealt > 0 and tree != null:
			var at: Vector2 = _opt(opts, &"at", pos + Vector2(0.0, -NUMBER_UP_PX)) as Vector2
			var col: Color = _opt(opts, &"color", Color("fff08a")) as Color
			number(tree, at, dealt, col, crit, victim as Node2D)
			row["number"] = true
	if tree != null:
		Events.hit_feedback.emit(victim, pos, dealt, w)
	log.append(row)
	if log.size() > LOG_MAX:
		log.pop_front()


## An option by StringName or String key (callers write either).
static func _opt(opts: Dictionary, key: StringName, default: Variant) -> Variant:
	if opts.has(key):
		return opts[key]
	if opts.has(String(key)):
		return opts[String(key)]
	return default


## Flash the victim now (its own feedback_flash, else the shader on its flash target). True when something flashed.
static func flash(victim: Node, tail: int, gold: bool) -> bool:
	if victim.has_method(&"feedback_flash"):
		victim.call(&"feedback_flash", tail, gold)
		return true
	var t: CanvasItem = null
	if victim.has_method(&"feedback_flash_target"):
		t = victim.call(&"feedback_flash_target") as CanvasItem
	if t == null:
		return false
	return HitReaction.of(victim).flash(t, tail, gold)


static func jitter(victim: Node, px: int) -> bool:
	if not victim.has_method(&"feedback_jitter_target"):
		return false
	var t: Node2D = victim.call(&"feedback_jitter_target") as Node2D
	if t == null:
		return false
	HitReaction.of(victim).jitter(t, px)
	return true


## The victim's hurt sound layer, at most one every SOUND_GAP_F ticks for this victim. Returns the event played (&"" = none).
static func hurt_sound(tree: SceneTree, victim: Node) -> StringName:
	if tree == null or not victim.has_method(&"feedback_hurt_sound"):
		return &""
	var ev: StringName = victim.call(&"feedback_hurt_sound") as StringName
	if ev == &"":
		return &""
	# R63 begin (lane S)
	if R63Sfx.on() and R63Sfx.boss_name(victim) != &"":
		return &""  # Run 63 S (SOUND > R63 SFX): a route boss's own el63 hit / hurt (R60SfxHost) replace the shared boss_hurt_worm: never two
	# R63 end
	var now: int = Engine.get_physics_frames()
	var key: int = victim.get_instance_id()
	if _sound_tick.has(key) and now - int(_sound_tick[key]) < SOUND_GAP_F:
		return &""
	_sound_tick[key] = now
	SoundCues.play_id(tree, ev)
	return ev


## A damage number at `at`, moved off the hero; it rides with `follow` and counts up when the same target is hit again within
## DamageNumbers.MERGE_F ticks (a beam's ticks become one number).
static func number(tree: SceneTree, at: Vector2, amount: int, color: Color, crit: bool = false, follow: Node2D = null) -> void:
	if DamageNumber.no_digits_scene(tree):
		return  # Run 20 A: no damage digits in the story's rooms (F2 MENU > NO DAMAGE DIGITS IN THE STORY), from this path too
	var p: Vector2 = DamageNumbers.safe_point(tree, at)
	if DamageNumbers.on():
		DamageNumbers.spawn(tree, p, amount, color, crit, follow)
	else:
		DamageNumber.spawn(tree, p, amount, color)


## A poise break (Poise._on_break calls it for every owner): the owner freezes 12 ticks and flashes white-gold for 8.
static func break_moment(victim: Node) -> void:
	if victim == null or not victim.is_inside_tree() or not on():
		return
	if victim is Actor:
		(victim as Actor).add_hitstop(BREAK_FREEZE_F)
	flash(victim, BREAK_FLASH_F, break_gold())
	jitter(victim, 2)
	log.append({"victim": String(victim.name), "break": true, "freeze": BREAK_FREEZE_F, "flash": BREAK_FLASH_F, "tick": Engine.get_physics_frames()})


## Critic b1: the hero is drawn ABOVE bosses and enemies (a flash never hides him). Rooms add the boss after the hero, so the boss moves
## itself just before the first Hero sibling in its parent's draw order (no z_index change: the room's floor and backdrop keep theirs).
## Call it deferred from _ready.
static func draw_under_hero(n: Node) -> void:
	if n == null or not n.is_inside_tree():
		return
	var p: Node = n.get_parent()
	if p == null:
		return
	for c: Node in p.get_children():
		if c is Hero and c.get_index() < n.get_index():
			p.move_child(n, c.get_index())
			return


## The blow that crossed a boss's phase share: a beat (freeze 18, flash 6, shake 4 px 22 f). The bar flashes its notch on Events.boss_phase.
static func phase_beat(boss: Node) -> void:
	if boss == null or not boss.is_inside_tree() or not on():
		return
	if boss is Actor:
		(boss as Actor).add_hitstop(PHASE_FREEZE_F)
	flash(boss, PHASE_FLASH_F, false)
	jitter(boss, 2)
	Events.camera_shake.emit(4, 22)
	log.append({"victim": String(boss.name), "phase": true, "freeze": PHASE_FREEZE_F, "flash": PHASE_FLASH_F, "tick": Engine.get_physics_frames()})
