class_name ProjectileMotion
extends RefCounted
## Run 05 lane C (C2): how the hero's shots FLY, data first (data/projectiles.json, keyed by attack id). Projectile.spawn_hero asks for_shot(); a shot with a
## motion calls step() every physics tick BEFORE it moves, and step() only sets `vel` (the shape-cast, the pool, the hit and the wall code are the
## Projectile's own and unchanged). Nothing here rotates a sprite: the Projectile re-picks the nearest of the 16 pre-rendered angle rows each tick.
##   curve    the magic bolt: leaves the palm on a gentle swoop to one side, flies THROUGH the clicked point (a cubic that ends along the aim), then carries on
##            straight. bolt_l and bolt_r take opposite sides, so a held cast weaves. data: side, curve (swoop size as a share of the range), reach_*.
##   missile  the arcane missile: a volley of 3 fans out (slow, straight), then each curls onto the nearest enemy inside a cone round the mouse with a
##            turn-rate limit that grows (it homes in harder and faster), no target = it keeps its heading.
##   (chain   is not a motion: it is a hit rule, Projectile._chain_hop, read from `chain_jumps` in the same data row.)
## Every rule has an F2 PROJ row (default ON); OFF restores today's straight flight exactly (spawn_hero builds no motion).
const PATH: String = "res://data/projectiles.json"
const TAB: String = "PROJ"
const SAMPLES: int = 32
const CHEST: Vector2 = Vector2(0.0, -28.0)  ## InputSampler.CHEST
static var _data: Dictionary = {}
static var sound_log: Array[StringName] = []  ## the last projectile sounds asked for (tests read it)

var mode: StringName = &"curve"
var speed: float = 6.0
var age: int = 0
## curve
var _pts: PackedVector2Array = PackedVector2Array()
var _cum: PackedFloat32Array = PackedFloat32Array()
var _len: float = 0.0
var _s: float = 0.0
var _end_dir: Vector2 = Vector2.RIGHT
var curve_offset_px: float = 0.0  ## the biggest sideways distance of the swoop from the straight line (tests)
## missile
var spec: Dictionary = {}
var heading: float = 0.0
var target: Hurtbox = null
var cone_dir: Vector2 = Vector2.RIGHT
var cone_pt: Vector2 = Vector2.ZERO
var cone_origin: Vector2 = Vector2.ZERO


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"r5c_curve_pct", "CURVE SIZE (%)", "the swoop of the bolt as a share of the number in data/projectiles.json (100 = as written)", 0.0, 300.0, 10.0, 100.0)
	F2Tunables.add_number(TAB, &"r5c_magic_shot", "MAGIC SHOT (lab)", "0 = the bolt, 1 = arcane missiles (a volley of 3), 2 = chain lightning (jumps to 2 more bodies). The upgrade paths (PATHS tab) choose this by themselves from tier 4", 0.0, 2.0, 1.0, 0.0)


static func _load() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed as Dictionary
	return _data


## The row of an attack id ({} for none).
static func row(id: StringName) -> Dictionary:
	return (_load().get("attacks", {}) as Dictionary).get(String(id), {}) as Dictionary


## The sound kind of a shot: bolt, missile, chain, arrow, plasma ("" = none).
static func kind_of(d: AttackData) -> StringName:
	var r: Dictionary = row(d.id)
	if r.has("kind"):
		return StringName(String(r["kind"]))
	var pid: String = String(d.projectile_id)
	if pid.begins_with("sagitta_plasma"):
		return &"plasma"
	if pid.begins_with("sagitta_arrow"):
		return &"arrow"
	if pid == "proj_missile":
		return &"missile"
	if pid == "arcanum_laser":
		return &"bolt"
	return &""


## 0 = bolt, 1 = missiles, 2 = chain: what a magic bolt turns into (the lab row for now; the paths decide it from tier 4).
static func magic_variant() -> int:
	if Bridge.playing and Bridge.tape.has("magic_shot"):
		# a tape: "magic_shot": [[0, 0], [150, 1], [330, 2]] = the bolt from frame 0, missiles from frame 150, chain from frame 330 (the proofs)
		var v: int = 0
		for st: Variant in (Bridge.tape["magic_shot"] as Array):
			if Bridge.frame >= int((st as Array)[0]):
				v = int((st as Array)[1])
		return v
	var lab: int = roundi(F2Tunables.get_f(&"r5c_magic_shot", 0.0))
	if lab > 0:
		return lab
	match UpgradePaths.projectile_kind(&"arcanum"):  # the upgrade path of the magic weapon (tier 4 and up): Storm = chain, Starfall = missiles
		&"chain":
			return 2
		&"missile":
			return 1
	return 0


