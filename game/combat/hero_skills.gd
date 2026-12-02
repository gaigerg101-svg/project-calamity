class_name HeroSkills
extends RefCounted
## Run 12 contract 3 (docs/design/R12_CONTRACTS.md; GG: "another key for another kind of attack ... all three classes get some, fair and
## balanced"): the skill key (input `skill`, G). One skill per class, each with a GROUND and an AIR version; the skill and its element come
## from data/skill_nodes.json rows `kind: "skill"` (SkillNodes.equipped_skill). Every skill costs SKILL_COST mana (refused like a special).
##   mage  ARCANE VORTEX (arcanum_vortex):  ground = a vortex that travels along the floor and pulls; air = it hangs where cast and pulls harder,
##                                          ends with a burst (SkillVortex).
##   sword SKYFALL (ferrum_skyfall):        ground = RISING SLASH, an uppercut that launches him (hits above, 6); air = METEOR PLUNGE, a
##                                          straight dive (4) that always roots the earth spike where it lands (the deliberate slam, GG shot 5).
##   bow   ARROW STORM (sagitta_volley):    ground = ARROW RAIN, one arrow up and six falling round the pointer (2 each); air = FAN VOLLEY,
##                                          five arrows fanned at the pointer (3 each).
## Balance (one target that stays in it, 30 mana): vortex ground 6-16 (a still target / dragged along) / air 16 + pull, skyfall 6 + launch / 4 + spike, volley rain 12 /
## fan up to 15 point blank (docs/design/ABILITIES.md, Run 12 table).
## Each fires Events.skill_used(weapon, skill, airborne). The pose is the class's existing drawing (zero new body drawings): a copy of a
## move, named <skill>_ground / <skill>_air, with its own hits / shots stripped where the skill brings its own.

const SKILL_COST: float = 30.0
const DASH_CANCEL_F: int = 10
const SKILLS: Dictionary = {&"ferrum": &"ferrum_skyfall", &"arcanum": &"arcanum_vortex", &"sagitta": &"sagitta_volley"}
const POSES: Dictionary = {
	&"arcanum_vortex_ground": [&"arcanum_void_orb", &"arcanum_burst"],
	&"arcanum_vortex_air": [&"arcanum_void_orb", &"arcanum_burst"],
	&"ferrum_skyfall_ground": [&"ferrum_up_slash"],
	&"ferrum_skyfall_air": [&"ferrum_pogo"],
	&"sagitta_volley_ground": [&"sagitta_quick"],
	&"sagitta_volley_air": [&"sagitta_quick_air", &"sagitta_quick"],
}
const RISE_PX_S: float = 360.0
const RISE_DMG: int = 6
const PLUNGE_PX_S: float = 620.0
const PLUNGE_DMG: int = 4
const BURST_AHEAD_PX: float = 56.0  ## a sword skill's element bursts this far in front of him, clear of his body
const VORTEX_OUT_PX: float = 58.0  ## clear of his body box: the funnel's widest ring is 45 px each side (lead: never over his face or half his body)
const RAIN_ARROWS: int = 6
const RAIN_EVERY_F: int = 4
const RAIN_DELAY_F: int = 16
const RAIN_DMG: int = 2
const RAIN_HEIGHT_PX: float = 150.0
const RAIN_SPREAD_PX: float = 44.0
const RAIN_ORDER: Array[int] = [2, 5, 0, 4, 1, 3]
const FAN_ARROWS: int = 5
const FAN_SPREAD_DEG: float = 12.0
const FAN_DMG: int = 3

static var log: Array[Dictionary] = []  ## {weapon, skill, air, element, tick} (tests)


static func skill_of(w: StringName) -> StringName:
	return SKILLS.get(w, &"") as StringName


