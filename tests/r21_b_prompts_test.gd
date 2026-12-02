extends GdUnitTestSuite
## Run 21 lane B (P2): the opening's lessons are drawn key caps that show each action's OWN binding; rebinding a key changes the glyph.

const ROOM: String = "res://rooms/finale/opening.tscn"

var _room: OpeningFall
var _kp: OpeningKeyPrompt


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 U: this old suite pins the opening's caps as Run 33 drew them ("J" + a mouse picture, over his head); the ON side: tests/r34_u_hints_test.gd
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	InputPrompts.last = &"key"


func after_test() -> void:
	InputMap.load_from_project_settings()  # undo the test's rebinding
	if is_instance_valid(_kp):
		_kp.queue_free()
	_kp = null
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _first_key(action: StringName) -> String:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			return InputNames.short(e)
	return "?"


func _prompt() -> OpeningKeyPrompt:
	_kp = OpeningKeyPrompt.new()
	get_tree().root.add_child(_kp)
	return _kp


func test_each_lesson_shows_its_bound_key() -> void:
	var kp: OpeningKeyPrompt = _prompt()
	kp.show_lesson("drift")
	assert_array(kp.glyphs).contains_exactly([_first_key(&"move_left"), _first_key(&"move_right")])
	kp.show_lesson("attack")
	assert_array(kp.glyphs).contains_exactly([_first_key(&"attack_a")])
	assert_bool(kp.mouse_shown).override_failure_message("attack is bound to the left mouse button: the mouse is drawn").is_true()
	kp.show_lesson("parry")
	assert_array(kp.glyphs).contains_exactly([_first_key(&"parry")])
	assert_bool(kp.visible).is_true()
	print("R21B PROMPTS: drift %s, attack %s (+mouse), parry %s" % [str(["A", "D"]), _first_key(&"attack_a"), _first_key(&"parry")])


func test_rebinding_changes_the_glyph() -> void:
	var kp: OpeningKeyPrompt = _prompt()
	kp.show_lesson("parry")
	var before: String = kp.glyphs[0]
	var k: InputEventKey = InputEventKey.new()
	k.physical_keycode = KEY_V
	InputMap.action_erase_events(&"parry")
	InputMap.action_add_event(&"parry", k)
	kp.show_lesson("parry")
	assert_str(kp.glyphs[0]).is_equal("V")
	assert_str(kp.glyphs[0]).is_not_equal(before)
	var m: InputEventKey = InputEventKey.new()
	m.physical_keycode = KEY_Q
	InputMap.action_erase_events(&"move_left")
	InputMap.action_add_event(&"move_left", m)
	kp.show_lesson("drift")
	assert_str(kp.glyphs[0]).is_equal("Q")


func test_the_plate_is_drawn_not_gold() -> void:
	var kp: OpeningKeyPrompt = _prompt()
	kp.show_lesson("parry")
	assert_object(load(OpeningKeyPrompt.CAP_PNG)).is_not_null()
	var img: Image = (load(OpeningKeyPrompt.CAP_PNG) as Texture2D).get_image()
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			assert_bool(c.a == 0.0 or c.a == 1.0).override_failure_message("alpha 0/255 only").is_true()
			if c.a > 0.0:
				assert_bool(c.r > 0.6 and c.g > 0.45 and c.b < 0.35).override_failure_message("no gold on the plate").is_false()


## In the room: the first lesson shows the caps and no text prompt; OFF gives Run 20's words back.
func test_the_room_shows_caps_and_no_words() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as OpeningFall
	_room.name = "World"
	get_tree().root.add_child(_room)
	for i: int in 400:
		await _wait(1)
		if _room.stage == &"lesson":
			break
	assert_str(String(_room.stage)).is_equal("lesson")
	assert_str(_room.keys.lesson_id).is_equal("drift")
	assert_bool(_room.keys.visible).is_true()
	var words: Label = null
	for c: Node in _room.hud.get_children():
		if c is Label and (c as Label).visible:
			words = c as Label
	assert_object(words).override_failure_message("no text prompt while the caps show").is_null()
	# the plate never covers his drawing
	var feet: Vector2 = _room.hero.get_global_transform_with_canvas().origin
	var body: Rect2 = Rect2(feet.x - 12.0, feet.y - 56.0, 24.0, 56.0)
	assert_bool(_room.keys.plate_rect().intersects(body)).is_false()


## On a pad the caps show the pad's own names (or the key when the action has no pad input), and no mouse is drawn.
func test_on_a_pad_no_mouse_and_pad_names() -> void:
	InputPrompts.last = &"pad"
	var kp: OpeningKeyPrompt = _prompt()
	kp.show_lesson("attack")
	assert_bool(kp.mouse_shown).is_false()
	var want: String = InputPrompts.pad_label(&"attack_a")
	assert_str(kp.glyphs[0]).is_equal(want if want != "" else _first_key(&"attack_a"))
	InputPrompts.last = &"key"
