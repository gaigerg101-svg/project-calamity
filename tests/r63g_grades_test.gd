extends GdUnitTestSuite
## Run 63 G (G1 / G2, STORY > R63 GRADES pinned ON and OFF in every case). The rules page docs/goal63/G_RULES.md (v2: the critic's fixes),
## played through the real handlers: the Deep's MAX from its placement, "speedrun" (BONE) / "average" (SILVER) / "fight everything" (OPAL),
## a kill paid once per game (a foe brought back pays nothing), a death's -100 with no roll-back, the parry cap, CLEAN on top, TIME only
## after 75 % of the foes, the card (pauses, skips, closes itself), the saved files in user://tests/, the bests kept through a new game and
## never written after SKIP ROOM or a cheat.

var _w: Node = null
var _results: Dictionary = {}


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_GRADES, true)
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, false)
	F2Tunables.set_value(R63Scope.ROW_BOSS_FS, false)
	F2Tunables.set_value(R63Scope.ROW_BOSS_WH, false)
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, false)
	_results = GameState.boss_results.duplicate()
	GameState.boss_results = {}
	R63Grades.reset_for_test()
	R63Grades.save_path = "user://tests/r63g_grades.cfg"
	R63Grades.bests_path = "user://tests/r63g_bests.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	for p: String in [R63Grades.save_path, R63Grades.bests_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	R63Grades.watch_always = true


func after_test() -> void:
	if _w != null and is_instance_valid(_w):
		_w.free()
	_w = null
	for c: Node in get_tree().root.get_children():
		if c is R63Card:
			c.free()
	R63Grades.card_up = null  # never a freed card for a later suite (S's r63s_sfx_test met one in the gate)
	R63Card.walk_press_f = -1
	get_tree().paused = false
	R63Grades.reset_for_test()
	R63Grades.save_path = "user://r63_grades.cfg"
	R63Grades.bests_path = "user://r63_bests.cfg"
	GameState.boss_results = _results
	F2Tunables.end_test()


## A watcher in the tree that stays in `area` (the test scene is in no area: its first physics frame must not move him out).
func _watcher(area: String) -> Node:
	if _w != null and is_instance_valid(_w):
		_w.free()
	var w: Node = R63Grades._Watch.new()
	add_child(w)
	R63Grades._watcher = w
	w.set(&"_scene_id", get_tree().current_scene.get_instance_id() if get_tree().current_scene != null else 0)
	R63Grades.here = area
	R63Grades.sheet(area)
	_w = w
	return w


func _kills(w: Node, n: int, hit_each: bool = false) -> void:
	w.set(&"_since_kill", 100000)  # a new chain
	for i: int in n:
		w.call(&"_on_kill", null, Vector2.ZERO, 0)
		if hit_each:
			w.call(&"_on_hurt", Vector2.ZERO, 1)


func _gated_rooms(w: Node, hit: bool) -> void:
	_kills(w, 6, hit)
	for i: int in 3:
		R63Grades.wave_cleared("d0_moths", i, 3)
	w.call(&"_end_fight")
	_kills(w, 5, hit)
	for i: int in 3:
		R63Grades.wave_cleared("d2_thrall", i, 3)
	w.call(&"_end_fight")


func _serpent(w: Node, hits: int) -> void:
	w.set(&"_boss_hits", 0)  # the fight begins (the watcher resets it when a boss enters the tree)
	for i: int in hits:
		w.call(&"_on_hurt", Vector2.ZERO, 1)
	GameState.boss_results[&"forest"] = &"killed"
	w.call(&"_read_bosses")
	R63Grades.upgrade_found("double_jump")  # the serpent's gifts (Kit.unlock)
	R63Grades.upgrade_found("grapple")


