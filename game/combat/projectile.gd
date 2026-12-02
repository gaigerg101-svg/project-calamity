class_name Projectile
extends Node2D
## A pooled projectile that sweeps its path every tick (kickoff 11.2: shape-cast, never teleport through).
## Two kinds share one pool:
##   * enemy / turret shots (spawn): "gold" = pale gold glint, PARRYABLE (reflected back when the hero parries it);
##     "red" = dodge it (a parry does not work, i-frames and jumps do). Drawn from 1-px squares in palette colours.
##   * the hero's shots (spawn_hero): an arrow or a bolt from an AttackData (speed, gravity, pierce, close-range
##     damage, impact effect). Drawn by a looping pixelfx sprite whose angle row follows the flight direction
##     (pre-rendered rows, flip_h only: never a rotation).
## Never parented to the shooter: the pool lives in /World/Effects (FxSpawner.fx_root).
## The Rampart Sigil blocks anything in group "projectiles" / "projectile" through block(by) (or reflect / despawn).

const COLORS: Dictionary[StringName, Array] = {
	&"gold": [Color(2.2, 2.0, 1.1), Color(1.0, 0.78, 0.2), Color(1.0, 1.0, 0.9)],  ## body (HDR), rim, core
	## dodge tell: danger_red body (#ff3b2f) with skin_shade (#7a3f48) rim and white core: no Ferrum ramp step
	## (night doc 4.2: crimson means Ferrum only, red means dodge)
	&"red": [Color(1.0, 0.23, 0.18), Color("7a3f48"), Color("f8f2e0")],
	&"reflected": [Color(2.4, 2.2, 1.4), Color(1.0, 0.78, 0.2), Color(1.0, 1.0, 1.0)],
}
const LIFE_F: int = 360
const REFLECT_TRAIL_PX: int = 46  ## Run 12 C2: the streak behind a parried shot
const IMPACT_FX: StringName = &"hit_impact_steel"  ## neutral steel: blows from enemies and shots are not any school's colour
const ANGLE_BUCKET_DEG: float = 5.0  ## the sprite row is re-picked when the flight direction moves this much
static var _pool: Array = []  ## untyped on purpose: a freed scene leaves freed instances in here

var kind: StringName = &"gold"
var team: StringName = &"enemy"
var tier_carry: bool = false  ## Run 23 A: this shot carries the tier-up colour (TierCarry)
var vel: Vector2 = Vector2(-2.0, 0.0)  ## px per frame
var gravity: float = 0.0  ## px per frame per frame (hero arrows: a slight arc)
var damage: int = 1
var half: float = 3.0
var active: bool = false
var origin_node: Node = null
var age: int = 0
var parried_count: int = 0
var hits: int = 0
var data: AttackData = null  ## the hero's move that fired it (null for enemy shots)
var last_hit_fx: StringName = &""  ## Run 21 C: the burst its last body hit spawned (tests)
var facing: int = 1
var pierce_left: int = 0
var ignore_world: bool = false  ## Run 07 B: the full-length beam goes through walls (hero_combat _fire_beam sets it; every spawn clears it)
var riposte: bool = false  ## fired inside the riposte window: the damage already includes the bonus
## Day 01 review (C2 item 13): a gold shot made to be parried back (the Golem's chunks, night doc 13): without the Brooch a parry
## sends it straight back instead of breaking it. Whoever spawns the shot sets it after spawn(); every spawn clears it.
var always_reflect: bool = false
var crit: bool = false  ## Day 01 C2: fired while every hit is a crit (Open Vial): the damage already includes the crit bonus
var life_f: int = LIFE_F
## Run 03 A4: the tier-4 Arcanum bolt splits in two where it ends (range, a wall or a hit). The two halves do not split again.
const SPLIT_DEG: float = 26.0
const SPLIT_LIFE_F: int = 18
static var splits_spawned: int = 0  ## halves spawned so far (tests)
var split_child: bool = false
var start_pos: Vector2 = Vector2.ZERO
var bounces_left: int = 0  ## Run 10 C3 (RICOCHET): a hero arrow turns off this many walls before it ends
var split_on_hit: bool = false  ## Run 10 C3 (SPLIT PLASMA): the first body hit splits the shot in two (the halves fly on)
var light_color: Color = Color(0, 0, 0, 0)  ## Run 10 contract 4: a hero bolt / arrow glows (group light_sources while active; lane E lights it)
var light_energy: float = 0.0
var light_radius_px: int = 0
var on_hit: Callable  ## (info: HitInfo, victim: Hurtbox, point: Vector2) -> void
var hit_log: Array[Dictionary] = []  ## {victim, damage, dist, frame}: what it hit (tests, the DPS bot)

