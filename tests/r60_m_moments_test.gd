extends GdUnitTestSuite
## Run 60 lane M (M3): the boss, plea, choice, victory, death, the phase dip and the menu duck, on the director's virtual clock with a
## stand-in boss (tests/r60_m_fake_boss.gd: group "bosses", started, state, fight_over). Pins MUSIC > R60 MUSIC on both sides.

const DT: float = 0.05
const FakeBoss: GDScript = preload("res://tests/r60_m_fake_boss.gd")
var ost: MusicOst = null
var boss: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	MusicOst.register_f2()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	# R61M begin: Run 60's map and moments are proven with the Run 61 rows that change them pinned OFF (R61 SONGS: r61_m_songs_test; R61 NO CHOICE:
	# r61_m_nochoice_test), so a default flip of either never turns this proof red (Run 54 lesson 4)
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, false)
	# R61M end
	# R63S begin: and lane S's Run 63 rows pinned OFF (R63 SMOOTH / SONGS / SFX: tests/r63s_*)
	R63Scope.register_f2()
	for r63s_id: StringName in [R63Scope.ROW_SMOOTH, R63Scope.ROW_SONGS, R63Scope.ROW_SFX]:
		F2Tunables.set_value(r63s_id, false)
	# R63S end
	ost = MusicOst.new()
	ost.virtual = true
	add_child(ost)
	ost.set_process(false)
	boss = FakeBoss.new()
	add_child(boss)


func after_test() -> void:
	if ost != null and is_instance_valid(ost):
		ost.free()
	if boss != null and is_instance_valid(boss):
		boss.free()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)


func _run(zone: StringName, seconds: float) -> void:
	ost.place_override = zone
	for i: int in roundi(seconds / DT):
		ost.step(DT)


func _fade(track: String) -> float:
	var f: float = 0.0
	for v: Array in (ost.state()["voices"] as Array):
		if v[0] == track:
			f = maxf(f, float(v[1]))
	return f


func _last(track: String) -> Dictionary:
	var l: Dictionary = {}
	for e: Dictionary in ost.track_log:
		if e["track"] == track:
			l = e
	return l


func _fight(zone: StringName) -> void:
	_run(zone, 5.0)
	boss.set(&"started", true)
	boss.set(&"state", &"fight")
	_run(zone, 1.2)


