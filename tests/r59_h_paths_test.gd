extends GdUnitTestSuite
## Run 59 lane H (N19, ANSWERS 5): the rule that opens Desire's Hall is data (data/story/paths.json), read by R59Paths. The default until GG and
## his partner decide: the Hall's door shows after the final boss on ANY path, as a side door; never before it; a typo opens nothing.
## Seen red: with "opens" read as "always" by mistake, test_the_hall_is_shut_before_the_final_boss fails.


func before_test() -> void:
	R59Paths.reset_for_test()
	R59Route.reset_for_test()


func after_test() -> void:
	R59Paths.reset_for_test()
	R59Route.reset_for_test()


func test_the_file_says_the_default() -> void:
	var d: Dictionary = R59Paths.door("hall")
	assert_str(String(d.get("opens", ""))).is_equal("after_final_boss")
	assert_str(R59Paths.mark("hall")).is_equal("side")
	assert_str(String(R59Paths.hook("hall"))).is_equal("hook_r59_side_door")


func test_the_hall_opens_after_the_final_boss_on_any_path() -> void:
	for lean: String in ["sparing", "killing", "mixed"]:
		assert_bool(R59Paths.open("hall", true, lean)).is_true()


func test_the_hall_is_shut_before_the_final_boss() -> void:
	for lean: String in ["sparing", "killing", "mixed"]:
		assert_bool(R59Paths.open("hall", false, lean)).is_false()


func test_a_path_rule_and_a_typo() -> void:
	R59Paths.data_override = {"doors": {"hall": {"opens": "after_final_boss", "paths": ["sparing"]}, "odd": {"opens": "sometimes"}}}
	assert_bool(R59Paths.open("hall", true, "sparing")).is_true()
	assert_bool(R59Paths.open("hall", true, "killing")).is_false()
	assert_bool(R59Paths.open("odd", true, "sparing")).is_false()
	assert_bool(R59Paths.open("nowhere", true, "sparing")).is_false()


func test_the_lean_from_the_fight_when_no_record_exists() -> void:
	R59Route.result = &"spared"
	var l: String = R59Paths.lean()
	assert_bool(l in ["sparing", "killing", "mixed"]).is_true()
