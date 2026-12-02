class_name DesireHazards
extends RefCounted
## The things Desire throws and calls down (Night 02 B3). All are Node2D under /World/Effects (FxSpawner.fx_root), whole-pixel positions,
## pixelfx sprites at scale 1 (no rotation: the feather uses pre-rendered angle rows). Each ticks on its own _physics_process, so the time
## stop can freeze them (`freeze_all`) without touching the hero's own nodes. Sigils are exempt: they appear while time is stopped.
##   Feather  the feather fan (gold = parryable): a perfect parry sends it back at her (on_parried), a late one destroys it (block)
##   Pillar   the halo pillars (red = dodge only): a red ring on the floor, then a column of light that hurts what stands in it
##   Sigil    after a time stop: a gold clock on the floor where you stood (red = dodge only): it glows, then a column goes up
##   SunPulse phase 2 (Run 03 B2): one pulse of the sunburst that sweeps the floor (red = dodge only: jump it, or stay in the air)

const GROUP: StringName = &"desire_hazard"
## Run 13 A: in the finale red means dodge on the blow itself, not only its tell: her dodge-only hazards use the `_red` sheets (tools/fx_r13a_red.py, the tell_dodge ramp). Off = the old arena, untouched.
static var red_sheets: bool = false


static func sheet(id: StringName) -> StringName:
	if red_sheets:
		var r: StringName = StringName(String(id) + "_red")
		if FxSpawner.has_fx(r):
			return r
	return id


## The hero's hurtboxes `rect` touches that `marked` does not hold yet, hit once each. kind &"red": a parry never stops it.
static func hit_hero(tree: SceneTree, rect: Rect2, owner_node: Node, damage: int, source: Vector2, knock: Vector2, marked: Array[Hurtbox]) -> bool:
	var landed: bool = false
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
			var spr: AnimatedSprite2D = FxSpawner.spawn_in(tree, DesireHazards.sheet(&"world_desire_smite_hit"), info.contact, 1 if knock.x >= 0.0 else -1, 0.0)
			if spr != null:
				spr.z_index = -1  # Run 15 B: her hit bursts behind the hero, never over his body
	return landed


## Free every live hazard (the withdrawal, the end of the fight).
static func clear(tree: SceneTree) -> void:
	for n: Node in tree.get_nodes_in_group(GROUP):
		if n.has_method(&"despawn"):
			n.call(&"despawn")
		else:
			n.queue_free()


## The time stop: pause (on) every hazard except the exempt ones and every projectile the hero's weapons made, remembering what it paused in
## `paused`; resume (off) exactly those. Returns how many nodes it touched. The hero, his moves and his input are never touched.
static func freeze_all(tree: SceneTree, on: bool, paused: Array[Node]) -> int:
	var n: int = 0
	if on:
		paused.clear()
		var all: Array[Node] = tree.get_nodes_in_group(GROUP)
		all.append_array(tree.get_nodes_in_group(&"projectiles"))
		for h: Node in all:
			# Run 15 (GG's log, 19:46): a hazard without an `exempt` property returned null and bool(null) crashed the time stop
			if h.get(&"exempt") == true or not h.is_physics_processing() or paused.has(h):
				continue
			h.set_physics_process(false)
			paused.append(h)
			n += 1
	else:
		for h: Node in paused:
			if is_instance_valid(h):
				h.set_physics_process(true)
				n += 1
		paused.clear()
	return n


