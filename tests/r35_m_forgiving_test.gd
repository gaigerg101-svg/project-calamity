extends GdUnitTestSuite
## Run 35 M items 7 and 8 (F2 FEEL > R35 FORGIVING; rule M8): (7) a death in the Sapheart's arena restarts at the fight: the 250-tick approach plays once per road and never again
## after a death (about 2 s back in control instead of 6); Forest and Deep deaths return him in ~0.9 s at the last safe ground (measured by tools/r35/m_play.gd --script=death,
## numbers in docs/goal35/ITER_M.md). (8) the forgiveness table against Celeste's published numbers; the one missing value, coyote (ours 5 ticks, Celeste's 6), is +1 behind the row.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const FLOOR_Y: float = MoveKit.FLOOR_Y
const LEDGE_RUN_X: float = 130.0  ## the dash that leaves the ledge (movement_buffers_test): the 8-frame dash covers ~84 px

var _room: Node2D = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R34Feel.register_f2()  # registers R35 FORGIVING too
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Kit.force_active = 1
	Kit.reset_story()
	R35Move.new_road()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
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


func _load_boss() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "SapForgiveTest"
	get_tree().root.add_child(_room)
	await _wait(2)


func test_the_approach_plays_once_per_road_and_not_after_a_death() -> void:
	await _load_boss()
	var hero: Hero = _room.get(&"hero") as Hero
	assert_bool(hero.input.enabled).override_failure_message("the first time he is held through the approach").is_false()
	await _wait(260)
	assert_array(_room.get(&"approach_log") as Array).is_equal(["pan", "beat", "beat", "tear", "home", "go"])
	_room.free()  # the death: the room reloads
	_room = null
	await _wait(2)
	await _load_boss()
	var hero2: Hero = _room.get(&"hero") as Hero
	assert_bool(hero2.input.enabled).override_failure_message("after a death the fight starts at once, he is not held").is_true()
	await _wait(60)
	assert_array(_room.get(&"approach_log") as Array).override_failure_message("the approach replayed after a death").is_empty()
	R35Move.new_road()  # a new road (the Forest loads): once more
	_room.free()
	_room = null
	await _wait(2)
	await _load_boss()
	assert_bool((_room.get(&"hero") as Hero).input.enabled).override_failure_message("a new road plays the approach again").is_false()


func test_off_replays_the_approach_after_every_death() -> void:
	F2Tunables.set_value(R35Move.FORGIVE_ROW, false)
	await _load_boss()
	await _wait(10)
	_room.free()
	_room = null
	await _wait(2)
	await _load_boss()
	assert_bool((_room.get(&"hero") as Hero).input.enabled).override_failure_message("OFF: Run 34 holds him through the approach again").is_false()


## The coyote window: a jump on airborne tick k after dashing off a ledge works for k <= the window. ON = Celeste's 6, OFF = Run 34's 5.
func _coyote_window() -> int:
	var best: int = 0
	var base_hero: Hero = MoveKit.arena(get_tree(), Vector2(LEDGE_RUN_X, FLOOR_Y), "crisp", true)
	_hero = base_hero
	var base: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(80, {"dash": [[8, 10]]}))
	var leave: int = MoveKit.first(base, 9, func(r: Dictionary) -> bool: return not r["floor"])
	for k: int in [4, 5, 6, 7, 8]:
		MoveKit.drop(_hero)
		_hero = MoveKit.arena(get_tree(), Vector2(LEDGE_RUN_X, FLOOR_Y), "crisp", true)
		var press: int = leave + k - 1
		var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(80, {"dash": [[8, 10]], "jump": [[press, press + 30]]}))
		var rose: int = MoveKit.first(rows, press, func(r: Dictionary) -> bool: return float(r["vy"]) < -100.0)
		if rose >= 0 and rose <= press + 1:
			best = k
	return best


func test_coyote_is_six_ticks_on_and_five_off() -> void:
	Kit.force_active = 0  # every key his (the story would not have the dash yet, and the ledge dash needs it)
	var on: int = await _coyote_window()
	MoveKit.drop(_hero)
	_hero = null
	F2Tunables.set_value(R35Move.FORGIVE_ROW, false)
	var off: int = await _coyote_window()
	print("R35 FORGIVING coyote window: ON %d ticks, OFF %d ticks (Celeste 6)" % [on, off])
	assert_int(off).is_equal(5)
	assert_int(on).is_equal(6)


## The forgiveness table (ours vs Celeste's Player.cs: coyote 6 ticks, up-corner 4 px, dash corner 4 px; the jump buffer is not in the excerpt read: ~5 ticks). Numbers read from the tuning.
func test_the_forgiveness_table() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(2)
	var t: TuningData = _hero.tuning
	print("R35 FORGIVENESS (ours | Celeste): coyote %d+%d | 6; jump buffer %d | ~5; input/dash buffer %d | ~5; head corner %d px | 4; ledge-lip corner %d px | 4 (dash); wall coyote %d" % [t.coyote_f, _hero.r35.coyote_extra(), t.jump_buffer_f, t.input_buffer_f, t.corner_head_px, t.corner_lip_px, t.wall_coyote_f])
	assert_int(t.coyote_f + _hero.r35.coyote_extra()).is_equal(6)
	assert_int(t.jump_buffer_f).is_greater_equal(5)
	assert_int(t.input_buffer_f).is_greater_equal(5)
	assert_int(t.corner_head_px).is_equal(4)
	assert_int(t.corner_lip_px).is_between(3, 4)
