class_name ParryWard
extends RefCounted
## Run 10 lane B (B5, FEEL_SPECS): the parry box. While his guard is up (HeroCombat.guard_window() is perfect or late), a gold
## (parryable) enemy shot that enters a box bigger than his body is parried right there, before it reaches him: FRONT_PX in front,
## BACK_PX behind, PAD_Y above and below his 12 x 46 body. Red shots are never touched (dodge them). The hit goes through
## HeroCombat._on_hero_hit, so the windows, the reflect, the freeze and Events.parried are the same as a body hit.
## F2 PARRY > PARRY V10 OFF: no box (his body only, Run 09).

const FRONT_PX: float = 40.0
const BACK_PX: float = 8.0
const PAD_Y: float = 10.0
## Run 11 A3 (GG 10 Nov: "for all classes the parry hitbox needs to be more generous and larger"): 1.5x the catch area. Shots: the Run 10 box
## 60 x 66 px (3960 px2) becomes 81 x 74 px (5994 px2, x1.51). Melee: a gold blow's hitbox is caught while it touches the hero's guard area
## (his 12 x 46 body grown to 1.5x its area, MELEE_GROW_X / Y px each side), not only his body. F2 PARRY > PARRY AREA x1.5 OFF = Run 10.
const R11_FRONT_PX: float = 60.0
const R11_BACK_PX: float = 9.0
const R11_PAD_Y: float = 14.0
const MELEE_GROW_X: float = 3.0  ## 18 x 46 -> body 12 + 6 = 18 wide ...
const MELEE_GROW_Y: float = 0.0  ## ... 18 x 46 = 828 px2 = 1.5 x 552


static func big() -> bool:
	return HeroCombat.parry_v10()


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)

var catches: int = 0  ## shots the box parried (tests)

## Run 10 B5 (bot numbers, B-2: presses made just AFTER the shot touched him were the only failures left): the late grace. A gold shot that
## reaches him with no guard up is held at the contact for GRACE_F ticks (it hangs there, he is not hurt yet); a parry pressed in those
## ticks parries it as if it had been caught in time; otherwise the hit lands when the grace runs out. Shots only (not melee), PARRY V10 only.
const GRACE_F: int = 4
var held: HitInfo = null
var held_until: int = -1
var held_vel: Vector2 = Vector2.ZERO
var saves: int = 0  ## shots parried inside the grace (tests)
var graced: int = 0  ## shots held (tests)


## HeroCombat._on_hero_hit asks this when a gold blow finds no guard. True = held (no damage now).
func hold(h: Hero, info: HitInfo) -> bool:
	if not HeroCombat.parry_v10() or info.projectile == null or not (info.projectile is Projectile) or h.invulnerable:
		return false
	if held != null:
		return held.projectile == info.projectile  # the same shot touching him again while it hangs
	var shot: Projectile = info.projectile as Projectile
	held = info
	held_until = h.tick + GRACE_F
	held_vel = shot.vel
	shot.vel = Vector2.ZERO
	shot.parried_count += 1  # the shot's own hit code then keeps it alive (as after a parry) instead of despawning it on him
	graced += 1
	return true


func _tick_grace(h: Hero) -> void:
	if held == null:
		return
	var shot: Projectile = held.projectile as Projectile
	var alive: bool = shot != null and is_instance_valid(shot) and shot.active
	if h.combat.guard_window() != &"" and alive:
		var info: HitInfo = held
		held = null
		shot.vel = held_vel
		if h.combat.call(&"_on_hero_hit", info):
			saves += 1
		return
	if h.tick >= held_until or not alive:
		var late: HitInfo = held
		held = null
		if alive:
			shot.vel = held_vel
			shot.despawn()
		var c: HeroCombat = h.combat
		if h.take_hit(late.damage, late.source_pos, late.knockback):
			c.damage_taken_log.append(late.damage)


static func box(h: Hero) -> Rect2:
	var on: bool = big()
	var front: float = Hero.HALF_W + (R11_FRONT_PX if on else FRONT_PX)
	var back: float = Hero.HALF_W + (R11_BACK_PX if on else BACK_PX)
	var pad: float = R11_PAD_Y if on else PAD_Y
	var x0: float = h.global_position.x - (back if h.facing > 0 else front)
	return Rect2(x0, h.global_position.y - Hero.BODY_H - pad, front + back, Hero.BODY_H + pad * 2.0)


## Run 11 A3: the guard area a gold melee blow is caught by: his body (12 x 46) grown MELEE_FRONT_PX forward = 1.5x its area.
const MELEE_FRONT_PX: float = 6.0


static func melee_box(h: Hero) -> Rect2:
	var x0: float = h.global_position.x - Hero.HALF_W - (MELEE_FRONT_PX if h.facing < 0 else 0.0)
	return Rect2(x0, h.global_position.y - Hero.BODY_H, Hero.HALF_W * 2.0 + MELEE_FRONT_PX, Hero.BODY_H)


## MoveRunner (an enemy's gold blow): the hero hurtboxes this hitbox touches through the guard area while his guard is up (perfect or late).
static func melee_catch(hb_attack: Hitbox) -> Array[Hurtbox]:
	var out: Array[Hurtbox] = []
	if hb_attack == null or not hb_attack.active or not big() or not hb_attack.is_inside_tree():
		return out
	var gr: Rect2 = hb_attack.global_rect()
	for n: Node in hb_attack.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == hb_attack.team or not (hb.actor is Hero) or hb_attack._hit.has(hb):
			continue
		var h: Hero = hb.actor as Hero
		if h.combat == null or h.combat.guard_window() == &"":
			continue
		if gr.intersects(melee_box(h)):
			out.append(hb)
	return out


## Once per hero tick, after the move for this tick has started (the guard may have gone up this tick).
func tick(h: Hero) -> void:
	if h.combat == null:
		return
	_tick_grace(h)
	if not HeroCombat.parry_v10() or h.combat.guard_window() == &"":
		return
	var r: Rect2 = box(h)
	for shot: Projectile in Projectile.active_of(&"enemy"):
		if not shot.active or shot.kind != &"gold" or shot.data != null:
			continue
		var p: Vector2 = shot.global_position
		if not r.grow(shot.half).has_point(p):
			continue
		var info: HitInfo = HitInfo.new()
		info.attacker = shot.origin_node
		info.projectile = shot
		info.damage = shot.damage
		info.team = shot.team
		info.kind = shot.kind
		info.parryable = true
		info.source_pos = p
		info.contact = p.round()
		info.knockback = Vector2(signf(shot.vel.x) * 160.0, -120.0)
		if h.combat.call(&"_on_hero_hit", info):
			catches += 1
		return  # one shot per tick: the guard ends on the first parry
