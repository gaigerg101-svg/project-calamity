extends GdUnitTestSuite
## Run 58 F (AUDIT_FLOW defect 8, FEEL > R58 FLOW): quitting mid-area keeps the last lantern. With the row ON a lantern lit in a BEGIN
## run (Chain.active) is the chain's checkpoint, and CONTINUE starts in that place at that lantern; with it OFF nothing is written (Run 57:
## the lanterns live in memory only). The file is Chain.chain_path, pointed at user://tests/ here (never the player's).

const PATH: String = "user://tests/r58f_chain.cfg"
const TRAIL: String = "res://rooms/snow/trail.tscn"

var _path_was: String = ""
var _active_was: bool = false
var _went: Array[String] = []
var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	R58Flow.reset_for_test()
	_path_was = Chain.chain_path
	_active_was = Chain.active
	Chain.chain_path = PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Chain.active = true
	Chain.scene_handler = func(p: String) -> void: _went.append(p)
	_went.clear()
	SnowRoom.entry = Vector2.INF
	_room = Node2D.new()
	_room.scene_file_path = TRAIL


func after_test() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Chain.chain_path = _path_was
	Chain.active = _active_was
	Chain.scene_handler = Callable()
	SnowRoom.entry = Vector2.INF
	R58Flow.reset_for_test()
	if is_instance_valid(_room):
		_room.free()
	F2Tunables.end_test()


func test_with_the_row_on_a_lit_lantern_is_where_continue_starts() -> void:
	F2Tunables.set_value(R58Scope.ROW_FLOW, true)
	R58Flow.note_lantern(_room, Vector2(1234.0, -56.0), "lantern_s2")
	var cp: Dictionary = Chain.load_checkpoint()
	assert_str(String(cp.get("step", ""))).is_equal(R58Flow.LANTERN_STEP)
	assert_str(String(cp.get("lantern_scene", ""))).is_equal(TRAIL)
	assert_str(String(cp.get("lantern_area", ""))).is_equal("snow")
	assert_bool(R58Flow.continue_from_lantern(get_tree(), cp)).is_true()
	assert_array(_went).is_equal([TRAIL])
	assert_object(SnowRoom.entry).is_equal(Vector2(1234.0, -56.0))


func test_with_the_row_off_a_lantern_writes_nothing() -> void:
	F2Tunables.set_value(R58Scope.ROW_FLOW, false)
	R58Flow.note_lantern(_room, Vector2(1234.0, -56.0), "lantern_s2")
	assert_bool(FileAccess.file_exists(PATH)).is_false()
	assert_bool(R58Flow.continue_from_lantern(get_tree(), {"step": "room"})).is_false()
