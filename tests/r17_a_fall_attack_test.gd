extends GdUnitTestSuite
## Run 17 lane A (GG: "a lot of the animations don't work while in the sky"; lane B's sky log: attack presses in the fall that started nothing):
## the cap of melee hits per jump (Run 05 M2) swallowed every swing after the first few, because a fall never lands. In a fall, a press of
## attack starts a swing whenever no swing is already running.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true


func after_test() -> void:
	Input.action_release(&"attack_a")
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## GG (13:00): "attacking in air feels buggy". Outside the Fall the same cap (2 melee hits per jump) swallowed the third press of a jump in the
## Hall and the Cloister. It is OFF by default now (F2 FEEL > M2 AIR CAP gives the old cap back): every air press in one jump starts a swing.
func test_every_air_press_in_the_hall_swings() -> void:
	FinaleRoom.start_checkpoint = 1
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(5)
	F2Tunables.set_value(&"desire_ai", false)
	var hero: Hero = _room.hero
	hero.invulnerable = true
	assert_bool(Feel.m2()).override_failure_message("the air cap is off by default").is_false()
	hero.global_position.y -= 120.0
	hero.velocity = Vector2.ZERO
	hero.set_state(&"air")
	await _wait(1)
	var c: HeroCombat = hero.combat
	for i: int in 6:
		assert_bool(c._start_from(&"attack_a", false)).override_failure_message("air swing %d of one jump was refused" % (i + 1)).is_true()
		c.runner.exit()
		c._end()
		hero.set_state(&"air")


func test_every_attack_press_in_the_fall_swings() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(5)
	F2Tunables.set_value(&"desire_ai", false)
	var hero: Hero = _room.hero
	hero.invulnerable = true
	assert_object(hero.fall_frame).override_failure_message("the hero is in the fall").is_not_null()
	var presses: int = 0
	var swings: int = 0
	for i: int in 16:
		await _wait(8)
		if hero.combat.runner.running:
			await _wait(30)
		if hero.combat.runner.running:
			continue
		Input.action_press(&"attack_a")
		await _wait(2)
		Input.action_release(&"attack_a")
		await _wait(2)
		presses += 1
		if hero.combat.runner.running or hero.state == &"attack":
			swings += 1
	print("[r17a fall attack] %d presses, %d swings" % [presses, swings])
	assert_int(presses).is_greater_equal(8)
	assert_int(swings).override_failure_message("%d of %d presses in the fall started a swing" % [swings, presses]).is_equal(presses)
