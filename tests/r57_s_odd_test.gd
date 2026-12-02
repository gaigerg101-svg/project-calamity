extends GdUnitTestSuite
## Run 57 lane S, Block C (the lead, 03:42: the no-fall chain is now what GG plays by default, so it gets the players the fast walk is not):
## the pick under odd input, each case played INTO the spar's end on the default yard with STORY > R57 NO FALL pinned ON:
## (a) nobody picks for 30 s; (b) each class picked, put away through the evening / card / road, back in the Forest (mana for magic);
## (c) attack / jump mashed through the hush and the pick (no accidental pick); (d) the scene beat skipped (Esc) and the tree paused during
## the pick; (e) the Forest restarted right after he arrives; and JUMP TO's story / Forest / boss entries with both R57 rows ON.

const TRAINING: String = "res://rooms/story/training.tscn"
const FOREST: String = "res://rooms/forest/forest.tscn"

var _room: Node = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	F2Tunables.persist = false
	GameState.reset()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.awake = false
	Story.bot_class = &""
	Story.bot_walk = false
	Story.name_path = "user://tests/r57_s_odd.cfg"
	Chain.chain_path = "user://tests/r57_s_odd_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	ForestRoute.scene_handler = h
	JumpTo.scene_handler = h  # never a real scene change in a test (L10's lesson)
	Story.register_f2()
	if ResourceLoader.exists("res://game/fx/r31_places.gd"):
		F2Tunables.add_toggle("WORLD", &"r31_places", "R31 FIRST ACT PLACES", "", true)
		F2Tunables.set_value(&"r31_places", true)
	F2Tunables.register_r56()
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, false)
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, true)
	F2Tunables.set_value(R57Scope.ROW_BOSS, false)
	F2Tunables.set_value(R57Scope.ROW_LINES, false)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	get_tree().paused = false
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if StoryInk.current != null and is_instance_valid(StoryInk.current):
		StoryInk.current.free()
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	JumpTo.scene_handler = Callable()
	JumpTo.reset_for_test()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.awake = false
	Story.bot_class = &""
	Story.active = false
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	Kit.force_active = -1
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func _open_yard() -> Hero:
	Showcase.start_chain(get_tree())
	_room = (load(TRAINING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	_room.call(&"_step_done", "spar")
	return _room.get(&"hero") as Hero


## Ticks until `until` holds (at most n), lines skipped once typed unless `read` (a person reading).
func _tick(n: int, until: Callable, each: Callable = Callable()) -> int:
	for i: int in n:
		if each.is_valid():
			each.call(i)
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
		await get_tree().physics_frame
		if bool(until.call()):
			return i
	return n


func _stage() -> String:
	return String(_room.get(&"stage"))


# ------------------------------------------------------------------ (a) nobody picks
func test_a_nobody_picks_for_30_s_then_the_one_under_the_cursor_is_taken_and_the_scene_goes_on() -> void:
	var hero: Hero = await _open_yard()
	await _tick(2400, func() -> bool: return _stage() == "pick")
	var opened: int = Engine.get_physics_frames()
	var waited: int = await _tick(2400, func() -> bool: return Story.picked != &"")
	assert_str(String(Story.picked)).override_failure_message("never blocks: the cursor's self after max_f").is_equal("sword")
	var secs: float = float(Engine.get_physics_frames() - opened) / 60.0
	assert_float(secs).override_failure_message("waited %.1f s (max_f 1800 = 30 s)" % secs).is_between(29.0, 31.5)
	assert_int(waited).is_less(2400)
	await _tick(1200, func() -> bool: return String(_room.get(&"tstage")) == "end")
	assert_str(String(_room.get(&"tstage"))).override_failure_message("the scene goes on to the evening").is_equal("end")
	assert_object(hero).is_not_null()


# ------------------------------------------------------------------ (b) each class: put away, then back in the Forest
func test_b_each_class_is_put_away_to_the_road_and_back_in_his_hand_in_the_forest() -> void:
	for k: StringName in [&"sword", &"magic", &"bow"]:
		Story.reset_for_test()
		Kit.force_active = 1
		Kit.reset_story()
		Showcase.start_chain(get_tree())
		Story.pick(k)
		for st: StringName in [&"evening", &"card", &"road"]:
			Story.step = st
			assert_bool(EmptyHands.story_unarmed()).override_failure_message("%s, %s: put away" % [k, st]).is_true()
		Story.to_forest(get_tree())
		var room: Node = (load(FOREST) as PackedScene).instantiate()
		add_child(room)
		await get_tree().physics_frame
		var hero: Hero = room.get(&"hero") as Hero
		assert_bool(EmptyHands.story_unarmed()).override_failure_message("%s: armed in the Forest" % k).is_false()
		assert_str(String(Loadout.weapon)).override_failure_message("%s: its weapon is the loadout's" % k).is_equal(String(Story.weapon_of(k)))
		assert_bool(Kit.has(&"weapon")).is_true()
		if k == &"magic":
			assert_float(hero.combat.mana_max).override_failure_message("magic: mana to cast").is_greater(0.0)
		room.free()  # (the weapon in his HAND per class is read by the walk's hand note on the real route: tests' chain gates differ)


# ------------------------------------------------------------------ (c) mashing
func test_c_attack_and_jump_mashed_through_the_hush_and_the_pick_never_pick_by_accident() -> void:
	var hero: Hero = await _open_yard()
	var mash: Callable = func(i: int) -> void:
		var a: StringName = [&"attack_a", &"jump", &"dash"][(i / 6) % 3]
		if i % 6 == 0:
			Input.action_press(a)
		elif i % 6 == 3:
			Input.action_release(a)
	await _tick(2400, func() -> bool: return _stage() == "pick", mash)
	var picked_at: int = await _tick(360, func() -> bool: return Story.picked != &"", mash)
	assert_str(String(Story.picked)).override_failure_message("mashed for 6 s into the pick: picked at tick %d" % picked_at).is_equal("")
	for a: StringName in [&"attack_a", &"jump", &"dash"]:
		Input.action_release(a)
	await _tick(45, func() -> bool: return false)
	Input.action_press(&"attack_a")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"attack_a")
	await get_tree().physics_frame
	assert_str(String(Story.picked)).override_failure_message("a press after a calm takes the self under the cursor").is_equal("sword")
	assert_object(hero).is_not_null()


# ------------------------------------------------------------------ (d) Esc during the beat, the pause during the pick
func test_d_the_beat_skipped_then_the_tree_paused_during_the_pick_and_the_waking_still_ends() -> void:
	Story.bot_class = &"bow"
	await _open_yard()
	await _tick(600, func() -> bool: return _stage() == "awaken" and (_room.get(&"awaken_marks") as Array).has(&"hush"))
	if bool(_room.get(&"_beat_live")):
		Beats.skip()  # Esc during a scene skips it (PlaytestMenu: no pause menu while a scene beat plays)
	await _tick(400, func() -> bool: return _stage() == "pick")
	assert_str(_stage()).override_failure_message("the skip (or the beat's own clock) opens the pick").is_equal("pick")
	var f0: int = int(_room.get(&"stage_f"))
	get_tree().paused = true
	for i: int in 120:
		await get_tree().physics_frame
	assert_int(int(_room.get(&"stage_f"))).override_failure_message("paused: the pick waits").is_equal(f0)
	get_tree().paused = false
	await _tick(2400, func() -> bool: return String(_room.get(&"tstage")) == "end")
	assert_str(String(Story.picked)).is_equal("bow")
	assert_str(String(_room.get(&"tstage"))).is_equal("end")


# ------------------------------------------------------------------ (e) the Forest restarted right after he arrives
func test_e_a_forest_restart_puts_him_at_the_rope_still_awake_and_armed() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	Showcase.start_chain(get_tree())
	Story.pick(&"magic")
	Story.awaken_mark(&"ignite")
	Story.to_forest(get_tree())
	for visit: int in 2:  # the first arrival, then the room again (a death restarts a chain room: a new instance, the statics kept)
		var room: Node = (load(FOREST) as PackedScene).instantiate()
		add_child(room)
		await get_tree().physics_frame
		var hero: Hero = room.get(&"hero") as Hero
		assert_float(hero.global_position.x).override_failure_message("visit %d: at the rope's foot" % visit).is_equal(ForestRoom.R57_WALK_IN_X)
		assert_bool(Story.awake).is_true()
		assert_bool(Kit.has(&"glow")).override_failure_message("visit %d: his eye lit" % visit).is_true()
		assert_bool(EmptyHands.story_unarmed()).override_failure_message("visit %d: armed" % visit).is_false()
		assert_str(String(Loadout.weapon)).is_equal("arcanum")
		room.free()


# ------------------------------------------------------------------ JUMP TO with both R57 rows ON (the new defaults)
func test_jump_to_with_both_rows_on_opens_each_entry_sanely() -> void:
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	JumpTo.go(get_tree(), "awakening")
	assert_str(String(Story.step)).override_failure_message("AWAKENING: the yard (no fall scene): %s" % [_seen]).is_equal("training")
	assert_bool(_seen.has(Story.AWAKE29)).is_false()
	Chain.leave()
	_seen.clear()
	JumpTo.go(get_tree(), "road")
	assert_str(_seen.back()).override_failure_message("THE ROAD: %s" % [_seen]).contains("road")
	Chain.leave()
	_seen.clear()
	JumpTo.go(get_tree(), "forest_edge")
	assert_bool(_seen.back().ends_with("forest.tscn")).override_failure_message("FOREST EDGE: %s" % [_seen]).is_true()
	assert_bool(Kit.has(&"weapon")).override_failure_message("FOREST EDGE: armed").is_true()
	assert_bool(EmptyHands.story_unarmed()).is_false()
	for id: String in ["wasteland_r57", "wasteland_r57_trench"]:
		if JumpTo.beat(id).is_empty():
			continue
		Chain.leave()
		_seen.clear()
		assert_bool(JumpTo.go(get_tree(), id)).override_failure_message("%s opens" % id).is_true()
		assert_int(_seen.size()).override_failure_message("%s: a scene: %s" % [id, _seen]).is_greater_equal(1)
		assert_bool(ResourceLoader.exists(_seen.back())).override_failure_message("%s -> %s" % [id, _seen.back()]).is_true()


# ------------------------------------------------------------------ JUMP TO > THE SPAR (the waking one press away)
func _jump_spar() -> void:
	assert_bool(JumpTo.go(get_tree(), "spar")).override_failure_message("THE SPAR is a JUMP TO row").is_true()
	assert_str(String(Story.step)).is_equal("training")
	_room = (load(TRAINING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame


func test_jump_to_the_spar_opens_the_yard_at_the_spar_end_and_desire_wakes() -> void:
	Story.bot_class = &"sword"
	await _jump_spar()
	var t: int = await _tick(900, func() -> bool: return String(_room.get(&"tstage")) == "r57_wake")
	assert_str(String(_room.get(&"tstage"))).override_failure_message("the waking started (tick %d)" % t).is_equal("r57_wake")
	assert_int(t).override_failure_message("within 10 s of the jump: %d ticks" % t).is_less(600)
	assert_array(Story.log).contains(["r57_spar_jump", "r57_wake"])
	assert_array(_room.get(&"steps_done") as Array).contains(["spar"])
	var hero: Node2D = _room.get(&"hero") as Node2D
	var seren: Node2D = _room.get(&"seren") as Node2D
	assert_float(absf(seren.global_position.x - hero.global_position.x)).override_failure_message("a step from her").is_less(80.0)
	await _tick(2400, func() -> bool: return Story.picked != &"")
	assert_str(String(Story.picked)).is_equal("sword")


func test_jump_to_the_spar_with_the_row_off_opens_the_yard_from_its_start() -> void:
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, false)
	await _jump_spar()
	await _tick(30, func() -> bool: return false)
	assert_bool(Story.log.has("r57_spar_jump")).override_failure_message("OFF: the old yard, from its start").is_false()
	assert_bool(["intro", "intro_line"].has(String(_room.get(&"tstage")))).override_failure_message("OFF: tstage %s" % _room.get(&"tstage")).is_true()

