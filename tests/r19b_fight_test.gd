extends GdUnitTestSuite
## Run 19 lane B: Desire in the fight (the brief: "an audit of frame holds and position pops for every clip, fix the worst; smear frames on
## fast moves; afterimages on blinks and dives"). tools/r19b/fight_audit.py found the worst holds where a move outlasts its drawn clip
## (p1_cast_b 31 ticks of one drawing, p3_cast_open 29): the extension now breathes. Fast strikes draw a smear.

func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _longest_run(m: PackedInt32Array, n: int) -> int:
	var worst: int = 0
	var run: int = 0
	for i: int in mini(n, m.size()):
		run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
		worst = maxi(worst, run)
	return worst


func test_a_move_that_outlasts_its_clip_never_holds_one_drawing_over_12_ticks() -> void:
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	await get_tree().physics_frame
	for c: StringName in [&"p1_cast_b", &"p3_cast_open", &"p1_cast_a", &"p1_lunge_windup", &"p3_plunge_windup"]:
		if not v.has_anim(c):
			continue
		var m: PackedInt32Array = v.tickmap_ext(c)
		var own: int = v.anim_ticks(c)
		# the extension after the clip's own length: no run over 12 (the clip's own last hold plus the first extension step included)
		var tail: PackedInt32Array = m.slice(maxi(0, own - 12), own + 120)
		assert_int(_longest_run(tail, tail.size())).override_failure_message("%s holds a drawing past its end" % c).is_less_equal(12)
	v.queue_free()


func test_a_fast_strike_draws_a_smear_and_a_slow_move_none() -> void:
	var v: DesireVisual = DesireVisual.new()
	add_child(v)
	await get_tree().physics_frame
	v.play(&"rake_strike" if v.has_anim(&"rake_strike") else &"idle")
	var seen: int = 0
	for i: int in 6:
		v.position.x += 14.0
		await get_tree().physics_frame
		seen = maxi(seen, v.smear_shown)
	assert_int(seen).override_failure_message("no smear on a 14 px/tick strike").is_greater_equal(1)
	var slow: int = 0
	for i: int in 6:
		v.position.x += 2.0
		await get_tree().physics_frame
		slow = maxi(slow, v.smear_shown)
	assert_int(slow).is_equal(0)
	v.queue_free()
