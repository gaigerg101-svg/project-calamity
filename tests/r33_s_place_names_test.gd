extends GdUnitTestSuite
## Run 33 S, class note 22: the first time he enters a place its name stands at the top for 2.5 s (data/story/places.json), once a game.

const WANT: Array[String] = ["town", "road", "ichor_forest", "deep_forest", "sapheart", "cairnspire", "hall"]

var _room: Node = null
var _cs0: Node = null


func before_test() -> void:
	PlaceNames.reset_for_test()
	PlaceNames.seen_path = "user://tests/r33_places_seen.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	PlaceNames.watch_always = true
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	var w: Node = get_tree().root.get_node_or_null(NodePath(PlaceNames.WATCH_NAME))
	if w != null:
		w.free()
	if is_instance_valid(_room):
		if get_tree().current_scene == _room:
			get_tree().current_scene = _cs0
		_room.free()
	PlaceNames.reset_for_test()
	PlaceNames.seen_path = "user://places_seen.cfg"


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_every_place_has_a_name_and_a_real_scene() -> void:
	var ids: Array[String] = []
	for p: Variant in PlaceNames.places():
		var d: Dictionary = p as Dictionary
		ids.append(String(d["id"]))
		assert_str(String(d.get("name", ""))).is_not_empty()
		for sp: Variant in (d["scenes"] as Array):
			assert_bool(ResourceLoader.exists(String(sp))).override_failure_message("missing scene %s" % sp).is_true()
	assert_array(ids).is_equal(WANT)
	assert_str(FileAccess.get_file_as_string(PlaceNames.DATA)).contains("DRAFT for Alex")


func test_the_fade_is_opaque_palette_steps_and_lasts_2_5_s() -> void:
	assert_int(PlaceNames.SHOW_F).is_equal(150)
	for t: int in PlaceNames.SHOW_F:
		assert_float(PlaceNames.colour_at(t).a).is_equal(1.0)
	assert_object(PlaceNames.colour_at(75)).is_equal(UiStyle.CREAM)
	assert_float(PlaceNames.colour_at(PlaceNames.SHOW_F).a).is_equal(0.0)


func test_first_entry_shows_once() -> void:
	PlaceNames.begin(get_tree())
	await _ticks(2)
	_cs0 = get_tree().current_scene
	_room = Node2D.new()
	_room.scene_file_path = "res://rooms/story/road.tscn"
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room
	await _ticks(PlaceNames.DELAY_F + 3)
	assert_array(PlaceNames.shown).is_equal(["road"])
	assert_object(_room.find_child("PlaceName", true, false)).is_not_null()
	assert_bool(PlaceNames.seen("road")).is_true()
	var again: Node2D = Node2D.new()  # back into the road: no second banner
	again.scene_file_path = "res://rooms/story/road.tscn"
	get_tree().root.add_child(again)
	get_tree().current_scene = again
	await _ticks(PlaceNames.DELAY_F + 3)
	get_tree().current_scene = _room
	again.free()
	assert_array(PlaceNames.shown).is_equal(["road"])


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_titles"]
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
