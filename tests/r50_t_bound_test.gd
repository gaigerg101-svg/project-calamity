extends GdUnitTestSuite
## Run 50 lane T (the lead, 18:45: with R50 TELEGRAPHS ON his first bound after the entry was drawn as a near-vertical head-first dive and sank ~20 px under the floor):
## a capped bound (10 px a tick) is drawn on the flight clip's drawings (never Run 45's angle-binned leap), no drawn frame's lowest opaque row is ever under the
## footing it lands on, it keeps its own target while the hero moves, and a new move never drops it mid-air.

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.set_value(&"r49_den", false)
	F2Tunables.set_value(&"r49_rig_anim", true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	if arena != null and is_instance_valid(arena):
		arena.free()
	arena = null
	RimefangR46._den_active = false
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _den() -> RimefangR46:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	return boss


## The lowest opaque row of the drawing on the body, in world y.
func _lowest_row(b: RimefangR46) -> float:
	var spr: Sprite2D = b.body
	if spr.texture == null:
		return -INF
	var img: Image = spr.texture.get_image()
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, img.get_size())
	var top: float = spr.global_position.y - (float(reg.size.y) * 0.5 if spr.centered else 0.0)
	for yy: int in range(reg.size.y - 1, -1, -1):
		for xx: int in reg.size.x:
			if img.get_pixel(reg.position.x + xx, reg.position.y + yy).a > 0.5:
				return top + float(yy)
	return -INF


func _fly(b: RimefangR46, to: Vector2, f: int, apex: float, max_t: int) -> Array:
	var worst: float = -INF
	var clips: Dictionary = {}
	for t: int in max_t:
		var done: bool = b._bound_settle(to, f, apex)
		b.global_position = b._pos.round()
		worst = maxf(worst, _lowest_row(b))
		clips[b._cur_clip] = true
		if done:
			return [worst, clips, t]
	return [worst, clips, -1]


func test_a_capped_bound_never_dives_under_the_floor() -> void:
	var b: RimefangR46 = _den()
	# the lead's case: a bound begun in the air (737, 872) down to the floor beside the hero, and two ordinary ones
	for start: Vector2 in [Vector2(737.0, 872.0), Vector2(1100.0, FLOOR_Y), Vector2(300.0, 700.0)]:
		b.mv.clear()
		b.on_wall = false
		b._pos = start
		var res: Array = _fly(b, Vector2(640.0, FLOOR_Y), 22, 60.0, 200)
		assert_int(int(res[2])).override_failure_message("the bound from %s never landed" % str(start)).is_greater(0)
		assert_float(float(res[0])).override_failure_message("from %s: a drawing's lowest row at %.0f, under the floor %.0f" % [str(start), float(res[0]), FLOOR_Y]).is_less_equal(FLOOR_Y + 1.0)
		assert_bool((res[1] as Dictionary).has("leap")).override_failure_message("from %s: Run 45's angle-binned leap was drawn %s" % [str(start), str((res[1] as Dictionary).keys())]).is_false()


func test_a_capped_bound_keeps_its_target_and_survives_a_new_move() -> void:
	var b: RimefangR46 = _den()
	b._pos = Vector2(1100.0, FLOOR_Y)
	b._bound_settle(Vector2(640.0, FLOOR_Y), 22, 60.0)
	assert_bool(b.mv.has("lp_to")).is_true()
	for t: int in 10:
		b._bound_settle(Vector2(200.0 + float(t) * 30.0, FLOOR_Y), 22, 60.0)  # the hero running under it
	assert_bool((b.mv["lp_to"] as Vector2).is_equal_approx(Vector2(640.0, FLOOR_Y))).override_failure_message("the target moved").is_true()
	b.begin_move(&"claw_string")
	assert_bool(b.mv.has("lp_from")).override_failure_message("a new move dropped the bound mid-air").is_true()


class StubDen:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(640, 900)
		add_child(cam)

	func is_den() -> bool:
		return true

	func set_phase(_n: int) -> void:
		pass

	func collapse(_id: String) -> void:
		pass

	func segment_rect(_n: int) -> Rect2:
		return Rect2(0, 0, 1280, 1080)

	func boss_spawn(_n: int) -> Vector2:
		return Vector2(1100, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	func perches(_n: int) -> Array:
		return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]
