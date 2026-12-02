extends GdUnitTestSuite
## Day 02 step A3: the F2 "aim debug" toggle (Cheats tab, off by default): a 1 px solid line from the chest to the aim, plus the
## aim index and its source as text in the pixel font.

var _hero: Hero
var _menu: PlaytestMenu


func before_test() -> void:
	GameSettings.reset_store()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.set_value(&"aim_debug", false, false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	GameSettings.reset_store()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _setup() -> PlaytestMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	_menu = PlaytestMenu.new()
	_hero.get_parent().add_child(_menu)
	return _menu


func test_aim_debug_is_off_by_default_and_a_cheats_row() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	assert_bool(bool(m.value_of(&"aim_debug"))).is_false()
	assert_bool(bool(m.default_of(&"aim_debug"))).is_false()
	assert_int(m.tab_of(&"aim_debug")).is_equal(3)
	assert_object(_hero.get_parent().get_node_or_null("AimOverlay")).is_null()


func test_the_toggle_adds_and_removes_the_overlay_in_the_world() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	m.set_value(&"aim_debug", true, false)
	var o: AimOverlay = _hero.get_parent().get_node_or_null("AimOverlay") as AimOverlay
	assert_object(o).is_not_null()
	assert_object(o.hero).is_same(_hero)
	assert_vector(o.scale).is_equal(Vector2.ONE)
	assert_float(o.rotation).is_equal(0.0)
	m.set_value(&"aim_debug", false, false)
	await get_tree().process_frame
	assert_bool(is_instance_valid(o) and not o.is_queued_for_deletion()).is_false()


func test_the_text_names_the_index_the_source_and_the_side() -> void:
	var m: PlaytestMenu = _setup()
	await get_tree().physics_frame
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(50.0, -50.0)
	await get_tree().physics_frame
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(60.0, -60.0)  # it moved: the mouse aims
	await get_tree().physics_frame
	var t: String = m.aim_debug_text()
	assert_str(t).contains("AIM 11")  # 45 degrees up on the ground: index 11
	assert_str(t).contains("45 DEG")
	assert_str(t).contains("FROM MOUSE")
	assert_str(t).contains("AIM SIDE RIGHT")
	assert_str(t).contains("BODY RIGHT")
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(-70.0, 20.0)
	await get_tree().physics_frame
	t = m.aim_debug_text()
	assert_str(t).contains("AIM SIDE LEFT")
	assert_str(t).contains("BODY RIGHT")  # the body only turns when the movement or the visual says so
	assert_str(t).contains("FROM MOUSE")


func test_the_line_is_one_pixel_solid_and_touches_both_ends() -> void:
	for pair: Array in [[Vector2i(0, 0), Vector2i(40, -40)], [Vector2i(5, 5), Vector2i(-30, 9)], [Vector2i(0, 0), Vector2i(0, -50)],
			[Vector2i(0, 0), Vector2i(60, 0)], [Vector2i(3, 3), Vector2i(3, 3)]]:
		var a: Vector2i = pair[0]
		var b: Vector2i = pair[1]
		var px: Array[Vector2i] = AimOverlay.line_pixels(a, b)
		assert_vector(Vector2(px[0])).is_equal(Vector2(a))
		assert_vector(Vector2(px[px.size() - 1])).is_equal(Vector2(b))
		assert_int(px.size()).is_equal(maxi(absi(b.x - a.x), absi(b.y - a.y)) + 1)  # one pixel per step along the long axis: 1 px thick
		for i: int in range(1, px.size()):  # connected: neighbours are at most one pixel apart on each axis
			assert_int(maxi(absi(px[i].x - px[i - 1].x), absi(px[i].y - px[i - 1].y))).is_equal(1)


func test_the_colours_are_palette_colours_and_the_font_is_the_native_pixel_font() -> void:
	var pal: Array[String] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	for e: Dictionary in ((parsed as Dictionary)["master"] as Array):
		pal.append(String(e["hex"]).trim_prefix("#").to_lower())
	for c: Color in [AimOverlay.MOUSE_C, AimOverlay.STICK_C, AimOverlay.KEYS_C, AimOverlay.FACING_C]:
		assert_bool(pal.has(c.to_html(false).to_lower())).override_failure_message(c.to_html(false)).is_true()
		assert_float(c.a).is_equal(1.0)
	assert_int(PlaytestMenu.SIZE).is_equal(16)