func test_the_row_gates_everything() -> void:
	F2Tunables.set_value(R63Scope.ROW_GRADES, false)
	assert_bool(R63Grades.on()).is_false()
	R63Grades.here = "deep"
	R63Grades.wave_cleared("d0_moths", 0, 3)
	R63Grades.found("d0_cap")
	R63Grades.upgrade_found("dash2")
	assert_int(int(R63Grades.sheet("deep")["score"])).is_equal(0)
	R63Grades.watch(get_tree())
	assert_object(get_tree().root.get_node_or_null(NodePath(R63Grades.WATCH_NAME))).is_null()
	F2Tunables.set_value(R63Scope.ROW_GRADES, true)
	assert_bool(R63Grades.on()).is_true()


func test_the_deeps_max_is_read_from_its_placement() -> void:
	assert_array(R63Grades.placed("deep")).contains_exactly([19, 6, 2, 4])  # rooms/forest/deep_encounters.json
	assert_int(R63Grades.max_of("deep")).is_equal(8000)  # 1 900 + 900 + 300 + 1 000 + 1 500 + 1 900 + 500
	assert_bool(R63Grades.graded("home")).is_false()  # the yard is not graded
	assert_int(R63Grades.medal_of(0.70, 0.58, true, 0)).is_equal(0)  # a runner's ratio without the kills is BONE
	assert_int(R63Grades.medal_of(0.70, 0.80, false, 3)).is_equal(1)
	assert_int(R63Grades.medal_of(0.90, 0.90, false, 0)).is_equal(1)  # OPAL needs every find
	assert_int(R63Grades.medal_of(0.90, 0.90, true, 2)).is_equal(1)  # ... and <= 1 death
	assert_int(R63Grades.medal_of(0.90, 0.90, true, 1)).is_equal(2)
	assert_str(R63Grades.grade_of(2, 1.01, 0)).is_equal("S")
	assert_str(R63Grades.grade_of(2, 1.01, 1)).is_equal("A")


func test_the_wastelands_placement_reads_ws_gauntlets_only_with_its_row() -> void:
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, false)
	R63Grades._placed.clear()
	assert_int(R63Grades.placed("wasteland")[0]).is_equal(17)  # data/wasteland/spawns44.json
	F2Tunables.set_value(R63Scope.ROW_WASTELAND, true)
	R63Grades._placed.clear()
	var p: Array[int] = R63Grades.placed("wasteland")
	if FileAccess.file_exists(R63Grades.WL_GAUNTLETS):
		assert_int(p[0]).is_greater(17)  # lane W's three gauntlets and two adds
		assert_int(p[2]).is_equal(3)
	else:
		assert_int(p[0]).is_equal(17)
	R63Grades._placed.clear()


