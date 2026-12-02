extends GdUnitTestSuite
## Night 02 A2: the skill tree screen (Tab): the pause, the hero's input lock, Tab through the HUD, the relic switch. Run 06 C2 replaced the
## screen's look and layout (grimoire pages): the rest of it is tested in r6_c2_tree_test.

var _hero: Hero
var _screen: SkillTreeScreen


func before_test() -> void:
	F2Tunables.clear_for_test()
	SkillTree.reset()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true


func after_test() -> void:
	if is_instance_valid(_screen):
		_screen.close()
	get_tree().paused = false
	_screen = null
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroCombat.showcase_only = true
	HeroHud.enabled = true
	F2Tunables.end_test()
	SkillTree.reset()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _open() -> SkillTreeScreen:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_screen = SkillTreeScreen.attach(_hero)
	return _screen


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


func test_opening_pauses_the_game_and_locks_the_hero_and_closing_gives_both_back() -> void:
	var s: SkillTreeScreen = _open()
	await _wait(2)
	s.open()
	assert_bool(get_tree().paused).is_true()
	assert_bool(_hero.input.is_locked(SkillTreeScreen.LOCK_REASON)).is_true()
	s._unhandled_input(_key(KEY_TAB))
	assert_bool(s.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_bool(_hero.input.is_locked()).is_false()


func test_a_click_on_a_movement_relic_switches_it_like_the_night_02_screen() -> void:
	var s: SkillTreeScreen = _open()
	F2Tunables.set_value(SkillTree.ALL_ID, false)
	s.open()
	s.set_page(&"movement")
	var rect: Rect2 = TreePages.node_by_id(&"movement", &"skill:glide")["rect"]
	assert_str(String(s.node_at(rect.get_center()))).is_equal("skill:glide")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = TreePages.node_by_id(&"movement", &"skill:double_jump")["rect"].get_center()
	s._unhandled_input(click)  # the first relic on: the ones after it stay off
	assert_bool(SkillTree.is_unlocked(&"double_jump")).is_true()
	assert_bool(SkillTree.is_unlocked(&"glide")).is_false()
	click.position = rect.get_center()
	s._unhandled_input(click)  # glide is not next in line yet (grapple is): the screen says so and changes nothing
	assert_bool(SkillTree.is_unlocked(&"glide")).is_false()
	assert_bool(s.node_at(Vector2(2.0, 2.0)) == &"").is_true()


func test_tab_in_play_opens_the_screen_through_the_hud() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var hud: HeroHud = HeroHud.attach(_hero)
	_screen = hud.screen
	assert_object(_screen).is_not_null()
	await _wait(3)
	Input.action_press(&"skills")
	await _wait(3)
	Input.action_release(&"skills")
	assert_bool(_screen.is_open).override_failure_message("Tab did not open the skill screen").is_true()
	_screen._unhandled_input(_key(KEY_ESCAPE))
	assert_bool(_screen.is_open).is_false()
	assert_bool(get_tree().paused).is_false()
