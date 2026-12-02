extends GdUnitTestSuite
## Run 31 S (GG note 2): Seren keeps a short lead (never parked at the screen's edge) and leaves through the door or off screen.
## (Setup from r31_s_leaves_lesson_test.) Run 31 S (GG note 1): movement taught in the home's first 30 s. Control the moment the ink clears, the MOVE caps by his feet within
## 10 s, gone once he walks; JUMP by his feet at the chest, gone once he jumps; the whisper and Seren wait for both. OFF = Run 30.

const HOME: String = "res://rooms/story/home28.tscn"

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Kit.reset_for_test()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r31_s_leaves.cfg"
	Chain.chain_path = "user://tests/r31_s_leaves_chain.cfg"
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	FootCaps.enabled = true
	F2Tunables.set_value(&"r31_places", true)
	FootCaps.reset_for_test()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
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


func test_a_lead_never_runs_past_the_lead_distance() -> void:
	var hero: Hero = await _open()
	var c: Node2D = _room.get(&"corvin") as Node2D
	c.global_position.x = hero.global_position.x + 10.0
	_room.call(&"lead_to", c, hero.global_position.x + 600.0, 240, 1.25)
	await _ticks(240)
	assert_float(c.global_position.x - hero.global_position.x).is_less_equal(StoryScene.LEAD_PX + 2.0)
	assert_float(c.global_position.x - hero.global_position.x).is_greater(StoryScene.LEAD_PX - 4.0)


func test_exit_through_the_door_hides_her() -> void:
	await _open()
	var c: Node2D = _room.get(&"corvin") as Node2D
	await _room.call(&"exit_npc", c, c.global_position.x + 12.0, 120, 1.2)
	assert_bool(c.visible).is_false()


func test_off_walks_and_waits_as_run30() -> void:
	F2Tunables.set_value(StoryScene.F2_LEAVES, false)
	var hero: Hero = await _open()
	var c: Node2D = _room.get(&"corvin") as Node2D
	c.global_position.x = hero.global_position.x + 10.0
	await _room.call(&"lead_to", c, hero.global_position.x + 300.0, 400, 1.25)
	assert_float(c.global_position.x - hero.global_position.x).is_greater(250.0)


func test_a_voice_from_above_sits_at_the_top_with_a_mark() -> void:
	var hero: Hero = await _open()
	var l: StoryLines = StoryLines.say("forest_seren", hero)
	assert_object(l).is_not_null()
	await _ticks(4)
	assert_bool(l.from_above).is_true()
	assert_int(l.off_side).is_equal(2)
	assert_float(l.box.position.y).is_less_equal(48.0)  # Run 34 lead: high, but under the HUD and the area title (was <= 14: it sat on them)
	l.free()
	StoryLines.current = null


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