func test_runner_bone_average_silver_fighter_opal() -> void:
	# SPEEDRUN: only the two gated rooms (nobody passes without them), a hit in the first, the serpent with 1 hit, no finds, no burl
	var w: Node = _watcher("deep")
	_kills(w, 2)
	w.call(&"_on_hurt", Vector2.ZERO, 1)
	_kills(w, 4)
	for i: int in 3:
		R63Grades.wave_cleared("d0_moths", i, 3)
	w.call(&"_end_fight")
	_kills(w, 5)
	for i: int in 3:
		R63Grades.wave_cleared("d2_thrall", i, 3)
	w.call(&"_end_fight")
	_serpent(w, 1)
	w.call(&"close_area", "deep")
	var run: int = int(R63Grades.sheet("deep")["score"])
	var run_m: int = R63Grades.medal("deep")
	var run_g: String = R63Grades.grade("deep")
	# AVERAGE: every foe with a hit in every fight, 2 of 4 caches, the burl, the serpent with 2 hits, 2 deaths
	R63Grades.begin(get_tree())
	GameState.boss_results = {}
	w = _watcher("deep")
	_gated_rooms(w, true)
	for n: int in [1, 2, 3, 1, 1]:
		_kills(w, n, true)
		w.call(&"_end_fight")
	R63Grades.found("d0_cap")
	R63Grades.found("d1_cap")
	R63Grades.upgrade_found("dash2")
	w.call(&"_on_died", Vector2.ZERO)
	w.call(&"_on_died", Vector2.ZERO)
	_serpent(w, 2)
	w.call(&"close_area", "deep")
	var avg: int = int(R63Grades.sheet("deep")["score"])
	var avg_m: int = R63Grades.medal("deep")
	var avg_g: String = R63Grades.grade("deep")
	# FIGHT EVERYTHING: every foe, the four caches, the burl, four parries, one death at a fight's start, the serpent with 1 hit
	R63Grades.begin(get_tree())
	GameState.boss_results = {}
	w = _watcher("deep")
	w.call(&"_on_died", Vector2.ZERO)
	_gated_rooms(w, false)
	for n: int in [1, 2, 3, 1, 1]:
		_kills(w, n)
		w.call(&"_end_fight")
	for k: String in ["d0_cap", "d1_cap", "d2_cap", "d3_cap"]:
		R63Grades.found(k)
	R63Grades.upgrade_found("dash2")
	for i: int in 4:
		w.call(&"_on_parry", null, HitInfo.new(), false)
	w.call(&"_end_fight")
	_serpent(w, 1)
	w.call(&"close_area", "deep")
	var fight: int = int(R63Grades.sheet("deep")["score"])
	print("R63G DEEP max %d | speedrun %d %s %s | average %d %s %s | fight everything %d %s %s" % [R63Grades.max_of("deep"), run, R63Grades.MEDALS[run_m], run_g,
		avg, R63Grades.MEDALS[avg_m], avg_g, fight, R63Grades.MEDALS[R63Grades.medal("deep")], R63Grades.grade("deep")])
	assert_int(run_m).is_equal(0)
	assert_str(run_g).is_equal("C")
	assert_int(avg_m).is_equal(1)
	assert_str(avg_g).is_equal("B")
	assert_int(R63Grades.medal("deep")).is_equal(2)
	assert_str(R63Grades.grade("deep")).is_equal("A")  # S needs 0 deaths
	assert_int(avg).is_greater(run)
	assert_int(fight).is_greater(avg)


func test_a_foe_brought_back_pays_nothing() -> void:
	var w: Node = _watcher("wasteland")
	var e: Node2D = Node2D.new()
	add_child(e)
	e.global_position = Vector2(400, 200)
	w.call(&"_on_spawn", e)
	w.call(&"_on_kill", e, Vector2.ZERO, 0)
	assert_int(int(R63Grades.sheet("wasteland")["score"])).is_equal(100)
	# a quit + CONTINUE: a new scene instance, the same foe at the same spot
	w.get(&"_occ").clear()
	var e2: Node2D = Node2D.new()
	add_child(e2)
	e2.global_position = Vector2(401, 199)
	w.call(&"_on_spawn", e2)
	w.call(&"_on_kill", e2, Vector2.ZERO, 0)
	assert_int(int(R63Grades.sheet("wasteland")["score"])).is_equal(100)
	assert_int(int(R63Grades.sheet("wasteland")["kills"])).is_equal(1)
	# wave 2 at wave 1's spot in the same scene instance is a new foe
	var e3: Node2D = Node2D.new()
	add_child(e3)
	e3.global_position = Vector2(400, 200)
	w.call(&"_on_spawn", e3)
	w.call(&"_on_kill", e3, Vector2.ZERO, 0)
	assert_int(int(R63Grades.sheet("wasteland")["kills"])).is_equal(2)
	for n: Node2D in [e, e2, e3]:
		n.free()


