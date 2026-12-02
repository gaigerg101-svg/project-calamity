extends GdUnitTestSuite
## Run 63 lane B, B6: the last blow's beat (R63BKillBeat), the row pinned on both sides.
##   * row OFF: play() makes nothing (null, no node, no hit-stop);
##   * row ON: one node under the boss's parent, 20 ticks of hit-stop on the boss, it ends by itself (rain_f) and logs done.

class FakeBoss extends Node2D:
	var hitstop: int = 0
	var hero: Node2D = null
	var _pos: Vector2 = Vector2(100, 200)

	func add_hitstop(f: int) -> void:
		hitstop += f


var _root: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63BBoss._d = {}
	R63BKillBeat.log.clear()
	_root = Node2D.new()
	_root.name = "R63BKillBeatTest"
	get_tree().root.add_child(_root)


func after_test() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	for n: Node in get_tree().root.get_children():
		if n is AnimatedSprite2D:
			n.free()  # the rain's sparks with no World land in /root (FxSpawner's last resort)
	R63BKillBeat.force = -1
	R63BKillBeat.log.clear()
	F2Tunables.end_test()


func test_row_off_makes_nothing() -> void:
	R63BKillBeat.force = 0
	var b: FakeBoss = FakeBoss.new()
	_root.add_child(b)
	assert_object(R63BKillBeat.play(b, &"forest")).is_null()
	assert_int(b.hitstop).is_equal(0)
	assert_int(R63BKillBeat.log.size()).is_equal(0)


func test_row_on_hitstop_then_done() -> void:
	R63BKillBeat.force = 1
	var b: FakeBoss = FakeBoss.new()
	_root.add_child(b)
	var kb: R63BKillBeat = R63BKillBeat.play(b, &"rimefang")
	assert_object(kb).is_not_null()
	await get_tree().process_frame
	assert_int(b.hitstop).is_equal(int(R63BBoss.part("kill_beat").get("hitstop_f", 20)))
	for _i: int in int(R63BBoss.part("kill_beat").get("rain_f", 90)) + 5:
		await get_tree().physics_frame
	assert_bool(is_instance_valid(kb)).is_false()
	assert_int(R63BKillBeat.log.size()).is_equal(1)
	assert_bool(bool(R63BKillBeat.log[0]["done"])).is_true()
