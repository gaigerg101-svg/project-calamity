class_name DesireSky
extends RefCounted
## Run 18 lane A: PHASE 3, the winged monster in the Fall (brief: "aerial, more shots, readable"; GG: "the attacks feel clunky and the
## animations are hard to read. It needs more projectile attacks"). DesireFinale owns the body and calls `tick` while its state is &"sky".
## The Fall is a box the hero falls in (the world scrolls past); it CIRCLES him at 150-190 px on a damped spring and stays in the camera's
## view (never a hit from off screen). The opening (3-5 s) is steering with no attacks (DesireFinale.fall_open_left).
## Poses (lane B, P3 CONTRACT): p3_glide, p3_cast_open (+ _hold, _recover), p3_plunge_windup / p3_plunge (+ _recover), p3_lance, p3_curtain,
## p3_eyes (+ _recover), p3_hurt, p3_stagger; each key pose held >= 8 ticks; fast moves set lane B's afterimage.
## ATTACKS (each danger >= 30 ticks ahead, in its shape):
##   shards   the Shard Ring      p3_cast_open   8 gold shards widen from its chest, slow, two wide gaps (parry one back)
##   plunge   the Plunge          p3_plunge_*    a dive along ONE diagonal band through where he is (a line mark), gold: parry = stagger
##   lance    the Sky Lance       p3_lance       a column of falling light at his x, then the lance down it
##   curtain  the Feather Curtain p3_curtain     a wall of feathers rises past him with 1-2 gaps that slide
##   eyes     Hungry Eyes         p3_eyes        3 eyes curve after him under the caps; one cut each, and each cut gives mana
##   spiral   the Spiral          p3_cast_open   below 35%: two arms of crimson shards turn out of its chest, marked gaps

const TAB: String = "FINALE"
## Run 19 A (brief: >= 8, >= 5 projectile): 9 attacks; projectile patterns: shards, plume, eyes, storm, curtain, grid, spiral
## Run 20 B (brief R5: the Spiral 0% is filler): replaced by the Converging Spiral (DesireSweep); `_spiral` stays.
const ATTACKS: Array[StringName] = [&"shards", &"plunge", &"plume", &"eyes", &"lance", &"storm", &"curtain", &"grid", &"converge"]
const UNLOCK: Dictionary = {&"shards": 1.01, &"plunge": 1.01, &"plume": 0.92, &"eyes": 0.84, &"lance": 0.76, &"storm": 0.66, &"curtain": 0.56, &"grid": 0.46, &"spiral": 0.35, &"converge": 0.4}
const SIGNATURE: Array[StringName] = [&"converge"]  ## starts on a downbeat (brief)
const PEAK_MOVES: Array[StringName] = [&"converge", &"storm", &"grid"]  ## preferred (and unlocked) while the song is at its peak


## Run 19 A (GG's MUSIC_PLAN.md: "the Spiral and the Fall's biggest patterns land on the peak"): true while lane C's conductor plays a
## section named as the peak (any name with "peak" in it). F2 FINALE > SKY: PEAK PATTERNS.
static func at_peak() -> bool:
	if not F2Tunables.get_b(&"r19_sky_peak", true):
		return false
	return String(Music.current_section()).to_lower().contains("peak")


const CLOUD_TOP_PX: float = 100.0  ## Run 19 A (the lead's walk on B2: legs sunk into the cloud tops at 114 m): 100 (was 72)  ## Run 19 A (brief: "never below the cloud tops"): its feet stay this far over the view's bottom edge
const NAMES: Dictionary = {&"shards": "THE SHARD RING", &"plunge": "THE PLUNGE", &"lance": "THE SKY LANCE", &"curtain": "THE FEATHER CURTAIN",
	&"eyes": "HUNGRY EYES", &"spiral": "THE SPIRAL", &"storm": "THE WING STORM", &"grid": "THE LANCE GRID", &"plume": "THE PLUME BARRAGE", &"converge": "THE CONVERGING SPIRAL"}
const WEIGHT: Dictionary = {&"shards": 2.5, &"plunge": 2.5, &"plume": 2.5, &"eyes": 2.0, &"lance": 2.0, &"storm": 2.5, &"curtain": 2.0, &"grid": 2.0, &"spiral": 2.5, &"converge": 2.5}
const MANA_PER_EYE: float = 12.0

var d: DesireFinale = null
var move: StringName = &""
var t: int = 0
var gap: int = 60
var ang: float = 0.0
var ang_v: float = 0.012
var radius: float = 170.0
var vel: Vector2 = Vector2.ZERO
var stagger_left: int = 0
var history: Array[StringName] = []
var started_moves: Dictionary = {}
var mv: Dictionary = {}
var marks: Array[Node] = []
var strike_rect: Rect2 = Rect2()
var strike_touched: bool = false
var eyes_cut: int = 0
var _marked: Array[Hurtbox] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var gallery: Array[StringName] = []  ## Run 19 A: the attack gallery's queue (picked in order, then again)


static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, &"r20_close_in", "CLOSE IN ON CAMPERS", "Run 20 (the ranged style won 7/7 in the Fall, 3/3 in the Cloister): kept far off, it comes in to him and answers with its long-reach patterns", true)
	F2Tunables.add_number(TAB, &"r20_sky_far_px", "SKY: FAR (px)", "Run 20: farther than this from it counts as keeping off (the Fall)", 140.0, 320.0, 10.0, 200.0)
	F2Tunables.add_toggle(TAB, &"r20_sky_more_gold", "SKY: MORE GOLD", "Run 20 (the parry style won 25% in the Fall): the Shard Ring always 2 gold, one gold feather in the Wing Storm, one gold shard riding the Converging Spiral. Off: Run 19 gold", true)
	F2Tunables.add_number(TAB, &"r20_converge_px_t", "SKY: CONVERGING SPIRAL CLOSE", "Run 20: px a tick the Converging Spiral's ring closes (b3: 1.25 hit 9 in 6)", 0.6, 2.5, 0.05, 1.0)
	F2Tunables.add_number(TAB, &"r20_burst_px_t", "SKY: CONVERGING SPIRAL BURST", "Run 20: px a tick its two burst rings widen", 0.8, 3.0, 0.1, 1.9)
	F2Tunables.add_toggle(TAB, &"sky_r18", "WINGED FALL (R18)", "Run 18: phase 3 circles you in the Fall with 6 readable attacks (Shard Ring, Plunge, Sky Lance, Feather Curtain, Hungry Eyes, Spiral). Off: Run 17's Fall", true)
	F2Tunables.add_number(TAB, &"sky_hp", "SKY: HEALTH", "Run 19: its health in the Fall (Run 18: 400; the bot dealt 55-340 of it before dying in every run)", 150.0, 700.0, 10.0, 260.0)
	F2Tunables.add_number(TAB, &"sky_breath_lo", "SKY: BREATH AT LOW HP", "Run 19: ticks between attacks when it is nearly spent (Run 18: 40)", 20.0, 120.0, 5.0, 70.0)
	F2Tunables.add_number(TAB, &"sky_breath_hi", "SKY: BREATH AT FULL HP", "Run 19: ticks between attacks at the start (Run 18: 70)", 30.0, 180.0, 5.0, 110.0)
	F2Tunables.add_toggle(TAB, &"r19_sky_peak", "SKY: PEAK PATTERNS", "Run 19: while the song is at its peak the Fall prefers the Spiral, the Wing Storm and the Lance Grid", true)
	F2Tunables.add_number(TAB, &"sky_radius", "SKY: CIRCLE (px)", "Run 18: how far from you it circles", 110.0, 240.0, 10.0, 170.0)


