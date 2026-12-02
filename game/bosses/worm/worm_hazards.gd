class_name WormHazards
extends RefCounted
## What the Veinwyrm throws and leaves (Run 03 B4). Every hazard is a Node2D under /World/Effects (group `worm_hazard`), whole-pixel positions,
## effect sprites from the world catalog (world_worm_*), no scale, no rotation, ticking on its own _physics_process (the worm's BossRunner
## decides WHEN one is made).
##   Spit     the head's gob (sickly gold-green) or spore pod: an arc to where you stood; on the floor it splashes and leaves a Pool (the gob:
##            nature/toxic-puddle) or a Cloud (the pod: nature/spore-burst, nature/poison-cloud, a wide zone), damage every 45 frames while inside
##   Pool     the ground you cannot stand on for a while (damage every 45 frames while inside), F2 POOL LIFE; a Cloud is a taller, wider Pool
##   Tornado  phase 2: a gold sand tornado (nature/tornado) that drifts across the arena
##   Eruption (Run 04B) a blow out of the floor with a ground telegraph: cracks glow where it will come (the mark), then a pixelfx nature effect
##            (root-snare, thorns, vine-whip) and a hit rect for a few frames: red, dodge it (jump the roots and thorns, step out of the vine)
##   Shard    (Run 03, no longer fired by the worm) a gold shard: kept for the proofs of the old fight

const GROUP: StringName = &"worm_hazard"
const SICK_A: Color = Color("86e03a")  # enemy_3
const SICK_B: Color = Color("d4ff86")  # enemy_4
const SICK_C: Color = Color("e08a14")  # ichor_2
const MAX_POOLS: int = 4
const MAX_CLOUDS: int = 2


## The hero's hurtboxes `rect` touches that `marked` does not hold yet, hit once each. Returns true when a blow landed.
static func hit_hero(tree: SceneTree, rect: Rect2, owner_node: Node, damage: int, source: Vector2, knock: Vector2, marked: Array[Hurtbox]) -> bool:
	var landed: bool = false
	if damage <= 0:
		return false
	for n: Node in tree.get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = hb.global_rect()
		if not rect.intersects(hr):
			continue
		marked.append(hb)
		var info: HitInfo = HitInfo.new()
		info.attacker = owner_node
		info.damage = damage
		info.team = &"enemy"
		info.kind = &"red"
		info.parryable = false
		info.source_pos = source
		var o: Rect2 = rect.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		info.knockback = knock
		info.hitstop_f = BossRunner.hitstop_frames()
		if hb.receive(info):
			landed = true
			BossRunner.hit_shake()
			if hb.actor is Actor:
				(hb.actor as Actor).add_hitstop(info.hitstop_f)
			FxSpawner.spawn_in(tree, &"hit_spark", info.contact, 1 if knock.x >= 0.0 else -1, 0.0)
	return landed


