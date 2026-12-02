extends GdUnitTestSuite
## Run 58 F (FEEL > R58 FLOW, `r58_flow`, read through R58Scope.flow()): the retry timer, the skip prompt and the Cairnspire card's hold-skip,
## each pinned ON and OFF (the OFF side is Run 57 exactly). Death to control and the entrance after a death are measured in game by
## tools/r58f/death_probe.py (docs/goal58/FLOW.md): Beats refuses scenes headless, so a suite cannot play an entrance.

const CARD: String = "res://rooms/forest/cairnspire_card.tscn"

var _card: Node = null
var _seen: Array[String] = []
var _scene: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	R58Scope.register_f2()
	SkipHold.reset_for_test()
	SkipHold.r58f_reset()
	_seen.clear()
	ForestRoute.scene_handler = func(p: String) -> void: _seen.append(p)
	ShowcaseRoute.card_then_hall = false
	Kit.force_active = 1
	Kit.reset_story()  # the card's _ready unlocks the rest of the kit: a story kit of the test's own, left after
	R58Flow.reset_for_test()
	_r61_pin_rows()  # Run 61 flip proof
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	_r61_unpin_rows()  # Run 61 flip proof
	for a: StringName in [&"jump", &"pause", &"attack_a"]:
		Input.action_release(a)
	if _card != null and is_instance_valid(_card):
		_card.free()
	_card = null
	ForestRoute.scene_handler = Callable()
	ShowcaseRoute.card_then_hall = false
	SkipHold.reset_for_test()
	SkipHold.r58f_reset()
	R58Flow.reset_for_test()
	if _scene != null and is_instance_valid(_scene):
		if get_tree().current_scene == _scene:
			get_tree().current_scene = null
		_scene.free()
	_scene = null
	var plate: Node = get_tree().root.get_node_or_null(NodePath(R58Flow.HINT_NAME))
	if plate != null:
		plate.free()
	Kit.force_active = -1
	Kit.leave()
	var mark: Node = get_tree().root.get_node_or_null(NodePath(SkipHold.MARK_NAME))
	if mark != null:
		mark.free()
	F2Tunables.end_test()


## A current scene of the test's own (a suite has none): the spot key reads its path.
func _fake_scene() -> void:
	var n: Node2D = Node2D.new()
	n.name = "R58FFakeScene"
	n.scene_file_path = "res://rooms/r58f_probe_spot.tscn"
	get_tree().root.add_child(n)
	get_tree().current_scene = n
	_scene = n


func _flow(on: bool) -> void:
	F2Tunables.set_value(R58Scope.ROW_FLOW, on)
	assert_bool(R58Scope.flow()).is_equal(on)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_boss_retry_waits_60_ticks_with_the_row_on_and_110_with_it_off() -> void:
	_flow(true)
	assert_int(R58Flow.restart_f(110)).is_equal(60)
	assert_bool(R58Flow.retry_skips()).is_true()
	_flow(false)
	assert_int(R58Flow.restart_f(110)).is_equal(110)
	assert_bool(R58Flow.retry_skips()).is_false()


func test_an_offered_scene_shows_its_prompt_after_45_ticks_and_hides_when_the_offers_stop() -> void:
	_flow(true)
	for i: int in SkipHold.R58F_SHOW_AFTER_F - 1:
		SkipHold.offer()
		await get_tree().physics_frame
	assert_bool(SkipHold.r58f_showing()).is_false()
	SkipHold.offer()
	assert_bool(SkipHold.r58f_showing()).is_true()
	await _ticks(4)
	assert_bool(SkipHold.r58f_showing()).is_false()


func _new_card() -> Node:
	_card = (load(CARD) as PackedScene).instantiate()
	get_tree().root.add_child(_card)
	return _card


func test_with_the_row_on_holding_jump_skips_the_card_before_its_first_second_and_the_prompt_shows() -> void:
	_flow(true)
	var c: Node = _new_card()
	await _ticks(14)
	Input.action_press(&"jump")
	await _ticks(SkipHold.HOLD_F + 2)
	assert_bool(bool(c.get(&"done"))).is_true()
	assert_int(int(c.get(&"f"))).is_less(60)  # Run 57: no key counted before tick 60
	assert_int(SkipHold.r58f_offered).is_greater(0)
	assert_bool(_seen.is_empty()).is_false()  # with a scene handler the card hands on at once (after_card)