func test_the_forests_placement_and_its_chunk_keys() -> void:
	assert_int(R63Grades.placed("forest")[0]).is_equal(10)  # rooms/forest/forest.json's chunks: s1 1, s2 3, s3 1, s4 2, s5 3
	var w: Node = _watcher("forest")
	var e: Node2D = Node2D.new()
	e.set_meta(&"forest_key", "s2:1")
	add_child(e)
	w.call(&"_on_spawn", e)
	assert_str(String(e.get_meta(&"r63_key"))).ends_with(":s2:1")
	w.call(&"_on_kill", e, Vector2.ZERO, 0)
	var e2: Node2D = Node2D.new()  # the same foe after a CONTINUE (its chunk spawns it with the same key)
	e2.set_meta(&"forest_key", "s2:1")
	add_child(e2)
	w.call(&"_on_spawn", e2)
	w.call(&"_on_kill", e2, Vector2.ZERO, 0)
	assert_int(int(R63Grades.sheet("forest")["kills"])).is_equal(1)
	e.free()
	e2.free()


func test_a_standing_foe_the_stream_places_again_is_one_foe() -> void:
	var w: Node = _watcher("snow")
	var e: Node2D = Node2D.new()
	add_child(e)
	e.global_position = Vector2(800, 240)
	w.call(&"_on_spawn", e)
	e.free()  # the stream puts it down (not killed)
	var e2: Node2D = Node2D.new()
	add_child(e2)
	e2.global_position = Vector2(802, 238)
	w.call(&"_on_spawn", e2)  # and places it again when its screen comes back
	assert_int(R63Grades.foes("snow")).is_equal(1)
	w.call(&"_on_kill", e2, Vector2.ZERO, 0)
	assert_int(int(R63Grades.sheet("snow")["kills"])).is_equal(1)
	assert_float(R63Grades.kill_share("snow")).is_equal(1.0)
	e2.free()


func test_a_walk_presses_through_the_card_at_its_tick() -> void:
	R63Grades.here = "deep"
	R63Card.walk_press_f = 30
	var c: R63Card = R63Card.new()
	c.area = "deep"
	get_tree().root.add_child(c)
	for i: int in 29:
		c._physics_process(1.0 / 60.0)
	assert_str(c.closed_by).is_equal("")
	c._physics_process(1.0 / 60.0)  # tick 30: a real Space press goes through Input
	await get_tree().process_frame
	R63Card.walk_press_f = -1
	assert_str(c.closed_by if is_instance_valid(c) else "key").is_equal("key")
	assert_bool(get_tree().paused).is_false()


func test_the_tally_marks_a_medal_up_a_streak_and_a_clean_fight() -> void:
	var w: Node = _watcher("cairnspire")  # a boss-only area: MAX 2 400
	var tl: Node = w.get(&"tally") as Node
	var heard: Array[String] = []
	var cb: Callable = func(a: String, m: int) -> void: heard.append("%s %d" % [a, m])
	R63Grades.bus.medal_up.connect(cb)
	tl.call(&"_process", 1.0 / 60.0)  # it meets the area at BONE
	R63Grades.sheet("cairnspire")["score"] = 1600  # 67 %: SILVER
	tl.call(&"_process", 1.0 / 60.0)
	assert_array(R63Grades.medal_ups).contains_exactly(["cairnspire SILVER"])
	assert_array(heard).contains_exactly(["cairnspire 1"])
	R63Grades.bus.medal_up.disconnect(cb)
	R63Grades.streak_n = 3
	tl.call(&"_process", 1.0 / 60.0)
	assert_int(int(tl.get(&"_streak_shown"))).is_equal(3)
	R63Grades.streak_n = 0  # the streak breaks: the plate fades, then goes
	for i: int in 20:
		tl.call(&"_process", 1.0 / 60.0)
	assert_int(int(tl.get(&"_streak_shown"))).is_equal(0)
	_kills(w, 1)
	w.call(&"_end_fight")  # a clean fight: NO HIT on the tally
	assert_int(int(tl.get(&"_clean_f"))).is_greater(0)


func test_the_chapter_result_counts_the_finished_areas() -> void:
	R63Grades.sheet("forest")["done"] = true
	R63Grades.sheet("deep")["done"] = true
	R63Grades.sheet("deep")["score"] = 4000
	var ch: Dictionary = R63Grades.chapter_result()
	assert_int(int(ch["done"])).is_equal(2)
	assert_int(int(ch["n"])).is_equal(5)
	assert_int(int(ch["score"])).is_equal(4000)
	assert_str(String(ch["grade"])).is_not_empty()


