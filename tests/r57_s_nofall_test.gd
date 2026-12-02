extends GdUnitTestSuite
## Run 57 lane S (STORY > R57 NO FALL, row r57_no_fall, every hunk through R57Scope.no_fall()): GG 29 Nov, "remove the fall during the
## tutorial where the person is caught by desire". Row ON: the steps have no awakening (no fall, no catch); the yard's spar end wakes Desire
## and the class is picked there (Story.pick: awake, the weapon, the glow, Loadout), on the default yard and the R56 Mill Yard; the bridge
## holds and its far end inks into the Forest; the Forest starts on its floor. Row OFF: today's chain exactly (STEPS_R30, the fall, the drop).
## Every case pins the rows it reads (r57_no_fall, r56_tutorial, r31_places) on its own side.

const TRAINING: String = "res://rooms/story/training.tscn"
const ROAD: String = "res://rooms/story/road.tscn"
const FOREST: String = "res://rooms/forest/forest.tscn"

var _room: Node = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R58 begin: R58 TUTORIAL is ON by default since Build 1 (the story's training step opens tutorial58); this suite proves the OLD yard
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, false)
	# R58 end
	F2Tunables.persist = false
	GameState.reset()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.awake = false
	Story.drop_at = Vector2.INF
	Story.bot_class = &""
	Story.bot_walk = false
	Story.name_path = "user://tests/r57_s_nofall.cfg"
	Chain.chain_path = "user://tests/r57_s_nofall_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	ForestRoute.scene_handler = h
	Story.register_f2()
	if ResourceLoader.exists("res://game/fx/r31_places.gd"):
		F2Tunables.add_toggle("WORLD", &"r31_places", "R31 FIRST ACT PLACES", "", true)
		F2Tunables.set_value(&"r31_places", true)
	F2Tunables.register_r56()
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, false)
	_r60_pin_rows()  # Run 60 flip proof
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if StoryInk.current != null and is_instance_valid(StoryInk.current):
		StoryInk.current.free()
	R55Scope.force = 0
	R56Scope.force_place = "-"
	R56Lessons.reset_for_test()
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	JumpTo.reset_for_test()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.awake = false
	Story.drop_at = Vector2.INF
	Story.bot_class = &""
	Story.bot_walk = false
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


func _pin(on: bool) -> void:
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, on)


# ------------------------------------------------------------------ the steps
func test_the_steps_have_no_awakening_with_the_row_on_and_the_road_leads_to_the_forest() -> void:
	_pin(true)
	Showcase.start_chain(get_tree())
	assert_bool(Story.route30()).is_true()
	assert_array(Story.steps()).is_equal(Story.STEPS_R57)
	assert_bool(Story.steps().has(&"awakening")).override_failure_message("no fall, no catch: no awakening step").is_false()
	Story.next(get_tree(), &"card")
	assert_str(_seen.back()).override_failure_message("the card, then the road").is_equal(Story.SCENES_R28[&"road"])
	Story.next(get_tree(), &"road")
	assert_str(_seen.back()).override_failure_message("the road's end: the Forest (%s)" % [_seen]).is_equal(Story.FOREST)
	assert_bool(_seen.has(Story.AWAKE29)).is_false()


func test_the_steps_with_the_row_off_are_run_30s_and_the_road_falls_into_the_awakening() -> void:
	_pin(false)
	Showcase.start_chain(get_tree())
	assert_array(Story.steps()).is_equal(Story.STEPS_R30)
	Story.next(get_tree(), &"road")
	assert_str(_seen.back()).is_equal(Story.AWAKE29)


func test_jump_to_awakening_opens_the_yard_with_the_row_on() -> void:
	_pin(true)
	JumpTo.go(get_tree(), "awakening")
	assert_str(String(Story.step)).override_failure_message("seen %s" % [_seen]).is_equal("training")
	assert_str(_seen.back()).contains("training")


func test_jump_to_awakening_opens_the_fall_with_the_row_off() -> void:
	_pin(false)
	JumpTo.go(get_tree(), "awakening")
	assert_str(String(Story.step)).is_equal("awakening")
	assert_str(_seen.back()).is_equal(Story.AWAKE29)


func test_his_hands_are_empty_from_the_evening_to_the_road_and_armed_again_in_the_forest_with_the_row_on() -> void:
	_pin(true)
	Showcase.start_chain(get_tree())
	Kit.force_active = 1
	Story.pick(&"bow")
	for st: StringName in [&"evening", &"card", &"road"]:
		Story.step = st
		assert_bool(Story.unarmed()).override_failure_message("%s: the weapon put away" % st).is_true()
	Story.step = &"training"
	assert_bool(Story.unarmed()).override_failure_message("the yard after the pick: armed").is_false()
	Story.to_forest(get_tree())
	assert_bool(Story.unarmed()).override_failure_message("the Forest: armed").is_false()


