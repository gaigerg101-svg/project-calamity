extends GdUnitTestSuite
## Run 56 lane A: the first Mawroot's and the Gold Bloom's idles re-timed so no drawing is held over 12 ticks (the per-tick film: 14 and 15),
## from <name>_r56.json beside each sheet (the same drawings; EnemyArt key "|r56"), only while R56Scope.anim() acts. OFF = Run 55 exactly.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r56()
	# R58 begin: ON by default since Run 58 (MIGRATIONS[21]): the Forest enemies' rigged clips replace the drawings this suite times (Run 56's idle holds live on Run 55's sheets): pinned OFF here; the rigged idles' own holds are not measured by any test yet (BUGS L24)
	for r58_old: StringName in [&"r52_forest_enemies", &"r55_begin"]:
		F2Tunables.set_value(r58_old, false)
	# R58 end


func after_test() -> void:
	R55Scope.force = -1
	R56Scope.force_place = "-"
	F2Tunables.end_test()


func _holds(id: StringName, clip: StringName) -> Array:
	var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
	return (art.clips.get(clip, {}) as Dictionary).get("holds", []) as Array


func test_on_in_the_forest_no_idle_drawing_is_held_over_12_ticks() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "forest"
	F2Tunables.set_value(F2Tunables.R56_ANIM, true)
	assert_bool(R56Scope.anim()).is_true()
	for pair: Array in [[&"forest_mawroot", &"idle_r45"], [&"forest_gold_bloom", &"idle"]]:
		var h: Array = _holds(pair[0] as StringName, pair[1] as StringName)
		assert_int(h.size()).override_failure_message("%s %s has its holds" % pair).is_equal(4)
		for v: Variant in h:
			assert_int(int(v)).override_failure_message("%s %s: a drawing over 12 ticks" % pair).is_less_equal(12)


func test_off_the_idles_are_run_55s() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "forest"
	F2Tunables.set_value(F2Tunables.R56_ANIM, false)  # the row is ON by default since 19:52: the OFF side pinned
	assert_bool(R56Scope.anim()).is_false()
	assert_str(EnemyArt.r56_extra_for(&"forest_mawroot", F2Tunables.r52_enemy_rows())).is_equal("")
	var h: Array = _holds(&"forest_mawroot", &"idle_r45")
	var hi: Array[int] = []
	for v: Variant in h:
		hi.append(int(v))
	assert_str(str(hi)).override_failure_message("OFF: the shipped 14-tick holds, got %s" % str(h)).is_equal("[14, 14, 14, 14]")


func test_on_the_gold_bloom_dies_in_eight_drawn_steps_with_no_gold() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "forest"
	F2Tunables.set_value(F2Tunables.R56_ANIM, true)
	var art: EnemyArt = EnemyArt.get_for(&"forest_gold_bloom", Color.WHITE)
	var cd: Dictionary = art.clips.get(&"death", {}) as Dictionary
	var frames: Array = cd.get("frames", []) as Array
	assert_int(frames.size()).override_failure_message("a drawn death: 8 drawings (was 4)").is_equal(8)
	var h: Array = cd.get("holds", []) as Array
	for i: int in h.size() - 1:
		assert_int(int(h[i])).override_failure_message("no drawing of the fall held over 12 ticks").is_less_equal(12)
	var gold: int = 0  # gold means parry only (the lead, 20:00): the dying bulb goes to its spent browns at once
	for t: Variant in frames:
		var img: Image = (t as Texture2D).get_image()
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5 and c.r > 0.85 and c.g > 0.5 and c.b < 0.6:
					gold += 1
	assert_int(gold).override_failure_message("no gold pixel in the death").is_equal(0)
