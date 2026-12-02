class_name R35Combat
extends RefCounted
## Run 35 lane C (docs/goal35/COMBAT_RULES.md): the F2 FEEL rows of this lane and the numbers behind them. The numbers live in data/config.json "r35c"
## (CombatConfig); a row's description prints them. ON = new, OFF = v3-r34-final exactly. One-line hooks in HeroCombat / Hero call in here.
##   R35 MELEE STILL   (rule C1) holding attack never moves him: no ground step, no string step, no plant or ease on a normal attack;
##                     he moves only by his own left/right at `attack_move_scale` x his own speed. Before: a standing swing stepped him 6 px forward.
##   R35 FACE THE AIM  (rule C2) every swing, shot and cast already turns him to the mouse side for the move (Run 06 A); now that side is also kept
##                     `face_hold_ticks` after the move, so a string of taps with the mouse behind him is one turn, not a flip back and forth between taps.
##                     Before: he faced his movement again on the first tick after every move (two flips a tap while running away from the mouse).
##   R35 HIT FEEL      (rules C3, C4) a light enemy recoils from a blow (idle / walk / an early tell, never in its active frames, 30 ticks apart); an arrow or a
##                     bolt freezes its target 5 ticks (was 3), as long as a light blow; when he is hit the scene freezes 3 ticks and the camera shakes 1 px x 4 ticks.
##   R35 FAIR FIGHTS  (rules C6, C8) the Rot Crow flies like a vulture (GG live 19 Nov: "it just floats, the attack looks awful"): it sits on its perch until you come
##                     near, takes off with a visible flap, then flies with momentum (arcs over you, overshoots, bobs on the wingbeat), never hovering still; its
##                     swoop shows wings up for 38 ticks first, locks its line 12 ticks before, passes through and climbs away; a gap follows. OFF: today's crow
##                     (perch, crouch, dive, crash, stuck 50 ticks, fly home). The Sapheart's tell table (item 5) joins this row.
## (the other rows are registered by their own items: BOSS MOMENTS)

const TAB: String = "FEEL"
const SECTION: String = "r35c"
const STILL_ROW: StringName = &"r35c_melee_still"
const SCALE_ROW: StringName = &"r35c_attack_move_scale"
const FACE_ROW: StringName = &"r35c_face_aim"
const HOLD_ROW: StringName = &"r35c_face_hold_ticks"
const HIT_ROW: StringName = &"r35c_hit_feel"
const LOCK_ROW: StringName = &"r35c_flinch_lockout_ticks"
const PROJ_ROW: StringName = &"r35c_proj_hitstop_ticks"
const HURT_FREEZE_ROW: StringName = &"r35c_hurt_freeze_ticks"
const HURT_SHAKE_ROW: StringName = &"r35c_hurt_shake_px"
const FAIR_ROW: StringName = &"r35c_fair_fights"
const CROW_WAKE_ROW: StringName = &"r35c_crow_wake_px"
const CROW_SPEED_ROW: StringName = &"r35c_crow_speed"
const CROW_SWOOP_ROW: StringName = &"r35c_crow_swoop_px_f"
const LASER_ROW: StringName = &"r35c_laser_damage_mult"
const MOMENT_ROW: StringName = &"r35c_boss_moments"
const MOMENT_FREEZE_ROW: StringName = &"r35c_moment_freeze_ticks"
const MOMENT_STILL_ROW: StringName = &"r35c_moment_still_f"
static var moment_log: Array[Dictionary] = []  ## tests: {kind, freeze, shake_px, still, burst} per boss moment (cleared by the suite in before_test)

static var hurt_log: Array[Dictionary] = []  ## tests: {freeze, others, shake_px, shake_ticks} of each hurt_feel call (cleared by the suite in before_test)


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f(SECTION, key, fallback)