static func on() -> bool:
	return F2Tunables.get_b(&"sky_r18", true)


func _init(owner_d: DesireFinale) -> void:
	d = owner_d
	rng.seed = 38


func begin() -> void:
	rng.seed = (d.rng.seed if d.rng != null else 38) + 9
	move = &""
	t = 0
	gap = 40
	stagger_left = 0
	eyes_cut = 0
	vel = Vector2.ZERO
	radius = F2Tunables.get_f(&"sky_radius", 170.0)
	ang = (d.global_position - _hc()).angle()
	var hp: int = Chain.desire_hp(int(F2Tunables.get_f(&"sky_hp", 260.0)), &"sky")  # Run 24 B: x the chain's level multiplier
	if d.health.max_hp != hp:
		d.health.hp = clampi(roundi(float(d.health.hp) * float(hp) / float(maxi(1, d.health.max_hp))), 1, hp)
		d.health.max_hp = hp
	_play(&"p3_glide", &"fall_idle")
	# the critics (Build 1): the gold ring on its chest and the dotted aim line to it read as debug, and gold means parry only; the grey
	# debris stones read as placeholders. In the open sky there is no chest ring and no debris: he falls and steers
	d.chest_ring.visible = false
	if d.field != null and is_instance_valid(d.field):
		d.field.paused = true
		for pc: FallDebris in d.field.pieces:
			if is_instance_valid(pc):
				pc.queue_free()
		d.field.pieces.clear()


func stop() -> void:
	_end_marks()
	d.visual.set_tell(&"")
	d.visual.afterimage = false
	move = &""


func _hc() -> Vector2:
	return d.hero.global_position + Vector2(0.0, -24.0) if d.hero != null else d.global_position


func _view() -> Rect2:
	var cam: Camera2D = d.get_viewport().get_camera_2d() if d.get_viewport() != null else null
	if cam == null:
		return d.box
	return Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func _play(a: StringName, fallback: StringName = &"fall_idle") -> void:
	d.visual.play(a if d.visual.has_anim(a) else fallback)


func _face_hero() -> void:
	var dx: float = _hc().x - d.global_position.x
	if absf(dx) > 6.0:
		d.facing = 1 if dx > 0.0 else -1
	d.visual.set_flipped(d.facing < 0)
	d.hurtbox.rect = Rect2(-28.0, -96.0, 56.0, 84.0)
	# Run 20 B (the lane check walk: 3 s of swings beside it with no damage): his drawn body is kept off its DRAWN body (wings, the reaching
	# arm), which reaches past this box, so his blade could not reach the box. The box grows to its drawn silhouette, 6 px in from each side
	# (GG: "hits always land")
	var dr: Rect2 = DrawnOverlap.drawn_rect(d)
	if dr.has_area():
		var local: Rect2 = Rect2(dr.position - d.global_position, dr.size).grow(-6.0)
		if local.has_area():
			d.hurtbox.rect = d.hurtbox.rect.merge(local)


## It circles him: a point on a circle round him that turns slowly, the body following it on a damped spring, kept inside the view (its
## whole body: 110 px over its feet), clear of the boss bar.
## Run 19 A (the lead's walk_b1 stills: it hugged the TOP-RIGHT corner, head and wing cut by the screen edge, and he chased it there; GG:
## "Desire sits half off screen"): it ROAMS THE FRAME. Six waypoints in the camera's view (left, centre, right thirds x high, mid), the
## next one picked every 2.5-3.5 s among those 120+ px from him (never two in a row on the same third); its body follows on the same
## damped spring. After every move its whole DRAWN silhouette is kept 16 px inside the frame, below the HUD band, its feet over the clouds.
var waypoint: Vector2 = Vector2(0.5, 0.6)  ## in view fractions (x, feet y)
var waypoint_f: int = 0
var thirds_seen: Dictionary = {}  ## tests: which thirds (0, 1, 2) its middle has been in
const WAY_X: Array[float] = [0.2, 0.5, 0.8]
const WAY_Y: Array[float] = [0.56, 0.68]  ## its feet: high (head under the HUD band) and mid (over the cloud tops)


func _pick_waypoint() -> void:
	var v: Rect2 = _view()
	var hc: Vector2 = d.hero.global_position
	var cur_third: int = WAY_X.find(waypoint.x)
	var best: Array[Vector2] = []
	for xi: int in WAY_X.size():
		if xi == cur_third:
			continue
		for yf: float in WAY_Y:
			var p: Vector2 = Vector2(v.position.x + v.size.x * WAY_X[xi], v.position.y + v.size.y * yf)
			if p.distance_to(hc) >= 120.0:
				best.append(Vector2(WAY_X[xi], yf))
	if best.is_empty():
		best.append(Vector2(WAY_X[(maxi(cur_third, 0) + 2) % 3], WAY_Y[0]))
	waypoint = best[rng.randi_range(0, best.size() - 1)]
	waypoint_f = rng.randi_range(150, 210)


