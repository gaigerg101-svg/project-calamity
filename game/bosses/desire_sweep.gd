class_name DesireSweep
extends DesireShot
## Run 20 lane B (brief R5: "replace the weak attacks with better patterns in the spirit of Calamity's bosses"): ONE drawn hazard that is a
## whole shape, not a shot: an expanding (or closing) RING with a gap, or a SEGMENT (a ray from its hand to the floor, a slanted wall of
## shards) with a gap. It is one node of the phase's shot budget (it is a DesireShot, in its group), crimson-magenta (dodge, never gold,
## never cut), with the 1 px dark outline (INK) on both sides of its band.
##   arm_f  the tell: it sits where it will start, drawn thin and dim WITH ITS GAP, harmless, for at least 30 ticks (brief: a tell of 30+
##          ticks in its own shape); then it lights and moves.
##   the gap  at least 2 hero widths wide where it meets him (the patterns size it; `gap_px_at` reports it for the tests).
## Patterns: DesireTall (Halo Rings, Gilded Rays), DesireCrawl (Shard Walls), DesireSky (the Converging Spiral).

const RING: StringName = &"ring"
const SEG: StringName = &"seg"
const HERO_W: float = 22.0  ## his drawn width (DesireFinale.HERO_DRAWN_HALF x 2): the gap rule is 2 of these
static var made: int = 0  ## tests

var mode: StringName = RING
var arm_f: int = 36
var thick: float = 3.0
# RING
var gap_a: float = 0.0  ## the gap's middle (radians)
var gap_w: float = 0.9  ## the gap's whole width (radians)
var gap_spin: float = 0.0  ## radians a tick the gap turns
var end_r: float = 520.0
# SEG: from a to b (world), the gap g0..g1 in px along it from a
var a: Vector2 = Vector2.ZERO
var b: Vector2 = Vector2.ZERO
var va: Vector2 = Vector2.ZERO
var vb: Vector2 = Vector2.ZERO
var g0: float = -1.0
var g1: float = -1.0
var gv: float = 0.0  ## px a tick the gap slides along it
var follow_off: Vector2 = Vector2.INF  ## a ray: `a` stays at its owner's position + this (its hand moves with it)
var b_min_x: float = -INF  ## a ray's floor end stays inside the room
var b_max_x: float = INF
var view_lock: bool = false  ## the Fall: it rides with the camera (the world scrolls past him), not the world
var _cam_last: Vector2 = Vector2.INF
var shards: bool = false  ## a wall of glass panes (the Shard Walls): a row of upright diamonds along it, not a beam
var kill_y: float = INF  ## a falling wall: gone once all of it is below this (the deck)
var hits: int = 0  ## tests
var lit_t: int = -1  ## ticks since it lit (-1: still its tell)


static func ring(tree: SceneTree, from: Node2D, c: Vector2, r0: float, dr: float, gap_mid: float, gap_width: float, tell: int, phase: int) -> DesireSweep:
	if not DesireShot.can_spawn(tree, phase):
		return null
	var s: DesireSweep = DesireSweep.new()
	s.mode = RING
	s.owner_node = from
	s.centre = c
	s.radius = r0
	s.speed = dr
	s.gap_a = gap_mid
	s.gap_w = gap_width
	s.arm_f = maxi(30, tell)
	s._init_common(tree, c)
	return s


static func seg(tree: SceneTree, from: Node2D, p0: Vector2, p1: Vector2, gap_from: float, gap_to: float, tell: int, phase: int) -> DesireSweep:
	if not DesireShot.can_spawn(tree, phase):
		return null
	var s: DesireSweep = DesireSweep.new()
	s.mode = SEG
	s.owner_node = from
	s.a = p0
	s.b = p1
	s.g0 = gap_from
	s.g1 = gap_to
	s.arm_f = maxi(30, tell)
	s._init_common(tree, p0)
	return s


func _init_common(tree: SceneTree, at: Vector2) -> void:
	look = &"sweep"
	gold = false
	_pos = at
	data = AttackData.new()
	data.id = &"desire_shot"
	data.damage = 1
	life = 9999
	FxSpawner.fx_root(tree).add_child(self)
	global_position = Vector2.ZERO  # it draws in world coordinates
	made += 1
	DesireShot.spawned += 1