## Registered from HeroCombat.register_f2 (setup), never lazily per frame.
static func register_f2() -> void:
	if F2Tunables.has(STILL_ROW):
		return
	F2Tunables.add_toggle(TAB, STILL_ROW, "R35 MELEE STILL",
		"ON (Run 35, GG 19 Nov: \"melee needs to stop moving you forward when you hold it\"): holding attack never moves you: no step forward on a swing, no string step, no slowing or planting on a normal attack. You move only by your own left / right, at the speed below. OFF: Run 34 (a standing swing steps you 6 px forward, a held string up to 12)", true)
	F2Tunables.add_number(TAB, SCALE_ROW, "R35 MOVE WHILE ATTACKING (%)", "how fast your own left / right moves you during a swing, as a share of your normal run (100 = unchanged; GG's rule: no normal attack slows him)",
		30.0, 100.0, 5.0, num("attack_move_scale", 1.0) * 100.0)
	F2Tunables.add_toggle(TAB, FACE_ROW, "R35 FACE THE AIM",
		"ON (Run 35, class playtest 18 Nov: \"shots fire the opposite way when the mouse is behind him\"): every swing, shot and cast already turns you to the mouse side; now you keep that side a moment after the move (number below), so tapping attack with the mouse behind you is one turn, not a flip back and forth. Nothing ever leaves your back, and turning never moves your body. OFF: Run 34 (you face your movement again at once)", true)
	F2Tunables.add_number(TAB, HOLD_ROW, "R35 KEEP THE AIM SIDE (TICKS)", "ticks you keep facing the mouse side after an aimed move ends (60 = 1 s; 12 = 0.2 s)",
		0.0, 30.0, 2.0, num("face_hold_ticks", 12.0))
	F2Tunables.add_toggle(TAB, HIT_ROW, "R35 HIT FEEL",
		"ON (Run 35, GG: \"yes\" to all three): a light enemy recoils from your blow (when it stands, walks or has only started its tell, never in its active frames, not again inside the lockout below); an arrow or a bolt freezes what it hits as long as a light blow does (was 3 ticks); when you are hit the whole scene freezes 3 ticks and the camera shakes 1 px for 4 ticks. No new sound, no flash. OFF: Run 34 (enemies keep walking through your blows, shots freeze 3 ticks, no weight when you are hit)", true)
	F2Tunables.add_number(TAB, LOCK_ROW, "R35 FLINCH LOCKOUT (TICKS)", "ticks before the same enemy can flinch again (30 = 0.5 s; it never stun-locks)", 10.0, 90.0, 5.0, num("flinch_lockout_ticks", 30.0))
	F2Tunables.add_number(TAB, PROJ_ROW, "R35 ARROW / BOLT FREEZE (TICKS)", "ticks an arrow or a bolt freezes its target (5 = a light sword blow; Run 34: 3)", 1.0, 10.0, 1.0, num("proj_hitstop_ticks", 5.0))
	F2Tunables.add_number(TAB, HURT_FREEZE_ROW, "R35 FREEZE WHEN HIT (TICKS)", "ticks the whole scene freezes when you take a hit (3 = 50 ms; 0 = none)", 0.0, 8.0, 1.0, num("hurt_freeze_ticks", 3.0))
	F2Tunables.add_toggle(TAB, FAIR_ROW, "R35 FAIR FIGHTS",
		"ON (Run 35, GG live 19 Nov: \"crow enemy just floats and its attack looks awful, make it like the vulture\"): the Rot Crow sits on its perch until you come near, takes off with a flap, then flies with momentum (arcs over you, overshoots, bobs on its wingbeat). Its swoop shows wings up for 38 ticks, locks its line 12 ticks before it goes, passes through and climbs away; then a gap of about 2 s. OFF: today's crow (crouch, dive, crash, stuck, fly home)", true)
	F2Tunables.add_number(TAB, CROW_WAKE_ROW, "R35 CROW WAKES WITHIN (PX)", "how close you come before a perched crow takes off", 100.0, 400.0, 20.0, num("crow_wake_px", 240.0))
	F2Tunables.add_number(TAB, CROW_SPEED_ROW, "R35 CROW FLIGHT SPEED (PX/TICK)", "its top speed in flight (2.6 = 156 px a second; your run is 4)", 1.0, 4.0, 0.2, num("crow_speed", 2.6))
	F2Tunables.add_number(TAB, CROW_SWOOP_ROW, "R35 CROW SWOOP SPEED (PX/TICK)", "how fast the swoop goes once it leaves (5.2 = 312 px a second)", 3.0, 8.0, 0.4, num("crow_swoop_px_f", 5.2))
	F2Tunables.add_toggle(TAB, MOMENT_ROW, "R35 BOSS MOMENTS",
		"ON (Run 35): the Sapheart's phase changes get the pixelfx burst of a kill and hold you still with it; its last blow (before the kill / spare choice) lands like the sword's kill: a longer freeze (number below), a 2 px shake, the burst, then one beat of stillness before it moves and the choice opens. No flash, no zoom, no new sound. OFF: Run 34", true)
	F2Tunables.add_number(TAB, MOMENT_FREEZE_ROW, "R35 MOMENT FREEZE (TICKS)", "ticks the boss and you hold on its last blow (12; the sword's kill is 10)", 4.0, 30.0, 2.0, num("moment_freeze_ticks", 12.0))
	F2Tunables.add_number(TAB, MOMENT_STILL_ROW, "R35 MOMENT STILLNESS (TICKS)", "ticks it stays still after the freeze, before the kill / spare choice (30 = half a second)", 0.0, 90.0, 5.0, num("moment_still_f", 30.0))
	F2Tunables.add_number(TAB, LASER_ROW, "R35 LASER DAMAGE (x)", "the bow's right-click laser damage as a share of Run 34's (0.42: 15 a body a fire = 9 a second sustained = the sword x1.2; 1.0 = Run 34's 37)", 0.1, 1.0, 0.02, num("laser_damage_mult", 0.42))
	F2Tunables.add_number(TAB, HURT_SHAKE_ROW, "R35 SHAKE WHEN HIT (PX)", "pixels the camera shakes for 4 ticks when you are hit (1; 0 = none)", 0.0, 3.0, 1.0, num("hurt_shake_px", 1.0))


