class_name DesireShot
extends Node2D
## Run 18 lane A: ONE projectile system for Desire in all three phases (brief: "Curving shots"; docs/design/DESIRE_FIGHT.md section 0).
## Every shot is animated: a spawn flare (pixelfx `hit_spark`, data/fx_picks.json row r18a_shot_flare), a pixel trail behind it while it flies,
## and a death pop (pixelfx `world_desire_smite_hit_red` / `world_desire_smite_hit` for gold; row r18a_shot_pop). No static icons.
## The homing caps are hard rules, each an F2 FINALE row and a test (tests/r18_a_shots_test.gd):
##   - turn rate at most SHOT TURN (deg/s), never over 90;
##   - homing stops at least SHOT HOMING STOP (s, never under 0.4) before the shot could reach him at its speed;
##   - a homing shot flies at most SHOT SPEED x RUN (never over 0.7) of his run speed: he can always outrun or outturn it.
## On-screen caps: SHOTS P1 (8) and SHOTS P3 (12): `can_spawn(tree, phase)` says no when the cap is reached.
## Gold means parry (a parried gold shot flies back at Desire for damage); crimson-magenta means dodge (or cut it, if `cuttable`).

const GROUP: StringName = &"desire_shots"
const FLARE_FX: StringName = &"hit_spark"
const POP_RED: StringName = &"world_desire_smite_hit_red"
const POP_GOLD: StringName = &"world_desire_smite_hit"
const FEATHER_FX: StringName = &"world_desire_feather"
const TAB: String = "FINALE"
const TRAIL_N: int = 7

const GOLD: Color = Color(1.9, 1.45, 0.55, 1.0)
const GOLD_MID: Color = Color("e0a33a")
const GOLD_LO: Color = Color("8a5a1e")
const RED_HOT: Color = Color(1.7, 0.32, 0.7, 1.0)
const RED_MID: Color = Color("c02a5a")
const RED_LO: Color = Color("5a1e2e")
const IVORY: Color = Color("f8f2e0")
## Run 19 A (brief: crimson = dodge, gold = parry, PALE VIOLET = cut it with the sword): the cuttable family
const VIOLET: Color = Color(1.35, 1.15, 1.75, 1.0)
const VIOLET_MID: Color = Color("b9a6e8")
const VIOLET_LO: Color = Color("5c4a8a")
const INK: Color = Color("12081a")  ## the 1 px dark outline round every shot (it reads on any background)
const Z_SHOTS: int = 60  ## above every fighter, wall and effect; only the HUD (a CanvasLayer) is over them
const HURT_SHARE_W: float = 0.75  ## his bullet hurtbox: 75% of his width x 80% of his height = 60% of his body
const HURT_SHARE_H: float = 0.8
static var grazes: int = 0  ## tests

var look: StringName = &"feather"  ## feather, wisp, shard, halo
var gold: bool = false
var vel: Vector2 = Vector2.ZERO
var speed: float = 2.0
var homing_f: int = 0  ## ticks it may steer toward him (0 = it flies straight)
var infernal_x: float = 1.0  ## Run 21 D: R21 INFERNAL speed factor, applied on its first tick (after the pattern set its fields)
var orbit_f: int = 0  ## ticks it circles its owner before it flies (the Wisps)
var orbit_a: float = 0.0
var orbit_r: float = 26.0
var spin: float = 0.0  ## the Rose: radians a tick it turns round `centre` while it widens at `speed`
var centre: Vector2 = Vector2.ZERO
var radius: float = 0.0
var life: int = 240
var age: int = 0
var damage: int = 1
var reflect_damage: int = 14
var cuttable: bool = false
var on_cut: Callable = Callable()  ## called when his blow cuts it (Hungry Eyes give mana)
var gravity: float = 0.0  ## px a tick a tick (the Ichor Spit's globs arc)
var land_y: float = INF  ## a glob that reaches this y becomes a puddle
var puddle_f: int = 0  ## ticks the puddle stays (it hurts while it does)
var puddle_w: float = 12.0
var burst_n: int = 0  ## Run 19 A, the Ichor Mortar: a glob that lands bursts into this many small shots (no puddle)
var half: Vector2 = Vector2(5.0, 5.0)
var owner_node: Node2D = null
var reflected: bool = false
var active: bool = true
var exempt: bool = false
var homing_stopped_at: int = -1  ## tests: the tick its steering ended (and why: the clock or the 0.4 s rule)
var max_turn_seen: float = 0.0  ## tests: the largest turn in one tick, in degrees
var data: AttackData = null
var hurtbox: Hurtbox = null
var sprite: AnimatedSprite2D = null
var _pos: Vector2 = Vector2.ZERO
var _trail: Array[Vector2] = []
var _marked: Array[Hurtbox] = []
static var spawned: int = 0  ## tests
var grazed: bool = false
var curve: float = 0.0  ## Run 19 A: radians a tick its heading turns (a pinwheel: the Halo Burst), until it returns
var drag: float = 1.0  ## its speed is multiplied by this each tick (it slows into the turn back)
var return_at: int = -1  ## the age it turns and flies straight back to its owner's chest (the Halo Burst)
var return_speed: float = 2.6
var returning: bool = false
var dart_speed: float = 0.0  ## Run 19 A: when its steering ends it stops, flashes for DART_TELL ticks, then darts straight at where he is
var dart_t: int = -1  ## ticks into the dart's tell (-1: not yet)
const DART_TELL: int = 30  ## the brief: no tell under 30 ticks
var salvo: int = 0  ## shots of one salvo (a Volley's fan) share it: once one lands, the others pass through him (one hit a salvo)
static var _salvo_landed: Dictionary = {}
static var _salvo_n: int = 0


