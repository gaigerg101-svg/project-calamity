extends GdUnitTestSuite
## Run 36 lane L item 2 (F2 WORLD > R36 LAYERS, docs/goal36/LIGHT_RULES.md L5): the Forest and the Deep have a front band. ON: the "fg" strip is fg_r36.png (opaque pixels, zero-mixel alpha,
## a gap between clumps, a hairline-only stretch over the climb); OFF = Run 35 (fg_r30, the empty strip). Every Forest / Deep room has >= 4 resident depth planes + the play art.

var _room: ForestRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	ForestRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	Kit.force_active = 1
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
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	for i: int in 3:
		await get_tree().physics_frame


func _fg_texture() -> Texture2D:
	var holder: Node = _room.get_node_or_null(^"Layer_fg")
	if holder == null:
		for c: Node in _room.get_children():
			if String(c.name).begins_with("Layer_fg"):
				holder = c
	for c: Node in holder.get_children() if holder != null else []:
		if c is Sprite2D:
			return (c as Sprite2D).texture
	return null


func test_on_the_front_band_is_the_new_strip_with_gaps() -> void:
	F2Tunables.set_value(LookLayers.ROW, true)
	await _load("res://rooms/forest/forest.tscn")
	var tex: Texture2D = _fg_texture()
	assert_object(tex).override_failure_message("the Forest has a front strip").is_not_null()
	assert_str(tex.resource_path).is_equal(LookLayers.FG_PATH)
	var img: Image = tex.get_image()
	var opaque: int = 0
	var mixed: int = 0
	var col_has: PackedInt32Array = PackedInt32Array()
	col_has.resize(img.get_width())
	for y: int in range(0, img.get_height(), 2):
		for x: int in range(0, img.get_width(), 2):
			var a: float = img.get_pixel(x, y).a
			if a > 0.999:
				opaque += 1
				col_has[x] = 1
			elif a > 0.001:
				mixed += 1
	assert_int(opaque).override_failure_message("the front band is drawn").is_greater(5000)
	assert_int(mixed).override_failure_message("alpha is 0 or 255 only (zero-mixel)").is_equal(0)
	var longest_gap: int = 0
	var gap: int = 0
	for x: int in img.get_width():
		if col_has[x - (x % 2)] == 0:
			gap += 1
			longest_gap = maxi(longest_gap, gap)
		else:
			gap = 0
	assert_int(longest_gap).override_failure_message("clumps have gaps between them (never a wall)").is_greater(150)


func test_off_is_run_35_the_empty_strip() -> void:
	F2Tunables.set_value(LookLayers.ROW, false)
	await _load("res://rooms/forest/forest.tscn")
	var tex: Texture2D = _fg_texture()
	if tex != null:
		assert_str(tex.resource_path).is_not_equal(LookLayers.FG_PATH)


func test_the_forest_and_the_deep_have_four_planes_and_a_front_band() -> void:
	F2Tunables.set_value(LookLayers.ROW, true)
	for p: String in ["res://rooms/forest/forest.tscn", DeepForest.SCENE]:
		await _load(p)
		var layers: int = 0
		for c: Node in _room.get_children():
			if String(c.name).begins_with("Layer_"):
				layers += 1
		assert_int(layers).override_failure_message("%s: sky, far, mid, near + the front band" % p).is_greater(4)
		_room.free()
		_room = null


func test_the_gorge_road_front_band_is_whole_pixel_and_stays_above_the_hero() -> void:
	F2Tunables.set_value(LookLayers.ROW, true)
	assert_str(LookLayers.story_override("road", "fg", "res://art/arenas/road/fg.png")).is_equal(LookLayers.ROAD_FG_PATH)
	assert_str(LookLayers.story_override("town", "fg", "res://art/arenas/town/fg.png")).override_failure_message("only the road is overridden").is_equal("res://art/arenas/town/fg.png")
	var img: Image = (load(LookLayers.ROAD_FG_PATH) as Texture2D).get_image()
	assert_int(img.get_width()).override_failure_message("2176 = the plate width for a 1.2x parallax in the 1920 px room").is_equal(2176)
	var opaque: int = 0
	for y: int in range(0, img.get_height(), 2):
		for x: int in range(0, img.get_width(), 2):
			var a: float = img.get_pixel(x, y).a
			assert_bool(a < 0.001 or a > 0.999).override_failure_message("alpha is 0 or 255 (zero-mixel)").is_true()
			if a > 0.999:
				opaque += 1
				assert_bool(y < 252).override_failure_message("nothing hangs below world y 250: a front band never hides the hero or a tell").is_true()
	assert_int(opaque).is_greater(1500)
	F2Tunables.set_value(LookLayers.ROW, false)
	assert_str(LookLayers.story_override("road", "fg", "res://art/arenas/road/fg.png")).override_failure_message("OFF = Run 35").is_equal("res://art/arenas/road/fg.png")
