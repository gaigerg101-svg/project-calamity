extends GdUnitTestSuite
## Run 34 lane T item 1: JUMP TO (game/test/jump_to.gd, data/test/jumps.json). Every beat of BEGIN loads: the right scene by the game's own seam,
## the right kit (nothing before the awakening; the weapon + mana + glow after it; parry, Ichor, Tab, the dash, the double jump each where the
## story gives them; everything from the card on), the class pick, the level bar and the purse. The Esc page is test mode only. A jump into
## the Forest or the Deep puts the hero at the beat's x with the screens behind him put down.

const FOREST: String = "res://rooms/forest/forest.tscn"
const DEEP: String = "res://rooms/forest/deep.tscn"
const FINALE: String = "res://rooms/finale/finale.tscn"
const STORY_SCENES: Dictionary[String, String] = {
	"home": "home28", "town": "town", "yard": "training", "evening": "evening", "two_weeks": "card", "road": "road", "awakening": "awakening",
}

var _went: Array[String] = []
var _room: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R58F begin
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)  # Run 58 F: this suite reads Run 57's Esc menu (CHEATS, TO LAB, SAVE LOG for a player); tests/r58_f_flow_test.gd holds FEEL > R58 FLOW's ON side
	# R58F end
	# R57S begin
	F2Tunables.set_value(R57Scope.ROW_NO_FALL, false)  # Run 57 S: this suite pins JUMP TO AWAKENING opening the fall's awakening (r57_s_nofall_test holds the ON side)
	# R57S end
	F2Tunables.set_value(&"r49_den", false)  # Run 49: this suite's beats load by their scene key; the den row is tests/r49_a_den_test's
	GameState.reset()
	Kit.reset_for_test()
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Loadout.test_mode = false
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r34_t_story.cfg"
	Chain.chain_path = "user://tests/r34_t_chain.cfg"
	PlaceNames.seen_path = "user://tests/r34_t_places.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	ChapterCard.reset_for_test()
	JumpTo.reset_for_test()
	ForestRoom.killed.clear()
	_went.clear()
	var h: Callable = func(p: String) -> void: _went.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	ForestRoute.scene_handler = h
	JumpTo.scene_handler = h
	Story.register_f2()
	_r60_pin_rows()  # Run 60 flip proof
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Bridge.stop()
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	JumpTo.reset_for_test()
	ShowcaseRoute.card_then_hall = false
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	PlaceNames.seen_path = "user://places_seen.cfg"
	for n: String in ["StoryWatch", "JumpPlacer", "ChainPrebake", "PlaceNamesWatch", "LoreWatch"]:
		var w: Node = get_tree().root.get_node_or_null(NodePath(n))
		if w != null:
			w.free()
	Loadout.test_mode = false
	Loadout.reset_to_defaults()
	Kit.reset_for_test()
	# R58T begin
	WastelandRoom.entry = Vector2.INF  # Run 58 T: a Wasteland beat's JUMP TO left its landing spot behind: the next suite's place44 loaded at it (r53_off_test: 78 nodes, 58 at the baseline)
	WastelandRoom.killed.clear()
	SnowRoom.entry = Vector2.INF
	# R58T end
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _go(id: String) -> void:
	_went.clear()
	assert_bool(JumpTo.go(get_tree(), id)).override_failure_message("no beat %s" % id).is_true()


# ------------------------------------------------------------------ the data
func test_the_list_is_every_beat_in_story_order() -> void:
	var ids: Array[String] = JumpTo.ids()
	# R57S begin
	var order: Array[String] = ["home", "town", "yard", "spar", "evening", "two_weeks", "road", "awakening", "forest_edge", "forest_wake", "forest_shrine", "forest_bloom", "forest_climb",
	# R57S end
		"forest_pit", "forest_calm", "deep_start", "deep_mid", "deep_canopy", "deep_end", "sapheart", "climb_out", "snow_s1", "snow_crown", "snow_s2", "snow_shrine", "snow_gorge", "snow_s3", "snow_falls_top", "snow_s4", "snow_s5", "snow_yard", "snow_s6", "snow_boss", "snow_boss46", "snow_boss49", "snow_ribgate", "wasteland_w1", "wasteland_sump", "wasteland_lamp", "wasteland_w2", "wasteland_crater", "wasteland_nest", "wasteland_w3", "wasteland_swing", "wasteland_longswing", "wasteland_quarry", "wasteland_bellows", "wasteland_w4", "wasteland_rise", "wasteland_approach", "wasteland_eye", "wasteland_eye_trench", "whard_crater", "whard_kite", "whard_longswing", "whard_spit", "whard_bellows", "whard_exam", "cairnspire", "hall", "desire_1", "desire_2", "desire_3",
		"ending_kill", "ending_spare"]
