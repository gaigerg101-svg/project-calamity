extends GdUnitTestSuite
## Run 18 lane B (brief, phase 3: "an afterimage on fast moves"): DesireVisual trails dithered wine copies of its last drawings while it moves
## fast (or a move forces them), none on a slow drift or standing, none with the F2 row off; the copies' shader keeps alpha 0/255.

func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_copies_only_on_fast_moves() -> void:
	F2Tunables.clear_for_test()
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	await _wait(2)
	for i: int in 12:
		v.position.x += 8.0
		await _wait(1)
	assert_int(v.after_shown).override_failure_message("fast: %d copies" % v.after_shown).is_greater_equal(2)
	for i: int in 12:
		v.position.x += 1.0
		await _wait(1)
	assert_int(v.after_shown).override_failure_message("slow drift: %d copies" % v.after_shown).is_equal(0)
	v.afterimage = true
	for i: int in 8:
		v.position.x += 3.0
		await _wait(1)
	assert_int(v.after_shown).is_greater_equal(1)
	F2Tunables.set_value(DesireVisual.AFTER_ROW, false)
	await _wait(2)
	assert_int(v.after_shown).is_equal(0)
	var src: String = FileAccess.get_file_as_string(DesireVisual.AFTER_SHADER)
	assert_bool(src.contains("discard")).is_true()
	assert_bool(src.contains("1.0);")).is_true()
	v.queue_free()
	F2Tunables.end_test()


## Run 18 B: the crawl's drawings follow how far it really moves (lane A's Cloister played `crawl` nearly still and `crawl_fast` at 3 px a
## tick): still, each drawing holds 12 ticks (a slow weight shift, never more); at the stride's own speed, the clip's 6; faster, quicker.
func _changes(v: DesireVisual, dx: float, ticks: int) -> Array[int]:
	var runs: Array[int] = []
	var last: int = v.drawing
	var run: int = 0
	for i: int in ticks:
		v.position.x += dx
		v.tick()
		run += 1
		if v.drawing != last:
			runs.append(run)
			run = 0
			last = v.drawing
	return runs


func test_the_crawl_steps_with_its_real_speed() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.register_f2()
	F2Tunables.set_value(&"r47f_fluid_cloister", false)  # Run 47 lead: pins Run 37's 8-drawing crawl (11-12 ticks a drawing when still); the R47 crawl is 16 drawings over the same 96-tick cycle (6 a drawing)
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	v.play(&"crawl")
	var still: Array[int] = _changes(v, 0.0, 120)
	assert_int(still.max()).override_failure_message("still: %s" % [still]).is_less_equal(12)
	assert_int(still.min()).is_greater_equal(11)
	v.play(&"crawl")
	var walk: Array[int] = _changes(v, 0.7, 120)
	assert_int(walk.max()).override_failure_message("at its stride: %s" % [walk]).is_less_equal(7)
	F2Tunables.set_value(DesireVisual.PACE_ROW, false)
	v.play(&"crawl")
	var off: Array[int] = _changes(v, 0.0, 60)
	assert_int(off.max()).is_less_equal(6)
	v.queue_free()
	F2Tunables.end_test()
