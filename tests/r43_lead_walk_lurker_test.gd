extends GdUnitTestSuite
## Run 43 lead: the BEGIN walk's Forest bot (ForestRoom.bot_tick, god mode as the walk plays it) gets past the Sap Lurker at the climb's
## foot (Build 1's walk stood in its pool, "stuck for 3 s at (1964, 320)" twice): it swings at a living Lurker ahead and climbs on.

const FOREST: String = "res://rooms/forest/forest.tscn"
var _room: ForestRoom = null


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab"]:
		Kit.unlock(k)
	ForestRoom.killed.clear()
	HeroHud.enabled = false
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	for a: StringName in [&"move_right", &"move_left", &"jump", &"attack_a", &"dash"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		if get_tree().current_scene == _room:
			get_tree().current_scene = null
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoom.killed.clear()
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_the_walk_bot_gets_past_the_lurker() -> void:
	_room = (load(FOREST) as PackedScene).instantiate() as ForestRoom
	_room.name = "WalkLurkerTest"
	get_tree().root.add_child(_room)
	for i: int in 150:
		await get_tree().physics_frame
	JumpPlacer.place(_room, {"x": 1800.0, "clear_chunks": 3})
	for i: int in 30:
		await get_tree().physics_frame
	var lurker: SapLurker = null
	for n: Node in _room.find_children("*", "SapLurker", true, false):
		lurker = n as SapLurker
	assert_object(lurker).override_failure_message("no Sap Lurker spawned in s3").is_not_null()
	var last: Vector2 = _room.hero.global_position
	var still: int = 0
	var worst_still: int = 0
	var climbed: bool = false
	for t: int in 20 * 60:
		_room.bot_tick()
		await get_tree().physics_frame
		var p: Vector2 = _room.hero.global_position
		still = still + 1 if p.distance_to(last) < 0.5 else 0
		worst_still = maxi(worst_still, still)
		last = p
		if p.y < 240.0:
			climbed = true
			break
	assert_bool(climbed).override_failure_message("he never climbed above the first shelf (at %s; stood still %d ticks)" % [last, worst_still]).is_true()
	assert_int(worst_still).override_failure_message("stood still %d ticks (the walk fails at 180)" % worst_still).is_less(180)


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_combat"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	R63Scope.register_f2()  # K's finding: the rows exist first, or a later register sets the flipped default over the pin
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
