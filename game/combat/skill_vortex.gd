class_name SkillVortex
extends Node2D
## Run 12 C6 (GG: "the mage spawns a vortex, with one version for the air (looks right floating) and one for the ground"): the mage's skill
## (G). The body is the picked vortex sheet (lead pick pending: proofs/r12/c/vortex_pick.png, candidate A wired) on a child sprite (scale 1,
## never rotated); damage is a short piercing sweep (a Projectile with no sprite, like the Beam's) every HIT_EVERY_F ticks, each body once
## per sweep; bodies inside PULL_R are pulled toward its eye (velocity, never teleported; a body with knockable == false is not pulled).
##   GROUND: it stands on the floor where it appears (VORTEX_OUT_PX ahead) and TRAVELS along it the way he faces, GROUND_SPEED px/tick,
##           stopping at a wall; lives GROUND_LIFE_F.
##   AIR:    it HANGS where it appears (in front of the hand), turning in place, pulls harder, lives AIR_LIFE_F, ends with a burst.
## An element (data/skill_nodes.json) adds its ElementMark and its status on every sweep that lands (ElementMark.STATUS); frost freezes
## the body 8 ticks, void doubles the pull. In /World/Effects; pauses while its owner is in hit-stop.

const SHEET: StringName = &"skill_vortex_a"  ## lead pick (fx_picks row 50), at game size; an element swaps in skill_vortex_<element> (Run 13 B: its own shape, proofs/fx_pick/rows/r13b_elements.png)
const SHEET_AIR: StringName = &"skill_vortex_air"  ## the same funnel with no dust or floor scuffs: its tip dissolves in the air
const BURST_EVERY_F: int = 24  ## an element's shape bursts from the floor under it this often
const AIR_CLEAR_PX: float = 34.0  ## an air vortex keeps its eye at least this far over the floor, so its tip never touches it
const GROUND_SPEED: float = 1.8
const GROUND_LIFE_F: int = 72
const AIR_LIFE_F: int = 80
const HIT_EVERY_F: int = 12
const GROUND_HIT_EVERY_F: int = 9  ## it moves past a body: more often, or a still target only takes one
const HIT_DMG: int = 2
const BURST_DMG: int = 4
const PULL_R: float = 64.0
const PULL_PX_S: float = 70.0
const RADIUS: float = 21.0
const FROST_FREEZE_F: int = 8

var hero: Hero = null
var base: AttackData = null
var air: bool = false
var element: StringName = &""
var face: int = 1
var age: int = 0
var life_f: int = GROUND_LIFE_F
var sweeps: int = 0
var hits: int = 0
var pulled: int = 0
var sprite: AnimatedSprite2D = null
var mark: ElementMark = null
var hit_cb: Callable = Callable()
static var debug: bool = false  ## tests: print each sweep


## The one banded light of the funnel (pass 1 at 46 px / 0.9 read as a grey bubble: small and faint now).
class FunnelLight extends Node2D:
	var light_color: Color = Color("8f80f0")
	var light_energy: float = 0.32
	var light_radius_px: int = 30


static func spawn(h: Hero, at: Vector2, is_air: bool, el: StringName, d: AttackData, cb: Callable) -> SkillVortex:
	var v: SkillVortex = SkillVortex.new()
	v.name = "SkillVortex"
	v.hero = h
	v.base = d
	v.air = is_air
	v.element = el
	v.face = h.facing if h.facing != 0 else 1
	v.life_f = AIR_LIFE_F if is_air else GROUND_LIFE_F
	v.hit_cb = cb
	FxSpawner.fx_root(h.get_tree()).add_child(v)
	var pos: Vector2 = at
	if is_air:  # it floats: never low enough for the tip to touch the floor
		var down: Dictionary = h.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(at, at + Vector2(0, AIR_CLEAR_PX), Actor.L_WORLD))
		if not down.is_empty():
			pos.y = (down["position"] as Vector2).y - AIR_CLEAR_PX
	v.global_position = pos.round()
	v.add_to_group(&"skill_entities")
	return v


func _ready() -> void:
	z_index = -1  # behind the hero
	var glow: FunnelLight = FunnelLight.new()  # lead, row 50b: a runtime light behind it, sized to the funnel (LightRig keeps it off his body box)
	glow.name = "FunnelLight"
	glow.position = _eye()
	if element != &"":
		glow.light_color = ElementMark.colors_of(element)[2]
	add_child(glow)
	glow.add_to_group(&"light_sources")
	sprite = AnimatedSprite2D.new()
	var sheet: StringName = SHEET_AIR if air else SHEET
	if element != &"":  # one clear colour per element: the whole funnel is recoloured (pass 1 catch: a violet vortex with a small mark did not read)
		sheet = StringName("skill_vortex_%s%s" % ["air_" if air else "", element])
	var anim: StringName = FxSpawner.configure(sprite, sheet, face, 0.0)
	if anim != &"":
		sprite.material = ElementMark.swap_material(&"", element, false) if element != &"" else LightRoom.emissive_material()  # unshaded either way: magic IS the light. Run 13 B: each element's sheet is its own shape now, so no silhouette cut
		add_child(sprite)
		sprite.play(anim)
	else:
		sprite.free()
		sprite = null
	if element != &"":
		mark = ElementMark.make(element, RADIUS)
		mark.position = Vector2(0, -24) if not air else Vector2.ZERO
		add_child(mark)  # small particles round it; the burst below carries the shape


