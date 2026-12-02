extends GdUnitTestSuite
## Run 21 lane B (P1): the opening falls through the layered storm sky (far / mid / near, whole pixels, the near layer wraps) and its
## lesson footholds are drawn islands sized to their pictures; OFF gives Run 20's single backdrop.

const ROOM: String = "res://rooms/finale/opening.tscn"
const LAYERS: Array[String] = ["far", "mid", "near"]

var _room: OpeningFall


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as OpeningFall
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(2)


func test_the_layers_are_native_and_alpha_clean() -> void:
	for n: String in LAYERS:
		var t: Texture2D = load(OpeningFall.SKY_DIR + n + ".png") as Texture2D
		assert_object(t).is_not_null()
		assert_int(t.get_width()).is_equal(640)
		var img: Image = t.get_image()
		var bad: int = 0
		for y: int in range(0, img.get_height(), 3):
			for x: int in range(0, img.get_width(), 3):
				var a: float = img.get_pixel(x, y).a
				if a != 0.0 and a != 1.0:
					bad += 1
		assert_int(bad).override_failure_message("%s: %d half-alpha pixels" % [n, bad]).is_equal(0)


func test_the_sky_follows_the_fall_in_whole_pixels() -> void:
	await _load()
	assert_int(_room.sky_layers.size()).is_equal(4)
	assert_object(_room.find_child("IntroBackdrop", true, false)).override_failure_message("the old backdrop is replaced").is_null()
	var far0: float = _room.sky_layers[&"far"].position.y
	var near0: float = _room.sky_layers[&"near"].position.y
	for i: int in 300:
		await _wait(1)
		for k: StringName in _room.sky_layers:
			var p: Vector2 = _room.sky_layers[k].position
			assert_bool(p == p.round()).override_failure_message("%s off the pixel grid" % k).is_true()
	assert_int(_room.field.scrolled).is_greater(0)
	assert_float(_room.sky_layers[&"near"].position.y).is_not_equal(near0)
	# the far sky moves least: never more than the near cloud
	assert_float(absf(_room.sky_layers[&"far"].position.y - far0)).is_less_equal(absf(float(_room.field.scrolled) * OpeningFall.NEAR_RATE))
	# the two near copies tile with no gap
	assert_float(_room.sky_layers[&"near2"].position.y - _room.sky_layers[&"near"].position.y).is_equal(float(_room._near_h))


func test_the_footholds_are_drawn_islands() -> void:
	await _load()
	var seen: Dictionary[String, bool] = {}
	for i: int in 2400:
		await _wait(1)
		if _room.stage == &"lesson":
			seen[String(_room._lesson()["id"])] = true
			if String(_room._lesson()["id"]) == "drift" and _room._line.size() >= 2 and not seen.has("line_checked"):
				await _wait(1)
				var prev: Texture2D = null
				for p: FallDebris in _room._line:
					var s2: Sprite2D = p.get_meta(&"r21_skin", null) as Sprite2D
					assert_object(s2).override_failure_message("a drift stone not drawn as an islet").is_not_null()
					if s2 != null:
						assert_bool(s2.texture != prev).override_failure_message("two neighbouring islets alike").is_true()
						prev = s2.texture
				seen["line_checked"] = true
			if is_instance_valid(_room._target):
				var sk: Sprite2D = _room._target.get_meta(&"r21_skin", null) as Sprite2D
				assert_object(sk).override_failure_message("lesson %s foothold not drawn" % _room._lesson()["id"]).is_not_null()
				assert_int(sk.texture.get_width()).is_equal(_room._target.size.x)
				assert_float(_room._target.self_modulate.a).is_equal(0.0)
		if _room.stage == &"over" or _room.stage == &"catch":
			break
	assert_bool(seen.has("attack") and seen.has("parry") and seen.has("line_checked")).is_true()
	assert_int(_room.skinned).is_greater_equal(3)
	print("R21B SKY: %d pieces drawn as islands, lessons %s" % [_room.skinned, str(seen.keys())])


