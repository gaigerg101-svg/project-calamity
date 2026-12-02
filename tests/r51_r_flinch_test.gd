extends GdUnitTestSuite
## Run 51 lane R (Q's flinch audit a, b; hunks agreed with T): with R51 TRANSITIONS ON the flinch's first draw (t 1) shows drawing 0, and a hit while the
## flinch runs keeps it going before the recoil peak (keys.hit) and after it jumps back to the peak drawing, never to drawing 1 from a settling drawing.

var boss: RimefangR46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _boss() -> RimefangR46:
	RimefangR46.register_r46()
	F2Tunables.register_r51()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	RimefangClips.clear_cache()
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	boss.hurtbox.enabled = true
	boss.started = true
	boss._brain_start()
	boss.cur = {}
	boss.window_open = false
	return boss


func _hit(b: RimefangR46) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = 1
	info.team = &"hero"
	b._on_hit(info)


func test_first_draw_shows_drawing_0() -> void:
	var b: RimefangR46 = _boss()
	_hit(b)
	b.tick += 1
	b.idle_look()
	assert_str(String(b.a_cur.get("id", ""))).is_equal("flinch")
	assert_int(b._cur_frame).is_equal(0)


func test_a_hit_after_the_peak_jumps_back_to_the_peak() -> void:
	var b: RimefangR46 = _boss()
	_hit(b)
	var t0: int = b.r50_flinch_t
	b.tick += 7  # settling (drawing 5-6)
	_hit(b)
	assert_int(b.r50_flinch_t).is_equal(b.tick - 2)
	b.tick += 1
	b.idle_look()
	assert_int(b._cur_frame).is_equal(2)  # the recoil peak (keys.hit), not drawing 1
	assert_int(t0).is_not_equal(b.r50_flinch_t)


func test_a_hit_before_the_peak_keeps_the_flinch_going() -> void:
	var b: RimefangR46 = _boss()
	_hit(b)
	var t0: int = b.r50_flinch_t
	b.tick += 1
	_hit(b)
	assert_int(b.r50_flinch_t).is_equal(t0)