func test_with_the_row_on_a_card_left_alone_shows_the_hold_prompt() -> void:
	_flow(true)
	_new_card()
	await _ticks(12 + SkipHold.R58F_SHOW_AFTER_F + 4)
	assert_bool(SkipHold.r58f_showing()).is_true()
	assert_object(get_tree().root.get_node_or_null(NodePath(SkipHold.MARK_NAME))).is_not_null()


func test_with_the_row_off_the_card_is_run_57s_no_hold_skip_no_offer() -> void:
	_flow(false)
	var c: Node = _new_card()
	await _ticks(14)
	Input.action_press(&"jump")
	await _ticks(SkipHold.HOLD_F + 2)
	assert_bool(bool(c.get(&"done"))).is_false()
	assert_int(SkipHold.r58f_offered).is_equal(0)
	assert_object(get_tree().root.get_node_or_null(NodePath(SkipHold.MARK_NAME))).is_null()


func test_with_the_row_on_the_third_death_on_one_spot_offers_the_hint_plate_when_he_is_back() -> void:
	_flow(true)
	Kit.unlock(&"parry")
	Kit.unlock(&"dash")
	var at: Vector2 = Vector2(300.0, 300.0)
	var pairs: Array = R58Flow.hint_pairs()
	assert_int(pairs.size()).is_equal(2)
	assert_str(String((pairs[0] as Array)[1])).is_equal("PARRY")
	assert_str(String((pairs[1] as Array)[1])).is_equal("DASH")
	_fake_scene()
	for i: int in 2:
		R58Flow.on_death(get_tree(), at + Vector2(float(i) * 10.0, 0.0))
		R58Flow.on_back(get_tree())
	await _ticks(2)
	assert_object(get_tree().root.get_node_or_null(NodePath(R58Flow.HINT_NAME))).is_null()
	R58Flow.on_death(get_tree(), at)
	R58Flow.on_back(get_tree())
	await _ticks(2)
	assert_object(get_tree().root.get_node_or_null(NodePath(R58Flow.HINT_NAME))).is_not_null()
	R58Flow.on_death(get_tree(), at + Vector2(R58Flow.SPOT_PX * 3.0, 0.0))  # another spot: its own count
	assert_int(int(R58Flow.deaths.size())).is_equal(2)


func test_with_the_row_off_no_death_is_counted_and_no_plate_shows() -> void:
	_flow(false)
	Kit.unlock(&"parry")
	_fake_scene()
	for i: int in 4:
		R58Flow.on_death(get_tree(), Vector2(300.0, 300.0))
		R58Flow.on_back(get_tree())
	await _ticks(2)
	assert_int(R58Flow.deaths.size()).is_equal(0)
	assert_object(get_tree().root.get_node_or_null(NodePath(R58Flow.HINT_NAME))).is_null()


func _quit_presses(on: bool) -> Array[String]:
	_flow(on)
	var got: Array[String] = []
	var pm: PauseMenu = PauseMenu.new()
	get_tree().root.add_child(pm)
	pm.quit_handler = func() -> void: got.append("quit")
	pm.show_menu(true)
	pm._run(&"quit")
	got.append("after one:" + pm.warning)
	pm._run(&"quit")
	pm.show_menu(false)
	pm.free()
	return got


func test_with_the_row_on_quit_asks_once_then_closes() -> void:
	var got: Array[String] = _quit_presses(true)
	assert_array(got).is_equal(["after one:" + PauseMenu.R58F_QUIT_ASK, "quit"])


func test_with_the_row_off_quit_closes_on_one_press() -> void:
	var got: Array[String] = _quit_presses(false)
	assert_array(got).is_equal(["quit", "after one:", "quit"])


func _line_cap(on: bool) -> Array[bool]:
	_flow(on)
	Story.headless_on = true
	Story.register_f2()
	var room: Node2D = Node2D.new()
	get_tree().root.add_child(room)
	var sp: Node2D = Node2D.new()
	room.add_child(sp)
	sp.global_position = Vector2(320.0, 300.0)
	var l: StoryLines = StoryLines.say("home_seren_2", sp)
	var out: Array[bool] = []
	assert_object(l).is_not_null()
	for i: int in 400:
		await get_tree().physics_frame
		if l.shown >= l.full.length():
			break
	out.append(l.r58f_cap_on())  # just typed: not yet (a reader's moment first)
	for i: int in StoryLines.R58F_CAP_AFTER_F + 1:
		await get_tree().physics_frame
	out.append(l.r58f_cap_on())
	l.queue_free()
	room.free()
	StoryLines.current = null
	Story.headless_on = false
	return out