func _circle(scale: float = 1.0) -> void:
	waypoint_f -= 1
	if waypoint_f <= 0:
		_pick_waypoint()
	var v0: Rect2 = _view()
	var want: Vector2 = Vector2(v0.position.x + v0.size.x * waypoint.x, v0.position.y + v0.size.y * waypoint.y)
	# Run 20 B (brief: "Desire closes the distance"; the ranged style won 7/7 in the Fall from ~230 px): kept off for 1 s, it comes in to
	# 110 px beside him, a little above (in his blade's reach after one step), until he is near again
	var far_px: float = DesireInfernal.f("sky_far_px", 140.0) if DesireInfernal.on() else F2Tunables.get_f(&"r20_sky_far_px", 200.0)  # Run 21 D: it stays on him
	var far_n: int = int(DesireInfernal.f("sky_far_f", 30.0)) if DesireInfernal.on() else 60
	far_f = far_f + 1 if Vector2(d._fx, d._fy).distance_to(d.hero.global_position) > far_px else maxi(0, far_f - 3)
	if far_f > far_n and move == &"" and not d.punish_on and F2Tunables.get_b(&"r20_close_in", true):  # (b2: never during a pattern: it lured him out of the Curtain's gap)
		var sd0: float = signf(d.global_position.x - d.hero.global_position.x) if absf(d.global_position.x - d.hero.global_position.x) > 1.0 else 1.0
		want = d.hero.global_position + Vector2(sd0 * 110.0, -30.0)
	if d.punish_on:
		# Run 19 balance (the blade styles dealt 100-120 of 250 in 70-150 s: it was never in reach): open after a move, it sags in to him,
		# 64 px off his side, a little above (his blade reaches)
		var sd: float = signf(d.global_position.x - d.hero.global_position.x) if absf(d.global_position.x - d.hero.global_position.x) > 1.0 else 1.0
		want = d.hero.global_position + Vector2(sd * 64.0, -6.0)
	want.y += sin(float(d.frame_n) * 0.04) * 6.0  # a slow bob on its wings
	vel += (want - Vector2(d._fx, d._fy)) * 0.012 * scale
	vel *= 0.86
	vel = vel.limit_length(4.0)
	d._fx += vel.x
	d._fy += vel.y
	var c: Vector2 = d.hero.global_position
	if Vector2(d._fx, d._fy).distance_to(c) < 90.0:  # it never parks on him
		var away: Vector2 = (Vector2(d._fx, d._fy) - c).normalized()
		d._fx += away.x * 3.0
		d._fy += away.y * 3.0
		if waypoint_f > 30:
			waypoint_f = 30
	_keep_in_view()
	if v0.size.x > 0.0:
		thirds_seen[clampi(int((d.global_position.x - v0.position.x) / (v0.size.x / 3.0)), 0, 2)] = true


## Run 19 A: a hard clamp after every move of its body: the whole DRAWN silhouette (DrawnOverlap.drawn_rect: every opaque pixel under it)
## 16 px inside the frame, its top below the HUD band (44 px), its feet over the cloud tops.
const EDGE_PX: float = 16.0
const HUD_BAND_PX: float = 44.0
var _last_view_y: float = INF


func _keep_in_view() -> void:
	var v: Rect2 = _view()
	if v.size.x <= 0.0:
		return
	# Run 20 B (gate triage, r19_a_forms: 19 of 2400 ticks under the cloud line): the camera moves AFTER it this tick, so when the view is
	# rising it is clamped against where the view will be (last tick's camera step again), not where it was
	var cam_dy: float = 0.0 if _last_view_y == INF else v.position.y - _last_view_y
	_last_view_y = v.position.y
	var hi_y: float = v.end.y - CLOUD_TOP_PX + minf(0.0, cam_dy) * 2.0
	d._fy = minf(d._fy, hi_y)
	var dr: Rect2 = DrawnOverlap.drawn_rect(d)
	if not dr.has_area():
		return
	dr.position += Vector2(d._fx, d._fy) - d.global_position  # where it is going this tick (the node snaps after)
	var lo: Vector2 = Vector2(v.position.x + EDGE_PX, v.position.y + HUD_BAND_PX + 2.0)
	var hi: Vector2 = Vector2(v.end.x - EDGE_PX, v.end.y - EDGE_PX)
	var dx: float = 0.0
	var dy: float = 0.0
	if dr.position.x < lo.x:
		dx = lo.x - dr.position.x
	elif dr.end.x > hi.x:
		dx = hi.x - dr.end.x
	if dr.position.y < lo.y:
		dy = lo.y - dr.position.y
	elif dr.end.y > hi.y:
		dy = hi.y - dr.end.y
	d._fx += dx
	d._fy = minf(d._fy + dy, hi_y)  # the cloud tops win over the HUD band (a tall drawing pushed down under the bar sank its feet)


# ------------------------------------------------------------------ the tick
func tick() -> void:
	if d.hero == null:
		return
	_face_hero()
	if stagger_left > 0:
		stagger_left -= 1
		vel *= 0.9
		d._fx += vel.x
		d._fy += vel.y
		if stagger_left == 0:
			d._end_punish()
			d.parry_open_on = false
			_play(&"p3_glide")
		_keep_in_view()  # (a stagger flung it with no clamp)
		return
	if move != &"":
		t += 1
		_attack_tick()
		_keep_in_view()
		return
	_circle()
	if d.visual.anim != &"p3_glide" and d.visual.anim != &"fall_idle" and (d.visual.finished or d.visual.anim in [&"p3_hurt", &"hurt"]):
		_play(&"p3_glide")
	if d.fall_open_left > 0:  # the opening: he steers, nothing attacks
		d.fall_open_left -= 1
		return
	if not F2Tunables.get_b(&"desire_ai", true):
		return
	if gap > 0:
		gap -= 1
		return
	if DesireShot.alive(d.get_tree()) > 5:
		return
	var pid: StringName = _pending if _pending != &"" else _pick()
	if id_from_gallery() and _pending == &"":
		pid = gallery.pop_front()
		gallery.append(pid)
	if pid in SIGNATURE and _pending_f < 120 and DesireTall.downbeat_wait() > 0:
		_pending = pid
		_pending_f += 1
		return
	_pending = &""
	_pending_f = 0
	_start(pid)


var _pending: StringName = &""
var _pending_f: int = 0
var far_f: int = 0  ## Run 20 B: ticks he has kept far off


func id_from_gallery() -> bool:
	return not gallery.is_empty()


func _pick() -> StringName:
	var hp: float = d.hp_ratio()
	var pool: Array[StringName] = []
	var weights: Array[float] = []
	var total: float = 0.0
	var peak: bool = DesireSky.at_peak()
	for id: StringName in ATTACKS:
		var big: bool = id in PEAK_MOVES
		if (hp > float(UNLOCK[id]) and not (peak and big)) or (not history.is_empty() and history[-1] == id):
			continue
		var w: float = float(WEIGHT[id]) * (3.0 if not started_moves.has(id) else 1.0)
		if far_f > 120 and id in [&"plunge", &"lance", &"converge", &"grid"] and F2Tunables.get_b(&"r20_close_in", true):
			w *= 3.0  # Run 20 B: kept off a long while, it answers with its long reach (the dive, the lance at his x, the ring round him)
		if peak and big:
			w *= 4.0  # Run 19 A (MUSIC_PLAN.md): the Spiral and the biggest patterns land on the song's peak
		pool.append(id)
		weights.append(w)
		total += w
	if pool.is_empty():
		return &"plunge"
	var r: float = rng.randf() * total
	for i: int in pool.size():
		r -= weights[i]
		if r <= 0.0:
			return pool[i]
	return pool[-1]


func _start(id: StringName) -> void:
	move = id
	t = 0
	mv = {}
	_marked.clear()
	strike_rect = Rect2()
	strike_touched = false
	history.append(id)
	if history.size() > 8:
		history.pop_front()
	started_moves[id] = int(started_moves.get(id, 0)) + 1
	d.move_id = id
	d.attack_id = id
	d.hook(StringName("dsr_%s_windup" % id))
	d._log_tell(id)
	Events.boss_move_started.emit(d, id)
	DesireInfernal.maybe_layer(d.get_tree(), d, d.hero, Vector2(0.0, -40.0), 3, DesireInfernal.roll(), &"feather")  # Run 21 D: R21 INFERNAL overlap


