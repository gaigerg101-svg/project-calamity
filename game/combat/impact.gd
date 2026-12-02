class_name Impact
extends RefCounted
## Run 04B B1 (GG, 8 Nov: "they don't sound or feel powerful"; V3_NEXT_COMBAT_FEEL.md): ONE system for how hard a hero blow lands.
##
## Every hero attack carries a tier (AttackData.impact_tier): light, medium, finisher, special, parry. The tier sets, in game frames:
##   the hit-stop BOTH sides take (target and attacker, via Actor.add_hitstop), the stun a normal target takes, the screen shake, the sound
##   slot (a SoundCues recipe) and, for a special, the crit-hit burst and a short music duck. All the numbers are rows of F2 COMBAT > IMPACT.
## It replaces Run 03 A2's per-weapon hit-stop rows as the default (HitFeel.hitstop stays, behind IMPACT TIERS = OFF) and the three separate
## hit code paths: MoveRunner (melee), Projectile (shots) and HeroCombat (blink cut) now all call prepare() before the blow and land() after it.
##
##   Impact.prepare(info, data, tuning, dmg, override, held)   before hb.receive(info): fills info.tier / hitstop_f / stun_f / shake_*
##   Impact.land(tree, info, hb, attacker, self_freeze)         after it landed: both freezes, shake, special burst + music duck
##   Impact.play_hit(tree, info, data)                          the hit sound slot, on the contact frame (the same tick as the freeze)
##
## A victim reads info.tier and info.stun_f itself (StrawDummy.on_hit): a normal target takes info.stun_f, a boss ignores it and fills its
## Poise instead (Poise.hit(info)). Normal hits never stun a boss.

const TAB: String = "IMPACT"
const LIGHT: StringName = &"light"
const MEDIUM: StringName = &"medium"
const FINISHER: StringName = &"finisher"
const SPECIAL: StringName = &"special"
const PARRY: StringName = &"parry"
const TIERS: Array[StringName] = [&"light", &"medium", &"finisher", &"special", &"parry"]
const HITSTOP_CAP: int = 30
## The hit recipe a right-click special plays when the move itself is a plain one (the Ferrum dash slash is also the attack-during-a-dash move).
const SPECIAL_RECIPE: Dictionary[StringName, StringName] = {
	&"ferrum": &"ferrum_dash_slash_hit", &"sagitta": &"bow_plasma_charged", &"arcanum": &"arcanum_sigil_burst", &"umbra": &"umbra_blink_hit",
}
## The ids of the crit-hit burst a special adds on top of its own impact. Run 17 A (GG, after Run 16: "a crimson ring with a line through
## it, like a crosshair, when the sword lands"): that was the crit_hit sheet (a ring and a horizontal bar). The burst is now the ringless
## pixelfx spark star (`hit_spark`, the same crimson-white family); crit_hit is never spawned by the sword (RING_FX stays only to be tested).
const BURST_FX: StringName = &"hit_spark"
const RING_FX: StringName = &"crit_hit"


## The effect a CRIT of this school spawns (MoveRunner._impact). Ferrum: the ringless spark star (never the ring); the other schools keep
## crit_hit_<school> if one exists, else their own impact.
static func crit_fx_for(school: StringName) -> StringName:
	return BURST_FX if school == &"ferrum" else StringName("crit_hit_%s" % school)

static var log: Array[Dictionary] = []  ## the last blows landed: {tier, id, freeze, stun, shake, duck, recipe, tick} (tests read it)
const LOG_MAX: int = 120


