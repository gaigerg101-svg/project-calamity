extends GdUnitTestSuite
## Run 64 K (P1, GG 2 Dec 07:56: "mana needs to charge much faster when standing still"): with FEEL > R64 POLISH ON the story's standing-still refill
## is 10 a second (F1 R64 STORY STILL (/S), 0-20); OFF it is Run 61's 3 (R61 FEEL ON) or Run 31's 2. A real hero in the scarce story bar, standing
## after a spend: 25 back within 0.8 s + 2.5 s ON. Seen red: before the hunk story_still() read 3.0 with the row ON. Pins: R64 POLISH and R61 FEEL.

var _hero: Hero = null
var _c: HeroCombat = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = true
	R61Scope.register_f2()
	R64Scope.register_f2()
	ManaMomentum.register_scarce_f2()
	F2Tunables.set_value(R61Scope.ROW_FEEL, true)
	ManaMomentum.force_scarce = -1
	Kit.force_active = -1


func after_test() -> void:
	ManaMomentum.force_scarce = -1
	Kit.force_active = -1
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_c = null
	F2Tunables.end_test()


func test_still_is_ten_a_second_on_and_runs_older_off() -> void:
	F2Tunables.set_value(R64Scope.ROW_POLISH, true)
	assert_float(ManaMomentum.story_still()).is_equal(10.0)
	F2Tunables.set_value(R64Scope.ROW_POLISH, false)
	assert_float(ManaMomentum.story_still()).is_equal(3.0)
	F2Tunables.set_value(R61Scope.ROW_FEEL, false)
	assert_float(ManaMomentum.story_still()).is_equal(2.0)


func test_the_f1_slider_fits_ten() -> void:
	assert_bool(ManaMomentum.F1_ROWS.has(ManaMomentum.R64K_STILL_ROW)).is_true()
	var r: Dictionary = F2Tunables.row(ManaMomentum.R64K_STILL_ROW)
	assert_bool(r.is_empty()).is_false()
	assert_float(float(r["hi"])).is_greater_equal(20.0)
	assert_float(float(r["default"])).is_equal(10.0)
	F2Tunables.set_value(R64Scope.ROW_POLISH, true)
	F2Tunables.set_value(ManaMomentum.R64K_STILL_ROW, 14.0)
	assert_float(ManaMomentum.story_still()).is_equal(14.0)


## A real hero on a floor in the scarce bar: spend all, stand: 25 is back in (0.8 s wait + 2.5 s) ON; OFF it is not back by then.
func test_a_standing_hero_has_25_back_in_about_3_3_seconds() -> void:
	for on: bool in [true, false]:
		F2Tunables.set_value(R64Scope.ROW_POLISH, on)
		_hero = MoveKit.arena(get_tree(), Vector2(0.0, MoveKit.FLOOR_Y - 30.0), "crisp", false)
		_c = _hero.combat
		Kit.force_active = 1
		ManaMomentum.force_scarce = 1
		for _i: int in 30:
			await get_tree().physics_frame
		assert_bool(_hero.is_on_floor()).is_true()
		_c.mana = 30.0
		_c.spend_mana(30.0)
		var t: int = 0
		while _c.mana < 25.0 - 0.001 and t < 60 * 15:
			await get_tree().physics_frame
			t += 1
		var s: float = float(t) / 60.0
		if on:
			assert_float(s).override_failure_message("ON: 25 back in %.2f s" % s).is_between(3.1, 3.45)
		else:
			assert_float(s).override_failure_message("OFF: 25 back in %.2f s" % s).is_greater(8.0)
		MoveKit.drop(_hero)
		_hero = null