func _end_move() -> void:
	_end_marks()
	d.visual.set_tell(&"")
	d.visual.afterimage = false
	d._end_punish()
	strike_rect = Rect2()
	move = &""
	d.move_id = &""
	d.attack_id = &""
	t = 0
	var lo: float = F2Tunables.get_f(&"sky_breath_lo", 70.0)
	var hi: float = F2Tunables.get_f(&"sky_breath_hi", 110.0)
	gap = DesireInfernal.gap(int(lerpf(lo, hi, clampf(d.hp_ratio(), 0.0, 1.0))) + rng.randi_range(0, 16))  # Run 21 D: R21 INFERNAL
	_play(&"p3_glide")


func _end_marks() -> void:
	for m: Node in marks:
		if is_instance_valid(m):
			m.queue_free()
	marks.clear()


func _mark(rs: Array[Rect2], frames: int, shape: StringName, dir: int = 1) -> DesireFinaleHazards.DangerMark:
	var m: DesireFinaleHazards.DangerMark = DesireFinaleHazards.DangerMark.spawn(d.get_tree(), rs, frames, shape, dir)
	marks.append(m)
	d.marks_shown.append({"move": move, "from": t, "active": t + frames, "rects": rs.duplicate(), "shape": shape})
	return m


func _chest() -> Vector2:
	return d.global_position + Vector2(float(d.facing) * 6.0, -56.0)


func _attack_tick() -> void:
	match move:
		&"shards":
			_ring(false)
		&"spiral":
			_spiral()
		&"converge":
			_converge()
		&"plunge":
			_plunge()
		&"lance":
			_lance()
		&"curtain":
			_curtain()
		&"eyes":
			_eyes()
		&"storm":
			_storm()
		&"grid":
			_grid()
		&"plume":
			_plume()
		_:
			_end_move()


func _cast_drift(scale: float = 0.25) -> void:
	_circle(1.2 if d.punish_on else scale)


## The Shard Ring: chest open (40, the key held 10+); 8 gold shards widen out of its chest slowly (0.8 px a tick, turning gently), two wide
## gaps (2 empty slots of 10, opposite); parry one back for damage, or stand in a gap. A ring marks where it forms from 10.
func _ring(_spiral_on: bool) -> void:
	if _beat_hold(40):
		return
	_cast_drift()
	if t == 1:
		_play(&"p3_cast_open", &"shards_windup")
	if t == 10:
		_mark([Rect2(_chest() - Vector2(40.0, 40.0), Vector2(80.0, 80.0))], 32, DesireFinaleHazards.DangerMark.RING)
	if t == 40:
		_play(&"p3_cast_open_hold", &"shards_strike")
		var c: Vector2 = _chest()
		var g: int = rng.randi_range(0, 9)
		var sp: float = 0.006 * (1.0 if rng.randf() < 0.5 else -1.0)
		# Run 19 A (GG via the brief: "the Shard Ring is all gold"): 1-2 of the 8 are gold (parry one back), the rest crimson (dodge)
		var golds: Array[int] = [(g + 2 + rng.randi_range(0, 2)) % 10]
		if d.hp_ratio() < 0.5 or F2Tunables.get_b(&"r20_sky_more_gold", true):  # Run 20 B (parry style 25% in the Fall): always 2
			golds.append((golds[0] + 5) % 10)
		for i: int in 10:
			if i == g or i == (g + 5) % 10:
				continue
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, c, Vector2.ZERO, &"shard", i in golds, 3)
			if s == null:
				continue
			s.centre = c
			s.orbit_a = TAU * float(i) / 10.0
			s.radius = 20.0
			s.spin = sp
			s.speed = 0.8
			s.life = 320
			s.half = Vector2(3.0, 4.0)
	if t == 70:
		_play(&"p3_cast_open_recover", &"shards_recover")
		d._begin_punish()
	if t >= 70 + 24:
		_end_move()


## The Spiral (below 35%): chest open; two arms of crimson shards turn out of it, one pair every 7 ticks for 84 ticks (the arms turn 12 deg a
## pair, so the gaps between the arms are wide and turn too); a ring marks the chest from 10.
func _spiral() -> void:
	_cast_drift()
	if t == 1:
		_play(&"p3_cast_open", &"shards_windup")
		mv["a0"] = rng.randf() * TAU
	if t == 10:
		_mark([Rect2(_chest() - Vector2(30.0, 30.0), Vector2(60.0, 60.0))], 32, DesireFinaleHazards.DangerMark.RING)
	if t == 40:
		_play(&"p3_cast_open_hold", &"shards_strike")
	if t >= 40 and t < 124 and (t - 40) % 7 == 0:
		var a: float = float(mv["a0"]) + float(t - 40) / 7.0 * deg_to_rad(12.0)
		for k: int in 2:
			var dir: Vector2 = Vector2.from_angle(a + PI * float(k))
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, _chest() + dir * 14.0, dir * 1.6, &"shard", false, 3)
			if s != null:
				s.life = 200
				s.half = Vector2(3.0, 4.0)
	if t == 124:
		_play(&"p3_cast_open_recover", &"shards_recover")
		d._begin_punish()
	if t >= 124 + 24:
		_end_move()


## THE CONVERGING SPIRAL (Run 20 B): its chest opens; round where he is a wide ring shows, thin and dim, its gap open (40 ticks). It lights
## and CLOSES on that point while its gap turns (a spiral): get out through the gap. Shards ride the ring. As it closes, two rings arm on
## the point (their gaps shown) and burst outward, the gap of each 60 px to one side of him, then the other: step into each. One shard
## riding the closing ring is gold (parry it back: the Fall's parry moment).
const CONVERGE_R: float = 140.0