## The motion of a fresh hero shot, or null (a plain straight shot). `muzzle` is where it leaves; `dir` its unit direction (already mirrored); `from` the hero.
static func for_shot(d: AttackData, from: Node, muzzle: Vector2, dir: Vector2) -> ProjectileMotion:
	var r: Dictionary = row(d.id)
	if r.is_empty():
		return null
	var m: StringName = StringName(String(r.get("motion", "")))
	if m == &"curve":
		var side: float = float(r.get("side", 1.0))
		var reach: float = clampf(_reach(from, muzzle, dir, float(r.get("reach_default", 150.0))), float(r.get("reach_min", 56.0)), float(r.get("reach_max", 240.0)))
		# the swoop runs through the pointer itself when the pointer is where the shot is aimed (within 12 deg of it): the clamp that keeps a standing
		# hero from aiming into the floor leaves the straight line alone
		var hero: Hero = from as Hero
		if hero != null and hero.input != null and hero.input.aim_analog:
			var to_pt: Vector2 = aim_point(from, muzzle) - muzzle
			if to_pt.length() > 8.0 and absf(rad_to_deg(dir.angle_to(to_pt))) < 12.0:
				dir = to_pt.normalized()
		var frac: float = float(r.get("curve", 0.16)) * F2Tunables.get_f(&"r5c_curve_pct", 100.0) / 100.0
		return make_curve(muzzle, dir, reach, side, frac, d.projectile_speed_px_f)
	if m == &"missile":
		return make_missile(r, d, from, muzzle, dir)
	if d.type == &"sagitta" and d.beam_len_px <= 0.0 and UpgradePaths.projectile_kind(&"sagitta") == &"homing":
		# the Spirit path (tier 4 and up): the arrows steer a little onto the nearest body in the cone round the mouse
		return make_homing(row(&"arrow_homing"), d, from, muzzle, dir)
	return null


## Distance from the muzzle to where the player pointed (the mouse or the stick offset), else a default.
static func _reach(from: Node, muzzle: Vector2, dir: Vector2, fallback: float) -> float:
	var hero: Hero = from as Hero
	if hero != null and hero.input != null and hero.input.aim_analog:
		var pt: Vector2 = hero.global_position + CHEST + hero.input.aim_offset
		return maxf(muzzle.distance_to(pt) * maxf(dir.dot((pt - muzzle).normalized()), 0.2), 1.0)
	return fallback


## The point the player pointed at (world), else `fallback`.
static func aim_point(from: Node, fallback: Vector2) -> Vector2:
	var hero: Hero = from as Hero
	if hero != null and hero.input != null and hero.input.aim_analog:
		return hero.global_position + CHEST + hero.input.aim_offset
	return fallback


## A swoop from `muzzle` through muzzle + dir * reach: a cubic Bezier that leaves at an angle to one side and arrives along `dir`. `side` +1 = the swoop
## is above the straight line (for either facing), -1 = below. `frac` is the swoop as a share of the reach (0 = a straight line).
static func make_curve(muzzle: Vector2, dir: Vector2, reach: float, side: float, frac: float, spd: float) -> ProjectileMotion:
	var m: ProjectileMotion = ProjectileMotion.new()
	m.mode = &"curve"
	m.speed = spd
	var up: Vector2 = Vector2(dir.y, -dir.x) * (1.0 if dir.x >= 0.0 else -1.0)  # +1 = above the line whichever way it flies
	var h: Vector2 = up * side * frac * reach
	var p0: Vector2 = muzzle
	var p3: Vector2 = muzzle + dir * reach
	var p1: Vector2 = p0 + dir * (0.35 * reach) + h
	var p2: Vector2 = p3 - dir * (0.35 * reach)
	m._pts.resize(SAMPLES + 1)
	m._cum.resize(SAMPLES + 1)
	var prev: Vector2 = p0
	var acc: float = 0.0
	var worst: float = 0.0
	for i: int in SAMPLES + 1:
		var t: float = float(i) / float(SAMPLES)
		var u: float = 1.0 - t
		var pt: Vector2 = p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t)
		acc += pt.distance_to(prev)
		prev = pt
		m._pts[i] = pt
		m._cum[i] = acc
		worst = maxf(worst, absf((pt - p0).dot(Vector2(-dir.y, dir.x))))
	m._len = acc
	m._end_dir = dir
	m.curve_offset_px = worst
	return m


## The point `s` px along the path; past the end it carries on straight along the aim.
func path_at(s: float) -> Vector2:
	if s >= _len:
		return _pts[_pts.size() - 1] + _end_dir * (s - _len)
	var i: int = 1
	while i < _cum.size() - 1 and _cum[i] < s:
		i += 1
	var a: float = _cum[i - 1]
	var b: float = _cum[i]
	return _pts[i - 1].lerp(_pts[i], clampf((s - a) / maxf(b - a, 0.0001), 0.0, 1.0))


