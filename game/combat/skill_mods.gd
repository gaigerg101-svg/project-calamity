class_name SkillMods
extends RefCounted
## Run 10 C3: what the owned skill-node mods (data/skill_nodes.json, kind "mod") change in play. HeroCombat owns one and calls it at four
## places: on_hit (every blow and shot that lands), on_fire (every shot that leaves), tick (once per physics tick) and the Events it listens to
## (parried, hero_rolled, warp_out). Each mod is one behaviour, asked with SkillNodes.has_mod(&"<mod>") at the moment it would act, so buying
## a node works at once. Bursts (a pillar's second rise, a void burst, the warp echo, the cleave's shockwave) are invisible hero Projectiles
## that stand still for a few ticks over an area: the hits, hit-stop, numbers and sounds are the shot path's own.

const SPIN_PULL_PX: float = 24.0  ## Spin Slash pulls a body this far toward him per hit (never closer than 18 px)
const PILLAR_AGAIN_F: int = 24  ## TWIN PILLAR: the second pillar rises this many ticks after the first
const WARP_ECHO_F: int = 10
const MARK_F: int = 180  ## HUNTER MARK: 3 s
const PARRY_MANA: float = 25.0
const PARRY_MANA_PERFECT: float = 40.0
const TRIPLE_DEG: float = 8.0
const WAVE_STEPS: int = 6  ## SHOCKWAVE: bursts rolling forward along the floor
const WAVE_STEP_PX: float = 24.0
const WAVE_STEP_F: int = 4
const DOUBLE_DASH_WINDOW_F: int = 45
const CHAIN_HOPS: int = 1  ## Run 13 E ARC CHAIN: one more foe
const SEEK_SPEC: Dictionary = {"turn_deg": 8.0, "range": 220.0, "cone_deg": 55.0, "retarget_cone_deg": 60.0}  ## Run 13 E SEEKER BOLT: a firm turn, only toward foes ahead (2.5 degrees a tick never reached a foe: the bolt is too fast; seen on the recorded strip)
var _echoed_move: int = -1  ## Run 13 E ECHO EDGE: the move start tick an echo was given for (one per swing)

var combat: HeroCombat = null
var _pending: Array[Dictionary] = []  ## {at_tick, pos, dmg, half, fx, face, pass (shared Array[Hurtbox] or null)}
var _reaped_move: int = -1  ## the move start tick a Reaper heal was given for (one heal per swing)
var _move_seen: Dictionary = {}  ## "<what>|<move start tick>" -> true: a per-move trigger already fired
var _dd_pending: bool = false
var _dd_second_until: int = -1
var log: Array[String] = []  ## what fired (tests, reports)


func _init(c: HeroCombat) -> void:
	combat = c
	Events.parried.connect(_on_parried)
	Events.hero_rolled.connect(_on_rolled)
	Events.warp_out.connect(_on_warp_out)


func disconnect_all() -> void:
	if Events.parried.is_connected(_on_parried):
		Events.parried.disconnect(_on_parried)
	if Events.hero_rolled.is_connected(_on_rolled):
		Events.hero_rolled.disconnect(_on_rolled)
	if Events.warp_out.is_connected(_on_warp_out):
		Events.warp_out.disconnect(_on_warp_out)


func _hero() -> Hero:
	return combat.hero if combat != null else null


func _note(s: String) -> void:
	log.append(s)
	if log.size() > 60:
		log.pop_front()