func test_time_needs_the_foes_and_never_pays_more_than_par() -> void:
	var w: Node = _watcher("deep")
	R63Grades.sheet("deep")["time_f"] = 10  # a run that takes no time and kills nothing
	w.call(&"close_area", "deep")
	assert_int(int(R63Grades.sheet("deep")["score"])).is_equal(0)
	R63Grades.begin(get_tree())
	w = _watcher("deep")
	_kills(w, 15)  # 15 of 19: >= 75 %
	var before: int = int(R63Grades.sheet("deep")["score"])
	R63Grades.sheet("deep")["time_f"] = 10
	w.call(&"close_area", "deep")
	assert_int(int(R63Grades.sheet("deep")["score"]) - before).is_equal(R63Grades.pts("time"))


func test_a_death_costs_100_and_rolls_nothing_back() -> void:
	var w: Node = _watcher("snow")
	_kills(w, 3)
	assert_int(int(R63Grades.sheet("snow")["score"])).is_equal(300 + 20 + 40)
	w.call(&"_on_died", Vector2.ZERO)
	assert_int(int(R63Grades.sheet("snow")["score"])).is_equal(260)
	assert_int(int(R63Grades.sheet("snow")["deaths"])).is_equal(1)


func test_parries_pay_three_a_fight() -> void:
	var w: Node = _watcher("wasteland")
	for i: int in 6:
		w.call(&"_on_parry", null, HitInfo.new(), false)
	assert_int(int(R63Grades.sheet("wasteland")["score"])).is_equal(3 * R63Grades.pts("parry"))
	assert_int(int(R63Grades.sheet("wasteland")["parries"])).is_equal(6)


func test_clean_is_on_top_and_a_hit_fight_has_none() -> void:
	var w: Node = _watcher("forest")
	_kills(w, 1)
	w.call(&"_end_fight")
	assert_int(int(R63Grades.sheet("forest")["clean"])).is_equal(1)
	assert_int(int(R63Grades.sheet("forest")["score"])).is_equal(100 + R63Grades.pts("clean"))
	_kills(w, 1)
	w.call(&"_on_hurt", Vector2.ZERO, 1)
	w.call(&"_end_fight")
	assert_int(int(R63Grades.sheet("forest")["clean"])).is_equal(1)
	assert_int(int(R63Grades.sheet("forest")["hits"])).is_equal(1)


func test_tab_buys_and_other_areas_gifts_pay_nothing() -> void:
	_watcher("snow")
	R63Grades.upgrade_found("dash2")  # the Deep's gift, not the Snow's
	R63Grades.upgrade_found("double_jump")
	assert_int(int(R63Grades.sheet("snow")["score"])).is_equal(0)


func test_the_card_pauses_skips_and_closes_itself() -> void:
	R63Grades.here = "deep"
	R63Grades.sheet("deep")["score"] = 4600
	R63Grades.sheet("deep")["kills"] = 11
	var c: R63Card = R63Card.new()
	c.area = "deep"
	get_tree().root.add_child(c)
	assert_bool(get_tree().paused).is_true()
	assert_object(R63Grades.card_up).is_same(c)
	assert_str(c.title_text()).is_equal("THE DEEP")
	assert_array(R63Card.last_lines).contains(["KILLS 11", "POINTS 4 600"])
	var k: InputEventKey = InputEventKey.new()
	k.keycode = KEY_SPACE
	k.pressed = true
	c._input(k)  # before SKIP_F: nothing
	assert_str(c.closed_by).is_equal("")
	c.t = 25
	c._input(k)
	assert_str(c.closed_by).is_equal("key")
	assert_bool(get_tree().paused).is_false()
	var c2: R63Card = R63Card.new()
	c2.area = "deep"
	get_tree().root.add_child(c2)
	for i: int in 330:
		c2._physics_process(1.0 / 60.0)
	assert_str(c2.closed_by).is_equal("time")
	assert_bool(get_tree().paused).is_false()