func _physics_process(_delta: float) -> void:
	if not active:
		return
	if owner_node == null or not is_instance_valid(owner_node):
		pop(false)
		return
	age += 1
	if view_lock:
		var cam: Camera2D = get_viewport().get_camera_2d() if get_viewport() != null else null
		if cam != null:
			var cc: Vector2 = cam.get_screen_center_position()
			if _cam_last != Vector2.INF:
				var dc: Vector2 = cc - _cam_last
				centre += dc
				a += dc
				b += dc
			_cam_last = cc
	if follow_off != Vector2.INF:
		a = owner_node.global_position + follow_off
	if age > arm_f:
		lit_t = age - arm_f
		if mode == RING:
			radius += speed
			gap_a += gap_spin
			if radius > end_r or radius < 2.0 or (speed > 0.0 and age % 6 == 0 and _past_view()):
				pop(false)
				return
		else:
			a += va
			b += vb
			b.x = clampf(b.x, b_min_x, b_max_x)
			if g0 >= 0.0:
				g0 += gv
				g1 += gv
			if minf(a.y, b.y) > kill_y:
				pop(false)
				return
		_hit_now()
	if age >= life:
		pop(false)
		return
	queue_redraw()


## A widening ring that has left the whole view (every corner inside it) is gone: no rings stacking off screen.
func _past_view() -> bool:
	var cam: Camera2D = get_viewport().get_camera_2d() if get_viewport() != null else null
	if cam == null:
		return false
	var v: Rect2 = Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	var far: float = 0.0
	for q: Vector2 in [v.position, Vector2(v.end.x, v.position.y), v.end, Vector2(v.position.x, v.end.y)]:
		far = maxf(far, q.distance_to(centre))
	return radius - thick > far


func _hit_now() -> void:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = DesireShot.bullet_rect(hb.global_rect())
		var contact: Vector2 = Vector2.INF
		if mode == RING:
			contact = _ring_contact(hr)
		else:
			contact = _seg_contact(hr)
		if contact == Vector2.INF:
			continue
		_marked.append(hb)
		var away: Vector2 = (hr.get_center() - (centre if mode == RING else contact)).normalized()
		var dirx: float = 1.0 if away.x >= 0.0 else -1.0
		var info: HitInfo = HitInfo.from_attack(data, owner_node, int(dirx), contact, BossRunner.hitstop_frames(), &"enemy")
		info.damage = damage
		info.kind = &"red"
		info.parryable = false
		info.source_pos = contact - away * 8.0
		info.knockback = Vector2(dirx * 150.0, -60.0)
		info.contact = contact.round()
		if hb.receive(info):
			hits += 1


## Where its band crosses his bullet box outside the gap (INF: it does not). Lenient: his middle must be outside the gap.
func _ring_contact(hr: Rect2) -> Vector2:
	var near: Vector2 = Vector2(clampf(centre.x, hr.position.x, hr.end.x), clampf(centre.y, hr.position.y, hr.end.y))
	var dmin: float = near.distance_to(centre)
	var dmax: float = 0.0
	for q: Vector2 in [hr.position, Vector2(hr.end.x, hr.position.y), hr.end, Vector2(hr.position.x, hr.end.y)]:
		dmax = maxf(dmax, q.distance_to(centre))
	if radius + thick * 0.5 < dmin or radius - thick * 0.5 > dmax:
		return Vector2.INF
	var ah: float = (hr.get_center() - centre).angle()
	if in_gap(ah):
		return Vector2.INF
	return centre + Vector2.from_angle(ah) * radius


func in_gap(ang: float) -> bool:
	return absf(wrapf(ang - gap_a, -PI, PI)) <= gap_w * 0.5