static func new_salvo() -> int:
	_salvo_n += 1
	if _salvo_landed.size() > 64:
		_salvo_landed.clear()
	return _salvo_n


static func register_f2() -> void:
	DesireInfernal.register_f2()
	F2Tunables.add_number(TAB, &"shot_turn_deg_s", "SHOT TURN (deg/s)", "Run 18: the most a curving shot of Desire's turns in a second (the brief's cap: 90)", 10.0, 90.0, 5.0, 80.0)
	F2Tunables.add_number(TAB, &"shot_home_stop_s", "SHOT HOMING STOP (s)", "Run 18: a curving shot stops steering this long before it could reach you (never under 0.4)", 0.4, 1.5, 0.05, 0.5)
	F2Tunables.add_number(TAB, &"shot_speed_x_run", "SHOT SPEED x RUN", "Run 18: a curving shot's top speed as a share of your run speed (never over 0.7)", 0.2, 0.7, 0.05, 0.6)
	F2Tunables.add_number(TAB, &"shots_p1", "SHOTS ON SCREEN P1", "Run 19: the most of Desire's shots alive at once in the Hall (the brief's budget: 10)", 2.0, 10.0, 1.0, 10.0)
	F2Tunables.add_number(TAB, &"shots_p2", "SHOTS ON SCREEN P2", "Run 19: the most of Desire's shots alive at once in the Cloister (the brief's budget: 12)", 2.0, 12.0, 1.0, 12.0)
	F2Tunables.add_number(TAB, &"shots_p3", "SHOTS ON SCREEN P3", "Run 19: the most of Desire's shots alive at once in the Fall (the brief's budget: 16)", 2.0, 16.0, 1.0, 16.0)
	F2Tunables.add_toggle(TAB, &"r20_crisp_feathers", "CRISP FEATHERS", "Run 20: Desire's feathers are drawn quills with a dark outline (crisp at 1x). Off: Run 18's pixelfx feather sheet (soft at 1x)", true)
	F2Tunables.add_toggle(TAB, &"r19_graze", "GRAZE", "Run 19: a shot of Desire's that passes within GRAZE (px) of you without hitting gives GRAZE MANA and a small spark (mana = momentum)", true)
	F2Tunables.add_number(TAB, &"r19_graze_px", "GRAZE (px)", "Run 19: how close a near miss must pass (outside your bullet hurtbox)", 2.0, 16.0, 1.0, 7.0)
	F2Tunables.add_number(TAB, &"r19_graze_mana", "GRAZE MANA", "Run 19: the mana one graze gives", 0.0, 20.0, 0.5, 3.0)


static func turn_cap_deg_s() -> float:
	if DesireInfernal.on():  # Run 21 D (GG: Calamity/Infernum intensity): the 90 cap lifted
		return DesireInfernal.f("turn_deg_s", 150.0)
	return minf(90.0, F2Tunables.get_f(&"shot_turn_deg_s", 80.0))


static func home_stop_s() -> float:
	if DesireInfernal.on():
		return DesireInfernal.f("home_stop_s", 0.25)
	return maxf(0.4, F2Tunables.get_f(&"shot_home_stop_s", 0.5))


static func speed_cap_px_t(hero: Node) -> float:
	var run: float = 150.0
	if hero != null and is_instance_valid(hero) and hero.has_method(&"run_speed"):
		run = float(hero.call(&"run_speed"))
	if DesireInfernal.on():
		return DesireInfernal.f("speed_x_run", 1.0) * run / 60.0
	return minf(0.7, F2Tunables.get_f(&"shot_speed_x_run", 0.6)) * run / 60.0