func test_a_boss_end_opens_its_card_once() -> void:
	var w: Node = _watcher("snow")
	GameState.boss_results[&"rimefang"] = &"killed"
	w.call(&"_read_bosses")
	assert_bool(bool(R63Grades.sheet("snow")["boss"])).is_true()
	w.call(&"beat_done", &"rimefang")  # B's kill beat ends: the card next tick
	w.call(&"_physics_process", 1.0 / 60.0)
	assert_array(R63Grades.cards).contains_exactly(["snow"])
	w.call(&"_read_bosses")
	assert_array(R63Grades.cards).contains_exactly(["snow"])


func test_a_boss_end_recorded_elsewhere_pays_nothing_and_opens_no_card() -> void:
	var w: Node = _watcher("forest")  # a JUMP TO / a test writes the machine's result while he is in the Forest
	GameState.boss_results[&"machine"] = &"killed"
	w.call(&"_read_bosses")
	assert_bool(bool(R63Grades.sheet("wasteland").get("boss", false))).is_false()
	assert_int(int(w.get(&"_card_wait"))).is_equal(-1)


func test_no_card_after_the_headmaster_with_the_last_fight_on() -> void:
	F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, true)
	var w: Node = _watcher("cairnspire")
	GameState.boss_results[&"r59_boss"] = &"killed"
	w.call(&"_read_bosses")
	assert_int(int(w.get(&"_card_wait"))).is_equal(-1)
	var c: R63Card = R63Grades.chapter_card(get_tree())
	assert_bool(c.chapter).is_true()
	assert_str(c.title_text()).is_equal("CHAPTER 1")


func test_saved_in_test_files_and_the_bests_outlive_a_new_game() -> void:
	var w: Node = _watcher("snow")
	_kills(w, 2)
	w.call(&"close_area", "snow")
	assert_bool(FileAccess.file_exists("user://tests/r63g_grades.cfg")).is_true()
	assert_bool(FileAccess.file_exists("user://tests/r63g_bests.cfg")).is_true()
	var best: int = int((R63Grades.bests()["snow"] as Dictionary)["score"])
	assert_int(best).is_greater(0)
	R63Grades.begin(get_tree())
	assert_bool(FileAccess.file_exists("user://tests/r63g_grades.cfg")).is_false()
	assert_int(int((R63Grades.bests()["snow"] as Dictionary)["score"])).is_equal(best)
	assert_int(int(R63Grades.sheet("snow")["score"])).is_equal(0)


func test_a_skip_room_anywhere_marks_the_area() -> void:
	var w: Node = _watcher("snow")
	w.call(&"_read_skips")  # the baseline
	R61Skip.log.append("refused")
	w.call(&"_read_skips")
	assert_bool(bool(R63Grades.sheet("snow").get("skipped", false))).is_false()  # a refused skip is no skip
	R61Skip.log.append("gives grapple")
	w.call(&"_read_skips")
	assert_bool(bool(R63Grades.sheet("snow").get("skipped", false))).is_true()
	R61Skip.log.pop_back()
	R61Skip.log.pop_back()


func test_no_best_after_skip_room_or_a_cheat() -> void:
	var w: Node = _watcher("wasteland")
	_kills(w, 5)
	GameState.boss_results[&"machine"] = &"skipped"
	w.call(&"_read_bosses")
	w.call(&"close_area", "wasteland")
	assert_bool(R63Grades.bests().has("wasteland")).is_false()
	R63Grades.begin(get_tree())
	GameState.boss_results = {}
	w = _watcher("forest")
	_kills(w, 5)
	R63Grades.sheet("forest")["tainted"] = true
	w.call(&"close_area", "forest")
	assert_bool(R63Grades.bests().has("forest")).is_false()