# R57W begin
	order.insert(order.find("wasteland_eye_trench") + 1, "wasteland_r57")  # Run 57 W: the new Wasteland boss's two JUMP TO beats (its mouth, its trench)
	order.insert(order.find("wasteland_r57") + 1, "wasteland_r57_trench")
# R57W end
# R58T begin
	var t58: Array[String] = []  # Run 58 T: one JUMP TO beat per lesson of the new tutorial (T58 01 MOVE ...), read from the data, right after THE SPAR
	for jid: String in ids:
		if jid.begins_with("t58_"):
			t58.append(jid)
	assert_int(t58.size()).override_failure_message("one T58 row per lesson").is_greater_equal(12)
	for k: int in range(t58.size() - 1, -1, -1):
		order.insert(order.find("spar") + 1, t58[k])
# R58T end
# R59T begin
	var t59: Array[String] = []  # Run 59 T: the 11-room table's rows (T59 01 MOVE ...), right after the T58 rows
	for jid: String in ids:
		if jid.begins_with("t59_"):
			t59.append(jid)
	assert_int(t59.size()).override_failure_message("one T59 row per room of the R59 table").is_equal(11)
	for k: int in range(t59.size() - 1, -1, -1):
		order.insert(order.find(t58.back()) + 1, t59[k])
	order.insert(order.find("wasteland_r57_trench") + 1, "cairnspire_r59")  # Run 59 H: the last fight's two beats
	order.insert(order.find("cairnspire_r59") + 1, "cairnspire_r59_hall")
# R59T end
	assert_array(ids).is_equal(order)
	for b: Dictionary in JumpTo.beats():
		var words: PackedStringArray = String(b["desc"]).split(" ", false)
		assert_int(words.size()).override_failure_message("%s: desc over 6 words" % b["id"]).is_less_equal(6)
		assert_int(String(b["label"]).length()).override_failure_message("%s: label too long for the page" % b["id"]).is_less_equal(18)


func test_every_beat_loads_a_scene_that_exists() -> void:
	for id: String in JumpTo.ids():
		_go(id)
		assert_int(_went.size()).override_failure_message("%s: no scene change (%s)" % [id, _went]).is_greater_equal(1)
		var path: String = _went[_went.size() - 1]
		if not STORY_SCENES.has(id):
			assert_bool(ResourceLoader.exists(path)).override_failure_message("%s -> %s does not exist" % [id, path]).is_true()
		Bridge.stop()
		Chain.leave()


# ------------------------------------------------------------------ the story steps
func test_a_story_beat_starts_its_scene_with_empty_hands_and_no_chapter_card() -> void:
	# R58 begin
	F2Tunables.set_value(&"r58_tutorial", false)  # R58: R58 TUTORIAL is ON by default since Build 1; this case proves the OLD yard (training.tscn)
	# R58 end
	for id: String in STORY_SCENES:
		Chain.leave()
		_go(id)
		assert_bool(Chain.active).is_true()
		assert_str(String(Story.step)).override_failure_message("%s: step %s" % [id, Story.step]).is_equal(String(JumpTo.beat(id)["step"]))
		assert_str(_went[_went.size() - 1]).override_failure_message("%s: %s" % [id, _went]).contains(STORY_SCENES[id])
		assert_array(ChapterCard.shown).is_empty()
		assert_bool(Kit.has(&"weapon")).is_false()
		assert_bool(Kit.has(&"parry")).is_false()
		assert_bool(Kit.has(&"dash")).is_false()
		assert_bool(Story.awake).is_false()
		assert_str(String(Story.start_step)).is_equal("")  # a later BEGIN starts at the home again


# R58 begin
## R58 TUTORIAL ON (the default since Build 1): JUMP TO YARD opens the new tutorial scene, with empty hands and no chapter card.
func test_the_yard_beat_with_r58_tutorial_on_opens_tutorial58_with_empty_hands_and_no_chapter_card() -> void:
	F2Tunables.set_value(&"r58_tutorial", true)
	Chain.leave()
	_go("yard")
	assert_bool(Chain.active).is_true()
	assert_str(String(Story.step)).override_failure_message("yard: step %s" % Story.step).is_equal(String(JumpTo.beat("yard")["step"]))
	assert_str(_went[_went.size() - 1]).override_failure_message("yard: %s" % [_went]).is_equal("res://rooms/story/tutorial58/tutorial58.tscn")
	assert_array(ChapterCard.shown).is_empty()
	assert_bool(Kit.has(&"weapon")).is_false()
	assert_bool(Kit.has(&"parry")).is_false()
	assert_bool(Kit.has(&"dash")).is_false()
	assert_bool(Story.awake).is_false()
	assert_str(String(Story.start_step)).is_equal("")
