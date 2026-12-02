extends GdUnitTestSuite
## Run 22 lane B x the Trials (lead's items): the results card says where the run took the level (start -> end) and what the next level gives; and a whole
## Trials run's Ichor, read from data (data/trials.json waves x each type's ichor_drop, a swarm = SWARM_SIZE moths), is pinned to what lane B's probe played
## (tools/r22/b_trials_probe.tscn: 20 / 34 / 54 = 108 Ichor, level 6), so a change to the waves, a drop or the level curve cannot quietly break the pace: the
## test fails and the number is decided again on purpose.

const RUN_ICHOR: int = 114  ## Run 24 (RETIRE_LIST R24-L2): C's retuned rooms (more waves, a per-wave "ichor" scale): 104 -> 114; one run level 7 (was 6), two 9, three the top
const PER_ROOM: Array[int] = [26, 40, 48]
const RUN_LEVEL: int = 7


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Loadout.xp_in_headless = true


func after_test() -> void:
	Loadout.xp_in_headless = false
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func _ichor_of(type_id: StringName) -> int:
	var path: String = "res://data/enemies/%s.json" % type_id
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return int((d as Dictionary).get("ichor_drop", 3))


func test_the_results_card_says_start_to_end_and_the_next_bonus() -> void:
	var rows: Array[Array] = TrialsResults.build_rows({"time_s": 90.0, "rooms": 3, "kills": 33, "ichor": 108, "deaths": 0, "level_start": 1, "level": 6})
	var lv: Array = rows[4]
	assert_str(String(lv[0])).is_equal("LEVEL")
	assert_str(String(lv[1])).is_equal("1 -> 6")
	assert_str(String(lv[2])).override_failure_message("the next level's bonus, names and numbers only").is_equal("NEXT  LEVEL 7: +4% DAMAGE")
	assert_str(String((TrialsResults.build_rows({"level_start": 6, "level": 6})[4] as Array)[1])).override_failure_message("no change: just the level").is_equal("6")
	assert_str(String((TrialsResults.build_rows({"level_start": 7, "level": 9})[4] as Array)[2])).is_equal("NEXT  LEVEL 10: +6% DAMAGE")
	assert_str(String((TrialsResults.build_rows({"level_start": 3, "level": Levels.max_level()})[4] as Array)[2])).is_equal("TOP LEVEL")
	F2Tunables.add_toggle("SKILLS", Loadout.F2_LEVELS, "R22 LEVELS", "probe", true)
	F2Tunables.set_value(Loadout.F2_LEVELS, false)
	assert_str(String((TrialsResults.build_rows({"level_start": 1, "level": 1})[4] as Array)[2])).override_failure_message("levels off: no bonus line").is_equal("")
	var labels: Array[String] = []
	for row: Array in rows:
		labels.append(String(row[0]))
	assert_array(labels).override_failure_message("C's rows are unchanged").is_equal(["ROOMS", "TIME", "KILLS", "ICHOR", "LEVEL", "DEATHS"])


func test_the_card_with_the_extra_line_still_fits_above_the_prompt() -> void:
	var r: Rect2 = TrialsResults.PANEL
	var bottom: float = r.position.y + 46.0 + 5.0 * 23.0 + 3.0 * 11.0 + 14.0  # Run 23 (R23-L2): rows start at +46; three sub lines (LEVEL's next bonus, the two BEST lines)
	assert_bool(bottom <= r.end.y - 22.0 - 4.0).override_failure_message("the last rule at %.0f meets PRESS ANY KEY at %.0f" % [bottom, r.end.y - 22.0]).is_true()


func test_a_whole_trials_run_gives_108_ichor_and_level_6_as_the_probe_played_it() -> void:
	var total: int = 0
	var per: Array[int] = []
	for i: int in Trials.room_count():
		var room_ichor: int = 0
		for w: Variant in Trials.room(i).get("waves", []) as Array:
			var k: float = float((w as Dictionary).get("ichor", 1.0))  # Run 24 C: a wave's drop scale, rounded per enemy as TrialsRoom.spawn_wave does
			for row: Variant in ((w as Dictionary).get("spawn", []) as Array):
				var id: StringName = StringName(String((row as Array)[0]))
				if id == &"mote_swarm":
					room_ichor += maxi(0, roundi(float(_ichor_of(&"mote_moth")) * k)) * TrialsRoom.SWARM_SIZE
				else:
					room_ichor += maxi(0, roundi(float(_ichor_of(id)) * k))
		per.append(room_ichor)
		total += room_ichor
	assert_array(per).override_failure_message("Ichor per room is %s (pinned 26 / 40 / 48 since Run 24): decide the pace again on purpose" % [per]).is_equal(PER_ROOM)
	assert_int(total).is_equal(RUN_ICHOR)
	assert_int(Levels.level_for_xp(total)).override_failure_message("one whole run reaches level %d (data/levels.json thresholds)" % RUN_LEVEL).is_equal(RUN_LEVEL)
	assert_int(Levels.level_for_xp(total * 2)).override_failure_message("two runs: level 9").is_equal(9)
	assert_int(Levels.level_for_xp(total * 3)).override_failure_message("three runs: the top").is_equal(Levels.max_level())
