extends GdUnitTestSuite
## Run 56 lane B: R56Bands (WORLD > R56 BACKGROUNDS) reads data/world_r56/bands/<place>.json and draws its bands with explicit whole-pixel
## rates: a band's screen x = x - round(left * rate) (a looped band: one sprite whose region moves); a place with no file, or a space with no
## entry, gets nothing; it applies once per room. The Mill Yard's plates (art/arenas/training56/far|mid|near.png) give StorySpace's plate rule
## the rates 1/32, 1/8, 1/2 for lane T's room width.

const TMP_DIR: String = "user://tests/r56_b/"
var _world: Node2D
var _dir_keep: String = ""


func before_test() -> void:
	_dir_keep = R56Bands.data_dir
	R56Bands.last.clear()
	for n: Node in get_tree().root.get_children():
		if String(n.name).begins_with("R56BBands"):
			get_tree().root.remove_child(n)
			n.free()


func after_test() -> void:
	R56Bands.data_dir = _dir_keep
	R56Bands.last.clear()
	if is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _space(id: String) -> StorySpace:
	_world = Node2D.new()
	_world.name = "R56BBands_" + id
	get_tree().root.add_child(_world)
	var sp: StorySpace = (load("res://rooms/story/spaces/%s.tscn" % id) as PackedScene).instantiate() as StorySpace
	sp.name = "Space"
	_world.add_child(sp)
	return sp


func _write(place: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var f: FileAccess = FileAccess.open(TMP_DIR + place + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	R56Bands.data_dir = TMP_DIR + "%s.json"


func test_no_file_or_no_entry_adds_nothing() -> void:
	R56Bands.data_dir = TMP_DIR + "missing_%s.json"
	var sp: StorySpace = _space("training31")
	R56Bands.apply(_world, "training")
	assert_object(sp.get_node_or_null(^"R56Bands")).is_null()
	_write("training", {"spaces": {"some_other_space": {"bands": []}}})
	R56Bands.apply(_world, "training")
	assert_object(sp.get_node_or_null(^"R56Bands")).is_null()


func test_bands_hide_and_scroll_by_whole_pixels() -> void:
	_write("training", {"spaces": {"training31": {"hide": ["far"], "bands": [
		{"name": "far", "png": "res://art/arenas/training56/far.png", "rate": 0.03125, "x": 0, "y": 0, "z": -20},
		{"name": "fg", "png": "res://art/arenas/training56/fg_r56.png", "rate": 1.25, "x": 0, "y": 320, "z": 30, "wrap": true}]}}})
	var sp: StorySpace = _space("training31")
	R56Bands.apply(_world, "training")
	var bs: Node2D = sp.get_node_or_null(^"R56Bands") as Node2D
	assert_object(bs).is_not_null()
	assert_bool((sp.layers[&"far"] as Sprite2D).visible).override_failure_message("the old far is hidden").is_false()
	var far: Sprite2D = bs.get_node(^"Band_far") as Sprite2D
	var fg: Sprite2D = bs.get_node(^"Band_fg") as Sprite2D
	assert_bool(fg.region_enabled and fg.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED).is_true()
	var cam: Camera2D = Camera2D.new()
	_world.add_child(cam)
	cam.make_current()
	for left: int in [0, 37, 320, 961]:
		cam.global_position = Vector2(float(left) + 320.0, 180.0)
		await get_tree().process_frame
		await get_tree().process_frame
		bs.call(&"place_all")
		var l: float = bs.call(&"left_edge")
		assert_float(l).is_equal(float(left))
		assert_float(far.position.x - l).override_failure_message("far at left %d" % left).is_equal(-roundf(float(left) * 0.03125))
		assert_float(far.position.x).is_equal(roundf(far.position.x))
		assert_float(fg.region_rect.position.x).is_equal(fposmod(roundf(float(left) * 1.25), float(fg.texture.get_width())))
	R56Bands.apply(_world, "training")
	assert_int(sp.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("R56Bands")).size()).override_failure_message("applied twice").is_equal(1)


func test_mill_yard_plates_give_the_rates() -> void:
	var span: float = 6880.0 - 640.0
	for pair: Array in [["far", 1.0 / 32.0], ["mid", 1.0 / 8.0], ["near", 1.0 / 2.0]]:
		var tex: Texture2D = load("res://art/arenas/training56/%s.png" % String(pair[0])) as Texture2D
		assert_object(tex).override_failure_message(String(pair[0])).is_not_null()
		assert_int(tex.get_height()).is_equal(360)
		var rate: float = (float(tex.get_width()) - 640.0) / span
		assert_float(absf(rate - float(pair[1]))).override_failure_message("%s rate %f" % [pair[0], rate]).is_less(0.001)


func test_every_place_file_points_at_real_pictures_and_layers() -> void:
	var names: Array[String] = ["sky", "far", "far_emit", "mid", "mid_emit", "near", "near_emit", "play", "play_emit", "fg"]
	for place: String in ["town", "training", "evening"]:
		var cfg: Dictionary = R56Bands.read(place)
		assert_bool(cfg.has("spaces")).override_failure_message(place + ": no spaces").is_true()
		var spaces: Dictionary = cfg["spaces"] as Dictionary
		for sid: Variant in spaces.keys():
			var e: Dictionary = spaces[sid] as Dictionary
			for n: Variant in e.get("hide", []) as Array:
				assert_bool(names.has(String(n))).override_failure_message("%s/%s hides an unknown layer %s" % [place, sid, n]).is_true()
			var sw: Dictionary = e.get("swap", {}) as Dictionary
			for k: Variant in sw.keys():
				assert_bool(names.has(String(k))).is_true()
				assert_object(R56Bands.tex_of(String(sw[k]))).override_failure_message(String(sw[k])).is_not_null()
			for b: Variant in (e.get("bands", []) as Array) + (e.get("pieces", []) as Array):
				var d: Dictionary = b as Dictionary
				var tex: Texture2D = R56Bands.tex_of(String(d.get("png", "")))
				assert_object(tex).override_failure_message("%s/%s: %s" % [place, sid, d.get("png", "")]).is_not_null()
				var r: float = float(d.get("rate", 1.0))
				assert_bool(r >= 0.0 and r <= 1.5).override_failure_message("%s rate %f" % [d.get("png", ""), r]).is_true()
				if tex != null and bool(d.get("wrap", false)):
					assert_int(tex.get_width()).override_failure_message("a looped band narrower than the screen still covers it").is_greater(0)