# ------------------------------------------------------------------ hits
func on_hit(info: HitInfo, victim: Hurtbox) -> void:
	var hero: Hero = _hero()
	if hero == null or info == null:
		return
	var id: String = String(info.data.id) if info.data != null else ""
	var actor: Node2D = victim.actor as Node2D if victim != null and victim.actor is Node2D else null
	if SkillNodes.has_mod(&"hit_dash_ready"):
		hero._dash_ready_tick = mini(hero._dash_ready_tick, hero.tick)
	if id.begins_with("ferrum_dash_slash") and SkillNodes.has_mod(&"dash_slash_reset"):
		hero._dash_ready_tick = mini(hero._dash_ready_tick, hero.tick)
		hero.air_dashes_left = maxi(hero.air_dashes_left, 1)
		_note("second wind")
	if id.begins_with("ferrum_spin_slash") and actor != null and SkillNodes.has_mod(&"spin_pull"):
		var dx: float = hero.global_position.x - actor.global_position.x
		var step: float = minf(SPIN_PULL_PX, maxf(0.0, absf(dx) - 18.0))
		if actor.has_method(&"knock"):
			actor.call(&"knock", 1 if dx > 0.0 else -1, int(step))  # a lab dummy slides in (and walks back home later)
		else:
			actor.global_position.x += signf(dx) * step
		_note("spin pull %.0f" % step)
	if id.begins_with("ferrum_reaper") and SkillNodes.has_mod(&"reap_heal") and _reaped_move != combat.move_start_tick:
		_reaped_move = combat.move_start_tick
		hero.hp = mini(hero.max_hp, hero.hp + 1)
		_note("soul reap")
	if id.begins_with("ferrum_slash_3") and actor != null and SkillNodes.has_mod(&"third_bleed"):
		StatusEffects.apply(actor, &"bleeding", &"ferrum", 3)
		_note("bleed")
	if id.begins_with("ferrum_slash_3") and victim != null and SkillNodes.has_mod(&"echo_edge") and _echoed_move != combat.move_start_tick:
		_echoed_move = combat.move_start_tick  # ECHO EDGE (Run 13 E): the finisher cuts again where the foe stands, as the dash slash's echo does
		combat._dash_echo(victim, info)
		_note("echo edge")
	if id.begins_with("arcanum_beam") and actor != null and SkillNodes.has_mod(&"beam_shock"):
		StatusEffects.apply(actor, &"shocked", &"arcanum", 1)
		_note("shock")
	if id.begins_with("sagitta_laser") and actor != null and SkillNodes.has_mod(&"laser_mark"):
		actor.set_meta(&"r10_marked_until", Engine.get_physics_frames() + MARK_F)
		_note("mark")


## HUNTER MARK: an arrow (not the laser) on a body the laser marked in the last 3 s hits twice as hard, as a crit (Projectile._hero_hit asks).
static func marked(actor: Node, d: AttackData) -> bool:
	if actor == null or d == null or d.type != &"sagitta" or String(d.id).begins_with("sagitta_laser") or not SkillNodes.has_mod(&"laser_mark"):
		return false
	return int(actor.get_meta(&"r10_marked_until", -1)) >= Engine.get_physics_frames()


# ------------------------------------------------------------------ shots
func on_fire(d: AttackData, p: Projectile, origin: Vector2, face: int, mult: float) -> void:
	if p == null or d == null:
		return
	var id: String = String(d.id)
	if d.type == &"arcanum" and d.beam_len_px <= 0.0 and SkillNodes.has_mod(&"bolt_pierce"):
		p.pierce_left += 1
	if d.type == &"arcanum" and d.beam_len_px <= 0.0 and not id.begins_with("arcanum_beam"):
		# Run 13 E (GG: "more like ricochet, especially for the mage"): the bolt upgrades, each on the shot's own proven paths
		if SkillNodes.has_mod(&"bolt_chain") and p.chain_left <= 0:
			p.chain_left = CHAIN_HOPS  # ARC CHAIN: after its hit the lightning leaps to the nearest other foe within 96 px, at 75 %
			_note("arc chain")
		if SkillNodes.has_mod(&"bolt_bounce"):
			p.bounces_left = maxi(p.bounces_left, 1)  # REBOUND BOLT: the mage's ricochet
		if SkillNodes.has_mod(&"bolt_seek") and (p.motion == null or p.motion.mode != &"homing") and _hero() != null:  # the bolt's own straight / swoop motion gives way (it was skipped before: the recorded strip showed no curve)
			p.motion = ProjectileMotion.make_homing(SEEK_SPEC, d, _hero(), origin, p.vel.normalized() if p.vel.length() > 0.01 else Vector2(float(face), 0.0))
			_note("seeker")
	if id.begins_with("sagitta_ice") and SkillNodes.has_mod(&"ice_shatter"):
		p.split_on_hit = true  # SHATTER: the lance breaks on its first hit and two shards fly on at half damage (the lance itself pierces on)
	if d.type == &"sagitta" and d.beam_len_px <= 0.0 and SkillNodes.has_mod(&"ricochet"):
		p.bounces_left = 1
	if id.begins_with("sagitta_plasma") and SkillNodes.has_mod(&"plasma_split"):
		p.split_on_hit = true
	if id.begins_with("sagitta_quick") and SkillNodes.has_mod(&"triple_shot"):
		for sgn: float in [-1.0, 1.0]:
			var a: AttackData = d.duplicate() as AttackData
			a.projectile_angle_deg = d.projectile_angle_deg + TRIPLE_DEG * sgn
			var q: Projectile = Projectile.spawn_hero(_hero().get_tree(), a, origin, face, _hero(), mult, combat._on_shot_hit)
			if q != null and SkillNodes.has_mod(&"ricochet"):
				q.bounces_left = 1
		_note("triple")


