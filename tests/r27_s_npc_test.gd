extends GdUnitTestSuite
## Run 27 lane S: Seren's and Corvin's scenes (game/npc/seren.tscn, corvin.tscn: StoryNpc) wear their own drawings (assets/npc/<id>/), play
## every story clip without a drawing held over 12 ticks (except the deliberate end poses and Corvin's breath), and say_at() stands over the head.
## SerenSpar (the spar) wears her drawings too, with no Ichor outline outside the parry tell.

const SEREN: String = "res://game/npc/seren.tscn"
const CORVIN: String = "res://game/npc/corvin.tscn"
const LOOPS: Array[StringName] = [&"idle", &"walk", &"talk", &"stance"]
const ONE_SHOTS: Array[StringName] = [&"thrust", &"offer_hand", &"sit", &"step_back"]

var _nodes: Array[Node] = []


func before_test() -> void:
	_nodes.clear()


func after_test() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.free()
	_nodes.clear()


func _spawn(path: String) -> StoryNpc:
	var n: StoryNpc = (load(path) as PackedScene).instantiate() as StoryNpc
	get_tree().root.add_child(n)
	_nodes.append(n)
	return n


func _wait(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame


func test_seren_wears_her_drawings_and_plays_every_clip() -> void:
	var s: StoryNpc = _spawn(SEREN)
	await _wait(1)
	assert_bool(s.stand_in).override_failure_message("Seren still wears the stand-in").is_false()
	for c: StringName in LOOPS + ONE_SHOTS:
		assert_bool(s.has_clip(c)).override_failure_message("no clip %s" % c).is_true()
	for c: StringName in LOOPS:
		s.play(c)
		var last: int = -1
		var held: int = 0
		var worst: int = 0
		var seen: Dictionary = {}
		for i: int in 120:
			await _wait(1)
			var k: int = s.frame_index()
			seen[k] = true
			held = held + 1 if k == last else 1
			last = k
			worst = maxi(worst, held)
		assert_int(worst).override_failure_message("%s holds a drawing %d ticks" % [c, worst]).is_less_equal(12)
		assert_int(seen.size()).override_failure_message("%s shows one drawing only" % c).is_greater(1)
	for c: StringName in ONE_SHOTS:
		var done: Array[StringName] = []
		var cb: Callable = func(x: StringName) -> void: done.append(x)
		s.clip_finished.connect(cb)
		s.play(c)
		await _wait(120)
		s.clip_finished.disconnect(cb)
		assert_array(done).override_failure_message("%s never finished" % c).contains([c])
	var at: Vector2 = s.say_at()
	assert_float(at.y).is_less(s.global_position.y - 40.0)


func test_corvin_wears_his_drawing_and_breathes() -> void:
	var c: StoryNpc = _spawn(CORVIN)
	await _wait(1)
	assert_bool(c.stand_in).is_false()
	c.play(&"breathe")
	var seen: Dictionary = {}
	for i: int in 120:
		await _wait(1)
		seen[c.frame_index()] = true
	assert_int(seen.size()).is_equal(2)
