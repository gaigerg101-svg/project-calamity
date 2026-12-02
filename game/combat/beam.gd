class_name Beam
extends Node2D
## Run 10 contract 1 (docs/design/R10_CONTRACTS.md): one straight beam, shared by the magic beam (right click with magic, through walls)
## and the bow laser (a full bow charge, stopped by the first wall). Beam.fire works out how long it is (a fixed length, or to the screen
## edge, cut at the first wall unless it goes through walls), lays pre-rendered 40 / 20 / 10 px pieces end to end at the nearest drawn aim
## (zero-mixel: never rotated, never scaled; the pieces are FxSpawner sprites under /World/Effects), adds the muzzle and end flares, and
## sends ONE damage sweep (a Projectile that crosses the whole length in two ticks, pierces, hits each body once). The Beam node itself is a
## marker in /World/Effects (group &"beams", and &"light_sources" when it glows) that lives life_f physics ticks: Events.beam_fired on its first
## tick, Events.beam_ended when it goes. It pauses while its owner is in hit-stop (Actor.hitstop_f); never Engine.time_scale.

const SEG_PX: float = 40.0
const MIN_PX: float = 24.0

var origin: Vector2 = Vector2.ZERO
var end_point: Vector2 = Vector2.ZERO
var dir: Vector2 = Vector2.RIGHT
var length: float = 0.0
var look_id: StringName = &""
var light_color: Color = Color(0, 0, 0, 0)
var light_energy: float = 0.0
var light_radius_px: int = 0
var spec: BeamSpec = null
var wall: bool = false  ## a wall stopped it
var edge: float = 0.0  ## the distance to the screen edge (+ pad) it was measured against (0 = a fixed length)
var pieces: Array[Dictionary] = []  ## {id, off}: the laid pieces, px along the beam
var face: int = 1
var elev_deg: float = 0.0  ## + up, relative to `face`
var sweep: Projectile = null  ## the damage sweep (null for a look-only beam)
var owner_node: Node2D = null
var sweeps: int = 1  ## damage sweeps sent (a lingering beam sends more)
var ticks: int = 0
var _fired: bool = false


## Fires a beam from `origin` along `dir` (any length; normalised here). Returns the Beam (already in the tree).
static func fire(owner: Node2D, from: Vector2, along: Vector2, s: BeamSpec) -> Beam:
	var tree: SceneTree = owner.get_tree() if owner != null and owner.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	var b: Beam = Beam.new()
	b.name = "Beam"
	b.spec = s
	b.owner_node = owner
	b.origin = from
	b.dir = along.normalized() if along.length() > 0.0001 else Vector2.RIGHT
	b.look_id = s.look_id
	b.light_color = s.light_color
	b.light_energy = s.light_energy
	b.light_radius_px = s.light_radius_px
	b.face = _face_of(owner, b.dir)
	b.elev_deg = rad_to_deg(atan2(-b.dir.y, b.dir.x * float(b.face)))
	if s.snap_rows:
		b.elev_deg = nearest_row(s.look_id, b.elev_deg)
		b.dir = Vector2(cos(deg_to_rad(b.elev_deg)) * float(b.face), -sin(deg_to_rad(b.elev_deg)))
	b._measure(owner)
	b._lay(tree)
	FxSpawner.fx_root(tree).add_child(b)
	b.global_position = from.round()
	b.add_to_group(&"beams")
	if s.light_energy > 0.0:
		b.add_to_group(&"light_sources")
	b._send_sweep(tree)
	if s.shake_px > 0:  # Run 12 C3: through Juice (a big release shakes, scaled by power; spam never)
		Juice.shake(s.shake_px, maxi(1, s.shake_f), s.power, StringName("beam_" + String(s.look_id)))
	if s.power > 0.0:
		Juice.impact_frame(0, s.power, &"beam")
	if s.sfx_layer != &"":
		SoundCues.play_id(tree, s.sfx_layer)
	return b


## The elevation (+ up) of the drawn row of `look` nearest `elev` (a sheet row v points along -v, clockwise on screen).
static func nearest_row(look: StringName, elev: float) -> float:
	var best: float = elev
	var err: float = INF
	for v: Variant in FxSpawner.fx_entry(look).get("angles", []):
		var e: float = -float(v)
		if absf(e - elev) < err:
			err = absf(e - elev)
			best = e
	return best


static func _face_of(owner: Node2D, d: Vector2) -> int:
	if absf(d.x) > 0.001:
		return 1 if d.x > 0.0 else -1
	if owner != null and &"facing" in owner:
		return 1 if int(owner.get(&"facing")) >= 0 else -1
	return 1