static func cap(phase: int) -> int:
	if DesireInfernal.on():
		return int(float(_cap20(phase)) * DesireInfernal.f("shots_cap_x", 1.5))
	return _cap20(phase)


static func _cap20(phase: int) -> int:
	if phase >= 3:
		return mini(16, int(F2Tunables.get_f(&"shots_p3", 16.0)))
	if phase == 2:
		return mini(12, int(F2Tunables.get_f(&"shots_p2", 12.0)))
	return mini(10, int(F2Tunables.get_f(&"shots_p1", 10.0)))


static func alive(tree: SceneTree) -> int:
	var n: int = 0
	for s: Node in tree.get_nodes_in_group(GROUP):
		if (s as DesireShot).active:
			n += 1
	return n


static func can_spawn(tree: SceneTree, phase: int, count: int = 1) -> bool:
	return alive(tree) + count <= cap(phase)


static func clear_all(tree: SceneTree) -> void:
	for s: Node in tree.get_nodes_in_group(GROUP):
		(s as DesireShot).pop(false)


## A shot leaves `at` with velocity `v` (px a tick). Returns null when the phase's cap is full (the pattern skips that one).
static func fire(tree: SceneTree, from: Node2D, at: Vector2, v: Vector2, kind_look: StringName, is_gold: bool, phase: int) -> DesireShot:
	if not can_spawn(tree, phase):
		return null
	var s: DesireShot = DesireShot.new()
	s.owner_node = from
	s.look = kind_look
	s.gold = is_gold
	s.infernal_x = DesireInfernal.speed_x(is_gold)
	s.vel = v
	s.speed = v.length()
	s._pos = at
	s.data = AttackData.new()
	s.data.id = &"desire_shot"
	s.data.damage = 1
	FxSpawner.fx_root(tree).add_child(s)
	s.global_position = at.round()
	spawned += 1
	var fl: AnimatedSprite2D = FxSpawner.spawn_in(tree, FLARE_FX, at.round(), 1, 0.0)
	if fl != null:
		fl.self_modulate = GOLD if is_gold else RED_HOT
		fl.z_index = 2
	return s


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(DesireHazards.GROUP)
	z_as_relative = false
	z_index = Z_SHOTS  # Run 19 A: shots draw above everything but the HUD
	if look == &"feather" and FxSpawner.has_fx(FEATHER_FX) and not F2Tunables.get_b(&"r20_crisp_feathers", true):
		sprite = AnimatedSprite2D.new()
		sprite.add_to_group(LightRoom.EMISSIVE_GROUP)
		sprite.material = outline_material()  # Run 19 A: the 1 px dark outline on the feather sheet too
		add_child(sprite)
		_set_art()
	_ensure_cut_box()


## Run 19 A: the patterns set `cuttable` AFTER fire() (which adds the shot: _ready has run by then), so the box his blade cuts is made on
## the first tick it is wanted, not only in _ready (Run 18's Wisps never had one).
func _ensure_cut_box() -> void:
	if cuttable and hurtbox == null:
		hurtbox = Hurtbox.new()
		hurtbox.team = &"enemy"
		hurtbox.rect = Rect2(-half - Vector2(3.0, 3.0), (half + Vector2(3.0, 3.0)) * 2.0)
		hurtbox.actor = self
		hurtbox.on_hit = _on_cut
		add_child(hurtbox)


func _set_art() -> void:
	if sprite == null:
		return
	var vis_dir: int = 1 if vel.x >= 0.0 else -1
	var deg: float = rad_to_deg(atan2(vel.y, absf(vel.x))) if vel.length() > 0.01 else 0.0
	var anim: StringName = FxSpawner.configure(sprite, FEATHER_FX, vis_dir, deg)
	if anim != &"":
		sprite.play(anim)
	sprite.self_modulate = (Color(2.0, 2.0, 2.0, 1.0) if reflected else (Color(1.25, 1.1, 0.8, 1.0) if gold else (Color(1.2, 1.05, 1.6, 1.0) if cuttable else Color(1.6, 0.4, 0.85, 1.0))))


static var _outline_mat: ShaderMaterial = null


static func outline_material() -> ShaderMaterial:
	if _outline_mat == null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = load("res://game/bosses/shot_outline.gdshader") as Shader
	return _outline_mat


func rect() -> Rect2:
	return Rect2(global_position - half, half * 2.0)


func hero_node() -> Node2D:
	if owner_node != null and is_instance_valid(owner_node):
		var h: Variant = owner_node.get(&"hero")
		if h is Node2D and is_instance_valid(h):
			return h as Node2D
	return null


