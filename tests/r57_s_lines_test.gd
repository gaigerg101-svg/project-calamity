extends GdUnitTestSuite
## Run 57 lane S (STORY > R57 WASTELAND LINES, row r57_lines, R57Scope.lines(); OFF by default): the Wasteland's eight written lines
## (data/story/wasteland.json, wl_*) said on place44 where each belongs (game/story/r57_wasteland_lines.gd). Row ON: the node is there and
## each line is said once as he passes its spot (her tracks only when Rimefang was spared); row OFF: no node, nothing said. Pins both rows
## it reads (r57_lines, and r57_no_fall / r57_boss OFF) on each side.

const PLACE44: String = "res://rooms/wasteland/place44.tscn"

var _room: Node = null
var _spared_was: StringName = &""


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	for r: StringName in R57Scope.ROWS:
		F2Tunables.set_value(r, false)
	R55Scope.force = 0
	_spared_was = Rimefang.result_memory
	R57WastelandLines.reset()
	StoryLines.said.clear()
	StoryLines.skip()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Rimefang.result_memory = _spared_was
	R57WastelandLines.reset()
	StoryLines.said.clear()
	StoryLines.skip()
	R55Scope.force = 0
	F2Tunables.end_test()


func _open(on: bool) -> Hero:
	F2Tunables.set_value(R57Scope.ROW_LINES, on)
	_room = (load(PLACE44) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room.get(&"hero") as Hero


func _pass(hero: Hero, x: float, rising: bool = false) -> void:
	for i: int in 8:
		hero.global_position = Vector2(x + 2.0, hero.global_position.y)
		if rising:
			hero.velocity = Vector2(0.0, -200.0)
		await get_tree().physics_frame
		if StoryLines.busy():
			StoryLines.skip()


func test_the_row_on_says_each_written_line_at_its_spot() -> void:
	Rimefang.result_memory = &"spared"
	var hero: Hero = await _open(true)
	var n: R57WastelandLines = _room.get_node_or_null(^"R57WastelandLines") as R57WastelandLines
	assert_object(n).override_failure_message("the lines' node with the row ON").is_not_null()
	for s: Dictionary in R57WastelandLines.SPOTS:
		await _pass(hero, float(s["x"]), bool(s.get("rising", false)))
	assert_array(n.said).contains_exactly(["wl_arrive", "wl_flask", "wl_flask_d", "wl_cloak", "wl_prints", "wl_pipe_d", "wl_salute", "wl_rail"])
	for id: String in n.said:
		assert_str(StoryLines.text(id)).override_failure_message("%s is a written line (no new words)" % id).is_not_empty()
	assert_array(StoryLines.said).contains(["wl_arrive", "wl_pipe_d", "wl_salute", "wl_rail"])


func test_once_a_run_a_second_visit_says_nothing_again() -> void:
	var hero: Hero = await _open(true)
	await _pass(hero, 8162.0)
	assert_array(R57WastelandLines.said_run).contains(["wl_pipe_d"])
	_room.free()
	StoryLines.said.clear()
	hero = await _open(true)
	await _pass(hero, 8162.0)
	assert_bool(StoryLines.said.has("wl_pipe_d")).override_failure_message("said again on the second visit").is_false()


func test_never_in_the_eyes_arena() -> void:
	F2Tunables.set_value(R57Scope.ROW_LINES, true)
	_room = (load(R57Scope.EYE_SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_object(_room.get_node_or_null(^"R57WastelandLines")).override_failure_message("the Eye's arena is a WastelandRoom too: no lines there").is_null()


func test_her_tracks_only_when_rimefang_was_spared() -> void:
	Rimefang.result_memory = &"killed"
	var hero: Hero = await _open(true)
	await _pass(hero, 3260.0)
	assert_bool(StoryLines.said.has("wl_prints")).override_failure_message("killed: no tracks").is_false()


func test_the_row_off_adds_nothing_and_says_nothing() -> void:
	Rimefang.result_memory = &"spared"
	var hero: Hero = await _open(false)
	assert_object(_room.get_node_or_null(^"R57WastelandLines")).is_null()
	await _pass(hero, 262.0)
	await _pass(hero, 8162.0)
	for id: String in ["wl_arrive", "wl_flask", "wl_pipe_d"]:
		assert_bool(StoryLines.said.has(id)).override_failure_message("OFF said %s" % id).is_false()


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