## Free every live hazard (the plea, the end of the fight).
static func clear(tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group(GROUP):
		n.queue_free()


static func count(tree: SceneTree, cls_name: String) -> int:
	var c: int = 0
	for n: Node in tree.get_nodes_in_group(GROUP):
		if String(n.get_meta(&"kind", "")) == cls_name:
			c += 1
	return c


## A looping effect sprite of the world catalog (pool, tornado): the catalog marks them one-shot, so the loop flag is switched on for the animation.
static func looping_fx(tree: SceneTree, id: StringName, at: Vector2) -> AnimatedSprite2D:
	var s: AnimatedSprite2D = FxSpawner.spawn_in(tree, id, at, 1, 0.0)
	if s == null:
		return null
	if s.sprite_frames != null and s.sprite_frames.has_animation(s.animation):
		s.sprite_frames = s.sprite_frames.duplicate()  # the loop flag is this sprite's, not the shared resource's
		s.sprite_frames.set_animation_loop(s.animation, true)
		s.play(s.animation)
	return s


# ---------------------------------------------------------------------------------------------------------------------
class Shard:
	extends Node2D
	var vel: Vector2 = Vector2.ZERO
	var life: int = 150
	var damage: int = 1
	var owner_node: Node = null
	var sprite: AnimatedSprite2D = null
	var hits: int = 0
	var age: int = 0
	var _marked: Array[Hurtbox] = []
	var _fx: Vector2 = Vector2.ZERO

	static func fire(tree: SceneTree, from: Vector2, aim: Vector2, speed: float, dmg: int, from_node: Node) -> Shard:
		var s: Shard = Shard.new()
		s.set_meta(&"kind", "shard")
		s.vel = (aim - from).normalized() * speed
		s.damage = dmg
		s.owner_node = from_node
		s._fx = from
		FxSpawner.fx_root(tree).add_child(s)
		s.add_to_group(WormHazards.GROUP)
		s.global_position = from.round()
		s.sprite = AnimatedSprite2D.new()
		s.add_child(s.sprite)
		var deg: float = rad_to_deg(s.vel.angle())
		var anim: StringName = FxSpawner.configure(s.sprite, &"world_worm_shard", 1, deg)
		if anim != &"":
			s.sprite.play(anim)
		return s

	func _physics_process(_delta: float) -> void:
		age += 1
		_fx += vel
		global_position = _fx.round()
		if age >= life:
			queue_free()
			return
		var r: Rect2 = Rect2(global_position + Vector2(-5.0, -5.0), Vector2(10.0, 10.0))
		if WormHazards.hit_hero(get_tree(), r, owner_node, damage, global_position - vel, Vector2(signf(vel.x) * 140.0, -90.0), _marked):
			hits += 1
			FxSpawner.spawn_in(get_tree(), &"hit_spark", global_position, 1, 0.0)
			queue_free()


# ---------------------------------------------------------------------------------------------------------------------
class Spit:
	extends Node2D
	var vel: Vector2 = Vector2.ZERO
	var grav: float = 0.16
	var land_y: float = 0.0
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var landed: bool = false
	var pod: bool = false  ## a spore pod: it bursts into a poison cloud instead of leaving a puddle
	var _fx: Vector2 = Vector2.ZERO
	var _marked: Array[Hurtbox] = []

	## Launched from the mouth at `from`, it lands at `target` (x) on the floor line `floor_y` after `flight_f` frames.
	static func throw_at(tree: SceneTree, from: Vector2, target_x: float, floor_y: float, flight_f: int, gravity: float, dmg: int, from_node: Node, as_pod: bool = false) -> Spit:
		var s: Spit = Spit.new()
		s.pod = as_pod
		s.set_meta(&"kind", "spit")
		s.grav = gravity
		s.damage = dmg
		s.owner_node = from_node
		s.land_y = floor_y
		var t: float = float(maxi(1, flight_f))
		s.vel = Vector2((target_x - from.x) / t, (floor_y - from.y - 0.5 * gravity * t * t) / t)
		s._fx = from
		FxSpawner.fx_root(tree).add_child(s)
		s.add_to_group(WormHazards.GROUP)
		s.global_position = from.round()
		return s

	func _physics_process(_delta: float) -> void:
		if landed:
			return
		age += 1
		vel.y += grav
		_fx += vel
		global_position = _fx.round()
		queue_redraw()
		var r: Rect2 = Rect2(global_position + Vector2(-4.0, -4.0), Vector2(8.0, 8.0))
		WormHazards.hit_hero(get_tree(), r, owner_node, damage, global_position - vel, Vector2(signf(vel.x) * 120.0, -100.0), _marked)
		if _fx.y >= land_y or age > 160:
			landed = true
			FxSpawner.spawn_in(get_tree(), &"world_worm_spore" if pod else &"world_worm_spit", Vector2(_fx.x, land_y), 1, 0.0)
			WormHazards.Pool.make(get_tree(), Vector2(_fx.x, land_y), damage, owner_node, pod)
			SoundCues.play(get_tree(), &"worm_burst")
			queue_free()

	func _draw() -> void:
		# a gob: a 6 x 6 blob of whole pixels, sickly gold-green with a pale core, and a short trail behind it
		draw_rect(Rect2(-3, -3, 6, 6), WormHazards.SICK_A)
		draw_rect(Rect2(-2, -4, 4, 8), WormHazards.SICK_A)
		draw_rect(Rect2(-1, -2, 3, 3), WormHazards.SICK_B)
		draw_rect(Rect2(-3, -2, 1, 2), WormHazards.SICK_C)
		var back: Vector2 = -vel.normalized()
		for k: int in [1, 2, 3]:
			var p: Vector2 = (back * float(k) * 4.0).round()
			draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 2, 2), WormHazards.SICK_A if k < 3 else WormHazards.SICK_C)