# ---------------------------------------------------------------------------------------------------------------------
class Feather:
	extends Node2D
	const ID: StringName = &"world_desire_feather"
	var vel: Vector2 = Vector2.ZERO
	var life: int = 170
	var age: int = 0
	var damage: int = 1
	var dir: int = 1
	var angle: float = 0.0  ## degrees off the horizontal of the flight, towards +x
	var reflect_damage: int = 16
	var reflect_speed: float = 5.0
	var half: Vector2 = Vector2(7.0, 5.0)
	var owner_node: Node = null  ## Desire
	var data: AttackData = null
	var reflected: bool = false
	var credited: bool = false  ## Run 03 B2: its perfect parry already cracked her shield (Events.parried), so arriving it does not crack it again
	var active: bool = true
	var exempt: bool = false
	var hits: int = 0
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	var _marked: Array[Hurtbox] = []
	var _pos: Vector2 = Vector2.ZERO

	static func spawn(tree: SceneTree, at: Vector2, facing: int, deg: float, speed: float, life_f: int, dmg: int, from: Node) -> Feather:
		var f: Feather = Feather.new()
		f.dir = facing
		f.angle = deg
		f.vel = Vector2(float(facing) * cos(deg_to_rad(deg)), sin(deg_to_rad(deg))) * speed
		f.life = life_f
		f.damage = dmg
		f.owner_node = from
		f._pos = at
		var j: Dictionary = (DesireMoves.attack_json(&"fan").get("feathers", {}) as Dictionary)
		f.reflect_damage = int(F2Tunables.get_f(&"desire_reflect_damage", float(j.get("reflect_damage", 16))))
		f.reflect_speed = float(j.get("reflect_speed_px_f", 5.0))
		var hf: Array = j.get("half", [7, 5])
		f.half = Vector2(float(hf[0]), float(hf[1]))
		f.data = DesireMoves.build(&"fan")
		f.data.id = &"desire_feather"
		f.data.damage = dmg
		f.data.hit_rects = [] as Array[Rect2]
		FxSpawner.fx_root(tree).add_child(f)
		f.global_position = at.round()
		return f

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		sprite.name = "Sprite"
		sprite.add_to_group(LightRoom.EMISSIVE_GROUP)
		_set_art()
		add_child(sprite)

	## The art for the flight now: the pre-rendered angle row nearest the heading (flip_h for the other way), the pivot at the quill's tip.
	func _set_art() -> void:
		var vis_dir: int = 1 if vel.x >= 0.0 else -1
		var deg: float = rad_to_deg(atan2(vel.y, absf(vel.x)))
		var anim: StringName = FxSpawner.configure(sprite, ID, vis_dir, deg)
		if anim != &"":
			sprite.play(anim)

	func rect() -> Rect2:
		return Rect2(global_position - half, half * 2.0)

	func _physics_process(_delta: float) -> void:
		if not active:
			return
		if not is_instance_valid(owner_node):
			despawn()
			return
		age += 1
		_pos += vel
		global_position = _pos.round()
		if reflected:
			var d: Node = owner_node
			if d != null and is_instance_valid(d) and d.has_method(&"body_rect"):
				var br: Rect2 = d.call(&"body_rect") as Rect2
				# Run 15: a parried feather follows her (she may have moved since the parry): the reward always lands
				var want: Vector2 = (br.get_center() - _pos).normalized() * reflect_speed
				vel = vel.lerp(want, 0.25)
				if rect().intersects(br):
					d.call(&"take_reflect", reflect_damage, global_position, self)
					despawn()
					return
		elif _hit_hero(get_tree()):
			hits += 1
			if active and not reflected:  # a plain hit (a parry turns it round or destroys it: then it is not plain)
				FxSpawner.spawn_in(get_tree(), &"world_desire_smite_hit", global_position, dir, 0.0)
				despawn()
				return
		if age >= life or _in_wall():
			despawn()

	func _in_wall() -> bool:
		var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
		q.position = global_position
		q.collision_mask = Actor.L_WORLD
		return not get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()

	func _hit_hero(tree: SceneTree) -> bool:
		var landed: bool = false
		var r: Rect2 = rect()
		if owner_node != null and owner_node.get("fan_landed") == true:
			return false  # one blow of the fan has landed: its other feathers pass through (the hero has no i-frames in a stagger)
		for n: Node in tree.get_nodes_in_group(Hurtbox.GROUP):
			var hb: Hurtbox = n as Hurtbox
			if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb) or not hb.is_inside_tree():
				continue
			var hr: Rect2 = hb.global_rect()
			if not r.intersects(hr):
				continue
			_marked.append(hb)
			var info: HitInfo = HitInfo.from_attack(data, owner_node, dir, global_position, BossRunner.hitstop_frames(), &"enemy")
			info.damage = damage
			info.kind = &"gold"
			info.parryable = true
			info.projectile = self
			info.source_pos = global_position - vel * 3.0
			info.knockback = Vector2(float(dir) * 150.0, -60.0)
			var o: Rect2 = r.intersection(hr)
			info.contact = (o.position + o.size * 0.5).round()
			if hb.receive(info):
				landed = true
				if owner_node != null and owner_node.get("fan_landed") != null:
					owner_node.set("fan_landed", true)
		return landed

	## A perfect parry (hero combat calls this): the feather turns, glows white-hot and flies back at her.
	func on_parried(_by: Node) -> void:
		if reflected or not active:
			return
		reflected = true
		age = 0  # Run 15: a fresh life for the way back (Run 14's slower feathers ran out of life before reaching her)
		life = maxi(life, 240)
		_marked.clear()
		var to: Vector2 = Vector2(-vel.x, -0.2 * absf(vel.x))
		if owner_node != null and is_instance_valid(owner_node) and owner_node.has_method(&"body_rect"):
			var br: Rect2 = owner_node.call(&"body_rect") as Rect2
			to = br.get_center() - global_position
		vel = to.normalized() * reflect_speed
		_set_art()
		sprite.self_modulate = Color(2.2, 2.0, 1.4)  # white-hot: it is the hero's now

	## A late parry (or a block) destroys it.
	func block(_by: Node = null) -> void:
		FxSpawner.spawn_in(get_tree(), &"hit_impact_steel", global_position, dir, 0.0)
		despawn()

	func despawn() -> void:
		active = false
		queue_free()


