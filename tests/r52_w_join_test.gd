extends GdUnitTestSuite
## Run 52 W (docs/goal52/ROOM_AUDIT.md J-01..J-05; RESEARCH.md s.3 "room fade: out 8-10 ticks, in 8-12, the whole join under 0.4 s"): with F2 WORLD > R52 SNOW ROOMS / R52 FOREST ROOMS ON
## the ink a join closes with is the short pair (JoinInk.CLOSE_F / OPEN_F), and a join Run 51 CUT (the Forest -> the Deep Forest -> the Sapheart -> the climb out: no ink, the last
## frame held 430-540 ms) closes an ink first. OFF: Run 51's 40 / 30 and its cuts, exactly. A place's row governs the joins LEAVING it.

var _scene: Node2D = null
var _old: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, false)
	StoryInk.log.clear()
	JoinInk.log.clear()
	JoinInk.forget()
	_old = get_tree().current_scene


func after_test() -> void:
	if StoryInk.current != null and is_instance_valid(StoryInk.current):
		StoryInk.current.free()
	StoryInk.current = null
	get_tree().current_scene = _old
	if _scene != null and is_instance_valid(_scene):
		_scene.free()
	_scene = null
	JoinInk.forget()
	F2Tunables.end_test()


## A stand-in for the scene being left: only its path matters (the place it is in).
func _leave(path: String) -> void:
	_scene = Node2D.new()
	_scene.name = "Left"
	get_tree().root.add_child(_scene)
	_scene.scene_file_path = path
	get_tree().current_scene = _scene


func test_the_places_are_read_from_the_scene_being_left() -> void:
	_leave("res://rooms/snow/falls.tscn")
	assert_str(JoinInk.area_of(_scene)).is_equal("snow")
	_scene.scene_file_path = "res://rooms/forest/deep.tscn"
	assert_str(JoinInk.area_of(_scene)).is_equal("forest")
	_scene.scene_file_path = "res://rooms/boss/forest_boss.tscn"
	assert_str(JoinInk.area_of(_scene)).is_equal("forest")
	_scene.scene_file_path = "res://rooms/showcase/landing.tscn"
	assert_str(JoinInk.area_of(_scene)).is_equal("")


func test_the_short_pair_meets_the_research_bar() -> void:
	assert_int(JoinInk.CLOSE_F).override_failure_message("fade out over 10 ticks").is_between(8, 10)
	assert_int(JoinInk.OPEN_F).override_failure_message("fade in over 8-12 ticks").is_between(8, 12)
	assert_int(JoinInk.CLOSE_F + JoinInk.OPEN_F).override_failure_message("the whole join over 0.4 s").is_less_equal(24)


func test_off_keeps_run51_ink_lengths() -> void:
	_leave("res://rooms/snow/falls.tscn")
	assert_that(JoinInk.pair(_scene)).is_equal(Vector2i(40, 30))
	StoryInk.close(get_tree(), 40, Callable(), 30)
	assert_int(StoryInk.current.ticks).is_equal(40)
	assert_int(StoryInk.current.open_ticks).is_equal(30)


func test_the_snow_row_shortens_a_snow_join_only() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	_leave("res://rooms/snow/falls.tscn")
	StoryInk.close(get_tree(), 40, Callable(), 30)
	assert_int(StoryInk.current.ticks).override_failure_message("a Snow join kept the 40-tick ink with R52 SNOW ROOMS ON").is_equal(JoinInk.CLOSE_F)
	assert_int(StoryInk.current.open_ticks).is_equal(JoinInk.OPEN_F)
	StoryInk.current.free()
	StoryInk.current = null
	StoryInk.close(get_tree(), 24, Callable(), 30)  # the story's own 24 / 30 (the awakening) is never touched
	assert_int(StoryInk.current.ticks).is_equal(24)
	StoryInk.current.free()
	StoryInk.current = null
	_scene.scene_file_path = "res://rooms/forest/forest.tscn"  # the Forest's row is still OFF
	StoryInk.close(get_tree(), 40, Callable(), 30)
	assert_int(StoryInk.current.ticks).is_equal(40)


func test_a_cut_becomes_an_ink_only_with_the_row_on() -> void:
	_leave("res://rooms/forest/forest.tscn")
	assert_bool(JoinInk.cut_to_ink(get_tree(), "res://rooms/forest/deep.tscn")).override_failure_message("a cut closed an ink with R52 FOREST ROOMS OFF").is_false()
	assert_array(StoryInk.log).is_empty()
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)
	assert_bool(JoinInk.cut_to_ink(get_tree(), "res://rooms/forest/deep.tscn")).override_failure_message("the Forest -> the Deep Forest stayed a hard cut with R52 FOREST ROOMS ON").is_true()
	assert_str(StoryInk.log.back()).is_equal("close %d" % JoinInk.CLOSE_F)
	assert_str(JoinInk.log.back()).is_equal("cut->ink forest deep.tscn")


func test_a_join_with_an_ink_up_is_not_covered_twice() -> void:
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)
	_leave("res://rooms/forest/forest.tscn")
	StoryInk.close(get_tree(), 40, Callable(), 30)
	StoryInk.current.k = 0.5  # an iris is already closing: the scene change inside its callback is plain
	assert_bool(JoinInk.cut_to_ink(get_tree(), "res://rooms/forest/deep.tscn")).is_false()


func test_a_place_the_row_does_not_own_is_left_alone() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)
	_leave("res://rooms/story/awakening29.tscn")
	assert_bool(JoinInk.cut_to_ink(get_tree(), "res://rooms/forest/forest.tscn")).is_false()
	assert_that(JoinInk.pair(_scene)).is_equal(Vector2i(40, 30))


func test_the_climb_out_belongs_to_the_snow_row_when_the_snow_is_the_route() -> void:
	SnowPass.register_f2()
	_leave("res://rooms/forest/join_hall.tscn")
	F2Tunables.set_value(SnowPass.ROW, false)
	assert_str(JoinInk.area_of(_scene)).override_failure_message("the climb out with no Snow on the route is the Forest's").is_equal("forest")
	F2Tunables.set_value(SnowPass.ROW, true)
	assert_str(JoinInk.area_of(_scene)).override_failure_message("the climb out into the Snow is still the Forest's join").is_equal("snow")
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
	assert_that(JoinInk.pair(_scene)).is_equal(Vector2i(JoinInk.CLOSE_F, JoinInk.OPEN_F))


## The lead 14:55: the two Wasteland joins (the place -> the Warden's Eye, the Eye -> the card) ride the SNOW row, so the route's pace is the same from the Snow to the Hall's gate.
func test_the_wasteland_joins_ride_the_snow_row() -> void:
	for path: String in ["res://rooms/wasteland/place44.tscn", "res://rooms/boss/wasteland_eye.tscn"]:
		_leave(path)
		assert_str(JoinInk.area_of(_scene)).override_failure_message("%s is not covered by a row" % path).is_equal("snow")
		assert_that(JoinInk.pair(_scene)).override_failure_message("%s is not Run 51's 40 / 30 ink with R52 SNOW ROOMS OFF" % path).is_equal(Vector2i(40, 30))
		F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)
		assert_that(JoinInk.pair(_scene)).override_failure_message("%s kept the 40 / 30 ink with R52 SNOW ROOMS ON" % path).is_equal(Vector2i(JoinInk.CLOSE_F, JoinInk.OPEN_F))
		F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, false)
		F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)  # the Forest row does not cover them
		assert_that(JoinInk.pair(_scene)).is_equal(Vector2i(40, 30))
		F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, false)
		_scene.free()
		_scene = null
