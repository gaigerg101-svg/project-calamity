extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "planks without posts"; the lead: nothing floats): PlankPosts gives a Snow plank whose painted picture draws nothing under its ends a drawn support from the colliders around it:
## a wall bracket (a solid within 34 px of an end), else a post to the ground (one under the middle of a narrow plank, one under each end of a wide one), else chains to a ceiling, else nothing (a bare plank is
## recorded). The audit list (data/snow/plank_posts.json) decides WHICH planks; the row F2 WORLD > R45 PERCHES (OFF = Run 44) decides whether any is drawn.

var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Perch.register_f2()
	_host = Node2D.new()
	add_child(_host)


func after_test() -> void:
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null
	F2Tunables.end_test()


func _solid(x: float, y: float, w: float, h: float) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(w, h)
	cs.shape = r
	b.add_child(cs)
	b.position = Vector2(x + w * 0.5, y + h * 0.5)
	_host.add_child(b)
	return b


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _plan(r: Rect2) -> Array[Dictionary]:
	return PlankPosts.plan(_host.get_world_2d().direct_space_state, r)


func test_a_a_wall_beside_an_end_gives_a_bracket() -> void:
	_solid(-60.0, -300.0, 40.0, 800.0)  # a wall whose face is at x -20; the plank starts at x 0
	await _settle()
	var sup: Array[Dictionary] = _plan(Rect2(0.0, 100.0, 70.0, 8.0))
	assert_int(sup.size()).is_equal(1)
	assert_str(String(sup[0]["kind"])).is_equal("wall")
	assert_float(float(sup[0]["wx"])).override_failure_message("the bracket ends on the wall face").is_equal_approx(-20.0, 1.5)


func test_b_ground_under_a_narrow_plank_gives_one_post_and_a_wide_one_two() -> void:
	_solid(-300.0, 300.0, 900.0, 40.0)  # ground 192 px under the plank's underside (y 108)
	await _settle()
	var narrow: Array[Dictionary] = _plan(Rect2(100.0, 100.0, 70.0, 8.0))
	assert_int(narrow.size()).is_equal(1)
	assert_str(String(narrow[0]["kind"])).is_equal("post")
	assert_float(float(narrow[0]["y1"])).override_failure_message("the post stands ON the ground (y 300)").is_equal_approx(300.0, 1.0)
	assert_float(float(narrow[0]["x"])).override_failure_message("under the middle").is_equal_approx(135.0, 1.0)
	var wide: Array[Dictionary] = _plan(Rect2(100.0, 100.0, 160.0, 8.0))
	assert_int(wide.size()).override_failure_message("a wide plank gets a post under each end").is_equal(2)


func test_c_a_ceiling_over_a_plank_over_a_pit_gives_two_chains_and_open_sky_gives_nothing() -> void:
	var open: Array[Dictionary] = _plan(Rect2(100.0, 100.0, 70.0, 8.0))
	assert_bool(open.is_empty()).override_failure_message("nothing around it: no support (the plank is recorded bare)").is_true()
	_solid(0.0, -100.0, 600.0, 40.0)  # a ceiling whose underside is 160 px over the plank's top
	await _settle()
	var sup: Array[Dictionary] = _plan(Rect2(100.0, 100.0, 70.0, 8.0))
	assert_int(sup.size()).is_equal(2)
	assert_str(String(sup[0]["kind"])).is_equal("chain")
	assert_float(float(sup[0]["y1"])).is_equal_approx(-60.0, 1.0)


func test_d_the_audit_list_picks_the_planks_and_the_row_off_draws_none() -> void:
	assert_bool(PlankPosts.hangs(1736.0, 160.0)).override_failure_message("the first trail plank of the audit list").is_true()
	assert_bool(PlankPosts.hangs(1736.0, 161.0)).is_false()
	assert_bool(PlankPosts.hangs(568.0, 100.0)).override_failure_message("a plank with a painted Y gallows under it (5%+ opaque in the 40 rows below) is NOT on the list: no double post").is_false()
	var chunk: Node2D = Node2D.new()
	chunk.position = Vector2(0.0, 0.0)
	_host.add_child(chunk)
	var plats: Array[Rect2] = [Rect2(1736.0, 160.0, 70.0, 8.0), Rect2(0.0, 0.0, 70.0, 8.0)]
	var on: PlankPosts = PlankPosts.attach(chunk, plats)
	assert_object(on).override_failure_message("one listed plank in this chunk: one node").is_not_null()
	assert_int(on.entries.size()).is_equal(1)
	F2Tunables.set_value(Perch.ROW, false)
	assert_object(PlankPosts.attach(chunk, plats)).override_failure_message("OFF = Run 44: no node").is_null()


func test_e_a_painted_pier_that_stops_in_the_air_is_drawn_down_to_the_ground() -> void:
	var space: PhysicsDirectSpaceState2D = _host.get_world_2d().direct_space_state
	assert_float(PlankPosts.plan_pier(space, 50.0, 100.0)).override_failure_message("nothing under it streamed in yet: ask again (-1)").is_equal(-1.0)
	_solid(-300.0, 180.0, 600.0, 40.0)  # ground whose top is 80 px under the pier's end
	await _settle()
	space = _host.get_world_2d().direct_space_state
	assert_float(PlankPosts.plan_pier(space, 50.0, 100.0)).override_failure_message("a pier ending 80 px above the ground must be extended to y 180").is_equal_approx(180.0, 1.0)
	assert_float(PlankPosts.plan_pier(space, 50.0, 172.0)).override_failure_message("a pier that ends within 14 px of the ground stands on it: nothing to draw").is_equal(0.0)


func test_f_the_audit_wrote_the_piers_and_the_node_carries_the_chunk_s_own() -> void:
	PlankPosts.hangs(0.0, 0.0)  # loads the file
	assert_int(PlankPosts._piers.size()).override_failure_message("the audit found painted piers under plank ends").is_greater_equal(10)
	for p: Dictionary in PlankPosts._piers:
		assert_int(int(p["w"])).is_between(6, 40)
	var chunk: Node2D = Node2D.new()
	chunk.position = Vector2(0.0, 0.0)
	_host.add_child(chunk)
	var n: PlankPosts = PlankPosts.attach(chunk, [] as Array[Rect2])
	assert_object(n).override_failure_message("trail chunk 0 has painted piers (x 558, 617): a node even with no hanging plank").is_not_null()
	assert_int(n.pier_entries.size()).is_greater_equal(2)