# ---------------------------------------------------------------------------------------------------------------------
class Pillar:
	extends Node2D
	var tell_f: int = 36
	var hold_f: int = 26
	var half: float = 15.0
	var height: float = 230.0
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var erupted: bool = false
	var hits: int = 0
	var exempt: bool = false
	var ids: StringName = &"world_desire_pillar"
	var sprite: AnimatedSprite2D = null
	var _marked: Array[Hurtbox] = []

	static func spawn(tree: SceneTree, floor_pos: Vector2, from: Node, dmg: int, tell: int, hold: int, half_w: float, h: float, sheet: StringName = &"world_desire_pillar") -> Pillar:
		var p: Pillar = Pillar.new()
		p.owner_node = from
		p.damage = dmg
		p.tell_f = tell
		p.hold_f = hold
		p.half = half_w
		p.height = h
		p.ids = sheet
		FxSpawner.fx_root(tree).add_child(p)
		p.global_position = floor_pos.round()
		return p

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)

	## The column's rect now (global): the whole height above the floor point, `half` each side.
	func rect() -> Rect2:
		return Rect2(global_position.x - half, global_position.y - height, half * 2.0, height)

	func _physics_process(_delta: float) -> void:
		if not is_instance_valid(owner_node):
			queue_free()
			return
		age += 1
		if age % 2 == 0:
			queue_redraw()
		if age >= tell_f and not erupted:
			erupted = true
			sprite = AnimatedSprite2D.new()
			var anim: StringName = FxSpawner.configure(sprite, DesireHazards.sheet(ids), 1, 0.0)
			sprite.add_to_group(LightRoom.EMISSIVE_GROUP)
			add_child(sprite)
			if anim != &"":
				sprite.play(anim)
				sprite.animation_finished.connect(despawn)
			Events.camera_shake.emit(2, 8)
		if erupted and age - tell_f <= hold_f:
			if DesireHazards.hit_hero(get_tree(), rect(), owner_node, damage, global_position, Vector2(0.0, -160.0), _marked):
				hits += 1
		if erupted and age - tell_f > hold_f + 40:
			despawn()

	func despawn() -> void:
		queue_free()

	## The tell: a dithered ring on the floor that closes in on the spot as the column nears (whole pixels, danger red on its rim: red = dodge).
	func _draw() -> void:
		if erupted:
			return
		var k: float = float(age) / float(maxi(1, tell_f))
		var rx: int = int(lerpf(half + 12.0, half - 2.0, k))
		var flick: bool = (age / 3) % 2 == 0
		for dx: int in range(-rx, rx + 1):
			var edge: bool = absi(dx) >= rx - 2
			if edge or (dx + (1 if flick else 0)) % 2 == 0:
				draw_rect(Rect2(dx, -3, 1, 1), Color("ff3b2f") if edge and flick else Color("5a1e2e"))
				draw_rect(Rect2(dx, -2, 1, 1), Color("5a1e2e"))
				draw_rect(Rect2(dx, -1, 1, 1), Color("23202b"))