## Run 05 lane C (C2): how this shot flies (ProjectileMotion: the magic bolt's swoop, the missiles' homing), its sound kind, its flight-sound player and the
## chain (a hit rule: after its first hit the shot jumps to up to `chain_left` more bodies, one hop every `_chain_gap_f` ticks).
var motion: ProjectileMotion = null
var snd_kind: StringName = &""
var _flight: AudioStreamPlayer = null
var chain_left: int = 0
var chain_hops: Array[Vector2] = []  ## the bodies the chain struck (centres), in order (tests)
var chain_links_laid: int = 0  ## lightning link sprites spawned so far (tests)
var _is_chain: bool = false
var _chain_wait: int = 0
var _chain_gap_f: int = 5
var _chain_reach: float = 96.0
var _chain_falloff: float = 0.75
var _chain_last: Vector2 = Vector2.ZERO

var _pass: Array[Hurtbox] = []
var _pos: Vector2 = Vector2.ZERO  ## the exact position; the node sits on its whole-pixel rounding
var _sprite: AnimatedSprite2D = null
var _anim_key: String = ""


static func spawn(tree: SceneTree, k: StringName, pos: Vector2, v: Vector2, dmg: int, from: Node) -> Projectile:
	var p: Projectile = _take(tree)
	p.kind = k
	p.team = &"enemy"
	p.vel = v
	p.gravity = 0.0
	p.damage = dmg
	p.half = 3.0
	p.origin_node = from
	p.data = null
	p.life_f = LIFE_F
	p.pierce_left = 0
	p.ignore_world = false  # Run 07 B
	p.bounces_left = 0
	p.bounces = 0
	p.split_child = false  # a pooled half used to keep this and never split again
	p.split_on_hit = false
	p.riposte = false
	p.on_hit = Callable()
	p.tier_carry = false
	p._begin(pos)
	p._show_sprite(false)
	return p


## The hero's shot from a move: leaves `pos` along the move's direction at its speed, mirrored by `face`.
static func spawn_hero(tree: SceneTree, d: AttackData, pos: Vector2, face: int, from: Node, mult: float, hit_cb: Callable) -> Projectile:
	var chain: bool = false
	if d.type == &"arcanum" and d.projectile_id == &"arcanum_laser" and d.beam_len_px <= 0.0 and d.id != &"proj_chain":
		# Run 05 C2: the magic bolt can turn into the missile volley or the chain bolt (the F2 PROJ lab row; the upgrade paths pick it from tier 4)
		var variant: int = ProjectileMotion.magic_variant()
		if variant == 1:
			return ProjectileMotion.fire_volley(tree, d, pos, face, from, mult, hit_cb)
		if variant == 2:
			d = ProjectileMotion.chain_move(d)
			chain = true
	var p: Projectile = _take(tree)
	p.kind = &"hero"
	p.team = &"hero"
	var dir: Vector2 = d.projectile_dir()
	p.vel = Vector2(dir.x * float(face), dir.y) * d.projectile_speed_px_f
	p.gravity = d.projectile_gravity
	p.damage = maxi(1, roundi(float(d.damage) * mult))
	p.half = d.projectile_half
	p.origin_node = from
	p.data = d
	p.facing = face
	p.life_f = d.projectile_life_f
	p.pierce_left = d.projectile_pierce
	p.ignore_world = false  # Run 07 B
	p.bounces_left = 0
	p.bounces = 0
	p.split_on_hit = false
	p.riposte = mult > 1.0
	p.crit = false
	p.on_hit = hit_cb
	var fresh: Array[Hurtbox] = []
	p._pass = fresh  # Run 10 C3: a burst may have shared its list with others; a reused shot never clears someone else's
	p._begin(pos)
	p._set_light(d)
	p._show_sprite(d.projectile_id != &"")  # a beam's damage sweep has no sprite of its own (the ray segments are drawn by HeroCombat)
	p.tier_carry = TierCarry.carrying(d.type)  # Run 23 A: a shot of the 3 after a tier-up carries its colour
	p._refresh_sprite()
	p._setup_run05(d, from, pos, Vector2(dir.x * float(face), dir.y), chain)
	# the muzzle can sit inside a wall (the archer pressed against it): a ray from inside a solid reports nothing,
	# so look from the body to the muzzle first and never let the shot reach a hurtbox behind the wall
	var body: Vector2 = Vector2((from as Node2D).global_position.x, pos.y) if from is Node2D else pos
	var wall: Variant = p._muzzle_wall(body, pos)
	if wall != null:
		p._impact_on_wall(wall as Vector2)
	return p