func _converge() -> void:
	_cast_drift()
	if t == 1:
		_play(&"p3_cast_open", &"shards_windup")
	if t == 6:
		var p: Vector2 = _hc() + Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-16.0, 16.0))
		# (gallery B: at the frame's edge the ring ran off screen; balance b2: clamping it whole into the view put him ON the ring as it lit,
		# 10 hits in 7) its middle stays 70 px inside the view and he is always well inside it (70+ px from its band): a part off screen
		# never reaches him
		var vw: Vector2 = _view().position
		p.x = clampf(p.x, vw.x + 70.0, vw.x + 570.0)
		p.y = clampf(p.y, vw.y + HUD_BAND_PX + 40.0, vw.y + 290.0)
		mv["p"] = p
		# (balance b1: 8 hits in 6 starts) his way out of a closing ring is his drift: the gap opens to his left or right (within 35 deg of
		# level) and turns slowly (25 deg over the whole close), never toward straight up or down
		var ga: float = (0.0 if rng.randf() < 0.5 else PI) + deg_to_rad(rng.randf_range(-35.0, 35.0))
		var spin: float = 0.004 * (1.0 if rng.randf() < 0.5 else -1.0)
		mv["spin"] = spin
		var close_v: float = -F2Tunables.get_f(&"r20_converge_px_t", 1.0)
		var r0: float = maxf(CONVERGE_R, p.distance_to(_hc()) + 70.0)
		var s: DesireSweep = DesireSweep.ring(d.get_tree(), d, p, r0, close_v, ga, 1.3, 40, 3)  # (b3: 9 hits in 6) a 75 deg gap
		if s != null:
			s.gap_spin = spin
			s.view_lock = true
			mv["ring"] = s
		d.marks_shown.append({"move": move, "from": t, "active": t + 40, "rects": [Rect2(p - Vector2(CONVERGE_R, CONVERGE_R), Vector2(CONVERGE_R, CONVERGE_R) * 2.0)], "shape": &"ring"})
		d.hook(&"dsr_converge")
	if t == 40:
		_play(&"p3_cast_open_hold", &"shards_strike")
	var rg0: Variant = mv.get("ring")
	if rg0 != null and is_instance_valid(rg0):
		for i: int in 6:
			var sh3: Variant = mv.get("sh_%d" % i)
			if sh3 != null and is_instance_valid(sh3):
				(sh3 as DesireShot).centre = (rg0 as DesireSweep).centre  # the shards ride the ring (it rides the camera)
	if t == 46:
		# shards ride the ring from the moment it lights (they turn with its gap and close with it); the one opposite the gap is gold
		var rg1: Variant = mv.get("ring")
		if rg1 != null and is_instance_valid(rg1):
			var ring: DesireSweep = rg1 as DesireSweep
			var n: int = 6
			for i: int in n:
				var a: float = ring.gap_a + ring.gap_w * 0.5 + 0.25 + (TAU - ring.gap_w - 0.5) * float(i) / float(n - 1)
				var sh: DesireShot = DesireShot.fire(d.get_tree(), d, ring.centre + Vector2.from_angle(a) * ring.radius, Vector2.ZERO, &"shard", i == n / 2, 3)
				if sh == null:
					continue
				sh.centre = ring.centre
				sh.orbit_a = a
				sh.radius = ring.radius
				sh.spin = float(mv.get("spin", 0.0))
				sh.speed = -F2Tunables.get_f(&"r20_converge_px_t", 1.0)
				sh.life = int(ring.radius / maxf(0.1, -sh.speed)) - 4
				sh.half = Vector2(3.0, 4.0)
				mv["sh_%d" % i] = sh
	# the burst: two rings arm on the point as the closing ring nears it (their 30-tick tell overlaps its end), then widen
	var bursts: int = 2 if d.hp_ratio() < 0.5 else 1  # (balance b1) one burst ring until its last half
	for k: int in bursts:
		if t == 46 + 84 + k * 26:
			var c: Vector2 = mv.get("p", _hc()) as Vector2
			var rg: Variant = mv.get("ring")
			if rg != null and is_instance_valid(rg):
				c = (rg as DesireSweep).centre  # it rode the camera
			var hp: Vector2 = _hc()
			var r: float = maxf(60.0, c.distance_to(hp))
			var tang: Vector2 = (hp - c).normalized().orthogonal()
			# the first burst's gap opens ON him (hold your line), the second 60 px to one side (a dive or a flare)
			var side_s: float = 0.0 if k == 0 else (1.0 if rng.randf() < 0.5 else -1.0)
			var at: Vector2 = hp + tang * side_s * 60.0
			# (r20_b_patterns: 29 px when he was 30 px from the point) the gap is 2.6 hero widths where it meets HIM, however near he is
			var w: float = clampf(DesireSweep.HERO_W * 4.0 / maxf(20.0, c.distance_to(hp)), 0.5, 2.0)  # (b3) 4 hero widths: he is still drifting out of the close
			var b: DesireSweep = DesireSweep.ring(d.get_tree(), d, c, 10.0, F2Tunables.get_f(&"r20_burst_px_t", 1.9), (at - c).angle(), w, 32, 3)
			if b != null:
				b.view_lock = true
				b._cam_last = (mv["ring"] as DesireSweep)._cam_last if mv.get("ring") != null and is_instance_valid(mv.get("ring")) else Vector2.INF
	if t == 46 + 84 + 26 + 32:
		_play(&"p3_cast_open_recover", &"shards_recover")
		d._begin_punish()
	if t >= 46 + 84 + 26 + 32 + 30:
		_end_move()


## The Plunge: it coils on its dive line (44, the key held 10, gold from 14), ONE diagonal band shows from 14 and is fixed on 32; it dives
## along it (12, afterimage) through where he was and 40 px on. Parried: p3_stagger and a free punish.
func _plunge() -> void:
	if t < 44:
		_circle(0.15)
	if t == 1:
		_play(&"p3_plunge_windup", &"lunge_windup")
	if t == 14:
		d.visual.set_tell(&"gold")
	if t >= 14 and t <= 32:
		var from: Vector2 = d.global_position + Vector2(0.0, -40.0)
		var to: Vector2 = _hc()
		var dir: Vector2 = (to - from).normalized() if to.distance_to(from) > 1.0 else Vector2(float(d.facing), 0.0)
		var end: Vector2 = to - dir * 52.0  # it stops SHORT of him
		end.y = minf(end.y, _view().end.y - CLOUD_TOP_PX)  # Run 19 A: never below the cloud tops: its claw reaches him, its body never ends inside him (critic, Build 1)
		mv["from"] = from
		mv["to"] = end
		var rs: Array[Rect2] = [Rect2(from, Vector2.ONE), Rect2(to + dir * 8.0, Vector2.ONE)]  # the band the claw sweeps, to him
		if t == 14:
			_mark(rs, 44 - 14 + 2, DesireFinaleHazards.DangerMark.LINE, 1 if end.x >= from.x else -1)
		elif not marks.is_empty() and is_instance_valid(marks[-1]):
			(marks[-1] as DesireFinaleHazards.DangerMark).set_rects(rs)
	if t == 44:
		_play(&"p3_plunge", &"lunge_strike")
		d.visual.afterimage = true
		mv["start"] = Vector2(d._fx, d._fy)
		strike_touched = false
	if t >= 44 and t < 56:
		var k: float = float(t - 43) / 12.0
		var e: float = 1.0 - pow(1.0 - k, 2.0)
		var p: Vector2 = (mv["start"] as Vector2) + ((mv["to"] as Vector2) - (mv["from"] as Vector2)) * e
		d._fx = p.x
		d._fy = p.y
		var lead: Vector2 = ((mv["to"] as Vector2) - (mv["from"] as Vector2)).normalized() * 34.0
		_strike(Rect2(d.global_position + lead + Vector2(-30.0, -76.0), Vector2(60.0, 60.0)), true)
	if t == 56:
		strike_rect = Rect2()
		d.visual.set_tell(&"")
		d.visual.afterimage = false
		_play(&"p3_plunge_recover", &"lunge_recover")
		d._begin_punish()
	if t >= 56 + 24:
		_end_move()


