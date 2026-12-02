extends GdUnitTestSuite
## Run 34 lane U, the flow check (docs/goal34/FLOW_MINUTES.md): the places where a person stood still not knowing what to do, and the hint that now ends it.
## The awakening's pick waits for him however long and nothing told him how to choose: after PICK_HINT_F ticks the keys (1 2 3, CHOOSE) stand by him.

const AWAKE: String = "res://rooms/story/awakening29.gd"

var _hero: Hero = null
var _room: Node = null
var _nodes: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_room):
		var fr: Variant = _room.get(&"frame")  # the scene's own FallFrame is a node that was never added (a script-made scene)
		if fr is Node and is_instance_valid(fr as Node) and not (fr as Node).is_inside_tree():
			(fr as Node).free()
		_room.free()
	_room = null
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _scene() -> Node:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_room = (load(AWAKE) as Script).new() as Node
	_room.set(&"hero", _hero)
	return _room


func _weapons(r: Node) -> Array[Node2D]:
	var ws: Array[Node2D] = []
	for i: int in 3:
		var n: Node2D = Node2D.new()
		n.position = Vector2(200.0 + 90.0 * float(i), 150.0)
		get_tree().root.add_child(n)
		_nodes.append(n)
		ws.append(n)
	r.set(&"weapons", ws)
	return ws


func test_the_pick_puts_each_key_on_its_weapon_after_four_seconds_not_before() -> void:
	var r: Node = _scene()
	var ws: Array[Node2D] = _weapons(r)
	r.set(&"stage_f", 120)
	r.call(&"_pick_hint")
	assert_int((r.get(&"_pick_caps") as Array).size()).override_failure_message("the keys came at 2 s").is_equal(0)
	r.set(&"stage_f", int(r.get(&"PICK_HINT_F")))
	r.call(&"_pick_hint")
	var caps: Array = r.get(&"_pick_caps") as Array
	assert_int(caps.size()).is_equal(3)
	for i: int in 3:
		var c: PickCap = caps[i] as PickCap
		assert_object(c.target).is_same(ws[i])
		assert_int(c.glyphs.size()).is_equal(1)
		assert_str(c.glyphs[0]).is_equal(OpeningKeyPrompt.glyph(StringName("weapon_%d" % (i + 1))))  # "1" on the first, "2" on the next, "3" on the last
		assert_float(c.position.x + float(c.size.x) * 0.5).is_equal_approx(ws[i].global_position.x, 1.5)
		assert_float(c.position.y + c.size.y).override_failure_message("the cap sits on / under its weapon").is_less(ws[i].global_position.y - 4.0)  # above it, clear by 4 px
	assert_int(int(r.get(&"PICK_HINT_F"))).is_between(120, 600)  # 2-10 s: nobody stands still for 10 s


func test_off_is_run_33_no_keys() -> void:
	F2Tunables.set_value(HintTable.ROW, false)
	var r: Node = _scene()
	_weapons(r)
	r.set(&"stage_f", 900)
	r.call(&"_pick_hint")
	assert_int((r.get(&"_pick_caps") as Array).size()).is_equal(0)