func _seg_contact(hr: Rect2) -> Vector2:
	var len: float = a.distance_to(b)
	if len < 1.0:
		return Vector2.INF
	var dv: Vector2 = (b - a) / len
	var box: Rect2 = hr.grow(thick * 0.5)
	var s: float = 0.0
	while s <= len:
		if not (g0 >= 0.0 and s >= g0 and s <= g1):
			var p: Vector2 = a + dv * s
			if box.has_point(p):
				# his middle inside the gap's span counts as through (lenient, like the ring)
				if g0 >= 0.0:
					var sm: float = (hr.get_center() - a).dot(dv)
					if sm >= g0 and sm <= g1:
						return Vector2.INF
				return p
		s += 2.0
	return Vector2.INF


## The gap's width in px where the ring meets a point (tests and the pattern's own rule).
func gap_px_at(p: Vector2) -> float:
	if mode == RING:
		return gap_w * p.distance_to(centre)
	return g1 - g0


# ------------------------------------------------------------------ drawing (world coordinates: the node sits at 0,0)
func _draw() -> void:
	var tell: bool = lit_t < 0
	var k: float = clampf(float(age) / float(maxi(1, arm_f)), 0.0, 1.0)
	if mode == RING:
		_draw_ring(tell, k)
	else:
		_draw_seg(tell, k)


func _arc(r: float, c: Color) -> void:
	if r < 1.0:
		return
	var a0: float = gap_a + gap_w * 0.5
	var a1: float = gap_a - gap_w * 0.5 + TAU
	var n: int = clampi(int(r * (a1 - a0) / 3.0), 8, 720)
	draw_arc(centre.round(), roundf(r), a0, a1, n, c, 1.0, false)


func _draw_ring(tell: bool, k: float) -> void:
	if tell:
		# its tell: a thin dim ring where it starts, the gap already open; it brightens and the hot arc runs as it nears
		var flick: bool = (age / 3) % 2 == 0 or k > 0.8
		_arc(radius + 1.0, DesireShot.INK)
		_arc(radius, DesireShot.RED_MID if flick else DesireShot.RED_LO)
		_arc(radius - 1.0, DesireShot.INK)
		return
	_arc(radius + 2.0, DesireShot.INK)
	_arc(radius + 1.0, DesireShot.RED_MID)
	_arc(radius, DesireShot.RED_HOT)
	_arc(radius - 1.0, DesireShot.RED_MID)
	_arc(radius - 2.0, DesireShot.INK)
	# the gap's lips: a short ivory tick at each end so the opening reads at a glance
	for e: float in [gap_a + gap_w * 0.5, gap_a - gap_w * 0.5]:
		var q: Vector2 = (centre + Vector2.from_angle(e) * radius).round()
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), DesireShot.IVORY)


## A segment rasterised by hand (Run 20 B, the gallery at 1x: draw_line's 1 px quads dropped pixels on steep rays, so steep rays read thin
## and shallow ones thick): one step a pixel along the major axis, and at each step a slab across it: INK, then the colour, then the core.
func _slab_line(p: Vector2, q: Vector2, half_w: int, outer: Color, core: Color, hot: Color) -> void:
	# (lane check: a rect per pixel per layer cost the Hall 2+ ms) consecutive steps on the same minor coordinate are one run: one rect a layer
	var d: Vector2 = q - p
	var n: int = int(maxf(absf(d.x), absf(d.y)))
	if n < 1:
		return
	var steep: bool = absf(d.y) > absf(d.x)
	var run_start: Vector2 = p.round()
	var run_len: int = 1
	for i: int in range(1, n + 2):
		var c: Vector2 = (p + d * float(mini(i, n)) / float(n)).round()
		var same: bool = i <= n and ((steep and c.x == run_start.x) or (not steep and c.y == run_start.y))
		if same:
			run_len += 1
			continue
		# emit the run from run_start along the major axis
		var lo_major: float = minf(run_start.y, run_start.y + float(run_len - 1) * signf(d.y)) if steep else minf(run_start.x, run_start.x + float(run_len - 1) * signf(d.x))
		var ln: float = float(run_len)
		if steep:
			draw_rect(Rect2(run_start.x - float(half_w + 1), lo_major, float(half_w * 2 + 3), ln), DesireShot.INK)
			if half_w > 0:
				draw_rect(Rect2(run_start.x - float(half_w), lo_major, float(half_w * 2 + 1), ln), outer)
			draw_rect(Rect2(run_start.x, lo_major, 1.0, ln), hot if half_w > 0 else core)
		else:
			draw_rect(Rect2(lo_major, run_start.y - float(half_w + 1), ln, float(half_w * 2 + 3)), DesireShot.INK)
			if half_w > 0:
				draw_rect(Rect2(lo_major, run_start.y - float(half_w), ln, float(half_w * 2 + 1)), outer)
			draw_rect(Rect2(lo_major, run_start.y, ln, 1.0), hot if half_w > 0 else core)
		run_start = c
		run_len = 1