## The Sky Lance: it points down at his column (44, held 12); a column of falling light at his x from 10, fixed on 30; the lance comes down
## it on 44 (14 ticks). Move sideways.
func _lance() -> void:
	_cast_drift(0.08)  # Run 20 B (the audit: 37 px of drift on one wingless pointing drawing read as a slide): it hangs nearly still while it points
	if t == 1:
		_play(&"p3_lance", &"lance_windup")
	var v: Rect2 = _view()
	if t <= 20:  # Run 19 balance (40% in the Fall, where he steers slowly): the column is fixed 24 ticks before the lance (was 14)
		mv["x"] = d.hero.global_position.x
	var x: float = float(mv.get("x", d.hero.global_position.x))
	if t == 10:
		_mark([Rect2(x - 12.0, v.position.y + 40.0, 24.0, v.size.y - 40.0)], 34 + 2, DesireFinaleHazards.DangerMark.COLUMN)
	if t > 10 and t <= 20 and not marks.is_empty() and is_instance_valid(marks[-1]):
		(marks[-1] as DesireFinaleHazards.DangerMark).set_rects([Rect2(x - 12.0, v.position.y + 40.0, 24.0, v.size.y - 40.0)] as Array[Rect2])
	if t >= 44 and t < 58:
		strike_rect = Rect2(x - 12.0, v.position.y + 40.0, 24.0, v.size.y - 40.0)
		_strike(strike_rect, false)
		if t == 44:
			Events.camera_shake.emit(2, 8)
			var beam: LanceBeam = LanceBeam.new()
			beam.h = v.size.y - 40.0
			beam.life = 14
			FxSpawner.fx_root(d.get_tree()).add_child(beam)
			beam.global_position = Vector2(x, v.position.y + 40.0).round()
	if t == 58:
		strike_rect = Rect2()
		d._begin_punish()
	if t >= 58 + 30:
		_end_move()


## The Feather Curtain: wings sweep up (40, held 10); a wall of feathers rises from the bottom of the view past him (2.2 px a tick) with 1-2
## gaps 64 px wide that slide sideways (0.5 px a tick). Flares mark where the wall will come up, the gaps dark, from 10.
func _curtain() -> void:
	_cast_drift()
	if t == 1:
		_play(&"p3_curtain", &"rain_windup")
		var v: Rect2 = _view()
		var n_gaps: int = 2 if d.hp_ratio() < 0.5 else 1
		var gaps: Array[float] = []
		for i: int in n_gaps:
			# Run 19 balance (80% in every retune): the first gap opens within 40 px of where he is when the wings sweep up (hold your line
			# or drift into it); a second, below half health, elsewhere
			var gx0: float = d.hero.global_position.x + (rng.randf_range(-40.0, 40.0) if i == 0 else rng.randf_range(-220.0, 220.0))
			gaps.append(clampf(gx0, v.position.x + 60.0, v.end.x - 60.0))
		mv["gaps"] = gaps
		mv["slide"] = 0.0  # Run 19 balance (80%): the gaps stay where the band shows them (a sliding gap left the warning behind)
	if t == 10:
		# Run 19 A (GG's Fall note, the brief: "its warning becomes a glowing band, NEVER a row of ticks"): one glowing band along the bottom
		# of the view where the wall will rise, broken only where the gaps are
		var v2: Rect2 = _view()
		var rs: Array[Rect2] = []
		var x0: float = v2.position.x + 4.0
		var gl: Array = (mv.get("gaps", []) as Array).duplicate()
		gl.sort()
		for g: Variant in gl:
			var gx: float = float(g)
			if gx - 58.0 > x0 + 8.0:
				rs.append(Rect2(x0, v2.end.y - 16.0, gx - 58.0 - x0, 12.0))
			x0 = gx + 58.0
		if v2.end.x - 4.0 > x0 + 8.0:
			rs.append(Rect2(x0, v2.end.y - 16.0, v2.end.x - 4.0 - x0, 12.0))
		_mark(rs, 32, DesireFinaleHazards.DangerMark.GLOW)
	if t == 40:
		var v3: Rect2 = _view()
		var c: CurtainHazard = CurtainHazard.new()
		c.owner_node = d
		c.gaps = (mv["gaps"] as Array).duplicate()
		c.slide = float(mv["slide"])
		c.x0 = v3.position.x
		c.x1 = v3.end.x
		c.y = v3.end.y - 6.0
		c.top = v3.position.y - 20.0
		FxSpawner.fx_root(d.get_tree()).add_child(c)
		mv["curtain"] = c
	if t == 70:
		_play(&"p3_glide")
		d._begin_punish()
	var cv: Variant = mv.get("curtain", null)
	if t >= 70 and (not is_instance_valid(cv) or t > 300):
		_end_move()


func _in_gap(x: float, shift: float) -> bool:
	for g: Variant in (mv.get("gaps", []) as Array):
		if absf(x - (float(g) + shift)) < 58.0:
			return true
	return false


## Hungry Eyes: hands to its face (40, held 10), then flung open: 3 eyes curve after him under the caps (100 ticks), then fly straight.
## One hit cuts each; each cut gives him mana. Flares mark where they open from 10.
func _eyes() -> void:
	if _beat_hold(40):
		return
	_cast_drift()
	if t == 1:
		_play(&"p3_eyes", &"fan_windup")
	var spots: Array[Vector2] = []
	for i: int in 3:
		spots.append(_chest() + Vector2.from_angle(-PI * 0.5 + (float(i) - 1.0) * 0.9) * 30.0)
	if t == 10:
		var rs: Array[Rect2] = []
		for p: Vector2 in spots:
			rs.append(Rect2(p - Vector2(2, 2), Vector2(4, 4)))
		_mark(rs, 32, DesireFinaleHazards.DangerMark.FLARE)
	if t == 40:
		for i: int in 3:
			var dir: Vector2 = (spots[i] - _chest()).normalized()
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, spots[i], dir * DesireShot.speed_cap_px_t(d.hero), &"wisp", false, 3)
			if s == null:
				continue
			s.cuttable = true
			s.homing_f = 100
			s.life = 240
			s.half = Vector2(4.0, 4.0)
			s.on_cut = on_eye_cut
	if t == 50:
		_play(&"p3_eyes_recover", &"fan_recover")
		d._begin_punish()
	if t >= 50 + 24:
		_end_move()