static func make_missile(r: Dictionary, d: AttackData, from: Node, muzzle: Vector2, dir: Vector2) -> ProjectileMotion:
	var m: ProjectileMotion = ProjectileMotion.new()
	m.mode = &"missile"
	m.spec = r
	m.speed = float(r.get("launch_speed", 3.0))
	m.heading = dir.angle()
	m.cone_dir = dir
	m.cone_origin = muzzle
	m.cone_pt = aim_point(from, muzzle + dir * float(r.get("range", 280.0)) * 0.5)
	return m


## The Spirit path's arrow: no launch phase, a constant speed, a gentle turn rate, a narrower cone than the missiles'.
static func make_homing(r: Dictionary, d: AttackData, from: Node, muzzle: Vector2, dir: Vector2) -> ProjectileMotion:
	var m: ProjectileMotion = ProjectileMotion.new()
	m.mode = &"homing"
	m.spec = r
	m.speed = d.projectile_speed_px_f
	m.heading = dir.angle()
	m.cone_dir = dir
	m.cone_origin = muzzle
	m.cone_pt = aim_point(from, muzzle + dir * float(r.get("range", 320.0)) * 0.5)
	return m


## One tick, before the shot moves: sets p.vel.
func step(p: Projectile) -> void:
	age += 1
	if mode == &"curve":
		var here: Vector2 = p.exact_pos()
		var nxt: Vector2 = path_at(_s + speed)
		_s += speed
		p.vel = nxt - here
		return
	if mode == &"homing":
		if target == null or not is_instance_valid(target) or not target.enabled or not target.is_inside_tree():
			target = _find(p, true)
		if target != null:
			var want: float = (target.global_rect().get_center() - p.exact_pos()).angle()
			var turn: float = deg_to_rad(float(spec.get("turn_deg", 3.0)))
			heading += clampf(angle_difference(heading, want), -turn, turn)
		p.vel = Vector2.from_angle(heading) * speed
		return
	_step_missile(p)


func _step_missile(p: Projectile) -> void:
	var launch: int = int(spec.get("launch_f", 10))
	if age > launch:
		speed = minf(speed + float(spec.get("accel", 0.25)), float(spec.get("speed_max", 7.0)))
		if target == null or not is_instance_valid(target) or not target.enabled or not target.is_inside_tree():
			target = _find(p, true)
		var turn: float = deg_to_rad(minf(float(spec.get("turn_start_deg", 2.5)) + float(age - launch) * float(spec.get("turn_ramp_deg", 0.5)), float(spec.get("turn_max_deg", 10.0))))
		if target != null:
			var want: float = (target.global_rect().get_center() - p.exact_pos()).angle()
			heading += clampf(angle_difference(heading, want), -turn, turn)
		else:  # nothing to curl onto: the fan closes up again along the aim
			heading += clampf(angle_difference(heading, cone_dir.angle()), -turn * 0.5, turn * 0.5)
	p.vel = Vector2.from_angle(heading) * speed


## The nearest enemy body inside the cone round the aim (first look: from the muzzle round the mouse; a retarget: round the missile's own heading).
func _find(p: Projectile, retarget_ok: bool) -> Hurtbox:
	var half: float = deg_to_rad(float(spec.get("cone_deg", 38.0)))
	var reach: float = float(spec.get("range", 280.0))
	var origin: Vector2 = cone_origin
	var axis: float = cone_dir.angle()
	var near: Vector2 = cone_pt
	if target != null and retarget_ok:  # the old target is gone: look round where the missile is flying
		origin = p.exact_pos()
		axis = heading
		near = origin + Vector2.from_angle(heading) * 60.0
		half = deg_to_rad(float(spec.get("retarget_cone_deg", 70.0)))
	var best: Hurtbox = null
	var best_d: float = INF
	for n: Node in p.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == p.team or not hb.is_inside_tree():
			continue
		var c: Vector2 = hb.global_rect().get_center()
		if origin.distance_to(c) > reach or absf(angle_difference(axis, (c - origin).angle())) > half:
			continue
		var dd: float = near.distance_to(c)
		if dd < best_d:
			best_d = dd
			best = hb
	return best


# ------------------------------------------------------------------ the volley and the chain (what a magic bolt turns into)
## A copy of `base` (the bolt's own move) turned into the missile: the numbers come from data/projectiles.json "proj_missile".
static func missile_move(base: AttackData) -> AttackData:
	var r: Dictionary = row(&"proj_missile")
	var m: AttackData = base.duplicate() as AttackData
	m.id = &"proj_missile"
	m.projectile_id = &"proj_missile"
	m.damage = maxi(1, roundi(float(base.damage) * float(r.get("damage_mult", 0.6))))
	m.projectile_speed_px_f = float(r.get("launch_speed", 3.0))
	m.projectile_gravity = 0.0
	m.projectile_pierce = 0
	m.projectile_half = float(r.get("half", 3.0))
	m.projectile_life_f = int(r.get("life_f", 80))
	m.impact_fx_id = &""
	return m


