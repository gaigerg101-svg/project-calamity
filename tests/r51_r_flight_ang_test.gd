extends GdUnitTestSuite
## Run 51 lane R (Q's audit 1, hunk agreed with T): a flight with no flight table (RimefangR46.draw_flight with no k: chain_dive's climb and dive, back_leap,
## wall_launch's strike) draws the rig's angled flight (flight_ang) with F2 SNOW BOSS > R51 TRANSITIONS ON, never Run 45's leap strips; it faces his facing,
## and a flight that starts on the floor gathers first (the standing crouch, then the compact leap). OFF: Run 45's strips exactly.

var boss: RimefangR46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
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


func _boss(on: bool) -> RimefangR46:
	RimefangR46.register_r46()
	F2Tunables.register_r51()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, on)
	RimefangClips.clear_cache()
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	boss.started = true
	boss._brain_start()
	boss.cur = {}
	return boss


func test_a_hop_draws_the_angled_flight_facing_him_and_gathers_first() -> void:
	var b: RimefangR46 = _boss(true)
	b.facing_f = -1
	b.idle_look()  # standing first
	b.tick += 1
	b.draw_flight(Vector2(0.6, -1.0), false)  # a hop back up and away (he faces the other way)
	assert_str(String(b.a_cur.get("id", ""))).is_equal("flight_ang")
	assert_bool(b.body.flip_h).override_failure_message("faces where he faces, not where he flies").is_true()
	var c: Dictionary = b.a_cur
	var per: int = int(c.get("launch", 0)) + int(c.get("paddle", 1))
	assert_int(b._cur_frame % per).override_failure_message("a floor launch starts on the crouch").is_equal(0)
	b.tick += 1
	b.draw_flight(Vector2(0.6, -1.0), false)
	assert_int(b._cur_frame % per).is_equal(1)
	assert_str(b.body.texture.resource_path).contains("rimefang_r51")


func test_row_off_draws_run_45s_leap() -> void:
	var b: RimefangR46 = _boss(false)
	b.facing_f = 1
	b.idle_look()
	b.tick += 1
	b.draw_flight(Vector2(1.0, -0.5), false)
	assert_str(b.body.texture.resource_path).not_contains("rimefang_r51")