# ---------------------------------------------------------------------------------------------------------------------
class Sigil:
	extends Node2D
	var half: float = 17.0
	var tell_f: int = 54
	var damage: int = 1
	var owner_node: Node = null
	var armed: bool = false  ## true once time runs again: only then does the countdown start
	var arm_age: int = 0
	var burst: Pillar = null
	var burst_done: bool = false  ## the column has gone up (it cannot go up twice)
	var exempt: bool = true  ## it appears while time is stopped
	var age: int = 0
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()

	static func spawn(tree: SceneTree, floor_pos: Vector2, from: Node, dmg: int, tell: int, half_w: float) -> Sigil:
		var s: Sigil = Sigil.new()
		s.owner_node = from
		s.damage = dmg
		s.tell_f = tell
		s.half = half_w
		FxSpawner.fx_root(tree).add_child(s)
		s.global_position = floor_pos.round()
		return s

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		var anim: StringName = FxSpawner.configure(sprite, DesireHazards.sheet(&"world_desire_sigil"), 1, 0.0)
		sprite.add_to_group(LightRoom.EMISSIVE_GROUP)
		add_child(sprite)
		if anim != &"":
			sprite.play(anim)

	## Time runs again: the countdown starts.
	func arm() -> void:
		armed = true

	func _physics_process(_delta: float) -> void:
		age += 1
		if not armed:
			return
		arm_age += 1
		# the clock glows red in the last third (the dodge tell)
		sprite.self_modulate = Color(2.4, 0.9, 0.7) if arm_age > tell_f * 2 / 3 and (arm_age / 3) % 2 == 0 else Color(1.9, 1.7, 1.2)
		# Night 02 B5: a freed `burst` reads back as null, so "burst == null" alone made the sigil burst AGAIN every 34 frames, for ever
		# (found by the fight bot). `burst_done` says it has gone off once.
		if arm_age >= tell_f and not burst_done:
			burst_done = true
			burst = Pillar.spawn(get_tree(), global_position, owner_node, damage, 0, 14, half, 230.0, &"world_desire_sigil_burst")
			sprite.visible = false
		if burst_done and (burst == null or not is_instance_valid(burst)):
			queue_free()

	func despawn() -> void:
		if burst != null and is_instance_valid(burst):
			burst.queue_free()
		queue_free()


# ---------------------------------------------------------------------------------------------------------------------
class SunPulse:
	extends Node2D
	const ID: StringName = &"world_desire_sunburst"
	const CENTRE_UP: float = 22.0  ## the burst's centre is this far above the floor point
	const HOLD_F: int = 12  ## frames the pulse hurts after it bursts
	var tell_f: int = 34
	var half: float = 26.0
	var height: float = 46.0
	var damage: int = 1
	var owner_node: Node = null
	var age: int = 0
	var erupted: bool = false
	var hits: int = 0
	var exempt: bool = false
	var sprite: AnimatedSprite2D = null
	var _marked: Array[Hurtbox] = []

	static func spawn(tree: SceneTree, floor_pos: Vector2, from: Node, dmg: int, tell: int, half_w: float, h: float) -> SunPulse:
		var p: SunPulse = SunPulse.new()
		p.owner_node = from
		p.damage = dmg
		p.tell_f = tell
		p.half = half_w
		p.height = h
		FxSpawner.fx_root(tree).add_child(p)
		p.global_position = floor_pos.round()
		return p

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)

	## The pulse's rect now (global): `half` each side of its x, `height` up from the floor point.
	func rect() -> Rect2:
		return Rect2(global_position.x - half, global_position.y - height, half * 2.0, height)

	func _physics_process(_delta: float) -> void:
		if not is_instance_valid(owner_node):
			queue_free()
			return
		age += 1
		if age % 2 == 0:
			queue_redraw()
		if age >= tell_f and not erupted:
			erupted = true
			sprite = AnimatedSprite2D.new()
			var anim: StringName = FxSpawner.configure(sprite, DesireHazards.sheet(ID), 1, 0.0)
			sprite.position = Vector2(0.0, -CENTRE_UP)
			sprite.add_to_group(LightRoom.EMISSIVE_GROUP)
			add_child(sprite)
			if anim != &"":
				sprite.play(anim)
				sprite.animation_finished.connect(despawn)
		if erupted and age - tell_f <= HOLD_F:
			if DesireHazards.hit_hero(get_tree(), rect(), owner_node, damage, global_position, Vector2(0.0, -150.0), _marked):
				hits += 1
		if erupted and age - tell_f > HOLD_F + 30:
			despawn()

	func despawn() -> void:
		queue_free()

	## The tell: a flat bar of dithered light on the floor that narrows to the pulse's width as it nears (red rim: dodge it).
	func _draw() -> void:
		if erupted:
			return
		var k: float = float(age) / float(maxi(1, tell_f))
		var rx: int = int(lerpf(half + 10.0, half - 4.0, k))
		var flick: bool = (age / 3) % 2 == 0
		for dx: int in range(-rx, rx + 1):
			var edge: bool = absi(dx) >= rx - 2
			if edge or (dx + (1 if flick else 0)) % 2 == 0:
				var red: bool = DesireHazards.red_sheets
				draw_rect(Rect2(dx, -3, 1, 1), Color("ff3b2f") if edge and flick else (Color("9a1d3c") if red else Color("ffc934")))
				draw_rect(Rect2(dx, -2, 1, 1), Color("5a1e2e") if red else Color("e08a14"))
				draw_rect(Rect2(dx, -1, 1, 1), Color("23202b") if red else Color("8a4410"))