static func _take(tree: SceneTree) -> Projectile:
	var live: Array = []
	for q_var: Variant in _pool:
		if is_instance_valid(q_var):  # drop the ones a freed scene took with it
			live.append(q_var)
	_pool = live
	for q_var: Variant in _pool:
		var q: Projectile = q_var as Projectile
		if not q.active and q.is_inside_tree():
			return q
	var p: Projectile = Projectile.new()
	_pool.append(p)
	FxSpawner.fx_root(tree).add_child(p)
	return p


static func active_count() -> int:
	var n: int = 0
	for q_var: Variant in _pool:
		if is_instance_valid(q_var) and (q_var as Projectile).active:
			n += 1
	return n


## Active shots of a team (tests).
static func active_of(team_name: StringName) -> Array[Projectile]:
	var out: Array[Projectile] = []
	for q_var: Variant in _pool:
		if is_instance_valid(q_var) and (q_var as Projectile).active and (q_var as Projectile).team == team_name:
			out.append(q_var as Projectile)
	return out


static func clear_pool() -> void:
	_pool.clear()


func _begin(pos: Vector2) -> void:
	tier_carry = false  # Run 23 A: a pooled shot never passes the carry on (spawn_hero sets it after this)
	age = 0
	hits = 0
	parried_count = 0
	always_reflect = false
	_pass.clear()
	hit_log.clear()
	motion = null
	snd_kind = &""
	chain_left = 0
	chain_hops.clear()
	chain_links_laid = 0
	_is_chain = false
	_chain_wait = 0
	_pos = pos
	start_pos = pos
	global_position = pos.round()
	_clip_on = false  # Run 11 A1: a pooled shot starts unclipped (HeroCombat turns the trail clip on for its straight shots)
	clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	active = true
	visible = true
	z_index = 0  # a pooled shot that was reflected drew behind him
	set_physics_process(true)
	queue_redraw()


func _ready() -> void:
	add_to_group(&"projectiles")
	add_to_group(&"projectile")


