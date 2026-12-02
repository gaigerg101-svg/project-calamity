extends GdUnitTestSuite
## Run 57 lane S: the hooks for the partner's words (game/story/story_hook.gd, data/story/hooks.json, docs/goal57/HOOKS.md). A hook is an
## EMPTY, named line key: each is called at its moment (one case per place: the Snow's four rooms, every boss's death through BossDeath);
## with no words it adds no node and says nothing; a text injected here is said through the existing line system and is gone after; never in
## the finale. No row reads them (a hook with no words is a no-op on both sides); the rows they live beside are pinned OFF here.

const SNOW: Dictionary = {"res://rooms/snow/trail.tscn": "hook_snow_arrival", "res://rooms/snow/falls.tscn": "hook_snow_falls",
		"res://rooms/snow/ridge.tscn": "hook_snow_ridge", "res://rooms/snow/mountain.tscn": "hook_snow_mountain"}

var _nodes: Array[Node] = []
var _injected: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	for r: StringName in R57Scope.ROWS:
		F2Tunables.set_value(r, false)
	F2Tunables.set_value(R57Scope.ROW_LINES, false)
	R55Scope.force = 0
	StoryHook.reset()
	StoryLines.skip()
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	for k: String in _injected:
		StoryLines.lines().erase(k)
	_injected.clear()
	StoryLines.skip()
	BossDeath.release_all()
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	R55Scope.force = 0
	StoryHook.reset()
	F2Tunables.end_test()


func _count(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children():
		c += _count(ch)
	return c


func _speaker() -> Node2D:
	var s: Node2D = Node2D.new()
	s.name = "R57HookSpeaker"
	s.position = Vector2(320.0, 300.0)
	get_tree().root.add_child(s)
	_nodes.append(s)
	return s


func test_every_hook_is_an_empty_named_line_key() -> void:
	var ks: Array[String] = StoryHook.keys()
	assert_int(ks.size()).override_failure_message("the hooks file lists the places").is_greater_equal(8)
	for k: String in ks:
		assert_bool(k.begins_with("hook_")).override_failure_message("%s: a hook key starts hook_" % k).is_true()
		assert_str(StoryLines.text(k)).override_failure_message("%s: no words are written this run" % k).is_empty()
		for f: String in ["where", "kind", "called_by"]:
			assert_bool(StoryHook.spec(StringName(k)).has(f)).override_failure_message("%s: %s" % [k, f]).is_true()


func test_a_hook_with_no_words_says_nothing_and_adds_no_node() -> void:
	var s: Node2D = _speaker()
	await get_tree().physics_frame
	var before: int = _count(get_tree().root)
	assert_bool(StoryHook.fire(&"hook_snow_falls", s)).is_false()
	await get_tree().physics_frame
	assert_int(_count(get_tree().root)).override_failure_message("a hook with no words added a node").is_equal(before)
	assert_array(StoryHook.log).contains(["hook_snow_falls"])
	assert_bool(StoryLines.busy()).is_false()


func test_an_injected_text_is_said_through_the_line_system_and_gone_after() -> void:
	var s: Node2D = _speaker()
	StoryLines.lines()["hook_snow_ridge"] = {"who": "mono", "text": "Test words only.", "s": 1.0}
	_injected.append("hook_snow_ridge")
	assert_bool(StoryHook.fire(&"hook_snow_ridge", s)).override_failure_message("the line is said").is_true()
	assert_bool(StoryLines.busy()).is_true()
	assert_str(StoryLines.current.full).is_equal("Test words only.")
	assert_array(StoryHook.log).contains(["hook_snow_ridge", "hook_snow_ridge:said"])
	assert_bool(StoryHook.fire(&"hook_snow_ridge", s)).override_failure_message("once a run").is_false()
	StoryLines.lines().erase("hook_snow_ridge")
	_injected.clear()
	StoryLines.skip()
	for i: int in 4:
		await get_tree().physics_frame
	assert_bool(StoryLines.busy()).override_failure_message("the line is gone after").is_false()
	assert_str(StoryLines.text("hook_snow_ridge")).is_empty()


func test_never_in_the_finale() -> void:
	var s: Node2D = _speaker()
	StoryLines.lines()["hook_snow_mountain"] = {"who": "mono", "text": "Test words only.", "s": 1.0}
	_injected.append("hook_snow_mountain")
	R55Scope.force = 4
	assert_bool(R57Scope.finale()).is_true()
	assert_bool(StoryHook.fire(&"hook_snow_mountain", s)).is_false()
	assert_bool(StoryLines.busy()).is_false()
	assert_bool(StoryHook.log.has("hook_snow_mountain")).is_false()


func test_every_boss_death_calls_its_hook() -> void:
	var b: Node2D = _speaker()
	BossDeath.begin(b, &"rimefang", null)
	assert_array(StoryHook.log).contains(["hook_death_rimefang"])
	BossDeath.begin(b, &"warden_eye", null)
	assert_array(StoryHook.log).contains(["hook_death_warden_eye"])


func test_each_snow_room_calls_its_hook_a_moment_after_he_arrives() -> void:
	for path: String in SNOW:
		StoryHook.reset()
		var room: Node = (load(path) as PackedScene).instantiate()
		get_tree().root.add_child(room)
		_nodes.append(room)
		for i: int in 110:
			await get_tree().physics_frame
		assert_array(StoryHook.log).override_failure_message("%s: %s" % [path, StoryHook.log]).contains([String(SNOW[path])])
		room.free()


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
