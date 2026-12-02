class_name Rampart
extends Node
## Rampart Sigil (night doc 9.1.1): with it ON the dash is a ram.
##   * invulnerable for the WHOLE dash (and through the dash attack's ghost window): Hero.ram_iframes
##   * no knockback while dashing and for GRACE_F ticks after: Hero.take_hit asks grace_active()
##     (during the ram take_hit returns false, no damage; in the grace window damage lands, nothing pushes you)
##   * blocks projectiles that touch the dashing hero (anything in group "projectiles" / "projectile"):
##     calls block() or reflect() on it if it has one, else despawn() (a pooled Projectile), else queue_free()
##   * breaks cracked walls (group "cracked_walls", ram_rect() / break_wall(dir)) BEFORE the body hits them,
##     so the dash does not stop
##   * bumps bodies in groups dummy / dummies / enemy / enemies that have on_ram(dir) (nothing is applied to
##     the ones that do not)
##   * pixelfx: a short force-field flash at the dash start, a shield-block on every blocked shot, a ram
##     shockwave at the first contact of a dash, debris from the wall (CrackedWall). The trail is gold (DashTrail).
## Hooks in hero.gd: on_dash_start(), pre_move(), post_move(), grace_active(). Nothing here runs without the relic.

const GRACE_F: int = 10  ## ticks after the ram with no knockback
const REACH_PX: float = 6.0  ## the ram feels this far in front of the body
const BODY: Rect2 = Rect2(-6.0, -46.0, 12.0, 46.0)
const PROJECTILE_GROUPS: Array[StringName] = [&"projectiles", &"projectile"]
const BUMP_GROUPS: Array[StringName] = [&"dummy", &"dummies", &"enemy", &"enemies"]
const WALL_GROUP: StringName = &"cracked_walls"
const FX_FLASH: StringName = &"relic_ram_flash"
## Run 04B A5 (GG: "remove the gold thing on the dash"): the gold force-field flash at the dash start is off. The ram's contact effects stay.
const DASH_START_FLASH: bool = false
const FX_BLOCK: StringName = &"relic_shield_block"
const FX_SHOCK: StringName = &"relic_ram_shock"
## Sounds from audio/sfx/ (played through MoveRunner.play_sfx, which frees each player when it ends).
const SFX_BLOCK: StringName = &"sfx_block_chip_01"  ## a shot stopped on the shield
const SFX_BUMP: StringName = &"sfx_hit_medium_01"  ## a body shoved
const SFX_WALL: StringName = &"sfx_hit_medium_02"  ## a cracked wall gives way
const HITSTOP_WALL_F: int = 3
const HITSTOP_BUMP_F: int = 3
const HITSTOP_BLOCK_F: int = 2

var hero: Hero
var blocked: int = 0  ## shots stopped (all time)
var walls_broken: int = 0
var bumps: int = 0
var unflinched: int = 0  ## hits taken in the grace window (damage landed, no knockback)
var sfx_log: Array[StringName] = []  ## every sound the ram asked for, in order (tests read it)

var _prev_pos: Vector2 = Vector2.ZERO
var _grace_until: int = -1
var _contacted: bool = false  ## the shockwave plays once per dash
var _bumped: Dictionary[int, bool] = {}


func setup(h: Hero) -> void:
	hero = h
	_prev_pos = h.global_position


func enabled() -> bool:
	# Run 06 C1: the Ram dash mode rams too (the relic still does, in every mode)
	return hero != null and (hero.relics.has(&"rampart") or hero.dash_modes.ram_on(hero))


## The ram is on while the dash (or the dash attack that came out of it) is running.
func ramming() -> bool:
	return enabled() and hero.ram_iframes


## True while the ram runs and for GRACE_F ticks after it.
func grace_active() -> bool:
	return enabled() and (hero.ram_iframes or hero.tick <= _grace_until)


func on_dash_start(_dir: int) -> void:
	if not enabled():
		return
	_prev_pos = hero.global_position
	_contacted = false
	_bumped.clear()
	_grace_until = hero.tick + GRACE_F
	if DASH_START_FLASH:
		_fx(FX_FLASH, hero.global_position + Vector2(0.0, -22.0), hero.facing)


## Before the hero moves this tick: a cracked wall inside the reach of this tick's step breaks now,
## so move_and_slide() carries the hero on through the gap.
func pre_move() -> void:
	if not enabled():
		return
	var d: int = hero.dash_dir
	var step: float = absf(hero.velocity.x) * Actor.DT
	var reach: Rect2 = _front_rect(hero.global_position, d, step + REACH_PX)
	for n: Node in hero.get_tree().get_nodes_in_group(WALL_GROUP):
		if not is_instance_valid(n) or not n.has_method(&"ram_rect") or not n.has_method(&"break_wall"):
			continue
		if bool(n.get(&"is_broken")):
			continue
		if reach.intersects(n.call(&"ram_rect") as Rect2):
			n.call(&"break_wall", d)
			walls_broken += 1
			_shock(Vector2(hero.global_position.x + d * (Hero.HALF_W + 2.0), hero.global_position.y - 22.0))
			hero.add_hitstop(HITSTOP_WALL_F)  # a short crunch
			_sfx(SFX_WALL)