func _physics_process(_delta: float) -> void:
	if not active:
		return
	if cuttable and hurtbox == null:
		_ensure_cut_box()
	if owner_node == null or not is_instance_valid(owner_node):
		pop(false)
		return
	age += 1
	if age == 1 and infernal_x != 1.0:  # Run 21 D: R21 INFERNAL, faster crimson shots
		vel *= infernal_x
		speed *= infernal_x
		dart_speed *= infernal_x
		return_speed *= infernal_x
	var before: Vector2 = vel
	if orbit_f > 0:
		orbit_f -= 1
		orbit_a += 0.09
		var c: Vector2 = owner_node.global_position + Vector2(0.0, -56.0)
		_pos = c + Vector2(cos(orbit_a), sin(orbit_a)) * orbit_r
		if orbit_f == 0:  # it leaves the orbit along its circle, then steers
			vel = Vector2(-sin(orbit_a), cos(orbit_a)) * speed
		before = vel
	elif spin != 0.0:
		orbit_a += spin
		radius += speed
		_pos = centre + Vector2(cos(orbit_a), sin(orbit_a)) * radius
	else:
		if homing_f > 0 and not reflected:
			_steer()
			if homing_f == 0 and dart_speed > 0.0:
				dart_t = 0  # its chase is over: it stops and flashes before the dart
		if dart_t >= 0 and not reflected:
			dart_t += 1
			if dart_t < DART_TELL:
				vel = vel * 0.6
			elif dart_t == DART_TELL:
				var hn: Node2D = hero_node()
				var aim_at: Vector2 = (hn.global_position + Vector2(0.0, -22.0)) if hn != null else _pos + vel
				vel = (aim_at - _pos).normalized() * dart_speed
				life = age + 120
				dart_t = 9999
		if return_at >= 0 and age >= return_at and not returning and not reflected:
			returning = true  # it flies straight back to its owner (never steering at him)
			var home: Vector2 = owner_node.global_position + Vector2(0.0, -64.0)
			vel = (home - _pos).normalized() * return_speed if home.distance_to(_pos) > 1.0 else Vector2.ZERO
			curve = 0.0
			drag = 1.0
			life = age + int(home.distance_to(_pos) / maxf(0.5, return_speed)) * 2 + 4  # Run 19 balance: through its chest and out the far side
		if curve != 0.0:
			vel = vel.rotated(curve)
		if drag != 1.0:
			vel *= drag
		vel.y += gravity
		_pos += vel
		if look == &"glob" and _pos.y >= land_y and burst_n > 0:  # Run 19 A: the Mortar's lob bursts into a small upward fan
			_pos.y = land_y
			var sv: int = DesireShot.new_salvo()  # Run 19 balance (the Mortar hit 9 times in 7): one burst = one hit at most
			for i: int in burst_n:  # Run 19 balance (75-91%): a small, steep spray that rises ~16 px and falls back inside the lob's column
				var a: float = deg_to_rad(-90.0 + (float(i) - float(burst_n - 1) * 0.5) * 22.0)
				var b: DesireShot = DesireShot.fire(get_tree(), owner_node, _pos + Vector2(0.0, -5.0), Vector2.from_angle(a) * 1.4, &"spark", false, 2)
				if b != null:
					b.gravity = 0.06
					b.life = 44
					b.half = Vector2(3.0, 3.0)
					b.salvo = sv
			pop(true)
			return
		if look == &"glob" and _pos.y >= land_y:  # it splashes: a short-lived crimson puddle on the floor
			_pos.y = land_y
			vel = Vector2.ZERO
			gravity = 0.0
			look = &"puddle"
			half = Vector2(puddle_w, 3.0)
			life = age + puddle_f
			_marked.clear()
			_trail.clear()
			var sp: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), POP_RED, _pos.round() + Vector2(0.0, -4.0), 1, 0.0)
			if sp != null:
				sp.z_index = -1
	if reflected:
		_return_to_owner()
		if not active:
			return
	global_position = _pos.round()
	if before.length() > 0.01 and vel.length() > 0.01:
		max_turn_seen = maxf(max_turn_seen, rad_to_deg(absf(before.angle_to(vel))))
	_trail.push_front(global_position)
	if _trail.size() > TRAIL_N:
		_trail.pop_back()
	if sprite != null and age % 6 == 0:
		_set_art()
	queue_redraw()
	if not reflected and _hit_hero():
		return
	if age >= life or (age > 20 and not _on_view(48.0)) or (look != &"halo" and look != &"puddle" and look != &"glob" and orbit_f == 0 and spin == 0.0 and _in_wall()):
		pop(true)