# R58 end


# ------------------------------------------------------------------ the kit, beat by beat
func _keys(has: Array[StringName], has_not: Array[StringName], id: String) -> void:
	for k: StringName in has:
		assert_bool(Kit.has(k)).override_failure_message("%s: should own %s" % [id, k]).is_true()
	for k: StringName in has_not:
		assert_bool(Kit.has(k)).override_failure_message("%s: should not own %s yet" % [id, k]).is_false()


func test_the_kit_is_what_the_story_has_given_by_each_beat() -> void:
	_go("forest_edge")
	_keys([&"weapon", &"mana", &"glow"], [&"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple", &"float"], "forest_edge")
	_go("forest_shrine")
	_keys([&"weapon", &"ichor"], [&"parry", &"tab", &"level", &"dash", &"double_jump"], "forest_shrine")  # Run 45: the Mawroot teaches attack + dodge, the parry waits for the Gold Bloom
	_go("forest_bloom")
	_keys([&"weapon", &"ichor", &"tab", &"level"], [&"parry", &"dash", &"double_jump"], "forest_bloom")
	_go("forest_climb")
	_keys([&"weapon", &"parry", &"ichor", &"tab", &"level"], [&"dash", &"run_trail", &"double_jump"], "forest_climb")
	_go("forest_pit")
	_keys([&"tab", &"dash", &"run_trail"], [&"double_jump", &"grapple", &"wings"], "forest_pit")
	_go("sapheart")
	_keys([&"dash"], [&"double_jump"], "sapheart")
	_go("climb_out")
	_keys([&"dash", &"double_jump"], [&"grapple", &"float", &"wings"], "climb_out")


func test_from_the_hall_on_he_has_everything() -> void:
	for id: String in ["hall", "desire_1", "desire_2", "desire_3", "ending_kill", "ending_spare"]:
		_go(id)
		Bridge.stop()
		assert_bool(Kit.active()).override_failure_message("%s: the gated kit still on" % id).is_false()
		_keys([&"weapon", &"parry", &"dash", &"double_jump", &"grapple", &"float", &"wings"], [], id)


func test_the_card_gives_the_rest_when_it_opens() -> void:
	_go("cairnspire")
	assert_str(_went[_went.size() - 1]).is_equal(ForestRoute.CARD_SCENE)
	assert_bool(ShowcaseRoute.card_then_hall).is_true()  # after it: the Hall's entrance, never the Processional


func test_the_class_pick_the_level_and_the_purse_are_in_place() -> void:
	_go("forest_climb")
	assert_str(String(Story.picked)).is_equal("sword")
	assert_bool(Story.awake).is_true()
	assert_int(Loadout.xp).is_equal(8)
	assert_int(Inventory.ichor()).is_equal(4)
	assert_str(str(Loadout.weapon)).is_equal(str(Story.weapon_of(&"sword")))
	_go("forest_calm")
	assert_int(Loadout.xp).is_equal(18)
	assert_int(Inventory.ichor()).is_equal(14)


# ------------------------------------------------------------------ the routes
func test_each_kind_goes_through_the_games_own_seam() -> void:
	_go("forest_edge")
	assert_str(_went[_went.size() - 1]).is_equal(FOREST)
	_go("deep_mid")
	assert_str(_went[_went.size() - 1]).is_equal(DEEP)
	_go("climb_out")
	assert_str(_went[_went.size() - 1]).is_equal(ShowcaseRoute.JOIN_SCENE)
	_go("hall")
	assert_str(_went[_went.size() - 1]).is_equal(FINALE)
	assert_int(FinaleRoom.start_checkpoint).is_equal(1)
	assert_bool(FinaleRoom.skip_beats).is_false()  # the entrance cutscene plays
	assert_bool(Showcase.begin_run).is_true()  # an ending goes to "END OF CHAPTER 1" and the title
	for n: int in [1, 2, 3]:
		_go("desire_%d" % n)
		assert_str(_went[_went.size() - 1]).is_equal(FINALE)
		assert_int(FinaleRoom.start_checkpoint).is_equal(n)
		assert_bool(FinaleRoom.skip_beats).is_true()


func test_an_ending_plays_the_dive_and_the_choice_from_a_take() -> void:
	_go("ending_kill")
	assert_bool(Bridge.playing).is_true()
	assert_str(str(Bridge.tape.get("name", ""))).is_equal("finale_end_kill")
	assert_int(int(Bridge.tape["finale_checkpoint"])).is_equal(3)
	assert_bool(bool(Bridge.tape["finale_spent"])).is_true()
	assert_bool((Bridge.tape["holds"] as Dictionary).has("attack_a")).is_true()
	Bridge.stop()
	_go("ending_spare")
	assert_bool((Bridge.tape["holds"] as Dictionary).has("grapple")).is_true()