## The pose move of `move_id` (<skill>_ground / _air): a copy of the first base move this hero has, renamed, its hits and shots stripped
## unless the skill keeps them (the sword's skill hits with its own blade).
static func pose(c: HeroCombat, move_id: StringName) -> AttackData:
	var src: AttackData = null
	for id: Variant in (POSES.get(move_id, []) as Array):
		var a: AttackData = c.attacks.get(id as StringName) as AttackData
		if a == null and ResourceLoader.exists("res://data/attacks/alt/%s.tres" % String(id)):
			a = load("res://data/attacks/alt/%s.tres" % String(id)) as AttackData  # the right-click alternates are not in attacks
		if a != null:
			src = a
			break
	if src == null:
		return null
	var d: AttackData = c.resolve(src).duplicate() as AttackData
	d.id = move_id
	d.next_id = &""
	d.alt_of = &""
	d.impact_tier = &"special"
	d.dash_cancel_from_f = DASH_CANCEL_F if d.dash_cancel_from_f < 0 else mini(d.dash_cancel_from_f, DASH_CANCEL_F)  # a dash cancels a big move (lock, 10 Nov)
	if String(move_id).begins_with("ferrum"):
		return d
	d.damage = 0
	var none: Array[Rect2] = []
	for i: int in d.hit_rects.size():
		none.append(Rect2())
	d.hit_rects = none
	d.release_f = -1  # no shot of its own: the skill brings its body
	d.fx_id = &""
	d.fx_event_ids = PackedStringArray()
	d.fx_event_sockets = PackedStringArray()
	d.fx_event_frames = PackedInt32Array()
	d.fx_event_angles = PackedFloat32Array()
	return d


## Fires the equipped skill of the weapon in hand. False when it could not start (no skill, no pose); the caller pays.
static func start(c: HeroCombat, skill: StringName, air: bool, element: StringName) -> bool:
	var hero: Hero = c.hero
	if forced_element() != &"":
		element = forced_element()
	var move_id: StringName = StringName(String(skill) + ("_air" if air else "_ground"))
	var d: AttackData = pose(c, move_id)
	if d == null:
		return false
	match skill:
		&"ferrum_skyfall":
			if air:
				d.damage = PLUNGE_DMG
			else:
				d.damage = RISE_DMG
				d.hop_px_s = RISE_PX_S
				d.move_from_f = 0
				d.move_mode = &"free"
	if element != &"":
		d.spark_fx_id = &""  # the plain hit spark has its own red
	c.begin_skill_move(d)
	var tree: SceneTree = hero.get_tree()
	if skill == &"ferrum_skyfall":
		ElementMark.tint_arcs(tree, &"ferrum", element, "arc_", 200, true)  # the arc itself takes the element's silhouette
		ElementMark.tint_arcs(tree, &"ferrum", element, "hit_,crit_,fin_,ferrum_", 200)  # and nothing red is left over
	var hand: Vector2 = c.aim_socket(Aim.socket_of(c.weapon))
	var dir: Vector2 = Aim.dir_from(hero, hand)
	match skill:
		&"arcanum_vortex":
			var base: AttackData = _any_shot(c, &"arcanum")
			var at: Vector2
			if air:
				at = hand + dir * VORTEX_OUT_PX
			else:
				at = _ahead_on_floor(hero)
			var v: SkillVortex = SkillVortex.spawn(hero, at, air, element, base, c._on_shot_hit)
			c.last_skill_node = v
		&"ferrum_skyfall":
			if air:
				hero.velocity.y = PLUNGE_PX_S
				c.arm_skill_slam(element)
			else:
				_mark_on(hero, element, 18.0, 24)
				ElementMark.burst(tree, element, hero.global_position + Vector2(float(hero.facing) * BURST_AHEAD_PX, 0.0), hero.facing)
		&"sagitta_volley":
			var arrow: AttackData = _any_shot(c, &"sagitta")
			if air:
				_fan(c, arrow, hand, dir, element)
			else:
				var rain: RainNode = RainNode.new()
				rain.c = c
				rain.arrow = arrow
				rain.element = element
				rain.target = _ground_under(hero, Aim.point(hero))
				FxSpawner.fx_root(tree).add_child(rain)
				c.last_skill_node = rain
				_up_arrow(c, arrow, hand)
	Juice.shake(2, 8, 0.85, StringName("skill_" + String(skill)))
	log.append({"weapon": c.weapon, "skill": skill, "air": air, "element": element, "tick": Engine.get_physics_frames()})
	Events.skill_used.emit(c.weapon, skill, air)
	return true


