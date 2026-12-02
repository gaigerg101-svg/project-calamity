extends GdUnitTestSuite
## Run 21 lead (UI): the HUD's drawn plate sits under the slots and the bars (F2 MENU > R21 HUD PLATE), and the Ichor counter is hidden
## in the story's rooms (F2 MENU > R21 NO ICHOR IN THE STORY); both OFF = Run 20.

var _hero: Hero
var _scene: Node
var _old_scene: Node


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroHud.card_seen = true


func after_test() -> void:
	if _old_scene != null:
		get_tree().current_scene = _old_scene
	_old_scene = null
	if is_instance_valid(_scene):
		_scene.queue_free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	HeroHud.card_seen = false
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hud() -> HeroHud:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return HeroHud.attach(_hero)


func _as_story_room() -> void:
	_scene = Node.new()
	_scene.scene_file_path = "res://rooms/showcase/landing.tscn"
	get_tree().root.add_child(_scene)
	_old_scene = get_tree().current_scene
	get_tree().current_scene = _scene


func test_the_plate_is_under_the_slots_and_bars_and_drawn_at_native_size() -> void:
	var hud: HeroHud = _hud()
	await _wait(2)
	var plate: Control = hud.parts.get(&"Plate", null) as Control
	assert_object(plate).is_not_null()
	var tex: Texture2D = UiStyle.hud("r21_plate")
	assert_object(tex).is_not_null()
	assert_vector(Vector2(tex.get_size())).is_equal(plate.size)
	assert_bool(HeroHud.plate_on()).is_true()
	for k: StringName in [&"WeaponIcon", &"SpecialIcon", &"HealthBar"]:  # drawn after (over) the plate, inside it
		var p: Control = hud.parts[k] as Control
		assert_int(p.get_index()).is_greater(plate.get_index())
		assert_bool(Rect2(plate.position, plate.size).encloses(Rect2(p.position, Vector2(p.size.x, minf(p.size.y, 12.0))))).override_failure_message(String(k)).is_true()
	var img: Image = tex.get_image()
	for y: int in img.get_height():  # zero-mixel: alpha is 0 or 255
		for x: int in img.get_width():
			var a: float = img.get_pixel(x, y).a
			assert_bool(a == 0.0 or a == 1.0).is_true()


func test_the_ichor_counter_hides_in_story_rooms_only() -> void:
	var hud: HeroHud = _hud()
	await _wait(2)
	assert_bool(hud.ichor_shown()).override_failure_message("the arena is not a story room").is_true()
	_as_story_room()
	assert_bool(hud.ichor_shown()).override_failure_message("the landing room is a story room").is_false()


func test_the_title_plaque_covers_the_lockup_and_is_drawn_at_native_size() -> void:
	assert_bool(ShowcaseTitle.cartouche_on()).is_true()
	var tex: Texture2D = load(ShowcaseTitle.CARTOUCHE) as Texture2D
	assert_object(tex).is_not_null()
	var r: Rect2 = Rect2(ShowcaseTitle.CARTOUCHE_AT, Vector2(tex.get_size()))
	var lockup: Rect2 = Rect2(Vector2(320 - ShowcaseTitle.RULE_HALF, ShowcaseTitle.RULE_Y - 40), Vector2(ShowcaseTitle.RULE_HALF * 2, 58))
	assert_bool(r.encloses(lockup)).override_failure_message("plaque %s, lockup %s" % [r, lockup]).is_true()
	var img: Image = tex.get_image()
	for y: int in img.get_height():
		for x: int in img.get_width():
			var a: float = img.get_pixel(x, y).a
			assert_bool(a == 0.0 or a == 1.0).is_true()