func test_fight_starts_the_boss_track_area_out_in_1s() -> void:
	_run(&"forest_boss", 5.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_15_forest_explore")
	boss.set(&"started", true)
	_run(&"forest_boss", 1.2)
	assert_str(String(ost.state()["bed"])).is_equal("ost_24_sapheart")
	assert_float(_fade("ost_15_forest_explore")).is_equal(0.0)
	assert_float(_fade("ost_24_sapheart")).is_greater(0.99)
	assert_bool(ost.moments[0].begins_with("fight")).is_true()


func test_plea_then_spare_victory_then_area_over_3s() -> void:
	_fight(&"forest_boss")
	boss.set(&"state", &"plea")
	_run(&"forest_boss", 1.7)
	assert_float(ost.world_mult()).is_less(0.1)
	assert_float(_fade("ost_12_choice")).is_greater(0.99)
	assert_float(float(ost.state()["lp_world"])).is_less(400.0)
	boss.emit_signal(&"fight_over", &"spared")
	_run(&"forest_boss", 2.2)
	assert_float(_fade("ost_12_choice")).is_equal(0.0)
	assert_float(_fade("ost_32_victory")).is_greater(0.99)
	_run(&"forest_boss", 28.5)  # the Victory (29.8 s) ends
	_run(&"forest_boss", 3.2)
	assert_str(String(ost.state()["bed"])).is_equal("ost_15_forest_explore")
	assert_float(_fade("ost_15_forest_explore")).is_greater(0.99)
	assert_float(float(_last("ost_15_forest_explore")["xfade"])).is_equal(3.0)


func test_kill_cuts_hard_two_seconds_silence_then_victory_minus_4db() -> void:
	_fight(&"snow_boss")
	boss.set(&"state", &"plea")
	_run(&"snow_boss", 2.0)
	boss.emit_signal(&"fight_over", &"killed")
	_run(&"snow_boss", 0.1)
	assert_float(ost.power()).is_less(0.0001)
	_run(&"snow_boss", 1.7)
	assert_float(ost.power()).is_less(0.0001)
	assert_float(_fade("ost_32_victory")).is_equal(0.0)
	_run(&"snow_boss", 0.4)
	assert_float(_fade("ost_32_victory")).is_greater(0.99)
	var p: float = ost.power()
	var want: float = pow(ost.gain_lin(&"ost_32_victory") * db_to_linear(-4.0), 2.0)
	assert_float(p).is_equal_approx(want, want * 0.05)


func test_death_falls_then_game_over_then_retry_from_loop_start() -> void:
	_fight(&"wasteland_boss")
	_run(&"wasteland_boss", 20.0)
	ost._on_hero_died(Vector2.ZERO)
	_run(&"wasteland_boss", 0.7)
	assert_float(ost.world_mult()).is_less(0.4)
	assert_float(float(ost.state()["lp_world"])).is_less(1000.0)
	_run(&"wasteland_boss", 3.0)  # 2.5 s after the death the Game Over comes in over 1.0 s
	assert_float(_fade("ost_13_game_over")).is_greater(0.99)
	ost._on_hero_respawned(Vector2.ZERO)
	_run(&"wasteland_boss", 1.2)
	var l: Dictionary = _last("ost_26_iron_procession")
	assert_str(String(l["how"])).is_equal("loop_start")
	assert_float(float(l["from"])).is_equal_approx(ost.loop_start(&"ost_26_iron_procession"), 0.01)
	assert_float(_fade("ost_13_game_over")).is_less(0.2)


func test_quick_retry_skips_game_over() -> void:
	_run(&"snow", 5.0)
	ost._on_hero_died(Vector2.ZERO)
	_run(&"snow", 1.4)
	ost._on_hero_respawned(Vector2.ZERO)
	_run(&"snow", 2.0)
	assert_float(_fade("ost_13_game_over")).is_equal(0.0)
	assert_float(ost.world_mult()).is_greater(0.99)
	var starts: int = 0
	for e: Dictionary in ost.track_log:
		if e["track"] == "ost_18_snow_explore":
			starts += 1
	assert_int(starts).is_equal(1)  # the area track resumed under the fall: never restarted


func test_final_boss_phase_dip_half_second_no_restart() -> void:
	_fight(&"final_boss")
	assert_str(String(ost.state()["bed"])).is_equal("ost_33_final_boss")
	ost._on_boss_phase(boss, 2)
	_run(&"final_boss", 0.25)
	assert_float(ost.world_mult()).is_less(0.3)
	_run(&"final_boss", 0.35)
	assert_float(ost.world_mult()).is_equal(1.0)
	var starts: int = 0
	for e: Dictionary in ost.track_log:
		if e["track"] == "ost_33_final_boss":
			starts += 1
	assert_int(starts).is_equal(1)


func test_menu_ducks_6db_and_lowpass_back_in_03s() -> void:
	_run(&"yard", 5.0)
	ost.menu_override = 1
	_run(&"yard", 0.4)
	assert_float(float(ost.state()["duck_db"])).is_equal_approx(-6.0, 0.01)
	assert_float(float(ost.state()["lp_music"])).is_less(1300.0)
	ost.menu_override = 0
	_run(&"yard", 0.35)
	assert_float(float(ost.state()["duck_db"])).is_equal_approx(0.0, 0.01)
	assert_float(float(ost.state()["lp_music"])).is_greater(19000.0)


func test_shrine_ducks_9db_dialogue_5db() -> void:
	_run(&"snow", 5.0)
	ost.shrine_override = 1
	_run(&"snow", 1.0)
	assert_float(float(ost.state()["duck_db"])).is_equal_approx(-9.0, 0.01)
	ost.shrine_override = 0
	_run(&"snow", 1.0)
	assert_float(float(ost.state()["duck_db"])).is_equal_approx(0.0, 0.01)


func test_second_boss_choice_starts_from_its_top() -> void:
	_fight(&"snow_boss")
	boss.set(&"state", &"plea")
	_run(&"snow_boss", 2.0)
	boss.emit_signal(&"fight_over", &"killed")
	_run(&"snow_boss", 35.0)
	_run(&"wasteland", 5.0)
	boss.free()
	boss = FakeBoss.new()
	add_child(boss)
	_fight(&"wasteland_boss")
	boss.set(&"state", &"plea")
	_run(&"wasteland_boss", 2.0)
	var l: Dictionary = _last("ost_12_choice")
	assert_str(String(l["how"])).is_equal("start")
	assert_float(float(l["from"])).is_equal(0.0)


func test_victory_gives_way_to_the_next_area_and_the_next_fight() -> void:
	_fight(&"wasteland_boss")
	boss.set(&"state", &"plea")
	_run(&"wasteland_boss", 2.0)
	boss.emit_signal(&"fight_over", &"killed")
	_run(&"wasteland_boss", 4.0)  # 2 s silence, then the Victory
	assert_float(_fade("ost_32_victory")).is_greater(0.5)
	_run(&"cairnspire", 3.0)  # the walk 2b: 10 s after the kill he is at the Cairnspire card
	assert_str(String(ost.state()["bed"])).is_equal("ost_22_cairnspire")
	assert_float(_fade("ost_32_victory")).is_equal(0.0)
	boss.free()
	boss = FakeBoss.new()
	add_child(boss)
	_fight(&"final_boss")
	assert_str(String(ost.state()["bed"])).is_equal("ost_33_final_boss")


func test_victory_holds_through_the_climb_and_the_same_area() -> void:
	_fight(&"forest_boss")
	boss.set(&"state", &"plea")
	_run(&"forest_boss", 2.0)
	boss.emit_signal(&"fight_over", &"spared")
	_run(&"forest_boss", 3.0)
	_run(&"climb", 5.0)
	assert_float(_fade("ost_32_victory")).is_greater(0.99)


func test_credits_once_then_the_title() -> void:
	_run(&"final_boss", 5.0)
	_run(&"credits", 3.0)  # R60Credits (group "r60_credits") after END OF CHAPTER 1 or the title's CREDITS
	assert_str(String(ost.state()["bed"])).is_equal("ost_14_credits")
	assert_float(_fade("ost_14_credits")).is_greater(0.99)
	_run(&"credits", 40.0)
	_run(&"title", 3.0)
	assert_str(String(ost.state()["bed"])).is_equal("ost_01_title")
	var n: int = 0
	for e: Dictionary in ost.track_log:
		if e["track"] == "ost_14_credits" and e["how"] != "silence":
			n += 1
	assert_int(n).is_equal(1)  # once: never looped