## The ground vortex's spot: VORTEX_OUT_PX ahead of him, or just short of a wall that is closer.
static func _ahead_on_floor(hero: Hero) -> Vector2:
	var from: Vector2 = hero.global_position + Vector2(0, -12)
	var to: Vector2 = from + Vector2(float(hero.facing) * VORTEX_OUT_PX, 0)
	var hit: Dictionary = hero.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, Actor.L_WORLD))
	var x: float = to.x if hit.is_empty() else (hit["position"] as Vector2).x - float(hero.facing) * 16.0
	return Vector2(x, hero.global_position.y)


## Stills only: `--skill_element=fire` on the command line (tools/capture.py --extra) forces the element, so all five can be shot from a tape.
static func forced_element() -> StringName:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--skill_element="):
			return StringName(a.trim_prefix("--skill_element="))
	return &""


## A shot move of the school to copy for the skill's arrows / sweeps.
static func _any_shot(c: HeroCombat, w: StringName) -> AttackData:
	for id: StringName in ([&"sagitta_quick", &"sagitta_heavy"] if w == &"sagitta" else [&"arcanum_bolt", &"arcanum_bolt_1", &"arcanum_cast_1", &"arcanum_burst"]):
		var a: AttackData = c.attacks.get(id, null) as AttackData
		if a != null:
			return a
	for a: AttackData in c.attacks.values():
		if a.type == w and a.is_projectile():
			return a
	for a: AttackData in c.attacks.values():
		if a.type == w:
			return a
	return null


static func _arrow_move(src: AttackData, dmg: int, speed: float, angle_deg: float) -> AttackData:
	var m: AttackData = src.duplicate() as AttackData
	m.damage = dmg
	m.projectile_speed_px_f = speed
	m.projectile_angle_deg = angle_deg
	m.projectile_gravity = 0.0
	m.projectile_life_f = 70
	m.projectile_pierce = 0
	m.impact_tier = &"medium"
	return m


static func _fan(c: HeroCombat, arrow: AttackData, hand: Vector2, dir: Vector2, element: StringName) -> void:
	if arrow == null:
		return
	var face: int = 1 if dir.x >= 0.0 else -1
	var base_ang: float = rad_to_deg(atan2(dir.y, dir.x * float(face)))
	for i: int in FAN_ARROWS:
		var a: float = base_ang + (float(i) - float(FAN_ARROWS - 1) * 0.5) * FAN_SPREAD_DEG
		var m: AttackData = _arrow_move(arrow, FAN_DMG, 8.0, a)
		_neutral_splash(m, element)
		var p: Projectile = Projectile.spawn_hero(c.hero.get_tree(), m, hand, face, c.hero, 1.0, _elemental_cb(c, element))
		_no_capsule(p)
		ElementMark.follow_shot(p, element)


static func _up_arrow(c: HeroCombat, arrow: AttackData, hand: Vector2) -> void:
	if arrow == null:
		return
	var m: AttackData = _arrow_move(arrow, RAIN_DMG, 9.0, -80.0)
	m.projectile_life_f = 24
	_no_capsule(Projectile.spawn_hero(c.hero.get_tree(), m, hand, c.hero.facing, c.hero, 1.0, c._on_shot_hit))


## Critic b3: the bow's teal splash survived on element arrows: they land on the neutral steel impact, and the burst carries the colour.
static func _neutral_splash(m: AttackData, element: StringName) -> void:
	if element != &"":
		m.impact_fx_id = &"hit_impact_steel"


## Critic b2: LightRig's glow capsule swallowed the arrow's shape: a skill arrow flies with no halo.
static func _no_capsule(p: Projectile) -> void:
	if p == null:
		return
	p.light_energy = 0.0
	if p.is_in_group(&"light_sources"):
		p.remove_from_group(&"light_sources")


