extends GdUnitTestSuite
## Run 61 lane B: FEEL > R61 FEEL (N5 the story's refill, N24 the air acceleration) and SNOW BOSS > R61 NO CHOICE (N22) read ON and OFF.
## N5: hit +7 / parry +12 / standing +3 a second ON; Run 31's 5 / 10 / 2 OFF; the bar (30) and the costs unchanged.
## N24: the air acceleration x0.85 ON in every preset, x1.0 OFF; the ground untouched.
## N22: the final boss at its plea HP goes straight to its death ON (no plea state, no spare possible); OFF the plea as in Run 60.
## Seen red: before the hunks, story_hit() did not exist and the boss stood in "plea" with the row ON. Pins: both rows on both sides.

const ARENA: String = "res://rooms/boss/cairnspire_r59.tscn"
const HERO_SCENE: String = "res://game/actors/hero.tscn"
var _room: R59Arena = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	R59Scope.register_f2()
	ManaMomentum.register_scarce_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	F2Tunables.set_value(R64Scope.ROW_POLISH, false)  # R64K: R64 POLISH (P1: 10 a second standing) pinned OFF: this suite proves Run 61's 3
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Boss.force_standin = true
	WastelandRoom.entry = Vector2.INF
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if is_instance_valid(_hero):
		_hero.free()
	_hero = null
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _feel(on: bool) -> void:
	F2Tunables.set_value(R61Scope.ROW_FEEL, on)


func test_story_refill_numbers_on_and_off() -> void:
	_feel(true)
	assert_float(ManaMomentum.story_hit()).is_equal(7.0)
	assert_float(ManaMomentum.story_parry()).is_equal(12.0)
	assert_float(ManaMomentum.story_still()).is_equal(3.0)
	_feel(false)
	assert_float(ManaMomentum.story_hit()).is_equal(5.0)
	assert_float(ManaMomentum.story_parry()).is_equal(10.0)
	assert_float(ManaMomentum.story_still()).is_equal(2.0)


## The target (GG: "mana also needs to regen faster"): one special leaves 5 of 30; the next 25 comes back standing in <= 10 s ON (0.8 s wait + 20 / 3).
func test_standing_after_one_special_is_under_ten_seconds() -> void:
	ManaMomentum.force_scarce = 1
	for on: bool in [true, false]:
		_feel(on)
		var wait_s: float = F2Tunables.get_f(&"mana_regen_delay", 0.8)
		var s: float = wait_s + 20.0 / ManaMomentum.story_still()
		if on:
			assert_float(s).is_less_equal(10.0)
		else:
			assert_float(s).is_greater(10.0)  # Run 31: 10.8 s
	ManaMomentum.force_scarce = -1


func test_air_accel_multiplier_on_and_off() -> void:
	_feel(true)
	assert_float(R61BFeel.air_accel_mult()).is_equal_approx(0.85, 0.0001)
	F2Tunables.set_value(R61BFeel.AIR_ROW, 0.7)
	assert_float(R61BFeel.air_accel_mult()).is_equal_approx(0.7, 0.0001)
	_feel(false)
	assert_float(R61BFeel.air_accel_mult()).is_equal(1.0)


## In the air, holding right from a standstill: the first tick's gain is the preset's air_accel x the multiplier.
func test_the_hero_gains_less_speed_in_the_air_with_the_row_on() -> void:
	var gains: Dictionary = {}
	for on: bool in [false, true]:
		_feel(on)
		_hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
		add_child(_hero)
		_hero.global_position = Vector2(0.0, -4000.0)  # high in empty air
		await get_tree().physics_frame
		_hero.velocity = Vector2.ZERO
		Input.action_press(&"move_right")
		await get_tree().physics_frame
		await get_tree().physics_frame
		var v0: float = _hero.velocity.x
		await get_tree().physics_frame
		gains[on] = _hero.velocity.x - v0
		Input.action_release(&"move_right")
		_hero.free()
		_hero = null
	assert_float(float(gains[false])).is_greater(0.0)
	assert_float(float(gains[true]) / float(gains[false])).is_equal_approx(0.85, 0.02)


## N11 cause 2: the sword's dash slash with no dash charge (spent a moment ago, back only on the ground) did NOTHING; ON it comes out in place.
func _sword_special_with_no_charge(row: bool) -> int:
	_feel(row)
	_hero = (load(HERO_SCENE) as PackedScene).instantiate() as Hero
	add_child(_hero)
	await get_tree().physics_frame
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.combat.mana = _hero.combat.mana_max
	_hero.dash_charges = 0
	var before: int = _hero.combat.specials
	_hero.combat.call(&"_start_special")
	return _hero.combat.specials - before


func test_the_dash_slash_comes_out_in_place_with_the_row_on() -> void:
	assert_int(await _sword_special_with_no_charge(true)).is_equal(1)
	assert_int(_hero.combat.r61b_in_place).is_equal(1)
	assert_int(_hero.dash_charges).is_equal(0)  # the dash economy untouched


func test_row_off_the_dash_slash_does_nothing_as_in_run_60() -> void:
	assert_int(await _sword_special_with_no_charge(false)).is_equal(0)
	assert_int(_hero.combat.r61b_in_place).is_equal(0)


func _boss_at_plea(no_choice: bool) -> R59Boss:
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, no_choice)
	R59Arena.hero_spawn = Vector2(1100.0, 296.0)
	_room = (load(ARENA) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	var b: R59Boss = _room.boss
	b.call(&"_begin_plea")  # what the last blow calls at the plea HP; the state is read at once (the dormant test arena's brain may move on next tick)
	return b


func test_no_choice_on_the_final_boss_dies_at_its_plea() -> void:
	var b: R59Boss = await _boss_at_plea(true)
	assert_str(String(b.state)).is_equal("kill")


func test_no_choice_off_keeps_the_plea() -> void:
	var b: R59Boss = await _boss_at_plea(false)
	assert_str(String(b.state)).is_equal("plea")
