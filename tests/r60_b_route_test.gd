extends GdUnitTestSuite
## Run 60 lane B (X10 and the critic's C2, C3, H5, H6): Kill and Spare are SAVED the moment the fight ends (the checkpoint keeps step "cairnspire" with
## its result, the path section with it), CONTINUE after the fight opens the hall at the mouth (no second fight), CONTINUE before it is the fight from
## its mouth with the full kit (Kit.active() false: the card's unlock_rest is not replayed, so no scarce mana), a JUMP TO is a fresh fight whatever the
## last one left in the statics, and every hit on the hero is logged in ONE place with its own move and "marked" read from the drawn marks (a mote
## still flying keeps lantern_motes). Pins: BOSSES > R59 FINAL BOSS on both sides; the chain file under user://tests/.
## Seen red: before the fix, test_the_result_is_saved_at_the_end reads step "cairnspire" with no "result" (CONTINUE replayed the fight).

const ARENA: String = "res://rooms/boss/cairnspire_r59.tscn"
var _went: Array[String] = []
var _room: R59Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	Chain.chain_path = "user://tests/r60_b_route_test.cfg"
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(Chain.chain_path)
	_went.clear()
	var h: Callable = func(p: String) -> void: _went.append(p)
	Chain.scene_handler = h
	Showcase.scene_handler = h
	ForestRoute.scene_handler = h
	R59Route.reset_for_test()
	R59Route.scene_handler = h
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Boss.force_standin = true
	GameState.reset()
	HeroHud.enabled = false
	Story.headless_on = true
	Chain.active = true
	WastelandRoom.entry = Vector2.INF


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	Chain.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	R59Route.reset_for_test()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	Story.headless_on = false
	Chain.active = false
	Kit.force_active = -1
	WastelandRoom.entry = Vector2.INF
	DirAccess.remove_absolute(Chain.chain_path)
	Chain.chain_path = "user://chain.cfg"
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, on)


func test_the_result_is_saved_at_the_end() -> void:
	for res: StringName in [&"killed", &"spared"]:
		_row(true)
		R59Route.fight_ended(res)
		var cp: Dictionary = Chain.load_checkpoint()
		assert_str(String(cp.get("step", ""))).is_equal("cairnspire")
		assert_str(String(cp.get("result", ""))).is_equal(String(res))
		assert_str(String(GameState.boss_results.get(&"r59_boss", &""))).is_equal(String(res))


func test_continue_after_the_fight_opens_the_hall() -> void:
	_row(true)
	assert_bool(R59Route.continue_from(null, {"step": "cairnspire", "result": "spared"})).is_true()
	assert_array(_went).contains_exactly([ARENA])
	assert_str(String(R59Arena.result_memory)).is_equal("spared")
	assert_bool(R59Route.final_done).is_true()
	R59Route.scene_handler = Callable()
	_room = (load(ARENA) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_bool(_room.east_open).is_true()
	assert_bool(_room.boss.started and _room.boss.state == &"done").is_true()


func test_continue_before_the_fight_is_the_fight_with_the_full_kit() -> void:
	_row(true)
	assert_bool(R59Route.continue_from(null, {"step": "cairnspire"})).is_true()
	assert_str(String(R59Arena.result_memory)).is_equal("")
	Kit.from_checkpoint({"step": "cairnspire"})  # what Chain.continue_run does first: no "kit" key = the full kit
	assert_bool(Kit.active()).is_false()  # Kit.active() false: every key owned, ManaMomentum.scarce() off


func test_a_jump_to_is_a_fresh_fight() -> void:
	_row(true)
	R59Arena.result_memory = &"killed"
	R59Route.final_done = true
	WastelandRoom.entry = Vector2(96.0, 296.0)  # JUMP TO > CAIRNSPIRE (WastelandJump puts the spot here)
	_room = (load(ARENA) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_str(String(R59Arena.result_memory)).is_equal("")
	assert_bool(_room.east_open).is_false()
	assert_bool(R59Route.final_done).is_false()


func test_every_hit_is_logged_once_with_its_own_move() -> void:
	_row(true)
	Chain.active = false
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true
	R59Arena.hero_spawn = Vector2(1300.0, 296.0)
	R59Route.scene_handler = func(_p: String) -> void: pass
	_room = (load(ARENA) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R59Boss = _room.boss
	b.gap_f = 1000000
	_room.hero.max_hp = 99
	_room.hero.hp = 99
	b._begin_move(&"lantern_motes")
	for i: int in 260:
		await get_tree().physics_frame
		if b.move_id == &"lantern_motes" and b.move_t == 90:
			b._end_move()
			b.gap_f = 1000000
			b._begin_move(&"crook_sweep")  # the next move runs while the motes still fly
	assert_int(b.hits_log.size()).is_greater(0)
	for h: Dictionary in b.hits_log:
		assert_bool(["lantern_motes", "crook_sweep"].has(String(h["move"]))).override_failure_message("hit labelled %s" % str(h)).is_true()
		assert_bool(bool(h["marked"])).override_failure_message("a hit with no live drawn mark over him: %s" % str(h)).is_true()
