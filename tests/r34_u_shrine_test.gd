extends GdUnitTestSuite
## Run 34 lane U (flow check): a person who runs past the untouched shrine with Ichor in his purse is told by a floor cap "Q TOUCH" standing at it, and Q touches it from a few steps away.
## F2 FEEL > R34 SHORT HINTS OFF = Run 33 (no cap, only the walk-in touch).

const SCENE: String = "res://rooms/forest/forest.tscn"

var _room: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	Mawroot.parry_taught = false
	ForestLevel.said.clear()
	Kit.force_active = 1
	Kit.reset_story()
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()


func after_test() -> void:
	Input.action_release(&"interact")
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as ForestRoom
	_room.name = "ForestShrineCapTest"
	get_tree().root.add_child(_room)
	await _wait(2)


func _put(p: Vector2) -> void:
	_room.stream.warm(p.x)  # Run 43 lead: a teleport lands in a chunk the stream may still be loading on its thread (he fell through s2 at SHRINE_X + 110)
	_room.hero.global_position = p
	_room.hero.velocity = Vector2.ZERO
	_room.cam.snap_now()


func test_walking_past_the_shrine_untouched_shows_the_touch_cap_on_its_floor() -> void:
	await _load()
	var lv: ForestLevel = _room.level
	Events.enemy_died.emit(null, Vector2(1000.0, 300.0), 3)  # the first Ichor drop: the counter is his
	_put(Vector2(ForestLevel.SHRINE_X - 140.0, 320.0))
	await _wait(6)
	assert_object(lv._shrine_keys).override_failure_message("a cap before he has passed it").is_null()
	_put(Vector2(ForestLevel.SHRINE_X + ForestLevel.SHRINE_PASS_PX + 60.0, 320.0))  # past it, no touch
	await _wait(30)
	assert_bool(Kit.has(&"tab")).is_false()
	var cap: OpeningKeyPrompt = lv._shrine_keys
	assert_object(cap).override_failure_message("no TOUCH cap after he walked past (ichor %s tab %s hero %s floor %s on %s active %s)" % [Kit.has(&"ichor"), Kit.has(&"tab"), _room.hero.global_position, _room.hero.is_on_floor(), HintTable.on(), Kit.active()]).is_not_null()
	assert_str(cap.word).is_equal("TOUCH")
	assert_str(cap.glyphs[0]).is_equal(OpeningKeyPrompt.glyph(&"interact"))
	assert_float(cap.plate_rect().end.y).override_failure_message("the cap's bottom %.1f is not on the shrine's floor (320)" % cap.plate_rect().end.y).is_equal_approx(320.0 - float(_room.cam.global_position.y - 180.0), 1.0)
	_put(Vector2(ForestLevel.SHRINE_X + ForestLevel.SHRINE_FAR_PX + 80.0, 320.0))  # far away: it goes
	await _wait(8)
	assert_object(lv._shrine_keys).is_null()


func test_q_touches_the_shrine_from_a_few_steps_and_the_cap_goes() -> void:
	await _load()
	var lv: ForestLevel = _room.level
	Events.enemy_died.emit(null, Vector2(1000.0, 300.0), 3)
	_put(Vector2(ForestLevel.SHRINE_X + 80.0, 320.0))
	await _wait(6)
	assert_bool(Kit.has(&"tab")).is_false()
	Input.action_press(&"interact")
	await _wait(6)
	Input.action_release(&"interact")
	assert_bool(Kit.has(&"tab")).override_failure_message("Q within %.0f px did not touch the shrine" % ForestLevel.SHRINE_Q_PX).is_true()
	await _wait(8)
	assert_object(lv._shrine_keys).override_failure_message("the cap stayed after the touch").is_null()


func test_off_is_run_33_no_cap_and_no_q() -> void:
	F2Tunables.set_value(HintTable.ROW, false)
	await _load()
	var lv: ForestLevel = _room.level
	Events.enemy_died.emit(null, Vector2(1000.0, 300.0), 3)
	_put(Vector2(ForestLevel.SHRINE_X + 120.0, 320.0))
	await _wait(8)
	assert_object(lv._shrine_keys).is_null()
	Input.action_press(&"interact")
	await _wait(6)
	Input.action_release(&"interact")
	assert_bool(Kit.has(&"tab")).override_failure_message("Q touched it with the row OFF").is_false()