func _physics_process(_delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(origin_node):  # (a freed node reads == null in Godot 4, so `origin_node != null and ...` never fired; is_instance_valid(null) is false and the assignment is harmless)
		origin_node = null  # Run 38 P0: the shooter was freed mid-flight (room change, a test's lab): a typed call on a freed node is a SCRIPT ERROR
	age += 1
	var life: int = life_f
	if age > life:
		_split(_pos)
		despawn()
		return
	if _chain_wait > 0:  # the chain: the bolt is spent, the lightning is hopping to the next body
		_chain_wait -= 1
		if _chain_wait == 0:
			_chain_hop()
		return
	if motion != null:
		motion.step(self)
	vel.y += gravity
	var from: Vector2 = _pos
	var to: Vector2 = from + vel
	var wall: Variant = _hit_world(from, to)
	if wall != null and bounces_left > 0 and _bounce(from, wall as Vector2):
		return
	if wall != null:
		_impact_on_wall((wall as Vector2).round() if data != null else to.round())
		return
	var swept: Rect2 = Rect2(from - Vector2(half, half), Vector2(half, half) * 2.0).merge(Rect2(to - Vector2(half, half), Vector2(half, half) * 2.0))
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == team or _pass.has(hb) or not hb.is_inside_tree():
			continue
		var rect: Rect2 = hb.global_rect()
		var reach_to: Vector2 = to
		if data != null and data.beam_len_px > 0.0:
			# Night 02 A4: a beam crosses its whole length in two ticks, so the bounding box of its path (a big square for a diagonal beam) would hit
			# bodies that are nowhere near the line: test the thick segment itself, and take the contact where the line first enters the body
			var t_in: float = _segment_enter(from, to, rect.grow(half))
			if t_in < 0.0:
				continue
			reach_to = from + (to - from) * t_in
		elif not swept.intersects(rect):
			continue
		if data != null:
			if _hero_hit(hb, rect, from, reach_to):
				return
			continue
		var info: HitInfo = HitInfo.new()
		info.attacker = origin_node
		info.projectile = self
		info.damage = damage
		info.team = team
		info.kind = kind
		info.parryable = kind == &"gold"
		info.source_pos = from
		info.contact = to.round()
		info.knockback = Vector2(signf(vel.x) * 160.0, -120.0)
		# R55D begin: lane D (Run 55, RULES R5): the knock stops at an edge (R55AttackSets.edge_stop: SnowEnemies.edge_knock for a shot too)
		R55AttackSets.edge_stop(hb, info)
		# R55D end
		var parried_before: int = parried_count
		if hb.receive(info):
			if parried_count > parried_before:
				return  # parried: on_parried() turned it around, it keeps flying (now the hero's)
			hits += 1
			FxSpawner.spawn_in(get_tree(), IMPACT_FX, to.round(), 1 if vel.x >= 0.0 else -1, 0.0)
			despawn()
			return
		_pass.append(hb)  # i-frames: it flies on through this body
	_pos = to
	global_position = _pos.round()
	if data != null:
		_refresh_sprite()
		if _clip_on:
			queue_redraw()  # Run 11 A1: the trail mask follows the shot
	elif age % 2 == 0:
		queue_redraw()


## Where (0..1 along from -> to) the segment first enters `r`, or -1 when it misses it (the slab test; a segment that starts inside gives 0).
func _segment_enter(a: Vector2, b: Vector2, r: Rect2) -> float:
	var t0: float = 0.0
	var t1: float = 1.0
	var d: Vector2 = b - a
	for axis: int in 2:
		var lo: float = r.position[axis]
		var hi: float = r.end[axis]
		if absf(d[axis]) < 0.00001:
			if a[axis] < lo or a[axis] > hi:
				return -1.0
		else:
			var u1: float = (lo - a[axis]) / d[axis]
			var u2: float = (hi - a[axis]) / d[axis]
			t0 = maxf(t0, minf(u1, u2))
			t1 = minf(t1, maxf(u1, u2))
			if t0 > t1:
				return -1.0
	return t0


## One hit of the hero's shot on `hb`. Returns true when the shot is spent (it despawned).
func _hero_hit(hb: Hurtbox, rect: Rect2, from: Vector2, to: Vector2) -> bool:
	var contact: Vector2 = Vector2(clampf(to.x, rect.position.x, rect.end.x), clampf(to.y, rect.position.y, rect.end.y)).round()
	var dist: float = start_pos.distance_to(contact)
	var dmg: int = damage
	if data.close_range_px > 0.0 and dist < data.close_range_px:
		dmg = maxi(1, roundi(float(damage) * data.close_mult))  # point blank is weak
	var marked: bool = team == &"hero" and SkillMods.marked(hb.actor, data)
	if marked:
		dmg *= 2  # Run 10 C3 HUNTER MARK
	var t: TuningData = origin_node.get(&"tuning") as TuningData if origin_node != null else null
	var info: HitInfo = HitInfo.from_attack(data, origin_node, facing, from, 0, &"hero")
	info.damage = dmg
	info.projectile = self
	info.kind = &"arrow"
	info.contact = contact
	info.knockback = Vector2(signf(vel.x) * absf(data.knockback_px_s.x), data.knockback_px_s.y)
	info.riposte = riposte
	info.crit = info.crit or crit or marked
	Impact.prepare(info, data, t, float(dmg))  # Run 04B B1: the shot's tier fills the freeze, the stun and the shake
	if not Impact.enabled():
		info.shake_px = mini(info.shake_px, 2)  # Run 03: a shot shakes at most 2 px (the tiers set their own)
	if not hb.receive(info):
		_pass.append(hb)  # i-frames: it flies on through this body
		return false
	hits += 1
	if _is_chain:
		chain_hops.append(hb.global_rect().get_center())
	hit_log.append({"victim": hb.actor, "damage": dmg, "dist": dist, "frame": age, "id": data.id})
	Impact.land(get_tree(), info, hb, null, false)  # the target freezes; the shooter does not (the shot left long ago)
	var ang: float = rad_to_deg(atan2(vel.y, absf(vel.x)))
	var hit_fx: StringName = HitVariety.pick(data.impact_id(), data) if team == &"hero" else data.impact_id()  # Run 21 C: R21 HIT VARIETY
	if team == &"hero":
		hit_fx = HitVariety.blocked_look(hit_fx, info)  # Run 23 A: a guarded front shows a steel spark
	last_hit_fx = hit_fx
	FxSpawner.spawn_in(get_tree(), hit_fx, contact, 1 if vel.x >= 0.0 else -1, ang)
	Impact.play_hit(get_tree(), info, data)
	ProjectileMotion.play_impact(get_tree(), snd_kind)
	if on_hit.is_valid():
		on_hit.call(info, hb, contact)
	Events.hit_landed.emit(origin_node, hb.actor, contact, dmg)
	if split_on_hit and not split_child:
		split_on_hit = false
		_pass.append(hb)
		_split(contact, true)
	if chain_left > 0 and _chain_begin(hb, contact):
		return true  # not despawned: the chain keeps the node until its last hop
	if pierce_left > 0:
		pierce_left -= 1
		_pass.append(hb)
		return false
	_pos = contact
	global_position = contact
	_split(contact)
	despawn()
	return true


## The hero parried a gold shot: it turns around and flies back as the hero's (faster, hits the shooter).
func on_parried(_by: Node) -> void:
	if _clip_on:
		set_trail_clip(false)  # turned round: the trail mask of its first flight no longer applies
	parried_count += 1
	kind = &"reflected"
	z_index = -1  # Run 12 C2: it can cross him on its way to the aim: behind him, never over his body
	team = &"hero"
	vel = Vector2(-signf(vel.x) * (absf(vel.x) + 1.0), 0.0)
	damage = 4
	_pass.clear()
	age = 0
	queue_redraw()


## Day 01 C2, A1 Mirror-Tongue Brooch: the parried shot flies back AT its shooter (aimed, not just reversed). Returns the new
## flight direction (zero when the shooter is gone: then it is reversed like a plain parry).
func reflect_at(by: Node) -> Vector2:
	var shooter: Node2D = origin_node as Node2D
	on_parried(by)
	if shooter == null or not is_instance_valid(shooter):
		return vel.normalized()
	var aim: Vector2 = shooter.global_position + Vector2(0.0, -16.0) - _pos
	if aim.length() < 1.0:
		return vel.normalized()
	vel = aim.normalized() * vel.length()
	queue_redraw()
	return vel.normalized()


## The Rampart Sigil ram stops a shot that touches the dashing hero.
func block(_by: Node = null) -> void:
	despawn()


## A shot sent back by something other than a parry (a reflecting ward): same as a parry for gold and red shots.
func reflect(by: Node = null) -> void:
	if team != &"hero":
		on_parried(by)


## Run 10 contract 4 (R10_CONTRACTS.md): a drawn hero bolt or arrow is a glow source while it flies (a beam's sweep has no sprite: the Beam glows).
const LIGHTS: Dictionary = {&"arcanum": ["arcanum", 0.8, 24], &"sagitta": ["sagitta", 0.6, 18]}  ## the owner's ramp (art/palette.json, its 3rd step), energy, radius


func _set_light(d: AttackData) -> void:
	var l: Array = LIGHTS.get(d.type, []) if d != null and d.projectile_id != &"" else []
	if l.is_empty():
		light_energy = 0.0
		if is_in_group(&"light_sources"):
			remove_from_group(&"light_sources")
		return
	var rp: Array[Color] = PaperDoll.ramp(String(l[0]))
	light_color = rp[mini(2, rp.size() - 1)] if not rp.is_empty() else Color.WHITE
	light_energy = float(l[1])
	light_radius_px = int(l[2])
	add_to_group(&"light_sources")


func despawn() -> void:
	if is_in_group(&"light_sources"):
		remove_from_group(&"light_sources")
	active = false
	visible = false
	set_physics_process(false)
	_chain_wait = 0
	ProjectileMotion.stop_flight(self, snd_kind)  # the flight loop ends with the shot
	if _sprite != null:
		_sprite.stop()


## The first solid point on the path (a Vector2), or null. A ray along the centre line gives the exact face; the hero's shots
## also sweep a box of their own size (kickoff: shape-cast each tick), so a corner the centre line misses still stops them.
func _hit_world(from: Vector2, to: Vector2) -> Variant:
	if ignore_world:  # Run 07 B
		return null
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var dir: Vector2 = vel.normalized()
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to + dir * half, Actor.L_WORLD)
	var r: Dictionary = space.intersect_ray(q)
	if not r.is_empty():
		return r["position"]
	if data == null:
		return null
	var sq: PhysicsShapeQueryParameters2D = _box_query(from)
	sq.motion = to - from
	var c: PackedFloat32Array = space.cast_motion(sq)
	if c.size() >= 2 and c[1] < 1.0:
		return from + (to - from) * c[1] + dir * half
	return null