static func still_on() -> bool:
	return F2Tunables.get_b(STILL_ROW, true)


## 0.3..1.0: his own speed while a swing runs and he holds a direction.
static func move_scale() -> float:
	return clampf(F2Tunables.get_f(SCALE_ROW, num("attack_move_scale", 1.0) * 100.0) / 100.0, 0.3, 1.0)


## Item 1: on the ground, with a direction held, a normal swing caps his speed at move_scale() x his own run (ease, not a snap). 1.0 = untouched.
static func cap_speed(hero: Hero, d: AttackData, on_floor: bool) -> void:
	if not on_floor or not still_on() or not normal(d) or hero.input.dir_x() == 0:
		return
	var k: float = move_scale()
	if k >= 0.999:
		return
	var cap: float = hero.run_speed() * k
	hero.velocity.x = move_toward(hero.velocity.x, clampf(hero.velocity.x, -cap, cap), 30.0)


## A normal attack: the ordinary press (the sword string, the bow's quick shot, the bolt, the bare-handed blows), never a held draw, a parry or a special.
## The committed moves (the beam, the charged laser, a held draw) keep their own slow (CLAUDE.md "Momentum", Run 12).
static func normal(d: AttackData) -> bool:
	return d != null and d.input_kind == &"attack" and not d.is_hold() and not d.is_parry()


# ------------------------------------------------------------------ item 2: face the aim (rule C2)
static func face_on() -> bool:
	return F2Tunables.get_b(FACE_ROW, true)


static func face_hold_ticks() -> int:
	return maxi(0, roundi(F2Tunables.get_f(HOLD_ROW, num("face_hold_ticks", 12.0))))


## HeroCombat._begin, after the aim has turned him: if the aim (mouse or stick) made him face another side than he moved toward, that side is the one to hold.
static func begin(c: HeroCombat, move_face: int) -> void:
	if not face_on() or c.hero == null or c.hero.facing == move_face:
		return
	if c.hero.input.aim_source != &"mouse" and c.hero.input.aim_source != &"stick":
		return
	c.r35_face_side = c.hero.facing
	c.r35_face_until = c.hero.tick + face_hold_ticks()


## HeroCombat.tick, every tick: while a move that kept the aim side runs, the hold counts from its last tick.
static func refresh_hold(c: HeroCombat) -> void:
	if c.r35_face_side != 0 and c.runner.running and c.hero.facing == c.r35_face_side:
		c.r35_face_until = c.hero.tick + face_hold_ticks()


