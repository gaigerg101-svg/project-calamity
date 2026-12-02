class_name FallDebrisField
extends Node2D
## Run 13 lane A: spawns and scrolls the debris of a fall from a data file (data/fall/*.json). The table is by depth band (`ratio` 1 at the top of the fall, 0 at
## the ground). Seeded, and counted in pixels of scroll, so a tape replays the same pieces. Whole pixels per tick: 2 px/tick is 120 px/s, inside the design's
## 90-140. Run 14: 1.6 px a tick on a fixed whole-pixel pattern (see scroll_now).

var box: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var data: Dictionary = {}
var ratio: float = 1.0
var paused: bool = false
var scrolled: int = 0  ## px since the fall began
var tick: int = 0  ## ticks since the fall began (the step pattern counts on it)
var last_dy: int = 0
var hero: Hero = null
var pieces: Array[FallDebris] = []
var spawned: int = 0
var script_rows: Array = []  ## the opening: pieces placed by hand ({at_px, kind, x, w})
var _next_px: int = 0
var _last_x: float = 320.0
var _script_i: int = 0


func load_file(path: String, seed_v: int = 13) -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	data = v as Dictionary if v is Dictionary else {}
	script_rows = data.get("script", []) as Array
	rng.seed = seed_v
	_last_x = box.get_center().x
	_next_px = int(data.get("first_px", 0))
	process_physics_priority = -15  # after the frame, before the hero


## Tenths of a pixel per tick now (Run 14: 16 = 1.6 px a tick, 20% slower than Run 13's 2). F2 FALL > FALL SCROLL % scales it.
func rate_x10() -> int:
	var b: Dictionary = _band()
	var r: int = int(b.get("scroll_x10", data.get("scroll_x10", int(b.get("scroll_px_f", data.get("scroll_px_f", 2))) * 10)))
	return maxi(roundi(float(r) * F2Tunables.get_f(&"fall_scroll_pct", 100.0) / 100.0), 0)


## This tick's step in whole pixels. A fractional rate is spread over a fixed pattern (16 tenths: 1,2,1,2,2, the same five steps for ever), counted in
## integers so it never drifts; every layer of the fall reads `scrolled`, so they all step on the same ticks.
func scroll_now() -> int:
	return FallDebrisField.step_px60(tick, rate_x60())


static func step_px(t: int, r_x10: int) -> int:
	return ((t + 1) * r_x10) / 10 - (t * r_x10) / 10


## Run 16 lane C (GG: "the third phase still falls a little too fast"; the brief: "a slower base rate that never judders"). The rate in SIXTIETHS of
## a pixel per tick (= px a second), so the slow rates can be the even ones: 80 = 4/3 px a tick steps 1,1,2 for ever (a 3-tick pattern, 20 times a
## second: it reads as steady), where 1.36 px in tenths would step on a 10-tick pattern that visibly limps. A band's "scroll_x60" wins over its
## "scroll_x10" (x 6: 16 tenths = 96 sixtieths, the same 1,2,1,2,2 as before, so the lab's fall is untouched). F2 FALL > FALL SCROLL % scales it.
func rate_x60() -> int:
	var b: Dictionary = _band()
	var r: int = int(b.get("scroll_x60", data.get("scroll_x60", -1)))
	if r < 0 or (b.has("scroll_x10") and not b.has("scroll_x60")):
		return rate_x10() * 6
	return maxi(roundi(float(r) * F2Tunables.get_f(&"fall_scroll_pct", 100.0) / 100.0), 0)


static func step_px60(t: int, r_x60: int) -> int:
	return ((t + 1) * r_x60) / 60 - (t * r_x60) / 60


func _band() -> Dictionary:
	var bands: Array = data.get("bands", []) as Array
	for b_var: Variant in bands:
		var b: Dictionary = b_var as Dictionary
		if ratio > float(b.get("to", 0.0)):
			return b
	return (bands.back() as Dictionary) if not bands.is_empty() else {}


func _physics_process(_delta: float) -> void:
	if paused:
		return
	var dy: int = scroll_now()
	tick += 1
	last_dy = dy
	scrolled += dy
	var retire_y: float = box.position.y + float(data.get("retire_top_px", 56))
	var i: int = pieces.size() - 1
	while i >= 0:
		var p: FallDebris = pieces[i]
		if not is_instance_valid(p):
			pieces.remove_at(i)
		else:
			p.step(dy, hero)
			if not p.gone and p.top_y() < retire_y:
				p.retire()
			if p.top_y() + float(p.size.y) < box.position.y - 8.0:
				pieces.remove_at(i)
				p.queue_free()
		i -= 1
	_spawn_script()
	if data.has("bands") and scrolled >= _next_px:
		_spawn_random()
	_reach_tick()


func _spawn_script() -> void:
	while _script_i < script_rows.size() and scrolled >= int((script_rows[_script_i] as Dictionary).get("at_px", 0)):
		var r: Dictionary = script_rows[_script_i] as Dictionary
		_script_i += 1
		add_piece(StringName(String(r.get("kind", "slab"))), Vector2(box.position.x + float(r.get("x", 320)), box.end.y + 8.0), int(r.get("w", 80)))