# ------------------------------------------------------------------ per tick
func tick() -> void:
	var hero: Hero = _hero()
	if hero == null:
		return
	var r: MoveRunner = combat.runner
	if r != null and r.running and r.data != null:
		var id: String = String(r.data.id)
		var key: String = "%s|%d" % [id, combat.move_start_tick]
		var full_chop: bool = id.begins_with("ferrum_cleave_full") or (id.begins_with("ferrum_charged_cleave") and not r.data.is_hold())  # the held twin releases into the full chop; the rig body's alternate is the chop itself
		if full_chop and r.frame >= r.data.startup_f and SkillNodes.has_mod(&"cleave_wave") and _once("wave|" + key):
			_shockwave(r.data)
		if id.begins_with("arcanum_rune_pillar") and r.frame >= r.data.startup_f and SkillNodes.has_mod(&"pillar_twice") and _once("pillar|" + key):
			_schedule(PILLAR_AGAIN_F, _rect_point(r.data, 0), r.data.damage, 22.0, StringName(r.data.fx_id), [])
			_note("twin pillar")
		if id.begins_with("arcanum_void_orb") and r.frame >= r.data.startup_f + r.data.active_f - 1 and SkillNodes.has_mod(&"void_burst") and _once("void|" + key):
			_schedule(0, _rect_point(r.data, r.data.hit_rects.size() - 1), maxi(3, r.data.damage * 2), 30.0, &"hit_impact_arcanum", [])
			_note("void burst")
	if _dd_pending and hero.state != &"dash":
		_dd_pending = false
		hero._dash_ready_tick = hero.tick
		if not hero.is_on_floor():
			hero.air_dashes_left += 1
		_dd_second_until = hero.tick + DOUBLE_DASH_WINDOW_F
		_note("double dash ready")
	var i: int = 0
	while i < _pending.size():
		var b: Dictionary = _pending[i]
		if hero.tick >= int(b["at"]):
			_pending.remove_at(i)
			_burst(b)
		else:
			i += 1


func _once(key: String) -> bool:
	if _move_seen.has(key):
		return false
	_move_seen[key] = true
	if _move_seen.size() > 64:
		_move_seen.clear()
		_move_seen[key] = true
	return true


## The centre of hit rect `i` of the running move, in the world (the rects are local to his feet, facing right).
func _rect_point(d: AttackData, i: int) -> Vector2:
	var hero: Hero = _hero()
	if d.hit_rects.is_empty():
		return hero.global_position + Vector2(60.0 * float(hero.facing), -30.0)
	var c: Vector2 = d.hit_rects[clampi(i, 0, d.hit_rects.size() - 1)].get_center()
	return hero.global_position + Vector2(c.x * float(hero.facing), c.y)


func _schedule(after_f: int, pos: Vector2, dmg: int, half: float, fx: StringName, shared: Array) -> void:
	_pending.append({"at": _hero().tick + after_f, "pos": pos, "dmg": dmg, "half": half, "fx": fx, "face": _hero().facing, "pass": shared})