# ---------------------------------------------------------------------------------------------------------------------
class Pool:
	extends Node2D
	var half_w: float = 28.0
	var height: float = 8.0
	var life: int = 480
	var age: int = 0
	var damage: int = 1
	var owner_node: Node = null
	var sprite: AnimatedSprite2D = null
	var tick_f: int = 0
	var hits: int = 0
	var _marked: Array[Hurtbox] = []

	## A pool (the gob: 56 px of toxic puddle) or, with `cloud`, a poison cloud (the pod: 140 px wide, 38 tall, its own F2 life).
	static func make(tree: SceneTree, at: Vector2, dmg: int, from_node: Node, cloud: bool = false) -> Pool:
		# at most WormHazards.MAX_POOLS pools (and MAX_CLOUDS clouds) at a time: the oldest dries up
		var pools: Array[Pool] = []
		var kind: String = "cloud" if cloud else "pool"
		for n: Node in tree.get_nodes_in_group(WormHazards.GROUP):
			if n is Pool and String(n.get_meta(&"kind", "")) == kind:
				pools.append(n as Pool)
		while pools.size() >= (WormHazards.MAX_CLOUDS if cloud else WormHazards.MAX_POOLS):
			pools.pop_front().queue_free()
		var p: Pool = Pool.new()
		p.set_meta(&"kind", kind)
		p.damage = dmg
		p.owner_node = from_node
		if cloud:
			p.half_w = 70.0
			p.height = 38.0
			p.life = int(F2Tunables.get_f(&"worm_cloud_s", 7.0) * 60.0)
		else:
			p.life = int(F2Tunables.get_f(&"worm_pool_s", 8.0) * 60.0)
		FxSpawner.fx_root(tree).add_child(p)
		p.add_to_group(WormHazards.GROUP)
		p.global_position = at.round()
		p.sprite = WormHazards.looping_fx(tree, &"world_worm_cloud" if cloud else &"world_worm_pool", at)
		if p.sprite != null:
			p.sprite.reparent(p, true)
		return p

	## The ground this pool covers (a thin rect on the floor line).
	func rect() -> Rect2:
		return Rect2(global_position + Vector2(-half_w, -height), Vector2(half_w * 2.0, height))

	func _physics_process(_delta: float) -> void:
		age += 1
		if age >= life:
			queue_free()
			return
		if sprite != null:
			sprite.visible = age < life - 60 or (age / 4) % 2 == 0  # the last second flickers: alpha is 0 or 255
		tick_f += 1
		if tick_f >= 45:
			_marked.clear()
			tick_f = 0
		if WormHazards.hit_hero(get_tree(), rect(), owner_node, damage, global_position, Vector2.ZERO, _marked):
			hits += 1


# ---------------------------------------------------------------------------------------------------------------------
class Tornado:
	extends Node2D
	var dir: int = 1
	var speed: float = 0.7
	var life: int = 420
	var damage: int = 1
	var age: int = 0
	var x_min: float = 0.0
	var x_max: float = 1000.0
	var owner_node: Node = null
	var sprite: AnimatedSprite2D = null
	var hits: int = 0
	var _x: float = 0.0
	var _marked: Array[Hurtbox] = []

	static func spawn(tree: SceneTree, at: Vector2, direction: int, spd: float, life_f: int, dmg: int, lo: float, hi: float, from_node: Node) -> Tornado:
		var t: Tornado = Tornado.new()
		t.set_meta(&"kind", "tornado")
		t.dir = direction
		t.speed = spd
		t.life = life_f
		t.damage = dmg
		t.x_min = lo
		t.x_max = hi
		t.owner_node = from_node
		t._x = at.x
		FxSpawner.fx_root(tree).add_child(t)
		t.add_to_group(WormHazards.GROUP)
		t.global_position = at.round()
		t.sprite = WormHazards.looping_fx(tree, &"world_worm_tornado", at)
		if t.sprite != null:
			t.sprite.reparent(t, true)
		return t

	func rect() -> Rect2:
		return Rect2(global_position + Vector2(-14.0, -92.0), Vector2(28.0, 92.0))

	func _physics_process(_delta: float) -> void:
		age += 1
		if age >= life:
			queue_free()
			return
		_x += float(dir) * speed
		if _x < x_min or _x > x_max:
			dir = -dir
			_x = clampf(_x, x_min, x_max)
		global_position.x = roundf(_x)
		if age % 40 == 0:
			_marked.clear()
		if sprite != null:
			sprite.visible = age < life - 40 or (age / 4) % 2 == 0
		if WormHazards.hit_hero(get_tree(), rect(), owner_node, damage, global_position, Vector2(float(dir) * 160.0, -140.0), _marked):
			hits += 1


