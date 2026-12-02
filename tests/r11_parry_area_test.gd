extends GdUnitTestSuite
## Run 11 A3 (GG 10 Nov: "for all classes the parry hitbox needs to be more generous and larger"): the catch area is 1.5x for every weapon.
## Shots: the parry box 60 x 66 px -> 81 x 74 px. Melee: a gold blow is caught by a guard area 1.5x his body (his body + 6 px forward).
## The late-press grace (Run 10 B5) is unchanged: tests/r10_b_test.gd keeps checking it. F2 PARRY > PARRY AREA x1.5 OFF = the Run 10 box.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Projectile.clear_pool()
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(weapon: StringName = &"ferrum") -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.facing = 1
	_hero.combat.select_weapon(weapon)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _press_parry() -> void:
	Input.action_press(&"parry")
	await get_tree().physics_frame
	Input.action_release(&"parry")


func test_the_shot_box_is_one_and_a_half_times_the_run_10_box() -> void:
	await _setup()
	HeroCombat.register_parry_f2()
	var now: Rect2 = ParryWard.box(_hero)
	var ratio: float = now.get_area() / (60.0 * 66.0)  # the Run 10 box was 60 x 66 px (the row's OFF side, retired in Run 22: RETIRE_LIST R22-A7)
	print("r11_parry: shot box %dx%d px (%d px2), x%.2f of the Run 10 box; melee guard area %d px2 (body 552)" % [now.size.x, now.size.y, now.get_area(), ratio, ParryWard.melee_box(_hero).get_area()])
	assert_float(ratio).is_between(1.45, 1.6)
	assert_float(ParryWard.melee_box(_hero).get_area() / (Hero.HALF_W * 2.0 * Hero.BODY_H)).is_between(1.45, 1.55)


## A still gold shot 62 px in front of his feet' centre: outside the Run 10 box (front edge 46 px), inside the new one (66 px).
func _still_shot_caught(weapon: StringName) -> int:
	await _setup(weapon)
	Projectile.spawn(get_tree(), &"gold", _hero.global_position + Vector2(62.0, -26.0), Vector2(-0.01, 0.0), 1, null)
	await _press_parry()
	for i: int in 4:
		await get_tree().physics_frame
	return _hero.parry_ward.catches


func test_every_weapon_catches_a_shot_62_px_in_front() -> void:
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		var n: int = await _still_shot_caught(w)
		assert_int(n).override_failure_message("%s: the 1.5x box missed a shot 62 px in front" % w).is_equal(1)
		MoveKit.drop(_hero)
		_hero = null
		Projectile.clear_pool()
		await get_tree().physics_frame


## A gold melee hitbox that stops 4 px short of his body: caught by the guard area while the guard is up, never without a guard.
func test_a_gold_blow_just_short_of_his_body_is_caught_while_the_guard_is_up() -> void:
	await _setup()
	var hb: Hitbox = Hitbox.new()
	hb.team = &"enemy"
	get_tree().root.add_child(hb)
	hb.global_position = _hero.global_position
	hb.activate(Rect2(Hero.HALF_W + 2.0, -30.0, 20.0, 12.0), 1)  # its left edge is 2 px past his body's right edge
	assert_int(ParryWard.melee_catch(hb).size()).override_failure_message("caught without a guard").is_equal(0)
	await _press_parry()
	await get_tree().physics_frame
	assert_str(String(_hero.combat.guard_window())).is_not_equal("")
	assert_int(ParryWard.melee_catch(hb).size()).override_failure_message("the guard area missed a blow 2 px short of his body").is_equal(1)
	hb.queue_free()