## The Shard Walls: a pane of rose-window glass every 8 px along the wall (upright diamonds 5 x 11, a 1 px INK rim, a lit edge), a dim
## crimson thread joining them so the wall reads as one thing.
static var _pane: ImageTexture = null


## One pane drawn once into a texture (RGBAH keeps the HDR crimson): 7 x 13, the INK rim, the mid body, a hot left edge, an ivory glint.
## (the lane check: drawing each pane as ~25 rects cost the Cloister 4 ms a frame with three walls up)
static func pane_tex() -> ImageTexture:
	if _pane != null:
		return _pane
	var img: Image = Image.create(7, 13, false, Image.FORMAT_RGBAH)
	img.fill(Color(0, 0, 0, 0))
	for y: int in range(-6, 7):
		var hw: int = 2 - absi(y) / 3
		for x: int in range(-hw - 1, hw + 2):
			img.set_pixel(x + 3, y + 6, DesireShot.INK)
	for y: int in range(-5, 6):
		var hw2: int = 2 - absi(y) / 3
		for x: int in range(-hw2, hw2 + 1):
			img.set_pixel(x + 3, y + 6, DesireShot.RED_HOT if x == -hw2 else DesireShot.RED_MID)
	for y: int in range(-2, 1):
		img.set_pixel(3, y + 6, DesireShot.IVORY)
	_pane = ImageTexture.create_from_image(img)
	return _pane


func _shard_row(p: Vector2, q: Vector2) -> void:
	var len: float = p.distance_to(q)
	if len < 1.0:
		return
	var dv: Vector2 = (q - p) / len
	draw_line(p.round() + Vector2(0.5, 0.5), q.round() + Vector2(0.5, 0.5), DesireShot.RED_LO, 1.0, false)  # the dim thread joining them
	var tex: ImageTexture = pane_tex()
	var s: float = 4.0
	while s < len - 2.0:
		draw_texture(tex, (p + dv * s).round() - Vector2(3.0, 6.0))
		s += 8.0


func _pieces() -> Array:
	var len: float = a.distance_to(b)
	if len < 1.0:
		return []
	var dv: Vector2 = (b - a) / len
	if g0 < 0.0 or g0 >= len or g1 <= 0.0:
		return [[a, b]]
	var out: Array = []
	if g0 > 0.0:
		out.append([a, a + dv * g0])
	if g1 < len:
		out.append([a + dv * g1, b])
	return out


func _draw_seg(tell: bool, k: float) -> void:
	for pc: Array in _pieces():
		var p: Vector2 = pc[0] as Vector2
		var q: Vector2 = pc[1] as Vector2
		if tell:
			var flick: bool = (age / 3) % 2 == 0 or k > 0.8
			_slab_line(p, q, 0, DesireShot.RED_LO, DesireShot.RED_MID if flick else DesireShot.RED_LO, DesireShot.RED_MID)
		elif shards:
			_shard_row(p, q)
		else:
			_slab_line(p, q, 1, DesireShot.RED_MID, DesireShot.RED_MID, DesireShot.RED_HOT)
	if g0 >= 0.0 and not tell:
		var len: float = maxf(1.0, a.distance_to(b))
		var dv: Vector2 = (b - a) / len
		for e: float in [g0, g1]:
			if e > 0.0 and e < len:
				draw_rect(Rect2((a + dv * e).round() - Vector2(1, 1), Vector2(3, 3)), DesireShot.IVORY)