func _physics_process(_delta: float) -> void:
	if hero != null and is_instance_valid(hero) and hero.hitstop_f > 0:
		return
	age += 1
	if not air:
		_travel()
	_pull()
	if age % (HIT_EVERY_F if air else GROUND_HIT_EVERY_F) == 0:
		_sweep(HIT_DMG)
	if element != &"" and age % BURST_EVERY_F == 1:
		ElementMark.burst(get_tree(), element, _floor_under(), face)
	if age >= life_f:
		if air:
			_sweep(BURST_DMG)
			FxSpawner.spawn_in(get_tree(), &"hit_impact_arcanum", global_position + _eye(), face, 0.0)
		queue_free()


## The floor under it (an air vortex: a ray down; nothing near = its own spot).
func _floor_under() -> Vector2:
	if not air:
		return global_position
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 160), Actor.L_WORLD))
	return hit["position"] as Vector2 if not hit.is_empty() else global_position


## The point it pulls to and hits round, from its node position (ground: half way up the funnel; air: the node itself).
func _eye() -> Vector2:
	return Vector2(0, -24) if not air else Vector2.ZERO  # ground: the sweep box (RADIUS) must clear the floor, or the muzzle check kills it


func _travel() -> void:
	var step: Vector2 = Vector2(float(face) * GROUND_SPEED, 0.0)
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var from: Vector2 = global_position + Vector2(0, -10)
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + step * 6.0, Actor.L_WORLD))
	if not hit.is_empty():
		life_f = mini(life_f, age + 6)  # a wall: it spins out
		return
	_fx += step.x
	var px: int = int(_fx)
	if px != 0:
		global_position.x += float(px)
		_fx -= float(px)


var _fx: float = 0.0


func _pull() -> void:
	var c: Vector2 = global_position + _eye()
	var k: float = PULL_PX_S * (2.0 if element == &"void" else 1.0) * (1.4 if air else 1.0)
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or hb.team == &"hero" or not (hb.actor is CharacterBody2D):
			continue
		var a: CharacterBody2D = hb.actor as CharacterBody2D
		if &"knockable" in a and not bool(a.get(&"knockable")):
			continue
		var to: Vector2 = c - hb.global_rect().get_center()
		var d: float = to.length()
		if d > PULL_R or d < 4.0:
			continue
		a.velocity.x = move_toward(a.velocity.x, signf(to.x) * k, k * 0.25)
		if air:
			a.velocity.y = move_toward(a.velocity.y, signf(to.y) * k * 0.6, k * 0.15)
		pulled += 1


func _sweep(dmg: int) -> void:
	if base == null or hero == null or not is_instance_valid(hero):
		return
	var m: AttackData = base.duplicate() as AttackData
	m.projectile_id = &""
	m.projectile_speed_px_f = 0.5
	m.projectile_angle_deg = 0.0
	m.projectile_gravity = 0.0
	m.projectile_life_f = 2
	m.projectile_pierce = 99
	m.projectile_half = RADIUS
	m.damage = dmg
	m.knockback_px_s = Vector2(0, -40)
	var p: Projectile = Projectile.spawn_hero(get_tree(), m, global_position + _eye(), face, hero, 1.0, _on_hit)
	if debug:
		print("vortex sweep: p %s base %s type %s pid %s" % [p, base.id, base.type, m.projectile_id])
	if p != null:
		p.ignore_world = true
		if debug:
			var near: Array[String] = []
			for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
				var hb: Hurtbox = n as Hurtbox
				if hb != null and hb.team != &"hero":
					near.append("%s %s en=%s" % [hb.actor.name if hb.actor != null else &"?", hb.global_rect(), hb.enabled])
			print("vortex sweep at %s half %.0f active %s life %d motion %s | %s" % [p.global_position, p.half, p.active, p.life_f, p.motion, ", ".join(near)])
	sweeps += 1


func _on_hit(info: HitInfo, victim: Hurtbox, point: Vector2) -> void:
	hits += 1
	if victim != null and victim.actor != null:
		HeroSkills.apply_element(element, victim.actor, &"arcanum")
	if hit_cb.is_valid():
		hit_cb.call(info, victim, point)
