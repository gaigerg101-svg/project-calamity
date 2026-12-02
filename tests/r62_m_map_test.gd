extends GdUnitTestSuite
## Run 62 M (D3, STORY > R62 MAP, R62Scope.map(): pinned ON and OFF). GG 1 Dec: "a cool map graphic ... all the bosses you need to defeat, what
## you need before you can fight that boss ... show where you are". The map's logic (where he is, what is beaten, what is next, the three lines)
## and its gates; the screen itself is filmed in game by tools/r62m/map_shots.tscn (a fresh game, mid-route, after the final boss, a fight).

var _results: Dictionary = {}


func before_test() -> void:
	F2Tunables.clear_for_test()
	R62Scope.register_f2()
	R62Map.reload()
	R62Map.force_on = -1
	R62Map.scene_override = ""
	R62Map.fight_override = -1
	_results = GameState.boss_results.duplicate()
	GameState.boss_results = {}


func after_test() -> void:
	GameState.boss_results = _results
	R62Map.force_on = -1
	R62Map.scene_override = ""
	R62Map.fight_override = -1
	F2Tunables.end_test()


func test_the_row_gates_the_map_both_sides() -> void:
	F2Tunables.set_value(R62Scope.ROW_MAP, false)
	assert_bool(R62Map.on()).is_false()
	assert_bool(R62Map.available(Engine.get_main_loop() as SceneTree)).is_false()
	assert_bool(R62Map.open_from(Engine.get_main_loop() as SceneTree)).is_false()
	F2Tunables.set_value(R62Scope.ROW_MAP, true)
	assert_bool(R62Map.on()).is_true()


func test_six_areas_left_to_right_and_desire_is_not_on_the_map() -> void:
	F2Tunables.set_value(R62Scope.ROW_MAP, true)
	var ids: Array = R62Map.areas().map(func(a: Variant) -> String: return String((a as Dictionary)["id"]))
	assert_array(ids).contains_exactly(["home", "forest", "deep", "snow", "wasteland", "cairnspire"])
	var text: String = FileAccess.get_file_as_string(R62Map.DATA_PATH).to_lower()
	for i: int in R62Map.areas().size():
		var a: Dictionary = R62Map.areas()[i] as Dictionary
		assert_bool(String(a["name"]).contains(String(a["short"]))).is_true()  # the short name is a part of the full name (D5: one word for one thing)
		assert_str(String(R62Map.boss_of(i).get("name", ""))).not_contains("DESIRE")
	assert_int(R62Map.area_of_scene("res://rooms/finale/hall.tscn")).is_equal(-1)
	assert_int(R62Map.area_of_scene("res://rooms/boss/desire_arena.tscn")).is_equal(-1)
	assert_int(R62Map.area_of_scene("res://rooms/showcase/title.tscn")).is_equal(-1)
	assert_bool(text.contains("desire_arena") or text.contains("rooms/finale")).is_false()


func test_you_are_here_by_scene() -> void:
	assert_int(R62Map.area_of_scene("res://rooms/story/training.tscn")).is_equal(0)
	assert_int(R62Map.area_of_scene("res://rooms/forest/forest.tscn")).is_equal(1)
	assert_int(R62Map.area_of_scene("res://rooms/forest/deep.tscn")).is_equal(2)
	assert_int(R62Map.area_of_scene("res://rooms/boss/forest_boss.tscn")).is_equal(2)
	assert_int(R62Map.area_of_scene("res://rooms/snow/ridge.tscn")).is_equal(3)
	assert_int(R62Map.area_of_scene("res://rooms/wasteland/place44.tscn")).is_equal(4)
	assert_int(R62Map.area_of_scene("res://rooms/boss/wasteland_r57.tscn")).is_equal(4)
	assert_int(R62Map.area_of_scene("res://rooms/boss/cairnspire_r59.tscn")).is_equal(5)
	assert_str(R62Map.area_id_of("res://rooms/snow/trail.tscn")).is_equal("snow")  # lane T's titles read the same table
	assert_str(R62Map.area_id_of("res://rooms/showcase/title.tscn")).is_equal("")
	assert_str(String(R62Map.area("wasteland").get("name", ""))).is_equal("THE WASTELAND")
	assert_bool(R62Map.area("nowhere").is_empty()).is_true()


func test_fresh_mid_and_after_the_final_boss() -> void:
	# a fresh game in the yard: nothing beaten, the next goal the Deep's boss
	assert_int(R62Map.next_goal(0)).is_equal(2)
	assert_str(R62Map.status_of(0, 0)).is_equal("YOU ARE HERE")
	assert_str(R62Map.status_of(2, 0)).is_equal("NEXT")
	assert_str(R62Map.status_of(3, 0)).is_equal("AHEAD")
	# his copy: CONTINUE in the Wasteland, no results saved: the two bosses behind him count (the route is linear)
	assert_bool(R62Map.beaten(2, 4)).is_true()
	assert_bool(R62Map.beaten(3, 4)).is_true()
	assert_bool(R62Map.beaten(4, 4)).is_false()
	assert_int(R62Map.next_goal(4)).is_equal(4)
	# a result marks a boss in the area he stands in (the fight is over, he has not left)
	GameState.boss_results[&"machine"] = &"killed"
	assert_bool(R62Map.beaten(4, 4)).is_true()
	assert_str(R62Map.status_of(4, 4)).is_equal("YOU ARE HERE")
	# after the final boss: all beaten, the next goal is the line's end
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	GameState.boss_results[&"r59_boss"] = &"killed"
	assert_int(R62Map.next_goal(5)).is_equal(R62Map.areas().size())
	# a SKIP ROOM in an arena counts as passed
	GameState.boss_results = {&"forest": R61Skip.SKIPPED}
	assert_bool(R62Map.beaten(2, 2)).is_true()


