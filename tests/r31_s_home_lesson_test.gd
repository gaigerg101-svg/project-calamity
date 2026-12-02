extends GdUnitTestSuite
## Run 31 S (GG note 1): movement taught in the home's first 30 s. Control the moment the ink clears, the MOVE caps by his feet within
## 10 s, gone once he walks; JUMP by his feet at the chest, gone once he jumps; the whisper and Seren wait for both. OFF = Run 30.

const HOME: String = "res://rooms/story/home28.tscn"

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r31_s_home.cfg"
	Chain.chain_path = "user://tests/r31_s_home_chain.cfg"
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	FootCaps.enabled = true
	F2Tunables.set_value(&"r31_places", true)
	FootCaps.reset_for_test()
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	FootCaps.enabled = DisplayServer.get_name() != "headless"
	FootCaps.reset_for_test()
	Chain.scene_handler = Callable()
	Story.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	F2Tunables.end_test()


func _open() -> Hero:
	_room = (load(HOME) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room.get(&"hero") as Hero


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()


func test_move_then_jump_taught_by_his_feet_in_order() -> void:
	var hero: Hero = await _open()
	assert_object(hero).is_not_null()
	var t0: int = 0
	while not (_room.get(&"lesson") as Array).has("move_cap") and t0 < 600:
		await _ticks(1)
		t0 += 1
	assert_int(t0).override_failure_message("the MOVE caps within 10 s").is_less(600)
	assert_bool(hero.input.is_locked(&"story")).override_failure_message("he has control").is_false()
	assert_array(FootCaps.shown).contains(["move"])
	var x0: float = hero.global_position.x
	Input.action_press(&"move_right")
	await _ticks(45)
	Input.action_release(&"move_right")
	await _ticks(20)
	assert_float(hero.global_position.x - x0).is_greater(28.0)
	assert_array(_room.get(&"lesson") as Array).contains(["moved"])
	var chest: Vector2 = _room.call(&"spot", "HomeChest", Vector2.INF) as Vector2
	if chest == Vector2.INF:
		await _ticks(1500)  # no chest in this space: the cap comes late anyway
	else:
		hero.global_position = Vector2(chest.x - 40.0, hero.global_position.y)
		await _ticks(10)
	assert_array(_room.get(&"lesson") as Array).contains(["jump_cap"])
	assert_bool(bool(_room.get(&"_seren_in"))).override_failure_message("Seren waits for the lesson").is_false()
	Input.action_press(&"jump")
	await _ticks(14)
	Input.action_release(&"jump")
	await _ticks(160)
	assert_array(_room.get(&"lesson") as Array).contains(["jumped", "whisper"])
	assert_array(FootCaps.learnt).contains(["drift", "jump"])


func test_off_is_run30() -> void:
	F2Tunables.set_value(&"r31s_home_lesson", false)
	var hero: Hero = await _open()
	await _ticks(60)
	assert_array(_room.get(&"lesson") as Array).is_empty()
	assert_array(FootCaps.shown).is_empty()
	assert_object(hero).is_not_null()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_opening"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