## A release waits for the next beat (<= 1 beat; never shortens a tell). Holds the clock on `at`; live marks live as long.
func _beat_hold(at: int) -> bool:
	if t != at:
		return false
	var key: String = "bw_%d" % at
	if not mv.has(key):
		mv[key] = DesireTall.beat_wait()
	if int(mv[key]) <= 0:
		return false
	mv[key] = int(mv[key]) - 1
	t -= 1
	for m: Variant in marks:
		if not is_instance_valid(m):
			continue  # cleared from outside (a phase end, a test)
		var dm: DesireFinaleHazards.DangerMark = m as DesireFinaleHazards.DangerMark
		if dm != null:
			dm.life += 1
	_cast_drift()
	return true


func _wing_tips() -> Array[Vector2]:
	var l: Vector2 = d.visual.socket(&"wing_l")
	var r: Vector2 = d.visual.socket(&"wing_r")
	if l == Vector2.ZERO or l == d.global_position:
		l = d.global_position + Vector2(-46.0, -78.0)
	if r == Vector2.ZERO or r == d.global_position:
		r = d.global_position + Vector2(46.0, -78.0)
	return [l, r]


## THE WING STORM: its wings sweep up (a flare at each wing tip from 8), and from 40 (+ a beat) each wing throws an arc of 6 feathers,
## one every 5 ticks, curving toward the other side so the two arcs cross in front of him. The first feather of each arc shows its path.
func _storm() -> void:
	if _beat_hold(40):
		return
	_cast_drift()
	if t == 1:
		_play(&"p3_curtain", &"rain_windup")
	var tips: Array[Vector2] = _wing_tips()
	if t == 8:
		_mark([Rect2(tips[0] - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Rect2(tips[1] - Vector2(2.0, 2.0), Vector2(4.0, 4.0))], 32, DesireFinaleHazards.DangerMark.FLARE)
	if t >= 40 and t < 40 + 6 * DesireInfernal.count(4) and (t - 40) % 6 == 0:  # Run 19 balance (73%): 4 a wing (was 6), 6 ticks apart, slower; Run 21 D: 6 a wing
		var hc: Vector2 = _hc()
		for k: int in 2:
			var from: Vector2 = tips[k]
			var side: float = -1.0 if k == 0 else 1.0
			var aim: float = (hc - from).angle() + side * deg_to_rad(34.0)  # it leaves wide and curves in across him
			# Run 20 B (the Fall's parry, 25%): the last feather of the right wing is gold (one parry moment in the storm)
			var gold_one: bool = F2Tunables.get_b(&"r20_sky_more_gold", true) and k == 1 and t == 58
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, from, Vector2.from_angle(aim) * 1.9, &"feather", gold_one, 3)
			if s != null:
				s.curve = -side * 0.009
				s.life = 220
				s.half = Vector2(4.0, 4.0)
		if t == 40:
			d.hook(&"dsr_storm")
	if t == 72:
		_play(&"p3_glide")
		d._begin_punish()
	if t >= 72 + 30:
		_end_move()


## THE LANCE GRID: two upright lines (one through him, one 96 px off) and two level lines (one through him, one 80 px off) flash across the
## view from 8; on 44 (+ a beat) lances fly down the upright lines, 16 ticks later along the level ones. A cell off both is safe.
func _grid() -> void:
	if _beat_hold(44):
		return
	_cast_drift(0.08)  # Run 20 B: the pointing pose hangs nearly still (a slide on one drawing otherwise)
	if t == 1:
		_play(&"p3_lance", &"lance_windup")
	if t == 8:
		var v: Rect2 = _view()
		var hc: Vector2 = _hc()
		var sx: float = 96.0 if rng.randf() < 0.5 else -96.0
		var sy: float = 80.0 if hc.y < v.get_center().y else -80.0
		var ups: Array[float] = [clampf(hc.x, v.position.x + 20.0, v.end.x - 20.0), clampf(hc.x + sx, v.position.x + 20.0, v.end.x - 20.0)]
		var levels: Array[float] = [clampf(hc.y + sy * 0.75, v.position.y + 50.0, v.end.y - 20.0)]  # Run 19 balance (71%): the level line 60 px off him (a line not to move into)
		var lines: Array = []
		for x: float in ups:
			lines.append([Vector2(x, v.position.y + 44.0), Vector2(x, v.end.y - 2.0), 44])
		levels.resize(1)  # Run 19 balance (75%): one level line (was 2): two upright + one level, the cells are wide
		for y: float in levels:
			var lr: bool = rng.randf() < 0.5
			lines.append([Vector2(v.position.x + 2.0 if lr else v.end.x - 2.0, y), Vector2(v.end.x - 2.0 if lr else v.position.x + 2.0, y), 64])
		mv["lines"] = lines
		for ln: Variant in lines:
			var a: Array = ln as Array
			_mark([Rect2(a[0] as Vector2, Vector2.ONE), Rect2(a[1] as Vector2, Vector2.ONE)], int(a[2]) - 8 + 2, DesireFinaleHazards.DangerMark.LINE, 1)
	for ln2: Variant in (mv.get("lines", []) as Array):
		var b: Array = ln2 as Array
		if t == int(b[2]):
			var p0: Vector2 = b[0] as Vector2
			var p1: Vector2 = b[1] as Vector2
			var spd: float = F2Tunables.get_f(&"r19_lance_px_t", 7.0)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, p0, (p1 - p0).normalized() * spd, &"lance", false, 3)
			if s != null:
				s.life = int(p0.distance_to(p1) / spd) + 2
				s.half = Vector2(4.0, 4.0)
	if t == 64:
		_play(&"p3_glide")
		d._begin_punish()
	if t >= 64 + 40:
		_end_move()


## THE PLUME BARRAGE: its hand comes up (a flare from 8); from 40 (+ a beat) three bursts of 3 feathers, 18 ticks apart, each aimed at him
## then (8 deg apart); the last burst's middle feather is gold (parry it back).
func _plume() -> void:
	if _beat_hold(40):
		return
	_cast_drift()
	if t == 1:
		_play(&"p3_eyes", &"fan_windup")
	var hand: Vector2 = _chest() + Vector2(float(d.facing) * 18.0, 4.0)
	if t == 8:
		_mark([Rect2(hand - Vector2(2.0, 2.0), Vector2(4.0, 4.0))], 32, DesireFinaleHazards.DangerMark.FLARE)
	for b: int in 2:  # Run 19 balance (47%, 22 hits in 11 fights): 2 bursts, 24 ticks apart, slower
		if t == 40 + b * 24:
			var aim: float = (_hc() - hand).angle()
			var salvo: int = DesireShot.new_salvo()
			for i: int in 3:
				var s: DesireShot = DesireShot.fire(d.get_tree(), d, hand, Vector2.from_angle(aim + (float(i) - 1.0) * deg_to_rad(11.0)) * 2.1, &"feather", b == 1 and i == 1, 3)  # (b3: the Plume went 24% -> 56% with a gold middle in both bursts: back to one)
				if s != null:
					s.life = 220
					s.half = Vector2(4.0, 4.0)
					s.salvo = salvo
	if t == 80:
		_play(&"p3_eyes_recover", &"fan_recover")
		d._begin_punish()
	if t >= 80 + 30:
		_end_move()


