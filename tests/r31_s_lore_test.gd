extends GdUnitTestSuite
## Run 31 S (GG note 6): lore objects. A "LoreSpot_*" node in the room is read with Q: its found lines in order over it. A trigger marker
## says its line once as he passes. F2 STORY > R31 LORE OFF = none.

var _room: Node2D = null
var _w: Lore = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Story.headless_on = true
	Story.register_f2()
	Lore.reset_for_test()
	StoryLines.reload()
	# Run 59 flip helper: a line an earlier suite left on the root (r31_s_leaves_test's mono_cot, its speaker freed, no longer `current`) still
	# ticks for its hold; with STORY > R59 TALK KEY ON (the default since Run 59) a line on screen owns every Q press, so it ate this suite's
	# read. Cleared here (Run 21 lesson 4: a test that reads a whole-tree thing clears it in before_test).
	for n: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		n.free()
	StoryLines.current = null
	InputSampler.r59f_line_f = -1000
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if StoryLines.current != null and is_instance_valid(StoryLines.current):
		StoryLines.current.free()
	StoryLines.current = null
	if is_instance_valid(_w):
		_w.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_room = null
	Lore.reset_for_test()
	Story.headless_on = false
	F2Tunables.end_test()


func _setup(spot_name: String, dx: float) -> Hero:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(200, MoveKit.FLOOR_Y), "crisp")
	_hero = hero
	_room = hero.get_parent() as Node2D
	var m: Marker2D = Marker2D.new()
	m.name = spot_name
	_room.add_child(m)
	m.global_position = Vector2(200.0 + dx, MoveKit.FLOOR_Y)
	Lore.scene_override = _room
	_w = Lore.new()
	get_tree().root.add_child(_w)
	return hero


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		if StoryLines.busy() and StoryLines.typed():
			StoryLines.skip()


func test_every_spot_has_one_to_three_lines_that_exist() -> void:
	var spots: Dictionary = Lore.data().get("spots", {}) as Dictionary
	assert_int(spots.size()).is_between(5, 9)
	for k: Variant in spots:
		var ls: Array = spots[k] as Array
		assert_int(ls.size()).override_failure_message(str(k)).is_between(1, 3)
		for id: Variant in ls:
			assert_str(StoryLines.text(str(id))).override_failure_message(str(id)).is_not_empty()


func test_q_reads_the_object_in_order() -> void:
	await _setup("LoreSpot_grave", 10.0)
	await _ticks(30)
	Input.action_press(&"interact")
	await _ticks(2)
	Input.action_release(&"interact")
	await _ticks(400)
	assert_array(Lore.read).is_equal(["lore_grave_1", "lore_grave_2"])


func test_a_trigger_says_its_line_once() -> void:
	var hero: Hero = await _setup("RiverIntoRoots", 8.0)
	await _ticks(60)
	assert_array(Lore.triggered).is_equal(["RiverIntoRoots"])
	assert_object(hero).is_not_null()


func test_off_reads_nothing() -> void:
	F2Tunables.set_value(Lore.F2_ROW, false)
	await _setup("LoreSpot_grave", 10.0)
	await _ticks(30)
	Input.action_press(&"interact")
	await _ticks(2)
	Input.action_release(&"interact")
	await _ticks(60)
	assert_array(Lore.read).is_empty()


## Run 31 S (head 2 stills: still_cost ran off both edges): a shot's one-row line fits the screen.
func test_every_shot_line_fits_one_row() -> void:
	for k: Variant in StoryLines.lines():
		var r: Dictionary = StoryLines.lines()[k] as Dictionary
		if str(r.get("who", "")) != "still":
			continue
		assert_int(UiStyle.width(str(r.get("text", "")))).override_failure_message("%s is too wide for one row" % k).is_less_equal(624)


## Run 31 S: two Talks in one room (the room's residents and the lore): only the nearer spot's cap shows.
func test_two_talks_show_one_cap() -> void:
	var hero: Hero = await _setup("LoreSpot_grave", 20.0)
	var other: Talk = Talk.attach(_room, hero, func(_id: String, _n: Node2D) -> void: pass)
	var near: Node2D = Node2D.new()
	_room.add_child(near)
	near.global_position = hero.global_position + Vector2(6.0, 0.0)
	var ls: Array[String] = ["town_v1"]
	other.add(near, ls)
	await _ticks(30)
	var lore_talk: Talk = _room.get_node_or_null(^"LoreTalk") as Talk
	assert_object(lore_talk).is_not_null()
	assert_bool(lore_talk._outranked()).is_true()
	assert_bool(other._outranked()).is_false()


## Run 31 S (main's BEGIN walk: 465 "cast a freed object" at forest:s5): a spot whose node a streamed chunk frees is skipped and pruned.
func test_a_freed_spot_is_skipped_and_pruned() -> void:
	var hero: Hero = await _setup("LoreSpot_grave", 10.0)
	var t: Talk = Talk.attach(_room, hero, func(_id: String, _n: Node2D) -> void: pass)
	var gone: Node2D = Node2D.new()
	_room.add_child(gone)
	gone.global_position = hero.global_position
	var ls: Array[String] = ["town_v1"]
	t.add(gone, ls)
	gone.free()
	assert_bool(t.nearest().is_empty()).is_true()
	assert_int(t.spots.size()).is_equal(0)
	await _ticks(5)
	assert_float(t.nearest_d()).is_equal(INF)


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