func _spawn_random() -> void:
	var b: Dictionary = _band()
	var gap: Array = b.get("gap_px", [90, 130]) as Array
	_next_px = scrolled + roundi(float(rng.randi_range(int(gap[0]), int(gap[1]))) * F2Tunables.get_f(&"fall_gap_pct", 100.0) / 100.0)
	var table: Dictionary = b.get("table", {"slab": 1}) as Dictionary
	if table.is_empty():
		return
	var total: float = 0.0
	for k: Variant in table.keys():
		total += float(table[k])
	var r: float = rng.randf() * total
	var kind: StringName = &"slab"
	for k: Variant in table.keys():
		r -= float(table[k])
		if r <= 0.0:
			kind = StringName(String(k))
			break
	# the next piece lands a real hop from the last, so one is always in reach: 120-260 px over, bounced back inside the box
	var margin: float = 56.0
	var step: float = rng.randf_range(120.0, 260.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	var x: float = _last_x + step
	if x < box.position.x + margin or x > box.end.x - margin - 96.0:
		x = _last_x - step
	x = clampf(x, box.position.x + margin, box.end.x - margin - 96.0)
	# Run 16 E (rule E5, the 960 px box): in a box wider than the screen a hop from the last piece could put the next one a screen away from
	# him. The footholds stay in his neighbourhood: never more than NEAR_PX to either side of him (the box's own margins still win)
	if hero != null and box.size.x > 640.0 and keep_in_reach():
		x = clampf(x, hero.global_position.x - NEAR_PX, hero.global_position.x + NEAR_PX - 96.0)
		x = clampf(x, box.position.x + margin, box.end.x - margin - 96.0)
	_last_x = x
	add_piece(kind, Vector2(x, _enter_y()), rng.randi_range(64, 96))


# ------------------------------------------------------------------ Run 16 lane E: always something in reach (FINALE_WORLD.md, rule E5)
const NEAR_PX: float = 280.0  ## a random piece enters at most this far to either side of him
const RESCUE_AFTER_F: int = 18  ## ticks with nothing in reach before a hook arch is sent to him
const RESCUE_CD_F: int = 50  ## ... and the ticks it is given to arrive before another may be sent
const RESCUE_SIDE_PX: float = 104.0  ## it enters this far to his side (never under his feet: rule E4)
var rescues: int = 0  ## hook arches sent because nothing was in reach (tests, the numbers script)
var _no_reach_f: int = 0


func keep_in_reach() -> bool:
	return bool(data.get("keep_in_reach", false))


## What the screen shows now (the box when there is no camera: a headless test without one).
func view_rect() -> Rect2:
	var c: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
	if c == null:
		return box
	return Rect2(c.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


## Where a new piece enters: just under the box, or just under the screen when the screen's bottom is higher (the 480 px box: a piece that
## entered 120 px under the screen took 1.5 s to show).
func _enter_y() -> float:
	if not keep_in_reach():
		return box.end.y + 8.0
	return minf(box.end.y, view_rect().end.y) + 8.0


## A live foothold or hook ring is on screen and inside the rope's range of him, or he stands on one.
func in_reach() -> bool:
	if hero == null:
		return true
	if hero.is_on_floor():
		return true
	var v: Rect2 = view_rect()
	var reach: float = hero.grapple.range_px() if hero.grapple != null else 240.0
	var body: Vector2 = hero.global_position + Vector2(0.0, -24.0)
	for p: FallDebris in pieces:
		if not is_instance_valid(p) or p.gone or p.thrown_f > 0:
			continue
		var r: Rect2 = Rect2(p.global_position, Vector2(p.size))
		if not v.intersects(r):
			continue
		var at: Vector2 = p.ring.global_position if p.ring != null else r.get_center()
		if at.distance_to(body) <= reach:
			return true
	return false


## Nothing in reach for RESCUE_AFTER_F ticks: a hook arch enters beside him, from under the screen, on the side with more room. Not while the
## band sends no debris at all (the last stretch of the fall: the wind cuts out and nothing new comes, by design).
func _reach_tick() -> void:
	if not keep_in_reach() or hero == null or (_band().get("table", {}) as Dictionary).is_empty():
		return
	if _no_reach_f < 0:
		_no_reach_f += 1
		return
	if in_reach():
		_no_reach_f = 0
		return
	_no_reach_f += 1
	if _no_reach_f < int(data.get("rescue_after_f", RESCUE_AFTER_F)):  # Run 17 C (GG: fewer platforms): the finale waits longer
		return
	_no_reach_f = -RESCUE_CD_F
	var side: float = 1.0 if hero.global_position.x < box.get_center().x else -1.0
	var w: int = 88
	var x: float = clampf(hero.global_position.x + side * RESCUE_SIDE_PX - float(w) * 0.5, box.position.x + 56.0, box.end.x - 56.0 - float(w))
	if absf(x + float(w) * 0.5 - hero.global_position.x) < 60.0:
		x = clampf(hero.global_position.x - side * RESCUE_SIDE_PX - float(w) * 0.5, box.position.x + 56.0, box.end.x - 56.0 - float(w))  # the wall was in the way: the other side
	add_piece(&"arch", Vector2(x, _enter_y()), w)
	_last_x = x
	rescues += 1


func add_piece(kind: StringName, at: Vector2, w: int = 80) -> FallDebris:
	var p: FallDebris = FallDebris.make(kind, at, w)
	p.field = self
	add_child(p)
	pieces.append(p)
	spawned += 1
	return p


## A piece Desire throws: flies along `v` px a tick for `flight_f` ticks, then it is an ordinary foothold (FINALE: an attack feeds your movement).
func add_thrown(at: Vector2, v: Vector2i, flight_f: int, w: int = 80) -> FallDebris:
	var p: FallDebris = add_piece(&"slab", at, w)
	p.thrown_v = v
	p.thrown_f = flight_f
	return p


## How many live pieces are inside the box now (the "always one reachable" check).
func reachable_count() -> int:
	var n: int = 0
	for p: FallDebris in pieces:
		if is_instance_valid(p) and not p.gone and p.top_y() > box.position.y + 40.0 and p.top_y() < box.end.y:
			n += 1
	return n