## The muzzle check of a hero shot: a wall between the body and the muzzle (a ray from the body centre at muzzle height), or the
## muzzle box already inside a solid. Returns the point to play the impact at, or null.
func _muzzle_wall(body: Vector2, muzzle: Vector2) -> Variant:
	if not is_inside_tree():
		return null
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if body.distance_to(muzzle) > 0.5:
		var r: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(body, muzzle, Actor.L_WORLD))
		if not r.is_empty():
			return r["position"]
	if not space.intersect_shape(_box_query(muzzle), 1).is_empty():
		return muzzle
	return null


func _box_query(at: Vector2) -> PhysicsShapeQueryParameters2D:
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = Vector2(half, half) * 2.0
	var sq: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	sq.shape = box
	sq.transform = Transform2D(0.0, at)  # pixel-ok: a physics query, nothing drawn is rotated
	sq.collision_mask = Actor.L_WORLD
	return sq


## The shot ended on a solid: the impact effect at that point, then it goes back to the pool.
func _impact_on_wall(at: Vector2) -> void:
	var fid: StringName = data.impact_id() if data != null else IMPACT_FX
	if data != null:
		ProjectileMotion.play_impact(get_tree(), snd_kind)
	FxSpawner.spawn_in(get_tree(), fid, at.round(), 1 if vel.x >= 0.0 else -1, 0.0)
	_pos = at
	global_position = at.round()
	_split(at - vel.normalized() * 4.0)
	despawn()