## Hero._tick, after the move: within the hold he keeps the aim side (the movement code that just ran may have turned him to his stick); a dash, a hit, a
## grapple or the hold running out frees him.
static func hold_face(hero: Hero) -> void:
	var c: HeroCombat = hero.combat
	if c == null or c.r35_face_side == 0:
		return
	if hero.tick > c.r35_face_until or not face_on():
		c.r35_face_side = 0
		return
	match hero.state:
		&"dash", &"hurt", &"stagger", &"grapple", &"pogo", &"mantle":
			c.r35_face_side = 0
		&"attack":
			pass  # the swing locks its own facing
		_:
			hero.facing = c.r35_face_side


# ------------------------------------------------------------------ item 3: hits that land (rules C3, C4)
static func hit_on() -> bool:
	return F2Tunables.get_b(HIT_ROW, true)


static func proj_hitstop_ticks() -> int:
	return maxi(1, roundi(F2Tunables.get_f(PROJ_ROW, num("proj_hitstop_ticks", 5.0))))


static func flinch_lockout_ticks() -> int:
	return maxi(1, roundi(F2Tunables.get_f(LOCK_ROW, num("flinch_lockout_ticks", 30.0))))


static func hurt_freeze_ticks() -> int:
	return maxi(0, roundi(F2Tunables.get_f(HURT_FREEZE_ROW, num("hurt_freeze_ticks", 3.0))))


static func hurt_shake_px() -> int:
	return maxi(0, roundi(F2Tunables.get_f(HURT_SHAKE_ROW, num("hurt_shake_px", 1.0))))


## IchorEnemy.on_hit, after its damage: a light enemy hit by the hero recoils (the enemy's own stagger, `flinch_ticks` long) while it stands, walks or has
## only begun its tell (the tell is cancelled: a blow buys the player the time); never in its attack or recovery, never twice inside the lockout, never a
## boss (bosses are not IchorEnemies), never a medium or heavy one (they have their poise). Returns true when it flinched.
static func flinch(e: IchorEnemy, info: HitInfo) -> bool:
	if not hit_on() or e == null or e.dead or info == null or info.team != &"hero" or e.weight != &"light":
		return false
	var now: int = Engine.get_physics_frames()
	if now - e.r35_flinch_at < flinch_lockout_ticks():
		return false
	match e.state:
		&"idle", &"move", &"hurt":
			pass
		&"tell":
			var tell_f: int = maxi(int(e.atk.get("tell_f", IchorEnemy.MIN_TELL_F)), 1)
			if float(e.state_f) >= float(tell_f) * num("flinch_early_frac", 0.5):
				return false
		_:
			return false  # attack, recover, stagger, spawn: never
	e.r35_flinch_at = now
	e.stagger(maxi(1, roundi(num("flinch_ticks", 12.0))))
	return true


## Hero.take_hit, after the damage: the scene freezes `hurt_freeze_ticks` (every actor with a hurtbox, so the blow that hit him holds too) and the camera shakes
## `hurt_shake_px` for `hurt_shake_ticks`. Never in the Desire fight (its hits are the lead's, locked), never on the blow that kills him.
static func hurt_feel(hero: Hero) -> void:
	if not hit_on() or hero == null or hero.hp <= 0 or not hero.is_inside_tree():
		return
	var tree: SceneTree = hero.get_tree()
	var freeze: int = hurt_freeze_ticks()
	var others: Array[Actor] = []
	for n: Node in tree.get_nodes_in_group(Hurtbox.GROUP):
		var a: Node = (n as Hurtbox).actor
		if a != null and Crunch.excluded(a):
			return
		if a is Actor and a != hero and not others.has(a as Actor):
			others.append(a as Actor)
	if freeze > 0:
		hero.add_hitstop(freeze)
		for a: Actor in others:
			a.add_hitstop(freeze)
	var px: int = hurt_shake_px()
	var ticks: int = maxi(1, roundi(num("hurt_shake_ticks", 4.0)))
	if px > 0:
		var cam: PixelCamera = hero.get_viewport().get_camera_2d() as PixelCamera if hero.get_viewport() != null else null
		if cam != null:
			cam.shake(px, ticks)  # direct: Events.camera_shake refuses anything under SHAKE_MIN_PX (2), this one is meant to be 1
	hurt_log.append({"freeze": freeze, "others": others.size(), "shake_px": px, "shake_ticks": ticks})
	if hurt_log.size() > 40:
		hurt_log.pop_front()


