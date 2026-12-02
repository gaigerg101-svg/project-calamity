extends GdUnitTestSuite
## Run 58 F (lane F item 1, a pure fix: no row): the warm list (data/flow/r58f_warm.json, tools/r58f/warm_lists.py) that R58Warm reads.
## Every scene it names and every file it lists exists; BEGIN's route runs home -> ... -> the Cairnspire card with no gap; nothing in it is
## the finale's (the Hall and Desire's places are never asked); and headless, a scene change asks nothing (the dummy renderer races
## threaded textures). The cut's time with and without the list is measured in game (tools/r58f/start_probe.py --nowarm=1, FLOW.md).

const ROUTE: Array[String] = ["res://rooms/story/home28.tscn", "res://rooms/story/town.tscn", "res://rooms/story/training.tscn",
	"res://rooms/story/evening.tscn", "res://rooms/story/card.tscn", "res://rooms/story/road.tscn", "res://rooms/forest/forest.tscn",
	"res://rooms/forest/deep.tscn", "res://rooms/boss/forest_boss.tscn", "res://rooms/forest/join_hall.tscn", "res://rooms/snow/trail.tscn",
	"res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn", "res://rooms/snow/boss46/arena46.tscn",
	"res://rooms/snow/join.tscn", "res://rooms/wasteland/place44.tscn", "res://rooms/boss/wasteland_r57.tscn", "res://rooms/forest/cairnspire_card.tscn"]


func before_test() -> void:
	R58Warm.reset_for_test()


func after_test() -> void:
	R58Warm.reset_for_test()


func test_the_route_is_whole_and_every_listed_file_exists_and_nothing_is_the_finales() -> void:
	assert_bool(FileAccess.file_exists(R58Warm.DATA)).is_true()
	for i: int in ROUTE.size() - 1:
		assert_str(R58Warm.next_of(ROUTE[i])).override_failure_message("next of %s" % ROUTE[i]).is_equal(ROUTE[i + 1])
	assert_str(R58Warm.next_of(ROUTE[ROUTE.size() - 1])).is_equal("")
	assert_array(R58Warm.nexts_of("res://rooms/story/town.tscn")).contains(["res://rooms/story/tutorial58/tutorial58.tscn"])  # R58 TUTORIAL's route: both next scenes are warmed
	assert_str(R58Warm.next_of("res://rooms/story/tutorial58/tutorial58.tscn")).is_equal("res://rooms/story/evening.tscn")
	var n: int = 0
	for sp: String in ROUTE:
		assert_bool(ResourceLoader.exists(sp)).override_failure_message(sp).is_true()
		var extra: Array = (R58Warm.data().get("extra", {}) as Dictionary).get(sp, []) as Array
		for f: String in R58Warm.files_of(sp):
			if not extra.has(f):  # a row's own files may land with that row's owner (ask() skips a path that does not exist)
				assert_bool(ResourceLoader.exists(f)).override_failure_message("%s lists %s" % [sp, f]).is_true()
			assert_bool(f.begins_with("res://rooms/finale/")).override_failure_message(f).is_false()
			n += 1
	assert_int(n).is_greater(1000)


func test_headless_a_scene_change_asks_nothing() -> void:
	assert_str(DisplayServer.get_name()).is_equal("headless")
	R58Warm.on_scene(get_tree())
	await get_tree().create_timer(R58Warm.DELAY_S + 0.2).timeout
	assert_array(R58Warm._asked).is_empty()
	for line: String in R58Warm.log:
		assert_bool(line.begins_with("ask ")).is_false()