## Run 03 A4: two halves of the bolt leave `at`, SPLIT_DEG either side of its flight, each with half the damage and a short life. They carry the
## bodies the bolt already passed, so a hit body is not hit twice. Only the hero's Arcanum bolt at tier 4 and up (F2 SPLIT BOLTS).
func _split(at: Vector2, force: bool = false) -> void:
	if split_child or data == null or team != &"hero":
		return
	if not force and (data.type != &"arcanum" or data.projectile_id != &"arcanum_laser" or not WeaponTiers.split_bolts()):
		return
	for sgn: float in [-1.0, 1.0]:
		var c: Projectile = Projectile.spawn_hero(get_tree(), data, at, facing, origin_node, 1.0, on_hit)
		if c == null:
			continue
		c.split_child = true
		c.vel = vel.rotated(deg_to_rad(SPLIT_DEG) * sgn)
		c.damage = maxi(1, ceili(float(damage) * 0.5))
		c.life_f = SPLIT_LIFE_F
		c.pierce_left = 0
		c._pass = _pass.duplicate()
		c._anim_key = ""
		c._refresh_sprite()
		splits_spawned += 1


## Run 10 C3 (RICOCHET): the shot turns off the wall it met (the wall's own normal), once per bounce left. False = no normal found (it ends).
func _bounce(from: Vector2, at: Vector2) -> bool:
	var dir: Vector2 = vel.normalized()
	var r: Dictionary = get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, at + dir * (half + 4.0), Actor.L_WORLD))
	if r.is_empty():
		return false
	var nrm: Vector2 = r["normal"] as Vector2
	if nrm.length() < 0.5:
		return false
	bounces_left -= 1
	bounces += 1
	vel = vel.bounce(nrm)
	if absf(vel.x) > 0.01:
		facing = 1 if vel.x > 0.0 else -1
	_pos = (r["position"] as Vector2) + nrm * (half + 1.0)
	global_position = _pos.round()
	FxSpawner.spawn_in(get_tree(), data.impact_id() if data != null else IMPACT_FX, (r["position"] as Vector2).round(), 1 if vel.x >= 0.0 else -1, 0.0)
	_anim_key = ""
	_refresh_sprite()
	return true


var bounces: int = 0  ## walls this shot turned off (tests)


## The exact (unrounded) position.
func exact_pos() -> Vector2:
	return _pos