## The pieces that lay a beam of `length` px end to end: 40 px pieces, then (exact tail) a 20 and a 10 px piece, so the end is within 5 px of
## `length`; without the exact tail (or without the small sheets) only 40 px pieces, rounded to the nearest whole one. Each {id, off}.
static func pieces_for(base_id: StringName, id20: StringName, id10: StringName, len_px: float, exact: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not exact or id20 == &"" or id10 == &"" or not FxSpawner.has_fx(id20) or not FxSpawner.has_fx(id10):
		for k: int in maxi(1, roundi(len_px / SEG_PX)):
			out.append({"id": base_id, "off": SEG_PX * float(k)})
		return out
	var whole: int = int(len_px / SEG_PX)
	var rem: float = len_px - SEG_PX * float(whole)
	if rem >= 35.0:
		whole += 1
		rem = 0.0
	for k: int in whole:
		out.append({"id": base_id, "off": SEG_PX * float(k)})
	var at: float = SEG_PX * float(whole)
	if rem >= 25.0:
		out.append({"id": id20, "off": at})
		out.append({"id": id10, "off": at + 20.0})
	elif rem >= 15.0:
		out.append({"id": id20, "off": at})
	elif rem >= 5.0:
		out.append({"id": id10, "off": at})
	if out.is_empty():
		out.append({"id": base_id, "off": 0.0})
	return out


## Distance along `d` from `o` to where the ray leaves `r` (the screen); at least MIN_PX.
static func rect_exit(o: Vector2, d: Vector2, r: Rect2) -> float:
	var t: float = INF
	if d.x > 0.001:
		t = minf(t, (r.end.x - o.x) / d.x)
	elif d.x < -0.001:
		t = minf(t, (r.position.x - o.x) / d.x)
	if d.y > 0.001:
		t = minf(t, (r.end.y - o.y) / d.y)
	elif d.y < -0.001:
		t = minf(t, (r.position.y - o.y) / d.y)
	return maxf(t if t < INF else r.size.length(), MIN_PX)


func _measure(owner: Node2D) -> void:
	if spec.max_len_px > 0.0:
		length = spec.max_len_px
	else:
		var r: Rect2 = spec.view_rect
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			r = Rect2(origin - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
		edge = rect_exit(origin, dir, r) + spec.edge_pad
		length = edge * spec.len_share
	if not spec.through_walls and owner != null and owner.is_inside_tree():
		var ray: Dictionary = owner.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(origin, origin + dir * length, Actor.L_WORLD))
		wall = not ray.is_empty()
		if wall:
			length = origin.distance_to(ray["position"] as Vector2)
	end_point = origin + dir * length


var _laid: Array[AnimatedSprite2D] = []  ## Run 11 A4: the pieces on screen now (a sweeping beam frees them when it lays the next ones)
var relays: int = 0  ## times a sweeping beam was laid again (tests)


## Run 12 C1: the beam is ONE line drawn in code (BeamLine); F2 BEAM > ONE-LINE BEAM OFF = the Run 10 pre-rendered pieces.
static func line_on() -> bool:
	return F2Tunables.get_b(&"r12c_beam_line", true)


var line: BeamLine = null  ## Run 12 C1: the drawn beam (null with the F2 row OFF)


func _lay(tree: SceneTree) -> void:
	for s: AnimatedSprite2D in _laid:
		if is_instance_valid(s):
			s.queue_free()
	_laid.clear()
	pieces = pieces_for(spec.look_id, spec.piece20_id, spec.piece10_id, length, spec.exact_tail)  # the length tiling (data; drawn only with the line OFF)
	if line_on():
		_lay_line()
		return
	for pc: Dictionary in pieces:
		_keep(FxSpawner.spawn_in(tree, pc["id"] as StringName, origin + dir * float(pc["off"]), face, -elev_deg))
	if spec.head_id != &"":
		_keep(FxSpawner.spawn_in(tree, spec.head_id, origin + dir * spec.head_offset_px, face, 0.0))
	if spec.tail_id != &"" and (wall or spec.tail_at_edge):
		_keep(FxSpawner.spawn_in(tree, spec.tail_id, end_point, face, 0.0))


## Run 12 C1: one continuous line from the hand to the end, at the exact angle (no drawn rows to snap to).
func _lay_line() -> void:
	var o: Vector2 = origin.round()
	var to_l: Vector2i = Vector2i((end_point - o).round())
	if line == null:
		line = BeamLine.new()
		line.name = "Line"
		line.seed_i = get_instance_id()
		add_child(line)
		var rp: Array[Color] = []
		if not spec.carry_ramp.is_empty():
			rp = spec.carry_ramp  # Run 23 A: the tier-up colour carried on the beam special too
		elif spec.line_ramp != "":
			rp = PaperDoll.ramp(spec.line_ramp)
		line.setup(Vector2i.ZERO, to_l, rp, spec.line_halves if spec.line_halves.size() >= 4 else BeamLine.HALVES_MAGIC, spec.life_f)
	else:
		line.set_ends(Vector2i.ZERO, to_l)


## A laid piece of a sweeping beam picks up its sheet where the beam's clock is (no restart flicker each relay) and is freed with the next lay.
func _keep(s: AnimatedSprite2D) -> void:
	if s == null or not spec.aim_cb.is_valid():
		return
	_laid.append(s)
	var n: int = s.sprite_frames.get_frame_count(s.animation) if s.sprite_frames != null else 1
	s.frame = (ticks / 2) % maxi(1, n)


## Run 11 A4: ends the beam now (its pieces go with it).
func end_now() -> void:
	for s: AnimatedSprite2D in _laid:
		if is_instance_valid(s):
			s.queue_free()
	_laid.clear()
	queue_free()


## Run 11 A4: a sweeping beam follows the hand and the pointer.
func _follow(tree: SceneTree, v: Array) -> void:
	var o: Vector2 = (v as Array)[0] as Vector2
	var d: Vector2 = ((v as Array)[1] as Vector2)
	if d.length() < 0.0001:
		return
	origin = o
	dir = d.normalized()
	face = _face_of(owner_node, dir)
	elev_deg = rad_to_deg(atan2(-dir.y, dir.x * float(face)))
	if spec.snap_rows:
		elev_deg = nearest_row(spec.look_id, elev_deg)
		dir = Vector2(cos(deg_to_rad(elev_deg)) * float(face), -sin(deg_to_rad(elev_deg)))
	wall = false
	edge = 0.0
	_measure(owner_node)
	_lay(tree)
	global_position = origin.round()
	relays += 1


## The one damage sweep: the move's numbers, crossing the whole length in two ticks, piercing, through walls only when the beam is.
func _send_sweep(tree: SceneTree) -> void:
	if spec.attack == null or owner_node == null:
		return
	var m: AttackData = spec.attack.duplicate() as AttackData
	m.projectile_id = &""  # the sweep is not drawn: the pieces are
	m.projectile_speed_px_f = maxf(length, 1.0) / 2.0
	m.projectile_angle_deg = -elev_deg
	m.projectile_gravity = 0.0
	m.projectile_life_f = 3
	if spec.pierce:
		m.projectile_pierce = maxi(m.projectile_pierce, 99)
	if spec.damage > 0:
		m.damage = spec.damage
	if spec.hitstop_tier > 0:
		m.hitstop_tier = spec.hitstop_tier
	if spec.width_px > 0:
		m.projectile_half = float(spec.width_px) * 0.5
	sweep = Projectile.spawn_hero(tree, m, origin, face, owner_node, damage_mult_or_one(), spec.hit_cb)
	if sweep != null:
		sweep.ignore_world = spec.through_walls


func damage_mult_or_one() -> float:
	return spec.damage_mult if spec.damage_mult > 0.0 else 1.0


func _physics_process(_delta: float) -> void:
	if not _fired:
		_fired = true
		Events.beam_fired.emit(self)
	if is_instance_valid(owner_node) and owner_node is Actor and (owner_node as Actor).hitstop_f > 0:  # Run 14 B: validity first (a freed owner threw every tick)
		return  # frozen with its owner
	ticks += 1
	if line != null:
		line.step()
		var left: int = maxi(1, spec.life_f) - ticks
		if left < BeamLine.TAPER_F:  # critic b1: the light thins out with the line, or a wide dull band stays round a thin beam
			light_energy = spec.light_energy * float(maxi(left, 0)) / float(BeamLine.TAPER_F)
	if ticks >= maxi(1, spec.life_f):
		for s: AnimatedSprite2D in _laid:
			if is_instance_valid(s):
				s.queue_free()
		_laid.clear()
		queue_free()
		return
	var following: bool = spec.aim_cb.is_valid() and is_instance_valid(owner_node)
	if following:
		var v: Variant = spec.aim_cb.call()
		if not (v is Array) or (v as Array).size() < 2:  # the pose that holds it ended: the beam ends with it
			end_now()
			return
		if ticks % maxi(1, spec.relay_every_f) == 0:
			_follow(get_tree(), v as Array)
	if spec.hit_every_f > 0 and ticks % spec.hit_every_f == 0:  # a lingering beam: laid again and a fresh sweep (each body once per sweep)
		var tree: SceneTree = get_tree()
		if not following:
			_lay(tree)
		if spec.sweep_damage > 0:
			spec.damage = spec.sweep_damage
		_send_sweep(tree)
		sweeps += 1


func _exit_tree() -> void:
	if not _fired:
		_fired = true
		Events.beam_fired.emit(self)
	Events.beam_ended.emit(self)


## Every live beam (tests, lane E).
static func live(tree: SceneTree) -> Array[Beam]:
	var out: Array[Beam] = []
	for n: Node in tree.get_nodes_in_group(&"beams"):
		if n is Beam and not n.is_queued_for_deletion():
			out.append(n as Beam)
	return out