# ---------------------------------------------------------------------------------------------------------------------
class Eruption:
	extends Node2D
	## A blow out of the floor at `global_position` (on the floor line). Frames 0 .. mark_f: cracks glow on the floor where it will come (the
	## telegraph: nothing hurts yet, always at least 15 frames, the moves use 24). At mark_f the pixelfx effect plays and the rect hurts for
	## active_f frames. Red: a parry never stops it (jump the roots and the thorns, step out of the vine).
	const INK_C: Color = Color("3b221f")
	const GOLD_A: Color = Color("e08a14")
	const GOLD_B: Color = Color("ffc934")
	var fx_id: StringName = &""
	var kind_name: String = "root"
	var mark_f: int = 24
	var active_f: int = 14
	var crack_w: float = 24.0
	var rect_size: Vector2 = Vector2(22.0, 42.0)
	var rect_dx: float = 0.0  ## the rect's centre, px from the floor point, already mirrored (a vine whips forward)
	var fx_dx: float = 0.0  ## where the effect is drawn from the floor point
	var facing: int = 1
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var hits: int = 0
	var erupted: bool = false
	var hit_delay_f: int = 0  ## frames after the effect starts before the rect hurts (the vine rises first)
	var _marked: Array[Hurtbox] = []

	static func make(tree: SceneTree, at: Vector2, kind_s: String, fx: StringName, mark: int, active: int, size: Vector2, dx: float, dir: int, dmg: int, from_node: Node) -> Eruption:
		var e: Eruption = Eruption.new()
		e.set_meta(&"kind", kind_s)
		e.kind_name = kind_s
		e.fx_id = fx
		e.mark_f = mark
		e.active_f = active
		e.rect_size = size
		e.rect_dx = dx
		e.facing = dir
		e.damage = dmg
		e.owner_node = from_node
		e.crack_w = size.x if kind_s != "vine" else 44.0
		FxSpawner.fx_root(tree).add_child(e)
		e.add_to_group(WormHazards.GROUP)
		e.global_position = at.round()
		SoundCues.play(tree, &"worm_burrow")
		return e

	func rect() -> Rect2:
		return Rect2(global_position + Vector2(rect_dx - rect_size.x * 0.5, -rect_size.y), rect_size)

	func _physics_process(_delta: float) -> void:
		age += 1
		if age == mark_f and not erupted:
			erupted = true
			FxSpawner.spawn_in(get_tree(), fx_id, global_position + Vector2(fx_dx, 0.0), facing, 0.0)
			SoundCues.play(get_tree(), &"worm_burst")
			Events.camera_shake.emit(1, 6)
		if erupted and age >= mark_f + hit_delay_f and age <= mark_f + active_f:
			if WormHazards.hit_hero(get_tree(), rect(), owner_node, damage, global_position, Vector2(float(facing) * 150.0, -150.0), _marked):
				hits += 1
		if age >= mark_f + active_f:
			queue_free()
			return
		if age < mark_f + 2:
			queue_redraw()

	## The ground telegraph: dashes of crack that flash gold (faster in the last 8 frames), a dust tick above each.
	func _draw() -> void:
		var left: float = rect_dx - crack_w * 0.5 if kind_name != "vine" else -6.0
		var fast: bool = age >= mark_f - 8
		var gold: Color = GOLD_B if (age / (2 if fast else 5)) % 2 == 0 else GOLD_A
		var x: float = left
		var i: int = 0
		while x < left + crack_w:
			var w: float = 3.0 if i % 2 == 0 else 2.0
			draw_rect(Rect2(x, -1.0, w, 2.0), INK_C)
			if age >= 4:
				draw_rect(Rect2(x, -1.0, w, 1.0), gold)
			if fast and i % 2 == 0:
				draw_rect(Rect2(x, -3.0, 1.0, 2.0), gold)
			x += 4.0
			i += 1