func test_his_hands_after_a_pick_with_the_row_off_are_today_s() -> void:
	_pin(false)
	Showcase.start_chain(get_tree())
	Story.pick(&"bow")
	Story.step = &"road"
	assert_bool(Story.unarmed()).override_failure_message("OFF: awake = armed, as today").is_false()


# ------------------------------------------------------------------ the default yard
func _open_yard() -> Hero:
	Showcase.start_chain(get_tree())
	_room = (load(TRAINING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room.get(&"hero") as Hero


## Ends the spar the way the yard does (her spar_stop), then ticks until `stop_at` holds (lines skipped once typed).
func _end_spar_and_tick(n: int, stop_at: Callable) -> Array[String]:
	_room.call(&"_step_done", "spar")
	var seen_stages: Array[String] = []
	for i: int in n:
		var st: String = "%s/%s" % [_room.get(&"tstage"), _room.get(&"stage")]
		if seen_stages.is_empty() or seen_stages.back() != st:
			seen_stages.append(st)
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
		await get_tree().physics_frame
		if bool(stop_at.call()):
			break
	return seen_stages


func test_the_yard_spar_end_wakes_desire_and_the_pick_is_the_storys() -> void:
	_pin(true)
	Story.bot_class = &"bow"
	var hero: Hero = await _open_yard()
	assert_object(hero).is_not_null()
	assert_bool(Story.awake).is_false()
	var stages: Array[String] = await _end_spar_and_tick(2400, func() -> bool: return String(_room.get(&"tstage")) == "end")
	assert_bool(bool(_room.get(&"r57_woke"))).override_failure_message("the waking ended (stages %s)" % [stages]).is_true()
	assert_bool(_room.get_node_or_null(^"ClassPick") != null).override_failure_message("the three selves stood beside him").is_true()
	assert_str(String(Story.picked)).is_equal("bow")
	assert_bool(Story.awake).override_failure_message("his eye is lit (Story.awake)").is_true()
	assert_bool(Kit.has(&"weapon")).override_failure_message("the weapon is his").is_true()
	assert_bool(Kit.has(&"glow")).override_failure_message("the glow is his").is_true()
	assert_str(String(Loadout.weapon)).is_equal("sagitta")
	assert_array(Story.log).contains(["r57_wake", "pick:bow"])
	var said: Array = _room.get(&"lines_said") as Array
	assert_array(said).contains(["spar_stop", "awaken_hush", "awaken_1", "awaken_pick", "awaken_mana", "awaken_after"])
	assert_str(String(_room.get(&"tstage"))).override_failure_message("then the ink to the evening").is_equal("end")


func test_the_three_selves_stand_on_open_ground_never_on_a_prop() -> void:
	_pin(true)
	Story.bot_class = &"sword"
	var hero: Hero = await _open_yard()
	var seren: Node2D = _room.get(&"seren") as Node2D
	hero.global_position = Vector2(1310.0, hero.global_position.y)  # where the walk's spar ended (the lead's look, 00:35: the SWORD self stood on the cart)
	seren.global_position = Vector2(1338.0, seren.global_position.y)
	for i: int in 90:
		await get_tree().physics_frame
	await _end_spar_and_tick(2400, func() -> bool: return String(_room.get(&"stage")) == "pick" and bool(_room.get(&"_r57_placed")))
	var pv: ClassPickView = _room.get_node_or_null(^"ClassPick") as ClassPickView
	assert_object(pv).is_not_null()
	var spans: Array[Vector2] = _room.call(&"r57_prop_spans") as Array[Vector2]
	var left: float = -_room.get_viewport().get_canvas_transform().origin.x
	assert_int(pv.centres.size()).is_equal(3)
	for c: float in pv.centres:
		assert_float(c).override_failure_message("a self off the screen: %s (left %.0f)" % [pv.centres, left]).is_between(left + 16.0, left + 624.0)
		for sp: Vector2 in spans:
			assert_bool(c + 24.0 > sp.x and c - 24.0 < sp.y).override_failure_message("a self at %.0f stands on %s (all %s)" % [c, sp, pv.centres]).is_false()


func test_a_person_picks_with_the_key_2_once_the_selves_stand() -> void:
	_pin(true)
	Story.bot_class = &""  # a person: no bot pick
	var hero: Hero = await _open_yard()
	assert_object(hero).is_not_null()
	await _end_spar_and_tick(2400, func() -> bool: return String(_room.get(&"stage")) == "pick" and int(_room.get(&"stage_f")) >= 70)
	assert_str(String(_room.get(&"stage"))).override_failure_message("the pick stands").is_equal("pick")
	assert_str(String(Story.picked)).override_failure_message("nobody picked for him").is_equal("")
	Input.action_press(&"weapon_2")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"weapon_2")
	await get_tree().physics_frame
	assert_str(String(Story.picked)).override_failure_message("2 = MAGIC").is_equal("magic")
	assert_str(String(Loadout.weapon)).is_equal("arcanum")


func test_the_selves_find_open_ground_wherever_the_spar_ends() -> void:
	_pin(true)
	Story.bot_class = &"sword"
	var report: Array[String] = []
	for at: float in [1180.0, 1380.0, 1500.0]:  # around the spar station (SackSpot + 90); at 1000 there is ground for one self only: Run 27's places stand (BUGS_S S-08)
		if is_instance_valid(_room):
			_room.free()
		Story.reset_for_test()
		var hero: Hero = await _open_yard()
		var seren: Node2D = _room.get(&"seren") as Node2D
		hero.global_position = Vector2(at, hero.global_position.y)
		seren.global_position = Vector2(at + 28.0, seren.global_position.y)
		for i: int in 90:
			await get_tree().physics_frame
		await _end_spar_and_tick(2400, func() -> bool: return String(_room.get(&"stage")) == "pick" and bool(_room.get(&"_r57_placed")))
		var pv: ClassPickView = _room.get_node_or_null(^"ClassPick") as ClassPickView
		var spans: Array[Vector2] = _room.call(&"r57_prop_spans") as Array[Vector2]
		var left: float = -_room.get_viewport().get_canvas_transform().origin.x
		var bad: int = 0
		for c: float in pv.centres:
			if c < left + 16.0 or c > left + 624.0:
				bad += 1
			for sp: Vector2 in spans:
				if c + 24.0 > sp.x and c - 24.0 < sp.y:
					bad += 1
		report.append("at %.0f: %s bad %d" % [at, pv.centres, bad])
	assert_str(" | ".join(report)).override_failure_message("selves: %s" % [report]).not_contains("bad 1").not_contains("bad 2").not_contains("bad 3").not_contains("bad 4")


func test_the_yard_spar_end_with_the_row_off_inks_out_with_no_pick() -> void:
	_pin(false)
	Story.bot_class = &"bow"
	var hero: Hero = await _open_yard()
	assert_object(hero).is_not_null()
	var stages: Array[String] = await _end_spar_and_tick(600, func() -> bool: return String(_room.get(&"tstage")) == "end")
	assert_str(String(_room.get(&"tstage"))).override_failure_message("stages %s" % [stages]).is_equal("end")
	assert_bool(bool(_room.get(&"r57_waking"))).is_false()
	assert_object(_room.get_node_or_null(^"ClassPick")).is_null()
	assert_str(String(Story.picked)).is_equal("")
	assert_bool(Story.awake).is_false()
	assert_bool(Story.log.has("r57_wake")).is_false()


# ------------------------------------------------------------------ the R56 Mill Yard (row r56_tutorial ON)
func test_the_mill_yard_spar_stop_wakes_desire_then_the_weir() -> void:
	_pin(true)
	F2Tunables.set_value(F2Tunables.R56_TUTORIAL, true)
	R55Scope.force = 3
	R56Scope.force_place = "training"
	R56Lessons.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	Story.bot_class = &"magic"
	var hero: Hero = await _open_yard()
	assert_object(hero).is_not_null()
	var y: R56Yard = _room.get_node_or_null(^"R56Yard") as R56Yard
	assert_object(y).override_failure_message("R56Yard runs the yard with r56_tutorial ON").is_not_null()
	y.cur = y.plan.size() - 2
	y.stage = &"spar_stop"
	var stages: Array[String] = []
	for i: int in 2400:
		if stages.is_empty() or stages.back() != String(y.stage):
			stages.append(String(y.stage))
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
		await get_tree().physics_frame
		if y.stage == &"weir":
			break
	assert_array(stages).override_failure_message("stages %s" % [stages]).contains(["spar_stop", "r57_wake"])
	assert_str(String(y.stage)).override_failure_message("then the weir (stages %s)" % [stages]).is_equal("weir")
	assert_str(String(Story.picked)).is_equal("magic")
	assert_bool(Story.awake).is_true()
	assert_bool(Kit.has(&"weapon")).is_true()
	assert_str(String(Loadout.weapon)).is_equal("arcanum")
	assert_bool(hero.input.is_locked()).override_failure_message("his keys are his again for the walk to the weir").is_false()


# ------------------------------------------------------------------ the road and the Forest
func _walk_road(n: int) -> Hero:
	Story.active = true
	Story.bot_walk = true
	_room = (load(ROAD) as PackedScene).instantiate()
	add_child(_room)
	await get_tree().physics_frame
	var hero: Hero = _room.get(&"hero") as Hero
	for i: int in n:
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()
		await get_tree().physics_frame
		if bool(_room.get(&"done")) or bool(_room.get(&"broke")):
			break
	return hero


func test_the_bridge_holds_and_its_far_end_leads_to_the_forest() -> void:
	_pin(true)
	var hero: Hero = await _walk_road(4000)
	assert_object(hero).is_not_null()
	assert_bool(bool(_room.get(&"broke"))).override_failure_message("the bridge broke (x %.0f)" % hero.global_position.x).is_false()
	assert_bool(bool(_room.get(&"done"))).override_failure_message("he never reached the far end (x %.0f, beats %s)" % [hero.global_position.x, _room.get(&"beats")]).is_true()
	assert_array(_room.get(&"beats") as Array).contains(["bridge_1", "r57_cross"])
	assert_object(_room.get_node_or_null(^"R57FarBank")).override_failure_message("the far bank's landing and steps").is_not_null()
	assert_object(_room.get_node_or_null(^"R57FarBankArt")).override_failure_message("the far bank's picture").is_not_null()
	assert_float(hero.global_position.y).override_failure_message("he went down the trail's steps (y %.0f)" % hero.global_position.y).is_greater(340.0)
	assert_float(hero.kill_y).override_failure_message("kill_y normal").is_less(1000.0)
	assert_bool(Story.drop_at == Vector2.INF).override_failure_message("no drop spot (no fall)").is_true()
	for i: int in 120:
		await get_tree().physics_frame
		if _seen.has(Story.FOREST):
			break
	assert_array(_seen).override_failure_message("the ink closes into the Forest: %s" % [_seen]).contains([Story.FOREST])


func test_the_road_with_the_row_off_still_breaks() -> void:
	_pin(false)
	var hero: Hero = await _walk_road(4000)
	assert_object(hero).is_not_null()
	assert_bool(bool(_room.get(&"broke"))).override_failure_message("OFF: the planks give (x %.0f)" % hero.global_position.x).is_true()
	assert_object(_room.get_node_or_null(^"R57FarBank")).override_failure_message("OFF: no far bank").is_null()
	assert_float(hero.kill_y).is_greater(10000.0)


func test_the_forest_starts_on_its_floor_with_the_row_on() -> void:
	_pin(true)
	_room = (load(FOREST) as PackedScene).instantiate()
	add_child(_room)
	await get_tree().physics_frame
	var hero: Hero = _room.get(&"hero") as Hero
	assert_float(hero.global_position.y).override_failure_message("feet on the floor line, no drop").is_greater_equal(310.0)
	assert_float(hero.global_position.x).override_failure_message("near the left end, at the rope's foot").is_less(160.0)
	var rope: Node2D = _room.get_node_or_null(^"R57Rope") as Node2D
	var post: Sprite2D = _room.get_node_or_null(^"R57RopePost") as Sprite2D
	assert_object(rope).override_failure_message("the rope he came down").is_not_null()
	assert_object(post).override_failure_message("its post on the floor").is_not_null()
	assert_float(post.position.y + float(post.texture.get_height())).override_failure_message("the post stands on the floor").is_equal(320.0)
	assert_bool(post.global_position.x + float(post.texture.get_width()) < hero.global_position.x - 12.0).override_failure_message("the post stands clear of him").is_true()


func test_the_forest_drops_him_in_with_the_row_off() -> void:
	_pin(false)
	_room = (load(FOREST) as PackedScene).instantiate()
	add_child(_room)
	await get_tree().physics_frame
	var hero: Hero = _room.get(&"hero") as Hero
	var land: Node2D = _room.get_node(^"LandSpot") as Node2D
	assert_float(land.global_position.y - hero.global_position.y).override_failure_message("OFF: the drop onto LandSpot").is_greater(150.0)
	assert_object(_room.get_node_or_null(^"R57Rope")).override_failure_message("OFF: no rope").is_null()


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


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_no_dialogue"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false