static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, &"imp_new", "IMPACT TIERS", "ON: every attack has a tier (light, medium, finisher, special) that sets hit-stop for both sides, stun, shake and sound. OFF: the Run 03 hit-stop by weapon", true)
	F2Tunables.add_number(TAB, &"imp_hs_light", "LIGHT HIT-STOP (F)", "both sides freeze this many frames on a light hit (sword 1, arrows)", 0.0, 12.0, 1.0, 3.0)
	F2Tunables.add_number(TAB, &"imp_hs_light_fast", "LIGHT, DAGGERS AND BOLTS (F)", "a dagger or bolt hit freezes less (they come fast)", 0.0, 12.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"imp_hs_medium", "MEDIUM HIT-STOP (F)", "sword 2 and the other middle blows", 0.0, 16.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"imp_hs_finisher", "FINISHER HIT-STOP (F)", "the third hit of the sword", 0.0, 24.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"imp_hs_finisher_dagger", "DAGGER FINISHER (F)", "the third hit of the daggers", 0.0, 24.0, 1.0, 8.0)
	F2Tunables.add_number(TAB, &"imp_hs_special", "SPECIAL HIT-STOP (F)", "every right-click special hit", 0.0, 24.0, 1.0, 12.0)
	F2Tunables.add_number(TAB, &"imp_stun_finisher", "FINISHER STUN (F)", "how long a finisher stuns a normal target (30 = half a second)", 0.0, 90.0, 3.0, 30.0)
	F2Tunables.add_number(TAB, &"imp_stun_special", "SPECIAL STUN (F)", "how long a special stuns a normal target (42 = 0.7 s)", 0.0, 120.0, 3.0, 42.0)
	F2Tunables.add_toggle(TAB, &"imp_hero_freeze", "HERO FREEZES TOO", "ON: you freeze with the target on the ground as well (both sides). OFF: Day 01's rule, only the target freezes on the ground", true)
	F2Tunables.add_number(TAB, &"imp_held_after", "HELD SWINGS KEEP LIGHT AFTER", "in a held (repeating) swing string, hits after this many swings freeze only the light amount (0 = off)", 0.0, 12.0, 1.0, 3.0)
	F2Tunables.add_number(TAB, &"imp_shake_medium", "MEDIUM SHAKE (PX)", "screen shake of a medium hit (whole pixels)", 0.0, 6.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"imp_shake_finisher", "FINISHER SHAKE (PX)", "screen shake of a finisher", 0.0, 6.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"imp_shake_special", "SPECIAL SHAKE (PX)", "screen shake of a special", 0.0, 6.0, 1.0, 3.0)
	F2Tunables.add_number(TAB, &"imp_shake_parry", "PARRY SHAKE (PX)", "screen shake of a perfect parry", 0.0, 6.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"imp_shake_f_medium", "MEDIUM SHAKE (F)", "how long the medium shake lasts", 1.0, 20.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"imp_shake_f_finisher", "FINISHER SHAKE (F)", "how long the finisher shake lasts", 1.0, 20.0, 1.0, 8.0)
	F2Tunables.add_number(TAB, &"imp_shake_f_special", "SPECIAL SHAKE (F)", "how long the special shake lasts", 1.0, 20.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"imp_push_finisher", "FINISHER PUSH (PX)", "how far a finisher knocks the training dummy back", 0.0, 16.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"imp_push_special", "SPECIAL PUSH (PX)", "how far a special knocks the training dummy back", 0.0, 24.0, 1.0, 16.0)
	F2Tunables.add_toggle(TAB, &"imp_burst", "SPECIAL BURST", "a crit-hit burst on every special hit (Ferrum's is crimson; the other schools keep their own impact)", true)
	F2Tunables.add_number(TAB, &"imp_duck_ms", "SPECIAL MUSIC DUCK (MS)", "the music dips this long on a special hit (0 = off)", 0.0, 200.0, 10.0, 40.0)
	F2Tunables.add_number(TAB, &"imp_duck_pct", "DUCK DEPTH (%)", "how much music is left during the dip", 0.0, 100.0, 5.0, 40.0)
	for id: StringName in [&"imp_hs_light_fast", &"imp_hs_finisher_dagger", &"imp_shake_parry", &"imp_shake_f_medium", &"imp_shake_f_finisher",
			&"imp_shake_f_special", &"imp_duck_pct", &"imp_held_after"]:
		F2Tunables.mark_advanced(id)
	Poise.register_f2()
	Crunch.register_f2()
	EmptyHands.register_f2()


static func enabled() -> bool:
	return F2Tunables.get_b(&"imp_new", true)


## True when the hero freezes with his target on the ground too (Run 04B: both sides; Day 01 was target only). OFF with IMPACT TIERS = OFF.
static func hero_freezes() -> bool:
	return enabled() and F2Tunables.get_b(&"imp_hero_freeze", true)


## The tier of a blow: the override (a right-click special started a plain move), else the attack's own, else light.
static func tier_of(d: AttackData, override: StringName = &"") -> StringName:
	if override != &"" and override in TIERS:
		return override
	if d != null and d.impact_tier in TIERS:
		return d.impact_tier
	return LIGHT


## Whole frames both sides freeze for a tier. `held` = the number of swings in the current held string (0 = a tap).
static func hitstop(tier: StringName, type: StringName, held: int = 0) -> int:
	var n: float = 0.0
	match tier:
		FINISHER:
			n = F2Tunables.get_f(&"imp_hs_finisher_dagger", 8.0) if type == &"umbra" else F2Tunables.get_f(&"imp_hs_finisher", 10.0)
		SPECIAL:
			n = F2Tunables.get_f(&"imp_hs_special", 12.0)
		MEDIUM:
			n = F2Tunables.get_f(&"imp_hs_medium", 4.0)
		PARRY:
			n = F2Tunables.get_f(&"parry_freeze_f", 4.0)  # the PARRY rows own it ("as now")
		_:
			n = _light(type)
	var after: int = roundi(F2Tunables.get_f(&"imp_held_after", 3.0))
	if after > 0 and held > after and (tier == FINISHER or tier == MEDIUM):
		n = minf(n, _light(type))  # a held string stops being sticky after the third swing
	return clampi(roundi(n * GameSettings.hitstop_strength()), 0, HITSTOP_CAP)


