extends GdUnitTestSuite
## Run 61 F (N12, FEEL > R61 DEATH, R61Scope.death(): pinned ON and OFF). GG 1 Dec: "detah animation needs to be slower and stop game and
## allow ocntinue form last checkpoint black fade different msuic track". The numbers and the gates of the death screen; the screen itself is
## filmed in game by tools/r61f/death_shots.tscn (a Forest place, a Snow place, the Wasteland, a boss arena).

func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	R61Death.log.clear()


func after_test() -> void:
	F2Tunables.end_test()


func test_the_death_is_drawn_at_least_1_2_s_and_the_card_has_two_entries() -> void:
	assert_int(R61Death.DRAWN_F).is_greater_equal(72)
	assert_array(R61Death.ITEMS).contains_exactly(["CONTINUE", "MAIN MENU"])
	assert_int(R61Death.FADE_STEP_F * 16).is_less_equal(40)  # the ink is down in under 0.7 s after the drawn death


func test_no_screen_with_the_row_off_or_outside_a_chain() -> void:
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)
	assert_bool(R61Scope.death()).is_false()
	assert_bool(R61Death.applies(Engine.get_main_loop() as SceneTree)).is_false()
	F2Tunables.set_value(R61Scope.ROW_DEATH, true)
	var was: bool = Chain.active
	Chain.active = false
	assert_bool(R61Death.applies(Engine.get_main_loop() as SceneTree)).is_false()  # the lab, TRIALS, THE HALL: never
	Chain.active = was
	assert_bool(R61Death.applies(null)).is_false()


func test_the_card_entries_answer_the_mouse() -> void:
	var d: R61Death = R61Death.new()
	assert_int(d.item_at(d.item_rect(0).get_center())).is_equal(0)
	assert_int(d.item_at(d.item_rect(1).get_center())).is_equal(1)
	assert_int(d.item_at(Vector2(5.0, 5.0))).is_equal(-1)
	d.free()