## A hit callback that adds the element's status, then the combat's own shot callback.
static func _elemental_cb(c: HeroCombat, element: StringName) -> Callable:
	return func(info: HitInfo, victim: Hurtbox, point: Vector2) -> void:
		if victim != null and victim.actor != null:
			apply_element(element, victim.actor, c.weapon)
		c._on_shot_hit(info, victim, point)


## The element's effect on a body it hit: fire burns, blood bleeds, storm shocks (StatusEffects), frost freezes 8 ticks; void only pulls harder.
static func apply_element(element: StringName, victim: Node, weapon: StringName) -> void:
	if element == &"" or victim == null or not is_instance_valid(victim):
		return
	if ElementMark.STATUS.has(element):
		StatusEffects.apply(victim, ElementMark.STATUS[element] as StringName, weapon, 0)
	elif element == &"frost" and victim is Actor:
		(victim as Actor).add_hitstop(SkillVortex.FROST_FREEZE_F)


static func _mark_on(hero: Hero, element: StringName, r: float, ticks: int) -> void:
	if element == &"":
		return
	var m: ElementMark = ElementMark.make(element, r)
	m.position = InputSampler.CHEST
	hero.add_child(m)
	hero.get_tree().create_timer(float(ticks) / 60.0, false, true).timeout.connect(m.queue_free)


## The floor under a world point (the rain lands there): a ray down from 40 px above it; the point itself when nothing is under it.
static func _ground_under(hero: Hero, p: Vector2) -> Vector2:
	var from: Vector2 = p + Vector2(0, -40)
	var hit: Dictionary = hero.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 400), Actor.L_WORLD))
	return hit["position"] as Vector2 if not hit.is_empty() else p


## ARROW RAIN: after RAIN_DELAY_F, RAIN_ARROWS arrows fall round `target` (spread RAIN_SPREAD_PX), one every RAIN_EVERY_F ticks.
class RainNode extends Node2D:
	var c: HeroCombat = null
	var arrow: AttackData = null
	var element: StringName = &""
	var target: Vector2 = Vector2.ZERO
	var age: int = 0
	var fired: int = 0
	var landings: Array[Dictionary] = []

	func _physics_process(_delta: float) -> void:
		if c == null or not is_instance_valid(c) or c.hero == null or arrow == null:
			queue_free()
			return
		age += 1
		if age >= RAIN_DELAY_F and (age - RAIN_DELAY_F) % RAIN_EVERY_F == 0 and fired < RAIN_ARROWS:
			var k: float = (float(RAIN_ORDER[fired % RAIN_ORDER.size()]) / float(maxi(1, RAIN_ARROWS - 1)) - 0.5) * 2.0  # -1 .. 1, scattered (pass 1 catch: in order they fell as a staircase)
			var x: float = target.x + k * RAIN_SPREAD_PX + float((fired * 7) % 5 - 2) * 3.0
			var from: Vector2 = Vector2(x, target.y - RAIN_HEIGHT_PX)
			var m: AttackData = HeroSkills._arrow_move(arrow, RAIN_DMG, 8.0, 90.0)
			HeroSkills._neutral_splash(m, element)
			var p: Projectile = Projectile.spawn_hero(get_tree(), m, from, 1, c.hero, 1.0, HeroSkills._elemental_cb(c, element))
			if p != null:
				p.ignore_world = false
				HeroSkills._no_capsule(p)
				ElementMark.follow_shot(p, element)
			if element != &"" and fired % 2 == 0:  # every other arrow's landing bursts in the element's shape
				landings.append({"at": Vector2(x, target.y), "f": age + int(RAIN_HEIGHT_PX / 8.0)})
			fired += 1
		for l: Dictionary in landings.duplicate():
			if age >= int(l["f"]):
				ElementMark.burst(get_tree(), element, l["at"] as Vector2, 1)
				landings.erase(l)
		if fired >= RAIN_ARROWS and landings.is_empty():
			queue_free()
