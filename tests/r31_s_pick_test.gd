extends GdUnitTestSuite
## Run 31 S (leftover): the awakening's pick waits for the player (no pick made for a person). OFF = Run 30 (the lit one after 30 s).

const AWAKE: String = "res://rooms/story/awakening29.gd"


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_pick_waits_by_default_and_off_is_run30() -> void:
	var sc: Script = load(AWAKE) as Script
	assert_bool(bool(sc.call(&"pick_waits"))).is_true()
	F2Tunables.set_value(&"r31s_pick_waits", false)
	assert_bool(bool(sc.call(&"pick_waits"))).is_false()


func test_the_auto_pick_is_behind_the_row() -> void:
	var src: String = FileAccess.get_file_as_string(AWAKE)
	assert_str(src).contains("stage_f >= PICK_MAX_F and not pick_waits()")


func test_the_awakening_calm_row() -> void:
	var sc: Script = load(AWAKE) as Script
	assert_bool(bool(sc.call(&"calm31"))).is_true()
	F2Tunables.set_value(&"r31s_awake_calm", false)
	assert_bool(bool(sc.call(&"calm31"))).is_false()
	var src: String = FileAccess.get_file_as_string(AWAKE)
	assert_str(src).contains("if Story.route30() and not calm31():")