## Run 05 C2: what the shot's data row adds (motion, bow drop, the chain, the sound kind). Nothing here runs for an enemy shot.
func _setup_run05(d: AttackData, from: Node, pos: Vector2, dir: Vector2, as_chain: bool) -> void:
	var r: Dictionary = ProjectileMotion.row(d.id)
	if r.has("gravity"):
		gravity = float(r["gravity"])
	if d.beam_len_px <= 0.0:
		motion = ProjectileMotion.for_shot(d, from, pos, dir)
		if motion != null and motion.mode == &"curve":
			vel = motion.path_at(motion.speed) - pos  # the first tick already leaves along the swoop (the sprite is picked from it)
			_anim_key = ""
			_refresh_sprite()
	if as_chain:
		_is_chain = true
		chain_left = UpgradePaths.tier_number(&"arcanum", "chain_jumps", int(r.get("chain_jumps", 2)))
		_chain_gap_f = int(r.get("hop_f", 5))
		_chain_reach = float(r.get("jump_px", 96.0))
		_chain_falloff = float(r.get("falloff", 0.75))
		split_child = true  # the chain bolt does not split
	snd_kind = ProjectileMotion.kind_of(d)
	if d.beam_len_px <= 0.0:
		ProjectileMotion.play_flight(self, snd_kind)


## The chain starts on the first body: the bolt is spent, the node stays (hidden) and hops.
func _chain_begin(hb: Hurtbox, at: Vector2) -> bool:
	_pass.append(hb)
	_chain_last = hb.global_rect().get_center().round()
	_chain_wait = maxi(_chain_gap_f, 1)
	ProjectileMotion.stop_flight(self, snd_kind)  # the bolt's flight loop ends on its first hit; the lightning hops without it
	life_f = maxi(life_f, age + _chain_wait * (chain_left + 1) + 4)
	_pos = at
	global_position = at
	vel = Vector2.ZERO
	if _sprite != null:
		_sprite.visible = false
	return true


## One hop: the nearest body inside the jump reach that the chain has not struck and can see; a link of lightning to it, then the same hit as the bolt's.
func _chain_hop() -> void:
	var best: Hurtbox = null
	var best_d: float = INF
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == team or _pass.has(hb) or not hb.is_inside_tree():
			continue
		var c: Vector2 = hb.global_rect().get_center()
		var dd: float = _chain_last.distance_to(c)
		if dd > _chain_reach or dd >= best_d:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters2D.create(_chain_last, c, Actor.L_WORLD)).is_empty():
			continue  # a wall between the two: lightning does not go through it
		best_d = dd
		best = hb
	if best == null:
		chain_left = 0
		despawn()
		return
	var rect: Rect2 = best.global_rect()
	var contact: Vector2 = rect.get_center().round()
	_chain_links(_chain_last, contact)
	chain_left -= 1
	damage = maxi(1, roundi(float(damage) * _chain_falloff))
	vel = (contact - _chain_last).normalized()
	var from_pt: Vector2 = _chain_last
	_pos = contact
	global_position = contact
	if not _hero_hit(best, rect, from_pt, contact):
		if chain_left > 0:  # the body was in i-frames: look for the next one
			_chain_last = contact
			_chain_wait = maxi(_chain_gap_f, 1)
		else:
			despawn()


## The lightning between two points: 32 px links laid along the true line, each one of the 16 pre-rendered angles (nearest, pixel positions).
func _chain_links(a: Vector2, b: Vector2) -> void:
	var dist: float = a.distance_to(b)
	if dist < 1.0:
		return
	var dir: Vector2 = (b - a) / dist
	var face: int = 1 if dir.x >= 0.0 else -1
	var ang: float = rad_to_deg(atan2(dir.y, absf(dir.x)))
	var n: int = maxi(1, roundi(dist / 32.0))
	for i: int in n:
		if FxSpawner.spawn_in(get_tree(), &"proj_chain_link", (a + dir * (dist * float(i) / float(n))).round(), face, ang) != null:
			chain_links_laid += 1


## Run 11 A1 (critic, b1: "a cyan trail runs BACKWARD from the bow through his face"): a straight hero shot clips its own sprite to the half
## plane ahead of the nock (the start point, TRAIL_BACK_PX behind the muzzle), so the baked trail is never longer than the distance flown.
## CanvasItem.clip_children: the mask is drawn by _draw_trail_mask and never shown; the sprite's pixels are kept or dropped, never blended.
const TRAIL_BACK_PX: float = 4.0
var _clip_on: bool = false
var _clip_from: Vector2 = Vector2.ZERO
var _clip_dir: Vector2 = Vector2.RIGHT