func test_restart_loads_the_same_beat_again() -> void:
	_go("forest_shrine")
	assert_str(JumpTo.last).is_equal("forest_shrine")
	_went.clear()
	assert_bool(JumpTo.restart(get_tree())).is_true()
	assert_str(_went[_went.size() - 1]).is_equal(FOREST)
	assert_int(JumpTo.log.size()).is_equal(2)
	JumpTo.last = ""
	assert_bool(JumpTo.restart(get_tree())).is_false()


func test_an_unknown_beat_is_refused() -> void:
	assert_bool(JumpTo.go(get_tree(), "nowhere")).is_false()
	assert_str(JumpTo.last).is_equal("")


# ------------------------------------------------------------------ the Esc page: test mode only
func test_the_esc_menu_has_jump_to_only_in_test_mode() -> void:
	var m: PauseMenu = auto_free(PauseMenu.new()) as PauseMenu
	assert_array(m.item_ids()).is_equal(PauseMenu.ITEMS)  # a player's menu keeps its six
	assert_bool(JumpTo.available()).is_false()
	Loadout.test_mode = true
	var ids: Array[StringName] = m.item_ids()
	assert_int(ids.size()).is_equal(PauseMenu.ITEMS.size() + 1)
	assert_int(ids.find(&"jump")).is_equal(ids.find(&"cheats") + 1)
	Loadout.test_mode = false


func test_the_jump_page_lists_every_beat_then_restart_then_back() -> void:
	Loadout.test_mode = true
	var m: PauseMenu = auto_free(PauseMenu.new()) as PauseMenu
	m.show_menu(true)
	m._go(&"jump")
	var rows: Array[Dictionary] = m.rows()
	assert_int(rows.size()).is_equal(JumpTo.ids().size() + 2)
	assert_str(String(rows[0]["label"])).is_equal("HOME")
	assert_str(String(rows[rows.size() - 2]["id"])).is_equal("jump_restart")
	assert_str(String(rows[rows.size() - 1]["id"])).is_equal("back")
	m.back()
	assert_str(String(m.page)).is_equal("main")
	Loadout.test_mode = false


# ------------------------------------------------------------------ the placement in the Forest and the Deep
func _load(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	await _wait(3)


func test_a_forest_jump_puts_him_at_x_with_the_screens_behind_him_down() -> void:
	Kit.force_active = 1
	await _load(FOREST)
	var b: Dictionary = JumpTo.beat("forest_pit")
	JumpPlacer.place(_room, b)
	await _wait(3)
	assert_float(_room.hero.global_position.x).is_between(float(b["x"]) - 2.0, float(b["x"]) + 8.0)
	assert_bool(ForestRoom.killed.has("Chunk0:0")).is_true()
	assert_bool(ForestRoom.killed.has("Chunk3:0")).is_true()
	assert_bool(ForestRoom.killed.has("Chunk4:0")).override_failure_message("the screens AHEAD keep their enemies").is_false()
	assert_bool(_room.level.dash_taken).is_true()
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e.has_meta(&"forest_key"):
			assert_bool(ForestRoom.killed.has(String(e.get_meta(&"forest_key")))).override_failure_message("a put-down enemy stands: %s" % e.name).is_false()
	Kit.force_active = -1


func test_the_edge_beat_is_the_games_own_landing() -> void:
	Kit.force_active = 1
	await _load(FOREST)
	var x0: float = _room.hero.global_position.x
	JumpPlacer.place(_room, JumpTo.beat("forest_edge"))
	assert_float(_room.hero.global_position.x).is_equal(x0)
	Kit.force_active = -1


func test_a_deep_jump_opens_the_arenas_behind_him() -> void:
	Kit.force_active = 1
	await _load(DEEP)
	var b: Dictionary = JumpTo.beat("deep_mid")
	JumpPlacer.place(_room, b)
	await _wait(3)
	assert_float(_room.hero.global_position.x).is_between(float(b["x"]) - 2.0, float(b["x"]) + 8.0)
	var ci: int = JumpPlacer.chunk_index_at(_room, float(b["x"]))
	assert_int(ci).is_greater(0)
	var behind: int = 0
	for e: Dictionary in _room.encounters.encs:
		var idx: int = int(_room.encounters._chunk_index.get(String(e.get("chunk", "")), -1))
		if idx >= 0 and idx < ci:
			behind += 1
			assert_bool(bool(e["done"])).override_failure_message("%s behind him is not done" % e.get("id", "")).is_true()
	assert_int(behind).is_greater(0)
	Kit.force_active = -1


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame"]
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


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu", &"r61_route"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
