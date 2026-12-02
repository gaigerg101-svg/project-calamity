extends GdUnitTestSuite
## Run 52 lane R (polish, W's den walk: a 722 ms frame at boss tick 840, the entrance's "eyes" mark): Entrance46._clip_eye() looked for the clip whose sheet is the body's by calling
## RimefangClips.clip() on EVERY clip id, and each call loads that clip's 16384 px sheet; during the entrance the held boss wears Run 45's idle strip (no clip's sheet), so every sheet was loaded
## for a null. With F2 SNOW BOSS > R52 RIMEFANG ON a clip is asked only when ITS sheet's path is the body's texture path: the same answers, no other sheet loaded. OFF: the loop as before.

var boss: RimefangR46 = null
var ent: Entrance46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	F2Tunables.set_value(&"r49_den", false)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()


func after_test() -> void:
	if ent != null and is_instance_valid(ent):
		ent.free()
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	ent = null
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _drawn_idle(on: bool) -> void:
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, on)
	RimefangClips.clear_cache()
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	var c: Dictionary = RimefangClips.clip(&"idle")
	boss._put_a(c, 7, "", "stalk")
	ent = Entrance46.new()
	ent.boss = boss


func test_the_held_boss_in_run_45s_strip_loads_no_sheet() -> void:
	for on: bool in [false, true]:
		before_test()
		F2Tunables.set_value(F2Tunables.R52_RIMEFANG, on)
		RimefangClips.clear_cache()
		RimefangR46.register_r46()
		boss = RimefangR46.make_for(null) as RimefangR46
		add_child(boss)
		var strip: Texture2D = load("res://assets/bosses/rimefang_r45/idle.png") as Texture2D
		boss.body.texture = strip  # (what the entrance shows: Run 45's idle strip, no clip's sheet)
		boss.body.region_enabled = true
		boss.body.region_rect = Rect2(0, 0, 224, 200)
		ent = Entrance46.new()
		ent.boss = boss
		var n0: int = RimefangClips._cache.size()
		var eye: Variant = ent._clip_eye()
		var loaded: int = RimefangClips._cache.size() - n0
		assert_bool(eye == null).override_failure_message("row %s: no clip matches Run 45's strip" % str(on)).is_true()
		if on:
			assert_int(loaded).override_failure_message("ON loaded %d sheets for a null" % loaded).is_equal(0)
		else:
			assert_int(loaded).override_failure_message("OFF loads them all (the test would pass for nothing)").is_greater(3)
		after_test()


func test_the_same_eye_point_without_loading_every_sheet() -> void:
	_drawn_idle(false)
	var before_off: int = RimefangClips._cache.size()
	var eye_off: Variant = ent._clip_eye()
	var loaded_off: int = RimefangClips._cache.size() - before_off
	after_test()
	before_test()
	_drawn_idle(true)
	var before_on: int = RimefangClips._cache.size()
	var eye_on: Variant = ent._clip_eye()
	var loaded_on: int = RimefangClips._cache.size() - before_on
	assert_bool(eye_off is Vector2).is_true()
	assert_bool(eye_on is Vector2).is_true()
	assert_vector(eye_on as Vector2).override_failure_message("the eye point must be the loop's").is_equal(eye_off as Vector2)
	assert_int(loaded_on).override_failure_message("ON loaded %d sheets (OFF loaded %d)" % [loaded_on, loaded_off]).is_less_equal(1)  # (the clip itself, already cached by the draw: 0)
