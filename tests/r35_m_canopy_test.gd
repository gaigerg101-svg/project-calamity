extends GdUnitTestSuite
## Run 35 M items 1 and 4 (lead's look fixes, 10:20): (1) the Deep canopy's second-wind burl is a world object in the eye's cyan, never gold and
## never a glyph (no chevron); the Deep's find list places it on the canopy's last branch; (2) on the canopy the camera frames him in the middle
## third of the screen (deep.json "top_zones": the camera's top limit eases lower there), and goes back when he leaves the stretch.

var _room: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	ForestRoom.register_f2()
	R35Move.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	Kit.force_active = 1  # BEGIN's story: the second dash charge is not his yet, so the burl is made
	Kit.reset_story()
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _deep() -> void:
	_room = (load(DeepForest.SCENE) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	await _wait(3)


func test_the_burl_is_cyan_never_gold_and_has_no_chevron() -> void:
	for c: Color in DashBurl.CYAN:
		# the eye's cyan family: blue and green clearly above red, so nothing in it can read as gold (#ffc934 / #fff08a have red high)
		assert_float(c.r).override_failure_message("a burl colour with red >= blue reads warm: %s" % c.to_html()).is_less(c.b)
	var src: String = FileAccess.get_file_as_string("res://game/world/forest/dash_burl.gd")
	assert_bool(src.contains("CHEVRON")).override_failure_message("the burl is a seed pod, not a chevron glyph").is_false()
	assert_bool(src.to_lower().contains("brass") or src.to_lower().contains("ffc934")).is_false()


func test_the_deep_places_the_burl_on_the_canopys_last_branch() -> void:
	await _deep()
	var burls: Array[DashBurl] = []
	for n: Node in _room.encounters.get_children():
		if n is DashBurl:
			burls.append(n as DashBurl)
	assert_int(burls.size()).override_failure_message("one burl in the Deep with R35 DASH ON").is_equal(1)
	var b: DashBurl = burls[0]
	assert_float(b.position.x).is_equal(3760.0)  # d4 x0 2880 + 880: the far end of the last branch (platform x 3636..3832)
	assert_float(b.position.y).is_equal(29.0)  # the branch's walk line


func test_no_burl_with_r35_dash_off() -> void:
	F2Tunables.set_value(R35Move.DASH_ROW, false)
	await _deep()
	for n: Node in _room.encounters.get_children():
		assert_bool(n is DashBurl).override_failure_message("a burl was made with R35 DASH OFF").is_false()


func test_the_camera_lowers_its_top_on_the_canopy_and_comes_back() -> void:
	await _deep()
	var top0: float = _room.cam.room_rect.position.y
	assert_float(top0).is_equal(-40.0)
	_room.hero.set_physics_process(false)  # he stands where he is put (no fall into a stretch that is not streamed in)
	_room.hero.global_position = Vector2(3000.0, 27.0)
	await _wait(90)
	assert_float(_room.cam.room_rect.position.y).override_failure_message("on the canopy the top limit should be -170").is_equal(-170.0)
	_room.hero.global_position = Vector2(100.0, 318.0)
	await _wait(90)
	assert_float(_room.cam.room_rect.position.y).override_failure_message("back at the start the limit is -40 again").is_equal(-40.0)


## Item 5: the glowcap hollow's floor reads (a FloorRim on the walk line, lit near the cap) and its brightest channel stays below danger crimson's.
func test_the_hollow_floor_rim_is_on_the_walk_line_and_dimmer_than_crimson() -> void:
	var d0: Node2D = (load("res://rooms/forest/chunks/d0.tscn") as PackedScene).instantiate() as Node2D
	var rim: FloorRim = null
	for n: Node in d0.get_children():
		if n is FloorRim:
			rim = n as FloorRim
	assert_object(rim).override_failure_message("d0 has no FloorRim").is_not_null()
	assert_float(rim.y).is_equal(320.0)
	assert_float(rim.source_x).is_equal(268.0)
	var crimson: Color = Color("e0204a")  # danger crimson-magenta (the brightest thing on screen)
	for c: Color in FloorRim.NEAR + FloorRim.MID + FloorRim.FAR:
		assert_float(maxf(c.r, maxf(c.g, c.b))).override_failure_message("a rim colour %s peaks above danger crimson's %s" % [c.to_html(), crimson.to_html()]).is_less(maxf(crimson.r, maxf(crimson.g, crimson.b)))
		assert_float(c.get_luminance()).override_failure_message("a rim colour %s is a lamp (%.2f)" % [c.to_html(), c.get_luminance()]).is_less(0.75)
		assert_float(c.r).override_failure_message("the rim must stay teal, not warm (%s)" % c.to_html()).is_less(c.b)
	d0.free()
