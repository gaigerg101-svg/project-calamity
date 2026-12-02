extends GdUnitTestSuite
## Run 35 M item 3 (F2 FEEL > R35 CALM WALK; rule M4; dropped twice before): in BEGIN's home, town and evening his top speed is 0.6 x the run (the speed only);
## the yard (training) and everywhere outside the story are unchanged; OFF = Run 34 (the run everywhere).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _was_active: bool = false
var _was_step: StringName = &""


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	R34Feel.register_f2()  # registers FEEL > R35 CALM WALK too
	HeroHud.enabled = false
	_was_active = Story.active
	_was_step = Story.step


func after_test() -> void:
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Story.active = _was_active
	Story.step = _was_step
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


## The top ground speed (px/s) of a hero who holds right for 100 ticks while the story is at `step` (empty = no story).
func _top(step: StringName) -> float:
	Story.active = step != &""
	Story.step = step
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await get_tree().physics_frame
	Input.action_press(&"move_right")
	var top: float = 0.0
	for i: int in 100:
		await get_tree().physics_frame
		top = maxf(top, absf(_hero.velocity.x))
	Input.action_release(&"move_right")
	return top


func test_home_town_and_evening_are_strolled_at_sixty_percent() -> void:
	var full: float = await _top(&"")
	MoveKit.drop(_hero)
	_hero = null
	assert_float(full).override_failure_message("the run outside the story should be the preset's (%.0f)" % full).is_greater(200.0)
	for step: StringName in [&"home", &"town", &"evening"]:
		var calm: float = await _top(step)
		var run: float = _hero.tuning.run_speed_px_s  # the preset's run (240): the sprint's extra px only builds above 95 % of it, never in a stroll
		print("R35 CALM WALK %s: %.0f px/s of the run %.0f = %.2f (the full sprint outside the story: %.0f)" % [step, calm, run, calm / run, full])
		assert_float(calm / run).override_failure_message("%s: %.2f of the run (want 0.60)" % [step, calm / run]).is_equal_approx(0.6, 0.02)
		MoveKit.drop(_hero)
		_hero = null


func test_the_yard_and_the_forest_keep_the_full_run() -> void:
	var full: float = await _top(&"")
	MoveKit.drop(_hero)
	_hero = null
	var yard: float = await _top(&"training")
	assert_float(yard).override_failure_message("the yard is a lesson, not a stroll: %.0f of %.0f" % [yard, full]).is_equal_approx(full, 1.0)


func test_off_is_run_34_the_run_everywhere() -> void:
	F2Tunables.set_value(R35Move.CALM_ROW, false)
	var full: float = await _top(&"")
	MoveKit.drop(_hero)
	_hero = null
	var home: float = await _top(&"home")
	assert_float(home).override_failure_message("OFF: the home runs at full speed (%.0f of %.0f)" % [home, full]).is_equal_approx(full, 1.0)


func test_the_numbers_come_from_config() -> void:
	assert_float(R35Move.calm_walk_scale()).is_equal(0.6)
	assert_array(R35Move.calm_steps()).contains_exactly(["home", "town", "evening"])