static func _light(type: StringName) -> float:
	if type == &"umbra" or type == &"arcanum":
		return F2Tunables.get_f(&"imp_hs_light_fast", 2.0)
	return F2Tunables.get_f(&"imp_hs_light", 3.0)


## The stun, in frames, a normal target takes from this tier (0 = none).
static func stun_frames(tier: StringName) -> int:
	match tier:
		FINISHER:
			return roundi(F2Tunables.get_f(&"imp_stun_finisher", 30.0))
		SPECIAL:
			return roundi(F2Tunables.get_f(&"imp_stun_special", 42.0))
	return 0


## Screen shake (whole pixels, frames) of a tier, times the player's screen shake setting and the old SHAKE BY HIT SIZE row.
static func shake(tier: StringName, freeze: int) -> Vector2i:
	var px: float = 0.0
	var f: float = 0.0
	match tier:
		MEDIUM:
			px = F2Tunables.get_f(&"imp_shake_medium", 1.0)
			f = F2Tunables.get_f(&"imp_shake_f_medium", 4.0)
		FINISHER:
			px = F2Tunables.get_f(&"imp_shake_finisher", 2.0)
			f = F2Tunables.get_f(&"imp_shake_f_finisher", 8.0)
		SPECIAL:
			px = F2Tunables.get_f(&"imp_shake_special", 3.0)
			f = F2Tunables.get_f(&"imp_shake_f_special", 10.0)
		PARRY:
			px = F2Tunables.get_f(&"imp_shake_parry", 2.0)
			f = float(freeze + 2)
	var n: int = clampi(floori(px * F2Tunables.get_f(&"hit_shake", 1.0) * GameSettings.shake_strength() + 0.001), 0, 6)
	return Vector2i(n, roundi(f) if n > 0 else 0)


## Fills the tier, the freeze, the stun and the shake of a hero blow BEFORE the victim receives it (so a victim can read them in on_hit).
## `dmg` is the damage the old formula uses. `override`: the tier a right-click special gives a plain move. `held`: swings in the held string.
static func prepare(info: HitInfo, d: AttackData, tuning: TuningData, dmg: float, override: StringName = &"", held: int = 0) -> void:
	var tier: StringName = tier_of(d, override)
	info.tier = tier
	if not enabled():  # IMPACT TIERS = OFF: Run 03's hit-stop by weapon and shake by hit size, no stun
		var base: int = tuning.hitstop_frames(dmg, d.hitstop_tier) if tuning != null else 4
		info.hitstop_f = HitFeel.hitstop(base, d.type)
		info.stun_f = 0
		info.shake_px = HitFeel.shake_px(info.damage, d.hitstop_tier, info.crit)
		info.shake_f = info.hitstop_f
		return
	info.hitstop_f = hitstop(tier, d.type, held)
	if Crunch.on():  # Run 28 F: the crunch's whole ticks (light 5, finisher/heavy 8); a kill or a boss's big blow is raised in land()
		info.set_meta(Crunch.R27_HS, info.hitstop_f)  # Desire (out of this run) gets this back: Crunch.restore_r27
		info.hitstop_f = Crunch.prepare_freeze(info, d, held)
	info.stun_f = stun_frames(tier)
	var s: Vector2i = shake(tier, info.hitstop_f)
	info.shake_px = s.x
	info.shake_f = s.y