# ------------------------------------------------------------------ item 3b: the Rot Crow (rules C6, C8; GG live note 10:10)
static func crow_on() -> bool:
	return F2Tunables.get_b(FAIR_ROW, true)


static func crow_num(key: String, fallback: float) -> float:
	match key:
		"wake_px":
			return F2Tunables.get_f(CROW_WAKE_ROW, num("crow_wake_px", fallback))
		"speed":
			return F2Tunables.get_f(CROW_SPEED_ROW, num("crow_speed", fallback))
		"swoop_px_f":
			return F2Tunables.get_f(CROW_SWOOP_ROW, num("crow_swoop_px_f", fallback))
	return num("crow_" + key, fallback)


# ------------------------------------------------------------------ item 4: weapons at the bottom, the laser priced (rule C5)
## The bow's right-click laser: Run 34 dealt 12 + 5 every 9 ticks x 5 = 37 to every body in the line for 25 mana (about 22 damage a second sustained at the mana
## regen of 15 a second) where the sword's held string is 9 in 68 ticks (7.9 a second). GG, 19 Nov: cut to the sword x1.2 = 9.5 a second. 15 damage a body per fire
## at 25 mana (a fire every 100 ticks) is 9.0 a second. `laser_damage_mult` 0.42 turns 12 + 25 into 5 + 10 (the first hit rounds to 5, the sweep to 2).
static func laser_mult(d: AttackData) -> float:
	if not F2Tunables.get_b(FAIR_ROW, true) or d == null or d.type != &"sagitta" or not String(d.id).begins_with("sagitta_laser"):
		return 1.0
	return clampf(F2Tunables.get_f(LASER_ROW, num("laser_damage_mult", 0.42)), 0.1, 1.0)


# ------------------------------------------------------------------ item 5: the Sapheart's tells (rule C6)
static func fair_on() -> bool:
	return F2Tunables.get_b(FAIR_ROW, true)


static func tell_min_ticks() -> int:
	return roundi(num("tell_min_s", 0.4) * 60.0)


static func tell_big_min_ticks() -> int:
	return roundi(num("tell_big_min_s", 0.6) * 60.0)


# ------------------------------------------------------------------ item 6: every enemy asks (rule C8)
## IchorEnemy.on_hit, after its own damage rule: inside its TELL a non-light enemy is braced: the hero's blow does `tell_damage_mult` (0.34) of its damage (at least 1, never a
## kill by the tell). The MASH PROBE of Run 35 (hold right + attack at one enemy, no dodge, real damage): the Mawroot died in 78 ticks, the Root Thrall in 65, the Burrow
## Maw in 100, the Spore Moth in 35, all for 0 hp, because three blows kill a 10-hp enemy before its 36-tick tell has run out. Braced, the tell completes and the lunge or the
## bite lands unless the player parries, jumps or dashes: the question is the verb, never "press the mouse". The punish stays where it was (after the attack: stuck x2, parried x3).
## BRACED = inside its tell: its poise does not fill and a finisher's stun does not take either (three blows used to break a medium enemy's poise, a 60-tick stagger that cancelled the
## tell before the lunge or the bite). A light enemy has no tell armour (it recoils instead: R35 HIT FEEL). -1 (a block) and 0 pass through.
static func braced(e: IchorEnemy, info: HitInfo) -> bool:
	if not fair_on() or e == null or info == null or info.team != &"hero" or e.weight == &"light":
		return false
	if e is Mawroot:  # its first bite starts with a 16-tick sniff before the gold tell: that is part of the wind-up
		var m: Mawroot = e as Mawroot
		if m.sniff_f >= 0 and m.sniff_f < Mawroot.SNIFF_F and e.state == &"idle":
			return true
	return e.state == &"tell"