## A burst: an invisible hero shot standing still over `half` px round pos for 4 ticks (each body once), plus its look.
func _burst(b: Dictionary) -> Projectile:
	var hero: Hero = _hero()
	var base: AttackData = combat.attacks.get(&"sagitta_quick", null) as AttackData
	if base == null:
		return null
	var m: AttackData = base.duplicate() as AttackData
	m.id = &"skill_burst"
	m.type = &"skill"
	m.projectile_id = &""
	m.projectile_speed_px_f = 0.0
	m.projectile_gravity = 0.0
	m.projectile_life_f = 4
	m.projectile_pierce = 99
	m.projectile_half = float(b["half"])
	m.damage = int(b["dmg"])
	m.hitstop_tier = 2
	m.close_range_px = 0.0
	m.beam_len_px = 0.0
	var p: Projectile = Projectile.spawn_hero(hero.get_tree(), m, b["pos"] as Vector2, int(b["face"]), hero, 1.0, combat._on_shot_hit)
	if p != null:
		p.ignore_world = true
		var shared: Array = b["pass"] as Array
		if not shared.is_empty() and shared[0] is Array:
			p._pass = shared[0]
	var fx: StringName = b["fx"] as StringName
	if fx != &"":
		FxSpawner.spawn_in(hero.get_tree(), fx, (b["pos"] as Vector2).round(), int(b["face"]), 0.0)
	bursts += 1
	return p


var bursts: int = 0  ## bursts fired (tests)


## SHOCKWAVE: WAVE_STEPS bursts rolling forward along his floor from the chop, every WAVE_STEP_F ticks; a body is hit once per wave.
func _shockwave(d: AttackData) -> void:
	var hero: Hero = _hero()
	var shared: Array[Hurtbox] = []
	var holder: Array = [shared]
	for k: int in WAVE_STEPS:
		var at: Vector2 = hero.global_position + Vector2((40.0 + WAVE_STEP_PX * float(k)) * float(hero.facing), -16.0)
		_schedule(k * WAVE_STEP_F, at, maxi(2, d.damage / 2), 12.0, &"dust_land", holder)
	_note("shockwave")


# ------------------------------------------------------------------ events
func _on_parried(_victim: Node, _hit: HitInfo, perfect: bool) -> void:
	if _hero() == null or not SkillNodes.has_mod(&"parry_mana"):
		return
	combat.gain_mana(PARRY_MANA_PERFECT if perfect else PARRY_MANA)
	_note("parry mana")


func _on_rolled(_pos: Vector2, facing: int) -> void:
	var hero: Hero = _hero()
	if hero == null:
		return
	if SkillNodes.has_mod(&"double_dash"):
		if hero.tick <= _dd_second_until:
			_dd_second_until = -1  # this was the second dash: the next one waits for the cooldown again
		else:
			_dd_pending = true
	if SkillNodes.has_mod(&"dash_cut"):
		var base: AttackData = combat.attacks.get(&"sagitta_quick", null) as AttackData
		if base != null:
			var m: AttackData = base.duplicate() as AttackData
			m.id = &"skill_dash_cut"
			m.type = &"skill"
			m.projectile_id = &""
			m.projectile_angle_deg = 0.0
			m.projectile_gravity = 0.0
			m.projectile_speed_px_f = float(hero.tuning.dash_speed_px_f)
			m.projectile_life_f = hero.tuning.dash_len_f
			m.projectile_pierce = 99
			m.projectile_half = 14.0
			m.damage = 2
			m.close_range_px = 0.0
			Projectile.spawn_hero(hero.get_tree(), m, hero.global_position + Vector2(0.0, -24.0), facing, hero, 1.0, combat._on_shot_hit)
			_note("dash cut")


func _on_warp_out(pos: Vector2, _dir: Vector2) -> void:
	if _hero() == null or not SkillNodes.has_mod(&"warp_echo"):
		return
	_schedule(WARP_ECHO_F, pos + Vector2(0.0, -24.0), 4, 20.0, &"hit_impact_arcanum", [])
	_note("warp echo")