## Steering under the caps: at most turn_cap_deg_s() a second, at most speed_cap_px_t(); it stops for good when he is closer than the
## distance it covers in home_stop_s() (it cannot hunt the last 0.4 s: a step aside always beats it).
func _steer() -> void:
	homing_f -= 1
	var h: Node2D = hero_node()
	if h == null:
		homing_f = 0
		return
	var cap_v: float = speed_cap_px_t(h)
	speed = minf(speed, cap_v)
	var to: Vector2 = (h.global_position + Vector2(0.0, -22.0)) - _pos
	if to.length() <= speed * 60.0 * home_stop_s() + half.x:
		homing_f = 0
		homing_stopped_at = age
		vel = vel.normalized() * speed
		return
	var max_t: float = deg_to_rad(turn_cap_deg_s() / 60.0)
	var cur: float = vel.angle() if vel.length() > 0.01 else to.angle()
	var want: float = to.angle()
	var d: float = clampf(wrapf(want - cur, -PI, PI), -max_t, max_t)
	vel = Vector2.from_angle(cur + d) * speed
	if homing_f == 0:
		homing_stopped_at = age


func _return_to_owner() -> void:
	var br: Rect2 = owner_node.call(&"body_rect") as Rect2 if owner_node.has_method(&"body_rect") else Rect2(owner_node.global_position, Vector2.ONE)
	vel = vel.lerp((br.get_center() - _pos).normalized() * 6.0, 0.3)
	if rect().intersects(br):
		if owner_node.has_method(&"take_reflect"):
			owner_node.call(&"take_reflect", reflect_damage, global_position, self)
		pop(true)


func _on_view(pad: float) -> bool:
	var cam: Camera2D = get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam == null:
		return true
	var c: Vector2 = cam.get_screen_center_position()
	return Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0)).grow(pad).has_point(_pos)


func _in_wall() -> bool:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.position = global_position
	q.collision_mask = Actor.L_WORLD
	return not get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


func _hit_hero() -> bool:
	if salvo != 0 and _salvo_landed.has(salvo):
		return false
	var r: Rect2 = rect()
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = bullet_rect(hb.global_rect())
		if not r.intersects(hr):
			if not grazed and F2Tunables.get_b(&"r19_graze", true) and r.intersects(hr.grow(F2Tunables.get_f(&"r19_graze_px", 7.0))):
				_graze(hb)
			continue
		_marked.append(hb)
		var info: HitInfo = HitInfo.from_attack(data, owner_node, 1 if vel.x >= 0.0 else -1, global_position, BossRunner.hitstop_frames(), &"enemy")
		info.damage = damage
		info.kind = &"gold" if gold else &"red"
		info.parryable = gold
		info.projectile = self
		info.source_pos = global_position - vel * 3.0
		info.knockback = Vector2((1.0 if vel.x >= 0.0 else -1.0) * 150.0, -60.0)
		var o: Rect2 = r.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		if hb.receive(info):
			if salvo != 0 and not reflected:
				_salvo_landed[salvo] = true
			if not reflected and active:
				pop(true)
			return true
	return false


## Run 19 A (brief: "the hero's bullet hurtbox is about 60% of his body"): his body box shrunk round its middle (his sprite stays whole).
static func bullet_rect(body: Rect2) -> Rect2:
	var sz: Vector2 = Vector2(body.size.x * HURT_SHARE_W, body.size.y * HURT_SHARE_H)
	return Rect2(body.get_center() - sz * 0.5, sz)


## A near miss: a little mana and a small spark where it passed (once a shot; never while he is hit or invulnerable).
func _graze(hb: Hurtbox) -> void:
	var h: Hero = hb.actor as Hero
	if h == null or h.invulnerable or h.state == &"stagger" or h.state == &"hurt":
		return
	grazed = true
	grazes += 1
	h.combat.gain_mana(F2Tunables.get_f(&"r19_graze_mana", 3.0))
	var sp: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), FLARE_FX, global_position.lerp(hb.global_rect().get_center(), 0.5).round(), 1, 0.0)
	if sp != null:
		sp.self_modulate = Color(1.3, 1.3, 1.6, 1.0)  # a pale spark (not gold: gold is the parry)
		sp.z_as_relative = false
		sp.z_index = Z_SHOTS + 1


## A gold shot parried (hero combat calls this): it turns white-hot and flies back into Desire for `reflect_damage`.
func on_parried(_by: Node) -> void:
	if reflected or not active or not gold:
		return
	reflected = true
	homing_f = 0
	orbit_f = 0
	spin = 0.0
	age = 0
	life = 240
	_marked.clear()
	_set_art()


func block(_by: Node) -> void:
	pop(true)