static func tell_armour(e: IchorEnemy, info: HitInfo, want: int) -> int:
	if want <= 0 or not braced(e, info):
		return want
	var mult: float = clampf(num("tell_damage_mult", 0.34), 0.1, 1.0)
	return mini(want, maxi(1, roundi(float(want) * mult)))


## Sapheart._tick_attack at the end of a move: the RAIN holds its cast pose (and the boss its attack state, so nothing else starts) while a drop is pending or still in
## the air, at most `rain_hold_max_f` ticks past the move's own end. The drops are unchanged: this only moves the boss's shown gap to where the danger really ends.
## Run 35's six person-pace fights were hurt "after the rain" 6 times in 22 blows (the rain's drops fall up to 194 ticks after the move's own end): the boss looked
## idle while the attack was still on.
static func rain_holds(b: Sapheart, t: int) -> bool:
	if not fair_on() or b.attack_id != &"rain" or b.get_tree() == null:
		return false
	if t >= b._move_end_f(&"rain") + int(num("rain_hold_max_f", 240.0)):
		return false
	return not b.rain_pending.is_empty() or ForestHazards.count(b.get_tree(), "spore") > 0


# ------------------------------------------------------------------ item 7: each starting weapon can win (rule C8)
## The bow's arrows (not the laser, which has its own price: laser_mult) at tier 1. Run 35's person-pace bot fights against the Sapheart (6 each, tier 1, real damage):
## sword 5/6 (median 81.5 s), magic 4/6 (76.9 s), bow 0/4 (every fight died in phase 1 with the boss at 42-76 %): the same bot deals about 2.5 damage a second with the bow
## against 4.1 with the sword (arrows cost aim and arc; the heart hangs high). `bow_damage_mult` scales the arrow's damage (3 -> 4.5, carried as a remainder).
static func weapon_mult(d: AttackData) -> float:
	if not fair_on() or d == null or d.type != &"sagitta" or d.beam_len_px > 0.0 or String(d.id).begins_with("sagitta_laser"):
		return 1.0
	return clampf(num("bow_damage_mult", 1.5), 0.5, 3.0)


# ------------------------------------------------------------------ item 8: the boss's moments (rule C7)
static func moments_on() -> bool:
	return F2Tunables.get_b(MOMENT_ROW, true)


## Sapheart: a phase change (&"phase", after HitFeedback.phase_beat's freeze 18 / flash / 4 px shake: only the kill's pixelfx burst is added) or the last blow (&"plea"): the boss and
## the hero freeze `moment_freeze_ticks` (12, the sword's kill is 10), a 2 px shake for 8 ticks (through the camera door: >= 2), the pixelfx burst of a "boss_big" blow, then the
## boss holds still `moment_still_f` ticks before it moves and the choice opens. No full-screen flash, no zoom, no new sound.
static func boss_moment(b: Sapheart, kind: StringName) -> void:
	if not moments_on() or b == null or not b.is_inside_tree():
		return
	var freeze: int = 0
	var shake: int = 0
	var still: int = 0
	if kind == &"plea":
		freeze = maxi(0, roundi(F2Tunables.get_f(MOMENT_FREEZE_ROW, num("moment_freeze_ticks", 12.0))))
		shake = 2
		still = maxi(0, roundi(F2Tunables.get_f(MOMENT_STILL_ROW, num("moment_still_f", 30.0))))
		b.add_hitstop(freeze)
		var h: Hero = b.hero
		if h != null:
			h.add_hitstop(freeze)
		Events.camera_shake.emit(shake, 8)
		b.r35_still_until = b.tick + freeze + still
	var burst: bool = false
	var sp: StringName = R29Fx.crunch_spark("boss_big", &"hit_spark")
	if FxSpawner.has_fx(sp):
		FxSpawner.spawn_in(b.get_tree(), sp, b.global_position.round(), 1, 0.0)
		burst = true
	moment_log.append({"kind": kind, "freeze": freeze, "shake_px": shake, "still": still, "burst": burst})
	if moment_log.size() > 20:
		moment_log.pop_front()