## After the hero moved: blocks shots and bumps bodies the hero swept through this tick.
func post_move() -> void:
	if not enabled():
		return
	var d: int = hero.dash_dir
	var now: Vector2 = hero.global_position
	var swept: Rect2 = _body_at(_prev_pos).merge(_body_at(now))
	swept = swept.merge(_front_rect(now, d, REACH_PX))
	_grace_until = hero.tick + GRACE_F
	var tree: SceneTree = hero.get_tree()
	for g: StringName in PROJECTILE_GROUPS:
		for n: Node in tree.get_nodes_in_group(g):
			_try_block(n, swept)
	for g: StringName in BUMP_GROUPS:
		for n: Node in tree.get_nodes_in_group(g):
			_try_bump(n, swept, d)
	_prev_pos = now


func _try_block(n: Node, swept: Rect2) -> void:
	var p: Node2D = n as Node2D
	if p == null or not p.is_inside_tree() or not p.visible:
		return
	if "active" in n and not bool(n.get(&"active")):
		return
	if "team" in n and StringName(n.get(&"team")) == &"hero":
		return  # a reflected shot belongs to the hero
	var half: float = float(n.get(&"half")) if "half" in n else 3.0
	if not swept.grow(half).has_point(p.global_position):
		return
	blocked += 1
	_event(&"block", p.global_position)
	# the spark sheet is drawn with the wall on its right (sparks fly left): mirrored, they spray back at the shooter
	_fx(FX_BLOCK, p.global_position, -hero.facing)
	hero.add_hitstop(HITSTOP_BLOCK_F)
	_sfx(SFX_BLOCK)
	if n.has_method(&"block"):
		n.call(&"block", hero)
	elif n.has_method(&"reflect"):
		n.call(&"reflect", hero)
	elif n.has_method(&"despawn"):
		n.call(&"despawn")  # the pooled Projectile: queue_free() would break its pool
	else:
		n.queue_free()


func _try_bump(n: Node, swept: Rect2, d: int) -> void:
	var b: Node2D = n as Node2D
	if b == null or not b.is_inside_tree() or not n.has_method(&"on_ram"):
		return
	var id: int = n.get_instance_id()
	if _bumped.has(id):
		return
	if not swept.intersects(_target_rect(b)):
		return
	_bumped[id] = true
	bumps += 1
	_event(&"bump", b.global_position)
	n.call(&"on_ram", d)
	hero.add_hitstop(HITSTOP_BUMP_F)
	_sfx(SFX_BUMP)
	_shock(Vector2(hero.global_position.x + d * (Hero.HALF_W + 2.0), hero.global_position.y - 22.0))


## The rectangle of a thing that can be bumped: its hurtbox if it has one, else a hero-sized box at its feet.
func _target_rect(b: Node2D) -> Rect2:
	var hb: Variant = b.get(&"hurtbox")
	if hb is Hurtbox:
		return (hb as Hurtbox).global_rect()
	return Rect2(b.global_position + Vector2(-9.0, -46.0), Vector2(18.0, 46.0))


func _shock(at: Vector2) -> void:
	if _contacted:
		return
	_contacted = true
	_fx(FX_SHOCK, at, hero.facing)


func _event(what: StringName, at: Vector2) -> void:
	if hero.has_node(^"/root/Bridge"):
		hero.get_node(^"/root/Bridge").call("event", &"ram", {"what": String(what), "x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1)})


func _sfx(sfx_name: StringName) -> void:
	sfx_log.append(sfx_name)
	MoveRunner.play_sfx(hero.get_tree(), sfx_name)


func _fx(id: StringName, at: Vector2, facing: int) -> void:
	if FxSpawner.has_fx(id):
		FxSpawner.spawn_in(hero.get_tree(), id, at, facing, 0.0)


static func _body_at(feet: Vector2) -> Rect2:
	return Rect2(feet + BODY.position, BODY.size)


static func _front_rect(feet: Vector2, d: int, len_px: float) -> Rect2:
	var b: Rect2 = _body_at(feet)
	if d >= 0:
		return Rect2(b.end.x, b.position.y + 2.0, len_px, b.size.y - 4.0)
	return Rect2(b.position.x - len_px, b.position.y + 2.0, len_px, b.size.y - 4.0)
