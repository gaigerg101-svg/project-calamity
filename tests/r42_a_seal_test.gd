extends GdUnitTestSuite
## Run 42 A: THE EXAM'S ICE SEAL (GG, Run 41 answers: "seal the yard's exit with ice until the third wave falls"). The seal is in the ridge data at the yard's exit; with F2 R42 NEW ASSETS OFF nothing is built;
## ON it is solid ONLY while a live `snow_exam` node exists and is not cleared, it never blocks without an exam (it removes itself), it opens (cracks, bursts, frees) when the exam says `cleared`, and a
## re-entry after a clear builds nothing. Seen red: test_a_seal_with_no_exam_never_blocks (an always-solid seal fails it).

var _seal: SnowSeal = null
var _exam: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	WastelandRoom.register_f2()
	SnowSeal.reset_for_test()
	for n: Node in get_tree().get_nodes_in_group(&"snow_seal"):
		n.free()


func after_test() -> void:
	if is_instance_valid(_seal):
		_seal.free()
	if is_instance_valid(_exam):
		_exam.free()
	_seal = null
	_exam = null
	for n: Node in get_tree().get_nodes_in_group(&"snow_seal"):
		n.free()
	SnowSeal.reset_for_test()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _fake_exam(cleared: bool) -> Node:
	var e: Node2D = Node2D.new()
	e.set_script(load("res://tests/r42_a_fake_exam.gd"))
	e.set(&"cleared", cleared)
	e.add_to_group(&"snow_exam")
	get_tree().root.add_child(e)
	return e


func _make() -> SnowSeal:
	F2Tunables.set_value(WastelandRoom.ASSETS_ROW, true)
	var s: SnowSeal = SnowSeal.make({"w": 18, "h": 215})
	assert_bool(s != null).is_true()
	s.position = Vector2(10436.0, 130.0)
	get_tree().root.add_child(s)
	return s


func test_the_data_has_the_seal_at_the_yards_exit() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/ridge_r38.json")) as Dictionary
	var found: bool = false
	for it: Variant in (d["items"] as Array):
		var id: Dictionary = it as Dictionary
		if String(id.get("k", "")) == "seal":
			found = true
			assert_float(float(id["x"])).is_between(10400.0, 10450.0)  # past the third floor's start (10360), before the shelf (10440+): the exit
			assert_float(float(id["y"])).is_equal(130.0)  # the yard's floor
	assert_bool(found).is_true()
	assert_bool(FileAccess.get_file_as_string("res://rooms/snow/chunks/ridge_r38_16.tscn").contains("\"k\": \"seal\"")).is_true()


func test_off_builds_nothing() -> void:
	assert_bool(WastelandRoom.assets_on()).is_true()  # ON by default since Run 42
	F2Tunables.set_value(WastelandRoom.ASSETS_ROW, false)
	assert_bool(WastelandRoom.assets_on()).is_false()
	assert_bool(SnowSeal.make({"w": 18, "h": 215}) == null).is_true()


func test_a_seal_with_no_exam_never_blocks() -> void:
	_seal = _make()
	await _wait(3)
	assert_int(_seal.body.collision_layer).is_equal(0)
	await _wait(SnowSeal.GRACE_F + 5)
	assert_bool(is_instance_valid(_seal)).is_false()  # it removed itself
	_seal = null


func test_a_live_exam_makes_it_solid_and_a_cleared_exam_opens_it() -> void:
	_exam = _fake_exam(false)
	_seal = _make()
	await _wait(4)
	assert_int(_seal.body.collision_layer).is_equal(Actor.L_WORLD)
	assert_str(String(_seal.state)).is_equal("sealed")
	_exam.set(&"cleared", true)
	await _wait(3)
	assert_int(_seal.body.collision_layer).is_equal(0)  # no longer solid the moment the third wave is down
	assert_str(String(_seal.state)).is_equal("cracking")
	await _wait(SnowSeal.CRACK_F + SnowSeal.BURST_F + 6)
	assert_bool(is_instance_valid(_seal)).is_false()
	_seal = null
	assert_bool(SnowSeal.opened).is_true()
	assert_bool(SnowSeal.make({"w": 18, "h": 215}) == null).override_failure_message("a re-entry after the clear builds no seal").is_true()


func test_an_exam_already_cleared_opens_it_at_once() -> void:
	_exam = _fake_exam(true)
	_seal = _make()
	await _wait(3)
	assert_bool(is_instance_valid(_seal)).is_false()
	_seal = null
