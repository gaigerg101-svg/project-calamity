extends GdUnitTestSuite
## Run 61 lane B: WORLD > R61 ROUTE read ON and OFF on the same code.
## N17: the Rot Serpent's road step gives the grapple (Kit + the chain's step), lowers a hook ring 260 px over the floor (no jump reaches it), and holds
## the road until he hangs on it (or 15 s); OFF: the road is never held, nothing is given here.
## N21: the den's way out opens the two side walls AND the two free pillars at floor level (bodies off), the sill beyond, and walking out past
## either edge is leaving; OFF: the roof alone (walls and pillars stand).
## Seen red: before the pillars came down the walk's bot stood at x 214 against pillar_w for 45 s (the roof's fallback took him out).
## Pins: R61 ROUTE on both sides; Kit.force_active / Chain.active set and restored; the rooms freed in after_test.

const FOREST_BOSS: String = "res://rooms/boss/forest_boss.tscn"
const DEN: String = "res://rooms/snow/boss49/arena49.tscn"
var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	Chain.active = true
	Chain.granted.clear()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	Kit.reset_for_test()
	Chain.active = false
	Chain.granted.clear()
	Chain.log.clear()  # the serpent's gift logs "grant:grapple": a later suite that counts the chain's grants (r54_q_shrine_chain_test) must not read it (Run 21 lesson 4)
	for a: StringName in [&"move_left", &"move_right", &"jump", &"grapple"]:
		Input.action_release(a)
	F2Tunables.end_test()


func _route(on: bool) -> void:
	F2Tunables.set_value(R61Scope.ROW_ROUTE, on)


func _forest() -> Node:
	_room = (load(FOREST_BOSS) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	return _room


func test_route_on_gives_the_grapple_and_a_ring_out_of_jump_reach() -> void:
	_route(true)
	var r: Node = await _forest()
	assert_bool(Kit.has(&"grapple")).is_false()  # absent before
	assert_bool(bool(r.call(&"_r61b_hold_road"))).is_true()
	assert_bool(Kit.has(&"grapple")).is_true()
	assert_bool(Chain.owns(&"grapple")).is_true()
	var ring: R61BHookRing = r.get(&"_r61b_ring") as R61BHookRing
	assert_object(ring).is_not_null()
	assert_float(320.0 - ring.rest.y).is_greater_equal(250.0)  # the floor is y 320: 260 px up, past any jump
	assert_bool(bool(r.call(&"_r61b_hold_road"))).is_true()  # the road waits ...
	r.set(&"_r61b_hook_used", true)
	r.set(&"_over_f", int(r.get(&"_r61b_hook_until")))
	assert_bool(bool(r.call(&"_r61b_hold_road"))).is_false()  # ... until he hung on it (or the 15 s)


func test_route_off_holds_nothing_and_gives_nothing() -> void:
	_route(false)
	var r: Node = await _forest()
	assert_bool(bool(r.call(&"_r61b_hold_road"))).is_false()
	assert_bool(Kit.has(&"grapple")).is_false()
	assert_object(r.get(&"_r61b_ring")).is_null()


func _den_open(on: bool) -> Node:
	_route(on)
	_room = (load(DEN) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	_room.call(&"_open_exit")
	await get_tree().physics_frame
	return _room


func _solid(r: Node, id: String) -> bool:
	var b: StaticBody2D = (r.get(&"bodies") as Dictionary).get(id) as StaticBody2D
	for ch: Node in b.get_children():
		if ch is CollisionShape2D and not (ch as CollisionShape2D).disabled:
			return true
	return false


func test_route_on_opens_walls_and_pillars_at_the_floor() -> void:
	var r: Node = await _den_open(true)
	assert_bool(bool(r.get(&"r61b_doors_open"))).is_true()
	for id: String in ["wall_l", "wall_r", "pillar_w", "pillar_e"]:
		assert_bool(_solid(r, id)).is_false()


func test_route_off_the_den_keeps_its_walls() -> void:
	var r: Node = await _den_open(false)
	assert_bool(bool(r.get(&"r61b_doors_open"))).is_false()
	for id: String in ["wall_l", "wall_r", "pillar_w", "pillar_e"]:
		assert_bool(_solid(r, id)).is_true()