## Cut by his blow (the Wisps): one hit and it pops.
func _on_cut(_info: HitInfo) -> bool:
	if not active:
		return false
	if on_cut.is_valid():
		on_cut.call()
	pop(true)
	return true


func pop(show: bool) -> void:
	if not active:
		return
	active = false
	if hurtbox != null:
		hurtbox.enabled = false
	if show and is_inside_tree():
		var sp: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), POP_GOLD if gold or reflected else POP_RED, global_position, 1, 0.0)
		if sp != null:
			sp.z_index = 2
	queue_free()


func despawn() -> void:
	pop(false)


var _buf: Array = []  ## [Rect2, Color] of this frame's drawing, so the outline goes under all of it


func _px(r: Rect2, c: Color) -> void:
	_buf.append([r, c])


## Run 19 A: every shot is drawn into a buffer, then a 1 px INK outline round the union, then the shot over it.
## Run 20 B (the lane check: the Fall's frame p95 over 20 ms with crisp feathers): the steady looks (no per-tick flicker) are drawn once
## per look, colour and heading (32 headings) into a texture with their INK outline, then stamped; the trail is drawn on its own.
const CACHED_LOOKS: Array[StringName] = [&"feather", &"lance", &"needle", &"shard", &"spark", &"crescent"]
static var _shape_cache: Dictionary = {}
var _baking: bool = false


func _cache_key() -> String:
	var violet: bool = cuttable and not gold and not reflected
	var ai: int = 0
	if look in [&"feather", &"lance", &"needle", &"crescent"]:
		ai = posmod(roundi(vel.angle() / TAU * 32.0), 32) if vel.length() > 0.01 else 0
	return "%s|%d|%d|%d|%d" % [look, int(gold), int(reflected), int(violet), ai]


func _bake(key: String) -> Array:
	var keep: Vector2 = vel
	if look in [&"feather", &"lance", &"needle", &"crescent"] and vel.length() > 0.01:
		var ai: int = int(key.get_slice("|", 4))
		vel = Vector2.from_angle(TAU * float(ai) / 32.0) * keep.length()
	_buf.clear()
	_baking = true
	_draw_shape()
	_baking = false
	vel = keep
	var occ: Dictionary = {}
	var lo_v: Vector2i = Vector2i(9999, 9999)
	var hi_v: Vector2i = Vector2i(-9999, -9999)
	for e: Array in _buf:
		var r: Rect2 = e[0] as Rect2
		for y: int in range(int(r.position.y), int(r.end.y)):
			for x: int in range(int(r.position.x), int(r.end.x)):
				occ[Vector2i(x, y)] = e[1]
				lo_v = Vector2i(mini(lo_v.x, x - 1), mini(lo_v.y, y - 1))
				hi_v = Vector2i(maxi(hi_v.x, x + 1), maxi(hi_v.y, y + 1))
	if occ.is_empty():
		return [null, Vector2.ZERO]
	var img: Image = Image.create(hi_v.x - lo_v.x + 1, hi_v.y - lo_v.y + 1, false, Image.FORMAT_RGBAH)
	img.fill(Color(0, 0, 0, 0))
	for k: Vector2i in occ:
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = k + o
			if not occ.has(q):
				img.set_pixel(q.x - lo_v.x, q.y - lo_v.y, INK)
	for e: Array in _buf:
		var r2: Rect2 = e[0] as Rect2
		for y2: int in range(int(r2.position.y), int(r2.end.y)):
			for x2: int in range(int(r2.position.x), int(r2.end.x)):
				img.set_pixel(x2 - lo_v.x, y2 - lo_v.y, e[1] as Color)
	var out: Array = [ImageTexture.create_from_image(img), Vector2(lo_v)]
	if _shape_cache.size() > 600:
		_shape_cache.clear()
	_shape_cache[key] = out
	return out


func _draw() -> void:
	if look in CACHED_LOOKS and sprite == null and dart_t < 0:
		var key: String = _cache_key()
		var hit: Array = _shape_cache[key] as Array if _shape_cache.has(key) else _bake(key)
		var mid_c: Color = IVORY if reflected else (GOLD_MID if gold else (VIOLET_MID if cuttable else RED_MID))
		var lo_c: Color = GOLD_LO if gold or reflected else (VIOLET_LO if cuttable else RED_LO)
		for i: int in range(1, mini(4, _trail.size())):
			var p: Vector2 = (_trail[i] - global_position).round()
			draw_rect(Rect2(p + Vector2(-2, -2), Vector2(4, 4)), INK)
			draw_rect(Rect2(p + Vector2(-1, -1), Vector2(2, 2)), mid_c if i <= 2 else lo_c)
		if hit[0] != null:
			draw_texture(hit[0] as ImageTexture, hit[1] as Vector2)
		return
	_buf.clear()
	_draw_shape()
	var occ: Dictionary = {}
	for e: Array in _buf:
		var r: Rect2 = e[0] as Rect2
		for y: int in range(int(r.position.y), int(r.end.y)):
			for x: int in range(int(r.position.x), int(r.end.x)):
				occ[Vector2i(x, y)] = true
	for k: Vector2i in occ:
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = k + o
			if not occ.has(q):
				draw_rect(Rect2(Vector2(q), Vector2.ONE), INK)
	for e: Array in _buf:
		draw_rect(e[0] as Rect2, e[1] as Color)


