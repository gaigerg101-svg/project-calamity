extends GdUnitTestSuite
## Run 34 lane U, item 2 (class playtest 18 Nov, note 20: "the camera feels stuck in the home; let it move"): the home's camera follows him to both ends of its
## room (no 1 px a tick crawl, no fixed stop), the town and yard's follow is no longer capped at 1 px a tick; F2 FEEL > R34 HOME CAMERA FOLLOW OFF = Run 33.

const HOME: String = "res://rooms/story/home28.tscn"

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r34_u_cam.cfg"
	Chain.chain_path = "user://tests/r34_u_cam_chain.cfg"
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	F2Tunables.set_value(&"r31_places", true)
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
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
	for i: int in 3:
		await get_tree().physics_frame
	return _room.get(&"hero") as Hero


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _cam_x() -> float:
	return (_room.get(&"cam") as Camera2D).global_position.x


func _limits() -> Vector2:
	var w: float = float(_room.get(&"room_w"))
	return Vector2(320.0, maxf(320.0, w - 320.0))


func test_the_step_is_whole_pixels_capped_and_never_stalls() -> void:
	assert_float(HomeCamera.step(0.4)).is_equal(0.0)
	assert_float(HomeCamera.step(1.0)).is_equal(1.0)  # at least a pixel while it is a pixel away
	assert_float(HomeCamera.step(-2.0)).is_equal(-1.0)
	assert_float(HomeCamera.step(500.0)).is_equal(float(HomeCamera.max_step()))
	assert_float(HomeCamera.step(-500.0)).is_equal(-float(HomeCamera.max_step()))
	var x: float = 0.0
	var ticks: int = 0
	while absf(x - 300.0) >= 1.0 and ticks < 200:  # 300 px away: arrives, never stalls short
		x += HomeCamera.step(300.0 - x)
		ticks += 1
	assert_bool(absf(x - 300.0) < 1.0).is_true()
	assert_int(ticks).override_failure_message("300 px took %d ticks" % ticks).is_less(80)


func test_the_home_camera_tracks_him_to_both_ends() -> void:
	var hero: Hero = await _open()
	var lim: Vector2 = _limits()
	var fy: float = hero.global_position.y
	hero.global_position = Vector2(float(_room.get(&"room_w")) - 30.0, fy)  # the far right end
	await _ticks(60)
	assert_float(_cam_x()).override_failure_message("right end: camera %.0f, limit %.0f" % [_cam_x(), lim.y]).is_equal_approx(lim.y, 1.0)
	hero.global_position = Vector2(30.0, fy)  # the far left end
	await _ticks(60)
	assert_float(_cam_x()).override_failure_message("left end: camera %.0f, limit %.0f" % [_cam_x(), lim.x]).is_equal_approx(lim.x, 1.0)
	hero.global_position = Vector2(lim.x + (lim.y - lim.x) * 0.5, fy)  # midway: it follows him there too
	await _ticks(60)
	assert_float(_cam_x()).is_equal_approx(roundf(hero.global_position.x), 2.0)


func test_on_it_arrives_in_a_few_ticks_off_it_crawls_a_pixel_a_tick() -> void:
	var hero: Hero = await _open()
	var lim: Vector2 = _limits()
	var travel: float = lim.y - lim.x
	assert_float(travel).override_failure_message("the home has %.0f px of camera travel" % travel).is_greater(8.0)
	hero.global_position = Vector2(float(_room.get(&"room_w")) - 30.0, hero.global_position.y)
	await _ticks(int(travel * 0.5))
	var on_x: float = _cam_x()
	assert_float(on_x).is_greater(lim.y - 2.0)  # ON: there in half the pixels' worth of ticks
	_room.free()
	F2Tunables.set_value(HomeCamera.ROW, false)
	hero = await _open()
	hero.global_position = Vector2(float(_room.get(&"room_w")) - 30.0, hero.global_position.y)
	await _ticks(int(travel * 0.5))
	assert_float(_cam_x()).override_failure_message("OFF crawls: %.0f" % _cam_x()).is_less(lim.y - 2.0)  # Run 33: 1 px a tick


func test_the_town_and_yard_camera_is_no_longer_capped_at_one_pixel_a_tick() -> void:
	assert_int(HomeCamera.max_step()).is_greater(1)
	assert_float(HomeCamera.follow()).is_greater(0.06)
	assert_bool(F2Tunables.has(HomeCamera.ROW)).is_true()
	assert_bool(HomeCamera.on()).is_true()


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
