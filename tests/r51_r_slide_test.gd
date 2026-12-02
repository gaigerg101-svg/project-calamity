extends GdUnitTestSuite
## Run 51 lane R (Q's audit 17b; hunk agreed with T): the wall swipe's skid-rake slide is drawn as a loop (slide_rake: rake1's slide drawing shuddering,
## the tail streaming) with F2 SNOW BOSS > R51 TRANSITIONS ON, never one drawing held for the whole slide; OFF it stays Run 50's rake1 drawing.

var boss: RimefangR46 = null
var arena: N50Den = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	RimefangR46._r50_cached_key = -1
	RimefangR46._den_active = false
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()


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


func _slide_drawings(on: bool) -> Array:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, on)
	RimefangClips.clear_cache()
	arena = N50Den.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	var b: RimefangR46 = boss
	b._pos = Vector2(200.0, b.stand_y())
	var r: Dictionary = (RimefangR46.r46_data()["moves"] as Dictionary)["wall_swipe"] as Dictionary
	var tf: int = int((r["tell"] as Array)[0])
	var cur: Dictionary = {"id": &"wall_swipe", "row": r, "start": 0, "sight": 0, "tell_f": tf}
	b.cur = cur
	b.moves_k.position_begin(cur)
	b.moves_k.tell_begin(cur)
	for t: int in range(1, tf + 1):
		b.moves_k.tell_tick(cur, t, tf)
	b.moves_k.strike_begin(cur)
	var out: Array = []
	var done: bool = false
	var n: int = 0
	while not done and n < 200:
		n += 1
		done = b.moves_k.strike_tick(cur, n)
		b.tick += 1
		if n > int(cur.get("drop_f", 16)):
			out.append("%s:%d" % [String(b.a_cur.get("id", "-")), b._cur_frame])
	boss.free()
	boss = null
	arena.free()
	arena = null
	return out


func test_the_slide_is_a_drawn_loop() -> void:
	var seq: Array = _slide_drawings(true)
	assert_int(seq.size()).is_greater(4)
	var run: int = 1
	var longest: int = 1
	for i: int in range(1, seq.size()):
		run = run + 1 if seq[i] == seq[i - 1] else 1
		longest = maxi(longest, run)
	assert_str(String(seq[0]).get_slice(":", 0)).is_equal("slide_rake")
	assert_int(longest).override_failure_message("no drawing held through the slide: %s" % str(seq)).is_less_equal(2)


func test_row_off_is_run_50() -> void:
	var seq: Array = _slide_drawings(false)
	assert_str(String(seq[0]).get_slice(":", 0)).is_equal("rake1")
class N50Den:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(300, 900)
		add_child(cam)
		cam.make_current()

	func is_den() -> bool:
		return true

	func collapse_done(id: StringName) -> void:
		collapsed.emit(id)

	func set_phase(_n: int) -> void:
		pass

	func collapse(_id: String) -> void:
		pass

	func segment_rect(n: int) -> Rect2:
		return Rect2(0, 0, 1280 if n == 1 else 1920, 1080)

	func boss_spawn(n: int) -> Vector2:
		return Vector2(1100, 1000) if n == 1 else Vector2(1620, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	func perches(n: int) -> Array:
		return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248 if n == 1 else 1888}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248 if n == 1 else 1888, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]