## A copy of `base` as the chain bolt (a fast straight bolt that jumps on its first hit).
static func chain_move(base: AttackData) -> AttackData:
	var r: Dictionary = row(&"proj_chain")
	var m: AttackData = base.duplicate() as AttackData
	m.id = &"proj_chain"
	m.projectile_speed_px_f = float(r.get("speed", 9.0))
	m.projectile_gravity = 0.0
	m.projectile_pierce = 0
	m.projectile_life_f = int(r.get("life_f", 40))
	return m


## Fires the volley (count missiles, fanned `fan_deg` either side of the aim). Returns the lead missile. Each starts on its own heading, so the fan opens
## by itself; the first is the one nearest the aim (straight ahead for an odd count).
static func fire_volley(tree: SceneTree, base: AttackData, pos: Vector2, face: int, from: Node, mult: float, hit_cb: Callable) -> Projectile:
	var r: Dictionary = row(&"proj_missile")
	var m: AttackData = missile_move(base)
	var n: int = UpgradePaths.tier_number(&"arcanum", "missile_count", int(r.get("count", 3)))
	var fan: float = float(r.get("fan_deg", 34.0))
	var lead: Projectile = null
	# the headings, evenly from -F to +F round the aim (3 missiles: -34, 0, 34); a wider fan for a bigger volley; the one nearest the aim leaves first
	var wide: float = fan * (1.0 + 0.15 * float(maxi(n - 3, 0)))
	var offs: Array[float] = []
	for i: int in n:
		offs.append(0.0 if n == 1 else lerpf(-wide, wide, float(i) / float(n - 1)))
	offs.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b) or (is_equal_approx(absf(a), absf(b)) and a < b))
	for i: int in n:
		var off: float = offs[i]
		var mi: AttackData = m.duplicate() as AttackData
		mi.projectile_angle_deg = m.projectile_angle_deg + off
		var p: Projectile = Projectile.spawn_hero(tree, mi, pos, face, from, mult, hit_cb)
		if p == null:
			continue
		p.split_child = true  # the tier-4 bolt split is the bolt's own
		if lead == null:
			lead = p
	return lead


# ------------------------------------------------------------------ the flight sound (a loop, stopped on impact)
## The flight cue `proj_flight_<kind>` (lane B fills the stream in SoundCues) on a player of the shot's own, looped when the stream can loop. The stop path
## is Projectile.despawn() -> stop_flight(). A kind without a cue stays silent. Every request is logged.
static func play_flight(p: Projectile, kind: StringName) -> void:
	if kind == &"":
		return
	var id: StringName = StringName("proj_flight_%s" % kind)
	sound_log.append(id)
	if sound_log.size() > 64:
		sound_log.pop_front()
	if not SoundCues.has_event(id) or SoundCues.volume(id) <= 0.001 or SoundCues.replaced(id):
		return
	var layers: Array = SoundCues.layers_for(id)
	if layers.is_empty():
		return
	var layer: Dictionary = layers[0] as Dictionary
	var path: String = MoveRunner.sfx_path(layer["id"] as StringName)
	if path == "":
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	stream = stream.duplicate() as AudioStream  # the loop flag must not leak into the same file played as a one-shot elsewhere
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var w: AudioStreamWAV = stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = maxi(1, w.data.size() / maxi(1, (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if w.stereo else 1)))
	if p._flight == null:
		p._flight = AudioStreamPlayer.new()
		p.add_child(p._flight)
	p._flight.stream = stream
	p._flight.volume_db = float(layer["db"]) + linear_to_db(SoundCues.volume(id))
	p._flight.pitch_scale = clampf(float(layer["pitch"]), 0.25, 4.0)
	p._flight.play()


static func stop_flight(p: Projectile, kind: StringName) -> void:
	if p._flight != null and p._flight.playing:
		p._flight.stop()
	if kind != &"":
		sound_log.append(StringName("stop_proj_flight_%s" % kind))
		if sound_log.size() > 64:
			sound_log.pop_front()


## The impact cue `proj_impact_<kind>` (a one-shot through SoundCues).
static func play_impact(tree: SceneTree, kind: StringName) -> void:
	if kind == &"":
		return
	var id: StringName = StringName("proj_impact_%s" % kind)
	sound_log.append(id)
	if sound_log.size() > 64:
		sound_log.pop_front()
	SoundCues.play(tree, id)
