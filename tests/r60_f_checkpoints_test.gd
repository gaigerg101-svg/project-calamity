extends GdUnitTestSuite
## Run 60 F (U2, STORY > R60 CHECKPOINTS, R60Scope.checkpoints()): CONTINUE everywhere. Pins r60_checkpoints ON and OFF in every case.
## A quit at any second after NEW GAME and CONTINUE returns to the start of the last story step, yard lesson (by its room id, only forward)
## or whitelisted place (the Forest, the Deep Forest, the Snow's places, the Wasteland's place: never a boss arena, a join or the card);
## Cairnspire's and the finale's own steps are never overwritten; nothing is re-saved later (the mark stands); a Run 59 save loads as before,
## an unknown step is said, a broken file is no save. The file is Chain.chain_path at user://tests/ (never the player's).

const PATH: String = "user://tests/r60f_chain.cfg"

var _path_was: String = ""
var _active_was: bool = false
var _story_went: Array[String] = []
var _chain_went: Array[String] = []
var _forest_went: Array[String] = []
var _snow_went: Array[String] = []
var _headless_was: bool = false


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	_headless_was = Story.headless_on
	Story.headless_on = true  # the story as a player has it (route 28 / 30, the R58 yard): Story.on() is false headless otherwise
	_path_was = Chain.chain_path
	_active_was = Chain.active
	Chain.chain_path = PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	_rm()
	Chain.active = true
	_story_went.clear()
	_chain_went.clear()
	_forest_went.clear()
	_snow_went.clear()
	Story.scene_handler = func(p: String) -> void: _story_went.append(p)
	Chain.scene_handler = func(p: String) -> void: _chain_went.append(p)
	ForestRoute.scene_handler = func(p: String) -> void: _forest_went.append(p)
	SnowRoom.scene_handler = func(p: String) -> void: _snow_went.append(p)
	SnowRoom.entry = Vector2.INF
	WastelandRoom.entry = Vector2.INF
	R60Checkpoint.log.clear()
	R60Checkpoint.take_start_lesson()


func after_test() -> void:
	_rm()
	Chain.chain_path = _path_was
	Chain.active = _active_was
	Story.scene_handler = Callable()
	Chain.scene_handler = Callable()
	ForestRoute.scene_handler = Callable()
	SnowRoom.scene_handler = Callable()
	SnowRoom.entry = Vector2.INF
	WastelandRoom.entry = Vector2.INF
	Story.skip_chapter_card = false
	Story.start_step = &""
	Story.reset_for_test()
	Story.headless_on = _headless_was
	R60Checkpoint.take_start_lesson()
	for n: String in ["LoreWatch", "StoryWatch", "PlaceNamesWatch"]:
		var w: Node = get_tree().root.get_node_or_null(NodePath(n))
		if w != null:
			w.free()
	F2Tunables.end_test()


func _rm() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func _row(on: bool) -> void:
	F2Tunables.set_value(R60Scope.ROW_CHECKPOINTS, on)
	assert_bool(R60Scope.checkpoints()).is_equal(on)


func _step() -> String:
	return String(Chain.load_checkpoint().get("step", ""))


func test_every_story_step_is_a_continue_point() -> void:
	_row(true)
	var steps: Array[StringName] = Story.steps()
	assert_int(steps.size()).is_greater(2)
	for id: StringName in steps:
		_rm()
		Story.go(null, id)
		var cp: Dictionary = Chain.load_checkpoint()
		assert_str(String(cp.get("step", ""))).override_failure_message("story step %s not saved" % id).is_equal(R60Checkpoint.STEP_STORY)
		assert_str(String(cp.get("story", ""))).is_equal(String(id))
		assert_int(R60Checkpoint.version_of(cp)).is_equal(R60Checkpoint.VERSION)
		_story_went.clear()
		assert_bool(R60Checkpoint.continue_from(null, cp)).is_true()
		assert_array(_story_went).override_failure_message("CONTINUE from %s went to %s" % [id, str(_story_went)]).contains([Story.scene_path(id)])


func test_a_lesson_comes_back_by_its_room_id_and_only_forward() -> void:
	_row(true)
	Story.go(null, &"training")
	R60Checkpoint.mark_lesson("move", 0)
	R60Checkpoint.mark_lesson("dash", 6)
	R60Checkpoint.mark_lesson("jump", 1)  # a walk back through an open gate never rewinds the save
	R60Checkpoint.mark_story(&"training")  # CONTINUE's own Story.go(training) keeps the lesson
	var cp: Dictionary = Chain.load_checkpoint()
	assert_str(String(cp.get("step", ""))).is_equal(R60Checkpoint.STEP_LESSON)
	assert_str(String(cp.get("lesson", ""))).is_equal("dash")
	_story_went.clear()
	assert_bool(R60Checkpoint.continue_from(null, cp)).is_true()
	assert_array(_story_went).contains([Story.scene_path(&"training")])
	assert_str(R60Checkpoint.take_start_lesson()).is_equal("dash")
	assert_str(R60Checkpoint.take_start_lesson()).is_equal("")  # read once