func set_trail_clip(on: bool) -> void:
	_clip_on = on and vel.length() > 0.01
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY if _clip_on else CanvasItem.CLIP_CHILDREN_DISABLED
	if _clip_on:
		_clip_dir = vel.normalized()
		_clip_from = start_pos - _clip_dir * TRAIL_BACK_PX
	queue_redraw()


func _draw_trail_mask() -> void:
	var n: Vector2 = Vector2(-_clip_dir.y, _clip_dir.x)
	var b: Vector2 = _clip_from - global_position
	draw_colored_polygon(PackedVector2Array([b + n * 400.0, b - n * 400.0, b - n * 400.0 + _clip_dir * 900.0, b + n * 400.0 + _clip_dir * 900.0]), Color.WHITE)


func _show_sprite(on: bool) -> void:
	if on and _sprite == null:
		_sprite = AnimatedSprite2D.new()
		_sprite.name = "Sprite"
		add_child(_sprite)
	if _sprite != null:
		_sprite.visible = on
		if not on:
			_sprite.stop()
	_anim_key = ""


## Picks the pre-rendered row closest to the flight direction (flip_h for facing left); re-picks only when it moves 5 degrees.
func _refresh_sprite() -> void:
	if _sprite == null or data == null or data.projectile_id == &"":
		return
	var face: int = 1 if vel.x >= 0.0 else -1
	var rel: float = rad_to_deg(atan2(vel.y, absf(vel.x)))
	var key: String = "%d|%d" % [face, roundi(rel / ANGLE_BUCKET_DEG)]
	if key == _anim_key:
		return
	_anim_key = key
	var anim: StringName = FxSpawner.configure(_sprite, data.projectile_id, face, rel)
	TierCarry.paint(_sprite, tier_carry and team == &"hero", data.type)  # Run 23 A (configure may have set the tier palette)
	if anim != &"":
		var keep: int = _sprite.frame if _sprite.is_playing() else 0
		_sprite.play(anim)
		_sprite.frame = keep % maxi(1, _sprite.sprite_frames.get_frame_count(anim))


func _draw() -> void:
	if data != null:
		if _clip_on:
			_draw_trail_mask()
		return  # the hero's shots are drawn by their sprite
	var c: Array = COLORS.get(kind, COLORS[&"gold"])
	var body: Color = c[0]
	var rim: Color = c[1]
	var core: Color = c[2]
	var flick: bool = (age / 2) % 2 == 0
	if kind == &"reflected" and vel.length() > 0.01:  # Run 12 C2: the sent-back shot streaks along its real direction (white, gold, dithered gold)
		var back: Vector2 = -vel.normalized()
		for i: int in range(3, mini(REFLECT_TRAIL_PX, int(float(age) * vel.length()) + 3)):  # never longer than the way it has flown back
			var p: Vector2 = (back * float(i)).round()
			var tcol: Color = core if i < 14 else rim
			if i >= 32 and (i + int(flick)) % 2 == 0:
				continue
			var half_w: int = 2 if i < 16 else (1 if i < 30 else 0)  # critic b1 "a hair": 5 px wide at the shot, tapering to 1 (reads at 1x)
			var side: Vector2 = Vector2(-back.y, back.x)
			for w: int in range(-half_w, half_w + 1):
				var q: Vector2 = (back * float(i) + side * float(w)).round()
				draw_rect(Rect2(q.x, q.y, 1, 1), core if absi(w) == 0 and i < 22 else tcol if absi(w) < 2 else rim)
	# a 7x7 diamond: rim, body, core (pixel squares only)
	for y: int in range(-3, 4):
		var w: int = 3 - absi(y)
		for x: int in range(-w, w + 1):
			var edge: bool = absi(x) == w
			var col: Color = rim if edge else (core if (x == 0 and y == 0) or (flick and absi(x) + absi(y) == 1) else body)
			draw_rect(Rect2(x, y, 1, 1), col)
	if kind == &"reflected":
		return
	# a short tail behind it, dithered
	var dir: int = -1 if vel.x >= 0.0 else 1
	for i: int in range(1, 6):
		if (i + int(flick)) % 2 == 0:
			draw_rect(Rect2(dir * (3 + i), 0, 1, 1), rim)
