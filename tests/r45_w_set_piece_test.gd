extends GdUnitTestSuite
## Run 45 W (the lead's reserve row: the Forest's bare screens, one set piece each): ForestSetPiece builds the rows of rooms/forest/set_pieces.json that belong to a room onto its floor line: whole pixels, behind the
## hero, no collider, the base pixel of each drawing on the floor, a lantern's warm light where the data names one; F2 WORLD > R45 PERCHES OFF (= Run 44) builds none; the Deep has none.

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


func test_a_the_arena_gets_three_pieces_standing_on_the_floor_line_and_the_lantern_has_a_light() -> void:
	var pieces: Array[ForestSetPiece] = ForestSetPiece.build(_host, "forest")
	assert_int(pieces.size()).override_failure_message("an arch, a grave marker and a log in the arena").is_equal(3)
	for p: ForestSetPiece in pieces:
		assert_float(p.position.y).override_failure_message("%s stands on the floor line (y 320)" % p.piece_id).is_equal(320.0)
		assert_float(p.position.x).is_between(3840.0, 4800.0)
		assert_bool(p.texture != null).is_true()
		var base: Array = p.img["base"] as Array
		var size: Array = p.img["size"] as Array
		assert_int(int(base[1])).override_failure_message("%s: the base row is the picture's last row (it rests on its lowest pixel)" % p.piece_id).is_equal(int(size[1]))
		assert_bool(p.z_index < 0).override_failure_message("behind the hero").is_true()
	await get_tree().process_frame
	var lights: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"light_sources"):
		if n.get_parent() is ForestSetPiece:
			lights += 1
	assert_int(lights).override_failure_message("the grave marker's lantern lights its stone").is_equal(1)


func test_b_other_rooms_and_the_row_off_build_nothing() -> void:
	assert_int(ForestSetPiece.build(_host, "deep").size()).is_equal(0)
	assert_int(ForestSetPiece.build(_host, "").size()).is_equal(0)
	F2Tunables.set_value(Perch.ROW, false)
	assert_int(ForestSetPiece.build(_host, "forest").size()).override_failure_message("OFF = Run 44: the empty arena").is_equal(0)