## An eye cut by his blow gives him mana (Hungry Eyes: "cut them for mana").
func on_eye_cut() -> void:
	eyes_cut += 1
	if d.hero != null and d.hero.combat != null:
		d.hero.combat.gain_mana(MANA_PER_EYE)


func _strike(r: Rect2, gold: bool) -> void:
	strike_rect = r
	for n: Node in d.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = hb.global_rect()
		if not r.intersects(hr):
			continue
		_marked.append(hb)
		strike_touched = true
		var info: HitInfo = HitInfo.new()
		info.attacker = d
		info.damage = 1
		info.team = &"enemy"
		info.kind = &"gold" if gold else &"red"
		info.parryable = gold
		info.source_pos = d.global_position
		var o: Rect2 = r.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		info.knockback = Vector2(float(d.facing) * 160.0, -60.0)
		info.hitstop_f = BossRunner.hitstop_frames()
		if hb.receive(info):
			BossRunner.hit_shake()


func on_parried(hit: HitInfo) -> void:
	if hit != null and hit.projectile != null:
		return
	if move == &"plunge":
		_end_marks()
		d.visual.set_tell(&"")
		d.visual.afterimage = false
		strike_rect = Rect2()
		move = &""
		d.move_id = &""
		d.attack_id = &""
		stagger_left = 90
		vel = Vector2(-float(d.facing) * 3.0, -1.5)
		_play(&"p3_stagger", &"parried_reel")
		d.parry_opens += 1
		d.parry_open_on = true
		d._begin_punish()
		gap = 30


func on_hurt() -> void:
	if move == &"" and stagger_left <= 0 and d.visual.anim in [&"p3_glide", &"fall_idle"]:
		_play(&"p3_hurt", &"hurt")


# ---------------------------------------------------------------------------------------------------------------------
## The Feather Curtain: one wall of feathers rising past him with its gaps (counted as ONE pattern, not one shot a feather). Drawn feather by
## feather (a quill and a crimson vane every 16 px); a gap is 64 px of nothing; the gaps slide.
class CurtainHazard:
	extends Node2D
	var owner_node: DesireFinale = null
	var gaps: Array = []
	var slide: float = 0.5
	var x0: float = 0.0
	var x1: float = 640.0
	var y: float = 0.0
	var top: float = 0.0
	var age: int = 0
	var exempt: bool = false
	var _marked: Array[Hurtbox] = []

	func _ready() -> void:
		add_to_group(DesireHazards.GROUP)
		z_as_relative = false
		z_index = DesireShot.Z_SHOTS  # Run 19 A: over everything but the HUD, like every shot

	func despawn() -> void:
		queue_free()

	func _gap(x: float) -> bool:
		for g: Variant in gaps:
			if absf(x - (float(g) + slide * float(age))) < 58.0:
				return true
		return false

	func _physics_process(_delta: float) -> void:
		age += 1
		y -= 1.4
		queue_redraw()
		if not is_instance_valid(owner_node) or y < top:
			queue_free()
			return
		for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
			var hb: Hurtbox = n as Hurtbox
			if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb):
				continue
			var hr: Rect2 = hb.global_rect()
			if hr.position.y > y + 6.0 or hr.end.y < y - 6.0:
				continue
			var cx: float = hr.get_center().x
			if _gap(cx) or cx < x0 or cx > x1:
				continue
			_marked.append(hb)
			var info: HitInfo = HitInfo.new()
			info.attacker = owner_node
			info.damage = 1
			info.team = &"enemy"
			info.kind = &"red"
			info.source_pos = Vector2(cx, y + 10.0)
			info.contact = Vector2(cx, y).round()
			info.knockback = Vector2(0.0, -120.0)
			info.hitstop_f = BossRunner.hitstop_frames()
			hb.receive(info)

	## Run 19 A (the lead: "a row of red ticks across the whole width"): a WALL, not a row: one continuous crimson band with a 1 px ink
	## edge, crowded with overlapping feathers (every 6 px, heights in a slow wave), broken only at the gaps (their edges lit ivory).
	func _draw() -> void:
		var ink: Color = DesireShot.INK
		var x: int = int(x0) + 2
		var run_from: int = -1
		while x <= int(x1) - 2:
			var solid: bool = not _gap(float(x))
			if solid and run_from < 0:
				run_from = x
			if (not solid or x >= int(x1) - 3) and run_from >= 0:
				var w: int = x - run_from
				var yb: float = roundf(y)
				draw_rect(Rect2(run_from - 1, yb - 4.0, w + 2, 9.0), ink)
				draw_rect(Rect2(run_from, yb - 3.0, w, 7.0), Color("5a1e2e"))
				draw_rect(Rect2(run_from, yb - 2.0, w, 3.0), Color("c02a5a"))
				draw_rect(Rect2(run_from, yb - 1.0, w, 1.0), DesireFinale.DANGER)
				for fx: int in range(run_from + 1, x - 2, 3):  # a crowd of feathers, never a comb
					var hgt: int = 7 + int(3.0 * sin(float(fx) * 0.15 + float(age) * 0.12))
					draw_rect(Rect2(fx - 1, yb - 3.0 - float(hgt) - 1.0, 4.0, float(hgt) + 2.0), ink)
					draw_rect(Rect2(fx, yb - 3.0 - float(hgt), 2.0, float(hgt)), Color("c02a5a"))
					draw_rect(Rect2(fx, yb - 3.0 - float(hgt), 1.0, 2.0), Color("f8f2e0"))
				draw_rect(Rect2(run_from, yb - 4.0, 1.0, 9.0), Color("f8f2e0"))  # the gap's edges lit
				draw_rect(Rect2(x - 1, yb - 4.0, 1.0, 9.0), Color("f8f2e0"))
				run_from = -1
			x += 1


## The Sky Lance itself: one solid beam of light down his column (an ivory core, crimson-magenta either side), flickering for its 14 ticks.
## No edge lines, no dotted fill (the critic, Build 1).
class LanceBeam:
	extends Node2D
	var h: float = 300.0
	var life: int = 14
	var age: int = 0

	func _ready() -> void:
		z_index = 2
		add_to_group(DesireHazards.GROUP)

	func despawn() -> void:
		queue_free()

	func _physics_process(_delta: float) -> void:
		age += 1
		queue_redraw()
		if age >= life:
			queue_free()

	func _draw() -> void:
		var w: int = 10 if age < life - 4 else 6
		draw_rect(Rect2(-w / 2, 0, w, h), DesireFinale.DANGER)
		draw_rect(Rect2(-1, 0, 2, h), Color(2.2, 2.0, 2.1, 1.0) if age % 2 == 0 else Color("f8f2e0"))