func test_with_the_row_on_a_typed_line_shows_the_skip_key_cap_after_a_moment() -> void:
	var got: Array[bool] = await _line_cap(true)
	assert_array(got).is_equal([false, true])


func test_with_the_row_off_a_line_shows_no_cap() -> void:
	var got: Array[bool] = await _line_cap(false)
	assert_array(got).is_equal([false, false])


func test_with_the_row_on_the_area_title_types_in_and_out_by_whole_letters() -> void:
	_flow(true)
	var b: PlaceNames.Banner = PlaceNames.Banner.new()
	b.text = "ICHOR FOREST"
	var n: int = b.text.length()
	b.t = 0
	assert_int(b.r58f_letters()).is_equal(0)
	b.t = 2 * 5
	assert_int(b.r58f_letters()).is_equal(5)
	b.t = 60
	assert_int(b.r58f_letters()).is_equal(n)
	b.t = PlaceNames.SHOW_F - 1
	assert_int(b.r58f_letters()).is_equal(1)
	b.free()


func test_with_the_row_off_the_area_title_keeps_its_palette_fade() -> void:
	_flow(false)
	assert_object(PlaceNames.colour_at(0)).is_equal(UiStyle.DUSK)
	assert_object(PlaceNames.colour_at(60)).is_equal(UiStyle.CREAM)


func _story_card_done_after_hold(on: bool) -> Array:
	_flow(on)
	Story.register_f2()
	var c: Node = (load("res://rooms/story/card.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(c)
	await _ticks(14)
	Input.action_press(&"jump")
	await _ticks(SkipHold.HOLD_F + 2)
	var out: Array = [bool(c.get(&"done")), int(c.get(&"f"))]
	Input.action_release(&"jump")
	for n: Node in get_tree().root.get_children():
		if n is StoryInk:
			n.free()
	c.free()
	return out


func test_with_the_row_on_holding_jump_skips_the_story_card_in_its_first_second() -> void:
	var got: Array = await _story_card_done_after_hold(true)
	assert_bool(bool(got[0])).is_true()
	assert_int(int(got[1])).is_less(60)


func test_with_the_row_off_the_story_card_keeps_run_57s_late_key() -> void:
	var got: Array = await _story_card_done_after_hold(false)
	assert_bool(bool(got[0])).is_false()


func _menu_ids(on: bool, test_mode: bool) -> Array[StringName]:
	_flow(on)
	var was: bool = Loadout.test_mode
	Loadout.test_mode = test_mode
	var pm: PauseMenu = PauseMenu.new()
	get_tree().root.add_child(pm)
	var ids: Array[StringName] = pm.item_ids()
	var tall: float = pm.panel().size.y
	pm.free()
	Loadout.test_mode = was
	ids.append(StringName(str(tall)))
	return ids


func test_with_the_row_on_a_players_menu_has_no_developer_rows_and_test_mode_brings_them_back() -> void:
	var player: Array[StringName] = _menu_ids(true, false)
	for id: StringName in PauseMenu.R58F_DEV_ITEMS:
		assert_bool(player.has(id)).override_failure_message(String(id)).is_false()
	assert_bool(player.has(&"quit")).is_true()
	assert_bool(player.has(&"resume")).is_true()
	var dev: Array[StringName] = _menu_ids(true, true)
	assert_bool(dev.has(&"cheats")).is_true()
	assert_bool(dev.has(&"lab")).is_true()
	assert_float(float(String(player[player.size() - 1]))).is_less(float(String(dev[dev.size() - 1])))  # the panel is shorter by the hidden rows


func test_with_the_row_off_the_menu_keeps_cheats_and_to_lab() -> void:
	var ids: Array[StringName] = _menu_ids(false, false)
	assert_bool(ids.has(&"cheats")).is_true()
	assert_bool(ids.has(&"lab")).is_true()


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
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
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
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
