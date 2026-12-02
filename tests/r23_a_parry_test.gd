extends GdUnitTestSuite
## Run 23 lane A, leftover 5: the perfect parry's gold flash one step bigger (parry_flash_r23: the Run 11 calamity/parry-flash recipe at scale
## 0.44, 12 sparks; picked by eye from 3, proofs/r23/a/fx_pick/parry_ichor.png). Only a perfect parry plays parry_fx_id (a late one spawns the
## steel impact). F2 PARRY > R23 PERFECT FLASH BIGGER; OFF = Run 22's flash.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _guard_flash() -> StringName:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	await MoveKit.play(get_tree(), MoveKit.tape(10, {"parry": [[3, 6]]}, {"preset": "crisp"}))
	var d: AttackData = _hero.combat.runner.data
	assert_object(d).is_not_null()
	assert_bool(d.is_parry()).override_failure_message("no parry move running").is_true()
	return d.parry_fx_id


func test_the_perfect_flash_is_one_step_bigger() -> void:
	var id: StringName = await _guard_flash()
	print("R23A parry flash: ", id)
	assert_str(String(id)).is_equal("parry_flash_r23")
	var big: Array = FxSpawner.fx_entry(&"parry_flash_r23").get("size", [0, 0])
	var old: Array = FxSpawner.fx_entry(&"parry_flash_r11").get("size", [0, 0])
	print("R23A parry flash cell %s (was %s)" % [str(big), str(old)])
	assert_int(int(big[0]) * int(big[1])).is_greater(int(old[0]) * int(old[1]))


func test_off_is_run_22() -> void:
	F2Tunables.set_value(HeroCombat.R23_PARRY_ROW, false)
	var id: StringName = await _guard_flash()
	assert_str(String(id)).is_equal("parry_flash_r11")