func test_the_three_lines_name_the_boss_the_needs_and_the_gift() -> void:
	var deep: Array = R62Map.lines_of(2)
	assert_str(String(deep[0][0])).is_equal("BOSS")
	assert_str(String(deep[1][0])).is_equal("NEED")
	assert_str(String(deep[2][0])).is_equal("GIVES")
	var needs: Array = (deep[1][1] as Array).map(func(n: Variant) -> String: return String((n as Array)[0]))
	assert_array(needs).contains_exactly(["DASH", "PARRY"])
	var cairn: Array = R62Map.lines_of(5)
	var lv: Array = (cairn[1][1] as Array)[0] as Array
	assert_str(String(lv[0])).is_equal("LEVEL 7")
	if Loadout.level() < 7:
		assert_str(String(lv[1])).is_equal("(YOU ARE %d)" % Loadout.level())  # his own level inside the need, never a bare score
	# readers' round 1: no boss = one row (YOU GET); a beaten boss = BOSS <name> (tick) BEATEN + GIVES, no NEED
	var home: Array = R62Map.lines_of(0, 0)
	assert_int(home.size()).is_equal(1)
	assert_str(String(home[0][0])).is_equal("YOU GET")
	var snow_beaten: Array = R62Map.lines_of(3, 4)
	assert_array(snow_beaten.map(func(r: Variant) -> String: return String((r as Array)[0]))).contains_exactly(["BOSS", "GIVES"])
	assert_str(String(((snow_beaten[0][1] as Array)[1] as Array)[0])).is_equal("BEATEN")
	assert_int(int(((snow_beaten[0][1] as Array)[1] as Array)[2])).is_equal(1)


func test_next_line_and_the_area_it_opens_on() -> void:
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	assert_str(R62Map.next_line(0)).contains("THE ROT SERPENT")
	assert_str(R62Map.next_line(0)).contains("THE DEEP")
	assert_int(R62Map.open_selection(0)).is_equal(2)  # a fresh game opens on the boss to beat, YOU ARE HERE stays on HOME
	assert_int(R62Map.open_selection(4)).is_equal(4)  # an area with its own boss opens on itself
	for id: StringName in [&"forest", &"rimefang", &"machine", &"r59_boss"]:
		GameState.boss_results[id] = &"killed"
	assert_str(R62Map.next_line(5)).is_equal("END OF CHAPTER 1")
	assert_int(R62Map.open_selection(5)).is_equal(5)


func test_hit_area_finds_each_emblem() -> void:
	for i: int in R62Map.areas().size():
		assert_int(R62Map.hit_area(R62Map.at_of(i))).is_equal(i)
	assert_int(R62Map.hit_area(Vector2(5.0, 350.0))).is_equal(-1)


func test_m_is_refused_in_a_fight_and_the_menu_entry_is_not() -> void:
	F2Tunables.set_value(R62Scope.ROW_MAP, true)
	var m: R62Map = R62Map.new()
	add_child(m)
	R62Map.scene_override = "res://rooms/forest/forest.tscn"
	R62Map.fight_override = 1
	assert_str(m.refuse_reason()).is_equal("fight")
	assert_bool(m.open()).is_false()
	assert_bool(m.is_open).is_false()
	assert_bool(m.open(true)).is_true()  # Esc > MAP: the world is already stopped
	assert_bool(get_tree().paused).is_true()
	assert_str(R62Map.sounds_played[-1]).is_equal(String((R62Map.data()["sounds"] as Dictionary)["open"]))
	for k: String in ["open", "select", "close"]:  # three existing files, never generated
		assert_str(MoveRunner.sfx_path(StringName(String((R62Map.data()["sounds"] as Dictionary)[k])))).is_not_empty()
	m.close()
	assert_bool(get_tree().paused).is_false()
	R62Map.fight_override = 0
	R62Map.scene_override = "res://rooms/finale/hall.tscn"
	assert_str(m.refuse_reason()).is_equal("scene")
	m.free()


func test_a_boss_whose_result_is_recorded_is_not_a_fight() -> void:
	F2Tunables.set_value(R62Scope.ROW_MAP, true)
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)  # Cairnspire's boss is on the map only with its row
	var m: R62Map = R62Map.new()
	add_child(m)
	var h: Node2D = Node2D.new()
	add_child(h)
	m.hero = h
	var b: Node2D = Node2D.new()
	b.add_to_group(&"bosses")
	add_child(b)
	R62Map.scene_override = "res://rooms/boss/cairnspire_r59.tscn"
	assert_bool(m.in_fight()).is_true()  # a living boss beside him
	GameState.boss_results[&"r59_boss"] = &"killed"
	assert_bool(m.in_fight()).is_false()  # after the real fight: the Headmaster stays at his plea floor, never "dead"
	b.free()
	h.free()
	m.free()


func test_the_road_follows_its_waypoints_and_stops_at_the_plates() -> void:
	for i: int in range(1, R62Map.areas().size()):
		var pts: Array[Vector2] = R62Map.road_points(i)
		var n: int = ((R62Map.areas()[i] as Dictionary).get("road", []) as Array).size()
		assert_int(pts.size()).is_equal(n + 2)
		assert_float(pts[0].distance_to(R62Map.at_of(i - 1))).is_equal_approx(22.0, 0.01)
		assert_float(pts[-1].distance_to(R62Map.at_of(i))).is_equal_approx(22.0, 0.01)
