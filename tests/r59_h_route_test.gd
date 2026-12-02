extends GdUnitTestSuite
## Run 59 lane H (N18, N19; the critic's finding 5): the route's hand-over to the last fight at Cairnspire is ONE # R59H hunk in
## ForestRoute.after_card's card_then_hall branch, and only there. One test per real caller (Run 56 lesson 5):
##   the route (the Cairnspire card's end, Chain.active, Story on): row ON -> the arena; row OFF -> the Hall exactly as before, nothing added;
##   JUMP TO > THE HALL and the TRIALS chain's end (both call Chain.rooms_done directly): the Hall even with the row ON;
##   CONTINUE from a checkpoint written at Cairnspire: row ON -> the arena; row OFF -> the Hall.
## Pins: BOSSES > R59 FINAL BOSS on both sides (after F2Tunables.clear_for_test()). The chain file: user://tests/.
## Seen red: with the hunk at the top of Chain.rooms_done (the paper's first draft) test_the_hall_jump_never_goes_to_cairnspire fails.

const ARENA: String = "res://rooms/boss/cairnspire_r59.tscn"
var _went: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	Chain.chain_path = "user://tests/r59_h_route_test.cfg"
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(Chain.chain_path)
	_went.clear()
	var h: Callable = func(p: String) -> void: _went.append(p)
	Chain.scene_handler = h
	Trials.scene_handler = h
	Showcase.scene_handler = h
	ForestRoute.scene_handler = h
	R59Route.reset_for_test()
	R59Route.scene_handler = h
	Story.headless_on = true
	Chain.active = true
	ShowcaseRoute.card_then_hall = false


func after_test() -> void:
	Chain.scene_handler = Callable()
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	R59Route.reset_for_test()
	Story.headless_on = false
	Chain.active = false
	ShowcaseRoute.card_then_hall = false
	DirAccess.remove_absolute(Chain.chain_path)
	Chain.chain_path = "user://chain.cfg"
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, on)


func test_the_route_goes_to_cairnspire_with_the_row_on() -> void:
	_row(true)
	ShowcaseRoute.card_then_hall = true
	ForestRoute.after_card(null)
	assert_array(_went).contains_exactly([ARENA])
	assert_array(R59Route.log).contains(["take"])
	assert_str(String(Chain.load_checkpoint().get("step", ""))).is_equal("cairnspire")


func test_the_route_goes_to_the_hall_with_the_row_off_and_adds_nothing() -> void:
	_row(false)
	ShowcaseRoute.card_then_hall = true
	ForestRoute.after_card(null)
	assert_array(_went).contains_exactly([Showcase.SCENES[&"finale"]])
	assert_array(R59Route.log).is_empty()
	assert_str(String(Chain.load_checkpoint().get("step", ""))).is_equal("finale")


func test_the_hall_jump_never_goes_to_cairnspire() -> void:
	_row(true)
	Chain.rooms_done(null)  # JUMP TO > THE HALL (JumpTo._hall) and the TRIALS chain's last room both call this directly
	assert_array(_went).contains_exactly([Showcase.SCENES[&"finale"]])
	assert_array(R59Route.log).is_empty()


func test_outside_a_story_chain_the_card_goes_to_the_hall() -> void:
	_row(true)
	Chain.active = false
	ShowcaseRoute.card_then_hall = true
	ForestRoute.after_card(null)
	assert_array(_went).contains_exactly([Showcase.SCENES[&"finale"]])
	assert_array(R59Route.log).is_empty()


func test_continue_from_cairnspire_row_on_returns_to_the_arena() -> void:
	_row(true)
	assert_bool(R59Route.continue_from(null, {"step": "cairnspire"})).is_true()
	assert_array(_went).contains_exactly([ARENA])


func test_continue_from_cairnspire_row_off_goes_to_the_hall() -> void:
	_row(false)
	assert_bool(R59Route.continue_from(null, {"step": "cairnspire"})).is_true()
	assert_array(_went).contains_exactly([Showcase.SCENES[&"finale"]])


func test_continue_from_another_step_is_not_ours() -> void:
	_row(true)
	assert_bool(R59Route.continue_from(null, {"step": "finale"})).is_false()
	assert_bool(R59Route.continue_from(null, {"room_id": "x"})).is_false()
	assert_array(_went).is_empty()
