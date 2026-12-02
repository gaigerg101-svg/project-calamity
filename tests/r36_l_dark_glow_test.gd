extends GdUnitTestSuite
## Run 36 lane L item 1 (docs/goal36/LIGHT_RULES.md L1-L3, F2 WORLD > R36 DARK GLOW): the Deep and the Forest dark, every drawn glow a light.
## ON: the pictures carry the area's ambient (a self_modulate under white), the Deep's glowcap and a Forest vein tree have a shaped light that
## reaches the pictures only (ROOM_MASK: never the hero, an enemy or a danger mark), no glow is the danger colour, every light texture is
## whole-pixel (alpha 255, a black margin). OFF = Run 35: nothing added, nothing dimmed.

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


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	await _wait(4)


func _glow() -> DarkGlow:
	return _room.get_node_or_null(^"DarkGlow") as DarkGlow


func test_on_the_deep_is_dark_and_its_glowcap_is_a_light() -> void:
	F2Tunables.set_value(DarkGlow.ROW, true)
	await _load(DeepForest.SCENE)
	var dg: DarkGlow = _glow()
	assert_object(dg).override_failure_message("R36 DARK GLOW ON adds the DarkGlow node").is_not_null()
	var dimmed: int = 0
	for holder: Node2D in _room.far_layers:
		for c: Node in holder.get_children():
			if c is Sprite2D and (c as Sprite2D).self_modulate.r < 0.9:
				dimmed += 1
	assert_int(dimmed).override_failure_message("the painted strips carry the area's ambient").is_greater(2)
	var glow_lights: int = 0
	for l: PointLight2D in dg.lights:
		if String(l.get_meta(&"kind", "")) == "glowcap":
			glow_lights += 1
			assert_int(l.range_item_cull_mask).override_failure_message("a glow light reaches the pictures only (ROOM_MASK)").is_equal(DarkGlow.ROOM_MASK)
			assert_int(l.range_item_cull_mask & 1).override_failure_message("never the hero's or an enemy's layer").is_equal(0)
	assert_int(glow_lights).override_failure_message("the Deep's first screen has its glowcap light").is_greater(0)
	assert_int(_room.hero.light_mask & DarkGlow.ROOM_MASK).override_failure_message("the hero is not on the pictures' layer").is_equal(0)


func test_on_a_forest_vein_tree_is_a_light() -> void:
	F2Tunables.set_value(DarkGlow.ROW, true)
	await _load("res://rooms/forest/forest.tscn")
	_room.hero.global_position = Vector2(1500.0, 300.0)
	_room.cam.reset()
	await _wait(20)
	var dg: DarkGlow = _glow()
	var ichor: int = 0
	for l: PointLight2D in dg.lights:
		if String(l.get_meta(&"kind", "")) == "ichor":
			ichor += 1
	assert_int(ichor).override_failure_message("the vein tree on the shrine's screen glows as a light").is_greater(0)


func test_off_is_run_35_nothing_added_nothing_dimmed() -> void:
	F2Tunables.set_value(DarkGlow.ROW, false)
	await _load(DeepForest.SCENE)
	assert_object(_glow()).override_failure_message("OFF adds nothing").is_null()
	for holder: Node2D in _room.far_layers:
		for c: Node in holder.get_children():
			if c is Sprite2D:
				assert_float((c as Sprite2D).self_modulate.r).override_failure_message("OFF leaves the pictures as painted").is_equal(1.0)
	assert_int(_room.find_children("Glow_*", "PointLight2D", true, false).size()).is_equal(0)


func test_no_glow_is_the_danger_colour() -> void:
	var kinds: Dictionary = DarkGlow.section().get("kinds", {}) as Dictionary
	assert_int(kinds.size()).is_greater(1)
	for k: String in kinds:
		var c: Color = Color(str((kinds[k] as Dictionary).get("colour", "ffffff")))
		var crimson: bool = c.s > 0.55 and (c.h > 0.9 or c.h < 0.03)
		assert_bool(crimson).override_failure_message("glow kind %s is crimson-magenta: danger is the only crimson" % k).is_false()
		assert_float(float((kinds[k] as Dictionary).get("energy", 1.0))).override_failure_message("glow %s outshines a danger light" % k).is_less(3.0)


func test_every_light_texture_is_whole_pixel() -> void:
	var data: Dictionary = DarkGlow.lights_data()
	var chunks: Dictionary = data.get("chunks", {}) as Dictionary
	var n: int = 0
	for cid: String in chunks:
		for v: Variant in (chunks[cid] as Array):
			var src: Dictionary = v as Dictionary
			if not src.has("tex"):
				continue
			var img: Image = (load(String(src["tex"])) as Texture2D).get_image()
			n += 1
			assert_int(img.get_width() % 2).override_failure_message("%s: an even size puts the centre on a pixel corner" % src["tex"]).is_equal(0)
			var opaque: bool = true
			for y: int in range(0, img.get_height(), 3):
				for x: int in range(0, img.get_width(), 3):
					if img.get_pixel(x, y).a < 0.999:
						opaque = false
			assert_bool(opaque).override_failure_message("%s: alpha is 255 everywhere (zero-mixel)" % src["tex"]).is_true()
			assert_float(img.get_pixel(1, 1).r).override_failure_message("a black margin: the atlas edge never shows").is_equal(0.0)
	assert_int(n).is_greater(3)