func _draw_shape() -> void:
	var violet: bool = cuttable and not gold and not reflected
	if dart_t >= 0 and dart_t < DART_TELL and (dart_t / 2) % 2 == 0:
		_px(Rect2(-2, -2, 4, 4), IVORY)  # the dart's tell: it flashes white where it hangs
	var hot: Color = IVORY if reflected else (GOLD if gold else (VIOLET if violet else RED_HOT))
	var mid: Color = IVORY if reflected else (GOLD_MID if gold else (VIOLET_MID if violet else RED_MID))
	var lo: Color = GOLD_LO if gold or reflected else (VIOLET_LO if violet else RED_LO)
	# the trail: its last positions, thinning to one dim pixel (whole pixels, no alpha)
	for i: int in range(1, 0 if _baking else _trail.size()):
		var p: Vector2 = _trail[i] - global_position
		var c: Color = mid if i <= 2 else lo
		if i <= 3:
			_px(Rect2(p + Vector2(-1, -1), Vector2(2, 2)), c)  # Run 19 A: no sparse single-pixel tail (a row of dots reads as a dotted line)
	match look:
		&"glob":
			_px(Rect2(-3, -3, 6, 6), mid)
			_px(Rect2(-2, -4, 4, 8), mid)
			_px(Rect2(-2, -2, 2, 2), hot)
		&"puddle":
			# a flat pool of ichor that bubbles and shrinks in its last ticks (it hurts while it stands)
			var left: int = life - age
			var hw: int = int(half.x) if left > 12 else int(half.x * float(left) / 12.0)
			_px(Rect2(-hw, -2, hw * 2, 3), lo)
			_px(Rect2(-hw + 2, -2, maxi(0, hw * 2 - 4), 1), mid)
			if (age / 6) % 3 == 0:
				_px(Rect2(((age * 7) % maxi(1, hw * 2)) - hw, -3, 1, 1), hot)
		&"wisp":
			# a crimson (or pale violet) eye, 10 px: a ragged flame of a body, a bright core, a pale iris and a dark slit pupil that looks where
			# it flies (Run 19 A, the B1 critic: "too small and dim at 1x")
			var f: int = (age / 4) % 2
			_px(Rect2(-4, -5 - f, 8, 11 + f), lo)
			_px(Rect2(-5, -4, 10, 8), mid)
			_px(Rect2(-4, -3, 8, 6), hot)
			var look_dir: Vector2 = (vel.normalized() if vel.length() > 0.01 else Vector2.RIGHT).round()
			_px(Rect2(Vector2(-2, -2) + look_dir, Vector2(4, 4)), IVORY)
			_px(Rect2(Vector2(-1, -2) + look_dir * 2.0, Vector2(2, 4)), RED_LO)
		&"shard":
			# a pane of rose-window glass: a thin diamond, light on one edge
			for y: int in range(-6, 7):  # Run 19 A: 7 x 13 (it was 5 x 11)
				var hw: int = 3 - absi(y) / 3
				for x: int in range(-hw, hw + 1):
					_px(Rect2(x, y, 1, 1), hot if x == -hw and absi(y) <= 3 else (lo if x == hw else mid))  # Run 20 B (audit: the panes bloomed into soft blobs at 1x): one hot edge pixel column
			_px(Rect2(-1, -2, 1, 4), IVORY)
		&"lance":
			# Run 19 A, Ethereal Lances: a long thin needle of light along its flight, a bright tip
			var dv: Vector2 = vel.normalized() if vel.length() > 0.01 else Vector2.RIGHT
			# Run 20 B (the audit: "the lances are thin streaks, soft at 1x"): a 3 px body behind the tip, 1 px at the tail and the point
			var ln: Vector2 = dv.orthogonal()
			for k: int in range(-10, 9):
				if k >= -5 and k <= 5:
					_px(Rect2((dv * float(k) + ln).round(), Vector2.ONE), mid if k > -3 else lo)
					_px(Rect2((dv * float(k) - ln).round(), Vector2.ONE), mid if k > -3 else lo)
				_px(Rect2((dv * float(k)).round(), Vector2.ONE), hot if k >= 3 else (mid if k >= -5 else lo))
			_px(Rect2((dv * 9.0).round(), Vector2.ONE), IVORY)
			_px(Rect2((dv * 8.0).round(), Vector2.ONE), IVORY)
		&"crescent":
			# Run 19 A, the Scythe: a low crescent of wing-edge skimming the deck, its horns forward
			var dirx: int = 1 if vel.x >= 0.0 else -1
			for k: int in range(-11, 12):
				var hgt: int = 5 - absi(k) / 3
				var xk: int = k * dirx
				var bend: int = absi(k) / 4
				_px(Rect2(xk - dirx * bend, -hgt, 1, hgt * 2), mid if absi(k) < 9 else hot)
			_px(Rect2(dirx * 10, -1, 2, 2), IVORY)
		&"needle":
			# Run 19 A, Bone Needles: a short pale-bone spine, a crimson tip
			var dn: Vector2 = vel.normalized() if vel.length() > 0.01 else Vector2.RIGHT
			for k: int in range(-4, 4):
				_px(Rect2((dn * float(k)).round(), Vector2.ONE), mid if k < 2 else hot)
		&"moth":
			# Run 19 A, the Moth Swarm: a moth 12 px across, its wings beating (pale violet: cut it), a bright body
			var up: bool = (age / 4) % 2 == 0
			_px(Rect2(-1, -3, 3, 7), lo)
			if up:
				_px(Rect2(-6, -5, 5, 4), mid)
				_px(Rect2(2, -5, 5, 4), mid)
				_px(Rect2(-5, -4, 2, 2), hot)
				_px(Rect2(4, -4, 2, 2), hot)
			else:
				_px(Rect2(-6, 1, 5, 4), mid)
				_px(Rect2(2, 1, 5, 4), mid)
				_px(Rect2(-5, 2, 2, 2), hot)
				_px(Rect2(4, 2, 2, 2), hot)
			_px(Rect2(0, -2, 1, 3), IVORY)
		&"soul":
			# Run 19 A, Candle Souls: a candle flame 8 x 12 that drifts after him (pale violet: cut it), a white-hot heart
			var fl: int = (age / 5) % 2
			_px(Rect2(-4, -2, 8, 6), lo)
			_px(Rect2(-3, -6 - fl, 6, 9 + fl), mid)
			_px(Rect2(-1, -9 - fl, 2, 4), hot)
			_px(Rect2(-2, -2, 4, 4), hot)
			_px(Rect2(-1, -1, 2, 2), IVORY)
		&"spark":
			# Run 19 A, the Halo Burst / the Mortar's burst: a piece of halo 9 px across, a white core in a bright ring
			_px(Rect2(-4, -2, 9, 5), mid)
			_px(Rect2(-2, -4, 5, 9), mid)
			_px(Rect2(-2, -2, 5, 5), hot)
			_px(Rect2(-1, -1, 3, 3), IVORY)
		&"halo":
			# its halo as a wheel: a ring 7 px across that turns (a bright arc runs round it)
			for i: int in 16:
				var a: float = TAU * float(i) / 16.0
				var q: Vector2 = (Vector2(cos(a), sin(a)) * 7.0).round()
				var lit: bool = ((i + age / 2) % 16) < 5
				_px(Rect2(q, Vector2.ONE), hot if lit else mid)
			_px(Rect2(-1, -1, 2, 2), lo)
		_:
			if sprite == null:
				# Run 20 B (the attack audit: "the feathers are soft red smears at 1x"): a crisp drawn quill along its flight, 15 px: a pale
				# shaft, a two-tone vane that is widest behind the middle, a hot tip; the 1 px INK outline goes round it all
				var fd: Vector2 = vel.normalized() if vel.length() > 0.01 else Vector2.RIGHT
				var nrm: Vector2 = fd.orthogonal()
				for k: int in range(-7, 8):
					var hw: int = 0 if k >= 6 or k <= -7 else (2 if k <= 1 and k >= -4 else 1)
					var base: Vector2 = fd * float(k)
					for w: int in range(-hw, hw + 1):
						var q: Vector2 = (base + nrm * float(w)).round()
						_px(Rect2(q, Vector2.ONE), lo if absi(w) == 2 else mid)
					_px(Rect2(base.round(), Vector2.ONE), hot if k >= 3 else (IVORY if k >= -2 else mid))
				_px(Rect2((fd * 7.0).round(), Vector2.ONE), IVORY)