## A blow landed (hb.receive(info) was true): both sides freeze, the screen shakes, a special bursts and dips the music.
## `self_freeze` false = the attacker keeps moving (a dash through the target, a shot that left long ago, the air budget spent).
static func land(tree: SceneTree, info: HitInfo, hb: Hurtbox, attacker: Actor, self_freeze: bool) -> void:
	Crunch.restore_r27(info, hb.actor if hb != null else null)
	if enabled() and Crunch.on() and hb != null and not (hb.actor is Hero) and not Crunch.skips(info, hb.actor):  # Run 28 F: the crunch owns both freezes, the push, the shake, the spark
		var cf: int = Crunch.land(tree, info, hb, attacker, self_freeze)
		_special_extras(tree, info)
		log.append({"tier": info.tier, "id": info.data.id if info.data != null else &"", "freeze": cf, "stun": info.stun_f, "shake": 0,
			"duck": 0, "self": Crunch.hero_freezes(info, attacker, self_freeze), "tick": Engine.get_physics_frames(), "crunch": true})
		if log.size() > LOG_MAX:
			log.pop_front()
		return
	var frames: int = info.hitstop_f
	if frames > 0:
		if hb != null and hb.actor is Actor:
			(hb.actor as Actor).add_hitstop(frames)
		if self_freeze and attacker != null:
			attacker.add_hitstop(frames)
	KillStop.land(info, hb, attacker, self_freeze)  # Run 23 A: the killing blow freezes both sides a few ticks longer (game/feedback/kill_stop.gd)
	if info.shake_px > 0 and hb != null and hb.actor is Hero:
		Events.camera_shake.emit(info.shake_px, maxi(info.shake_f, 1))  # a blow on the hero: unchanged
	elif info.shake_px > 0:  # Run 12 C3 (Juice): only big hits shake, scaled by power; a mashed string never does
		var pw: float = Juice.tier_power(info.tier) + (0.2 if info.crit else 0.0)
		Juice.shake(info.shake_px, maxi(info.shake_f, 1), pw, StringName("hit_" + String(info.tier)))
		if pw >= 0.95:
			Juice.impact_frame(0, pw, &"hit")
	var duck: int = 0
	if enabled() and info.tier == SPECIAL:
		var d: AttackData = info.data
		if F2Tunables.get_b(&"imp_burst", true) and d != null and d.type == &"ferrum" and not info.crit and FxSpawner.has_fx(BURST_FX) and d.input_kind != &"dash_attack":  # Run 12 (critic b3): he runs into the dash slash's own contact point: its burst rides the target, on the echo cut
			FxSpawner.spawn_in(tree, BURST_FX, info.contact, 1 if info.knockback.x >= 0.0 else -1, 0.0)
		duck = roundi(F2Tunables.get_f(&"imp_duck_ms", 40.0))
		if duck > 0 and tree != null:
			var music: Node = tree.root.get_node_or_null(^"Music")
			if music != null and music.has_method(&"duck_hit"):
				music.call(&"duck_hit", duck, F2Tunables.get_f(&"imp_duck_pct", 40.0) / 100.0)
	log.append({"tier": info.tier, "id": info.data.id if info.data != null else &"", "freeze": frames, "stun": info.stun_f, "shake": info.shake_px,
		"duck": duck, "self": self_freeze and attacker != null, "tick": Engine.get_physics_frames()})
	if log.size() > LOG_MAX:
		log.pop_front()


## A special's own extras under the crunch: its crit burst and the short music dip (the shake is the crunch's).
static func _special_extras(tree: SceneTree, info: HitInfo) -> void:
	if info.tier != SPECIAL:
		return
	var d: AttackData = info.data
	if F2Tunables.get_b(&"imp_burst", true) and d != null and d.type == &"ferrum" and not info.crit and FxSpawner.has_fx(BURST_FX) and d.input_kind != &"dash_attack":
		FxSpawner.spawn_in(tree, BURST_FX, info.contact, 1 if info.knockback.x >= 0.0 else -1, 0.0)
	var duck: int = roundi(F2Tunables.get_f(&"imp_duck_ms", 40.0))
	if duck > 0 and tree != null:
		var music: Node = tree.root.get_node_or_null(^"Music")
		if music != null and music.has_method(&"duck_hit"):
			music.call(&"duck_hit", duck, F2Tunables.get_f(&"imp_duck_pct", 40.0) / 100.0)


## The sound recipe (a SoundCues event) of a blow: the attack's own, or the school's special one when a special promoted a plain move.
static func recipe_of(info: HitInfo, d: AttackData) -> StringName:
	if d == null:
		return &""
	if enabled() and info.tier == SPECIAL and d.impact_tier != SPECIAL and SPECIAL_RECIPE.has(d.type):
		return SPECIAL_RECIPE[d.type]
	return d.hit_recipe


## The hit sound slot, on the contact frame. A recipe is a SoundCues event (today's sounds fill every slot); no recipe (a boss blow, old data)
## plays the attack's sfx_hit alone, as before.
static func play_hit(tree: SceneTree, info: HitInfo, d: AttackData) -> void:
	if d == null:
		return
	if d.is_projectile() and d.beam_len_px <= 0.0 and not d.events.is_empty():
		return  # Run 05 B4: a shot with an event table (cast on the release frame) lets the projectile's own proj_impact_<kind> be its hit sound, not the old recipe on top of it
	var recipe: StringName = recipe_of(info, d)
	if recipe != &"" and SoundCues.has_event(recipe):
		SoundCues.play(tree, recipe)
	elif d.sfx_hit != &"":
		MoveRunner.play_sfx(tree, d.sfx_hit)
