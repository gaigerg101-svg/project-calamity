extends GdUnitTestSuite
## Run 30 F item 3: the Sapheart's room in its wide mode (F2 WORLD > R30 SAPHEART WIDE, ON): the camera's room is 1280 x 540; the approach
## holds him, pans, beats twice, tears, pans home and gives control back before the fight; after the fight, Desire's line, his thought,
## then the gift: the double jump is his (Kit, a story run with nothing) and not before. OFF = Run 29's one screen.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Kit.force_active = 1
	Kit.reset_story()
	R35Move.new_road()  # Run 39 P0: approach_seen is a static; a suite that played the approach left it true (shard-1 order leak)
	F2Tunables.set_value(RotSerpent.R36_ROW, false)  # Run 36: this suite tests the Sapheart's arena approach (the OFF side of R36 FOREST BOSS)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	ForestHazards.clear(get_tree())
	Kit.force_active = -1
	Kit.leave()
	HeroHud.enabled = true
	GameState.reset()
	R35Move.new_road()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "SapArenaTest"
	get_tree().root.add_child(_room)
	await _wait(2)


func test_off_is_one_screen() -> void:
	F2Tunables.set_value(&"r30f_sapheart_wide", false)
	await _load()
	var cam: PixelCamera = _room.get(&"cam") as PixelCamera
	assert_float(cam.room_rect.size.x).is_equal(640.0)
	assert_bool(_room.get(&"wide") as bool).is_false()


func test_the_approach_holds_then_gives_back() -> void:
	await _load()
	var cam: PixelCamera = _room.get(&"cam") as PixelCamera
	var hero: Hero = _room.get(&"hero") as Hero
	assert_float(cam.room_rect.size.x).is_equal(1280.0)
	assert_bool(hero.input.enabled).override_failure_message("held through the approach").is_false()
	await _wait(260)
	assert_array(_room.get(&"approach_log") as Array).is_equal(["pan", "beat", "beat", "tear", "home", "go"])
	assert_bool(hero.input.enabled).override_failure_message("control back for the fight").is_true()
	assert_array(ForestLevel.said).contains(["sap_before"])
	var boss: Sapheart = _room.get(&"boss") as Sapheart
	assert_bool(boss.started).override_failure_message("the fight starts after it").is_true()


func test_the_after_moment_gives_the_double_jump() -> void:
	await _load()
	await _wait(260)
	assert_bool(Kit.has(&"double_jump")).override_failure_message("not his before").is_false()
	var boss: Sapheart = _room.get(&"boss") as Sapheart
	boss.fight_over.emit(&"spared")
	for i: int in 1500:
		await get_tree().physics_frame
		if (_room.get(&"after_log") as Array).has("gift"):
			break
	assert_array(_room.get(&"after_log") as Array).is_equal(["desire", "thought", "gift"])
	assert_bool(Kit.has(&"double_jump")).override_failure_message("given in the moment").is_true()
	assert_array(ForestLevel.said).contains(["sap_spare", "mono_spare", "sap_gift"])