func test_whitelisted_places_are_continue_points() -> void:
	_row(true)
	var places: Array[String] = [ForestRoute.SCENE, DeepForest.SCENE, SnowPass.FIRST, "res://rooms/snow/ridge.tscn", "res://rooms/snow/falls.tscn",
		"res://rooms/snow/mountain.tscn", WastelandRoom.PLACE44_SCENE, WastelandRoom.PLACE_SCENE]
	for p: String in places:
		_rm()
		ForestRoute._go(null, p)
		var cp: Dictionary = Chain.load_checkpoint()
		assert_str(String(cp.get("place", ""))).override_failure_message("place %s not saved" % p).is_equal(p)
		_chain_went.clear()
		assert_bool(R60Checkpoint.continue_from(null, cp)).is_true()
		assert_array(_chain_went).is_equal([p])
		assert_bool(Story.awake).is_true()
		assert_bool(Story.active).is_false()


func test_arenas_joins_and_the_card_are_never_continue_points() -> void:
	_row(true)
	ForestRoute._go(null, ForestRoute.SCENE)
	for p: String in [ForestRoute.CARD_SCENE, ForestRoute.BOSS_SCENE, ShowcaseRoute.JOIN_SCENE, SnowPass.JOIN, SnowPass.BOSS, EyeArena.SCENE,
			R57Scope.BOSS_SCENE, "res://rooms/boss/cairnspire_r59.tscn", "res://rooms/forest/join_snow.tscn", "res://rooms/wasteland/join_snow.tscn"]:
		ForestRoute._go(null, p)
		assert_str(String(Chain.load_checkpoint().get("place", ""))).override_failure_message("%s was saved" % p).is_equal(ForestRoute.SCENE)


func test_the_snow_room_to_room_cut_marks_the_next_place() -> void:
	_row(true)
	SnowRoom.leave(null, "res://rooms/snow/ridge.tscn")
	assert_array(_snow_went).is_equal(["res://rooms/snow/ridge.tscn"])
	assert_str(String(Chain.load_checkpoint().get("place", ""))).is_equal("res://rooms/snow/ridge.tscn")


func test_cairnspire_and_the_finale_are_never_overwritten() -> void:
	_row(true)
	for s: String in ["cairnspire", "finale"]:
		_rm()
		Chain.save_checkpoint({"step": s})
		Story.go(null, &"home")
		R60Checkpoint.mark_lesson("dash", 9)
		ForestRoute._go(null, ForestRoute.SCENE)
		assert_str(_step()).is_equal(s)


func test_the_mark_is_never_saved_again_with_later_state() -> void:
	_row(true)
	Chain._set_purse(5)
	Story.go(null, &"home")
	var at_mark: int = int(Chain.load_checkpoint().get("ichor", -1))
	Chain._set_purse(999)
	assert_bool(R60Checkpoint.save_now()).is_true()
	assert_int(int(Chain.load_checkpoint().get("ichor", -1))).is_equal(at_mark)


func test_with_the_row_off_nothing_is_written() -> void:
	_row(false)
	Story.go(null, &"home")
	R60Checkpoint.mark_lesson("dash", 6)
	ForestRoute._go(null, ForestRoute.SCENE)
	SnowRoom.leave(null, "res://rooms/snow/ridge.tscn")
	assert_dict(Chain.load_checkpoint()).is_empty()
	Chain.save_checkpoint({"step": "room", "room": 1})
	assert_bool(Chain.load_checkpoint().has("v")).is_false()  # Run 59's file exactly


func test_a_save_written_on_is_read_with_the_row_off_where_it_was_saved() -> void:
	_row(true)
	Story.go(null, &"home")
	var cp: Dictionary = Chain.load_checkpoint()
	_row(false)
	_story_went.clear()
	assert_bool(R60Checkpoint.continue_from(null, cp)).is_true()
	assert_array(_story_went).contains([Story.scene_path(&"home")])


func test_old_unknown_and_broken_saves() -> void:
	_row(true)
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("chain", "step", "room")
	cf.set_value("chain", "room", 2)
	cf.save(PATH)
	var old: Dictionary = Chain.load_checkpoint()
	assert_bool(R60Checkpoint.step_known(old)).is_true()  # a Run 59 save: CONTINUE as before
	assert_int(R60Checkpoint.version_of(old)).is_equal(0)
	assert_bool(R60Checkpoint.continue_from(null, old)).is_false()  # not ours: continue_run goes on as before
	cf.set_value("chain", "step", "a_step_no_build_wrote")
	cf.save(PATH)
	assert_bool(R60Checkpoint.step_known(Chain.load_checkpoint())).is_false()
	var f: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("[[[ not a config file")
	f.close()
	assert_dict(Chain.load_checkpoint()).is_empty()  # a broken file is no save, never a crash
	assert_bool(Chain.has_checkpoint()).is_false()


func test_continue_run_lands_a_story_save() -> void:
	_row(true)
	Story.go(null, &"home")
	_story_went.clear()
	assert_bool(Chain.continue_run(get_tree())).is_true()
	assert_array(_story_went).contains([Story.scene_path(&"home")])
	assert_bool(Story.active).is_true()


func test_title_ends_the_story() -> void:
	_row(true)
	Story.active = true
	Story.step = &"home"
	Story.awake = false
	R60Checkpoint.end_story()
	assert_bool(Story.active).is_false()
	assert_str(String(Story.step)).is_equal("")
	assert_bool(Story.unarmed()).is_false()  # THE LAB afterwards is armed (the critic's B4)
