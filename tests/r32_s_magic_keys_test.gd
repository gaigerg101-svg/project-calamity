extends GdUnitTestSuite
## Run 32 S (GG 18 Nov: "every time it does magic you should be able to look at them with your arrow keys or like move between them"):
## Left / Right arrows browse the magic (the right-click specials of the weapon in hand), the name shown; WASD moves him, the arrows no
## longer do (main's decision, docs/goal32/PLAN.md taste check 3). The Grimoire's cursor already moves on the same arrows. Saved
## bindings migrate (GameSettings INPUT_VERSION 4). The pad's bumpers still browse; the d-pad still picks weapons.

var _hero: Hero
var _toasts: Array[String] = []


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 U: this suite pins the toast "RIGHT CLICK: <name>" (the OFF side; ON shows the special's name alone, tests/r34_u_hints_test.gd)
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	HeroHud.enabled = false
	_toasts.clear()
	Events.hud_toast.connect(_on_toast)


func after_test() -> void:
	if Events.hud_toast.is_connected(_on_toast):
		Events.hud_toast.disconnect(_on_toast)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	GameSettings.reset_store()
	F2Tunables.end_test()


func _on_toast(msg: String, _kind: StringName) -> void:
	_toasts.append(msg)


func _key(k: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	return e


func _has(action: StringName, e: InputEvent) -> bool:
	for x: InputEvent in InputMap.action_get_events(action):
		if GameSettings.same_input(x, e):
			return true
	return false


func test_arrows_browse_the_magic_and_wasd_moves() -> void:
	assert_bool(_has(&"special_prev", _key(KEY_LEFT))).is_true()
	assert_bool(_has(&"special_next", _key(KEY_RIGHT))).is_true()
	assert_bool(_has(&"move_left", _key(KEY_LEFT))).override_failure_message("the left arrow still moves him").is_false()
	assert_bool(_has(&"move_right", _key(KEY_RIGHT))).override_failure_message("the right arrow still moves him").is_false()
	assert_bool(_has(&"move_left", _key(KEY_A))).is_true()
	assert_bool(_has(&"move_right", _key(KEY_D))).is_true()


func test_the_right_arrow_cycles_and_shows_the_name() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.ichor = 20
	assert_bool(SkillNodes.buy(&"sword_spin")).is_true()
	var start: StringName = Loadout.rmb_of(&"ferrum")
	_hero.combat._unhandled_input(_key(KEY_RIGHT))
	assert_int(_hero.combat.special_cycles).is_equal(1)
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_not_equal(String(start))
	assert_bool(_toasts.any(func(t: String) -> bool: return t.begins_with("RIGHT CLICK: ") and t.length() > 13)).override_failure_message("no name shown: %s" % [_toasts]).is_true()
	_hero.combat._unhandled_input(_key(KEY_LEFT))
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal(String(start))


func test_one_spell_still_shows_its_name() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	if _hero.combat.owned_specials(_hero.combat.weapon).size() != 1:
		return  # (only meaningful with one owned special: the start kit)
	_hero.combat._unhandled_input(_key(KEY_RIGHT))
	assert_bool(_toasts.size() > 0).override_failure_message("the arrow said nothing with one spell").is_true()


func test_saved_bindings_lose_the_arrows() -> void:
	var store: ConfigStore = ConfigStore.new("", false)
	GameSettings.reset_store(store)
	store.set_config(GameSettings.INPUT_META, "version", 3)
	store.set_config(GameSettings.INPUT_SECTION, "move_left", [_key(KEY_A), _key(KEY_LEFT)])
	var changed: Array[StringName] = GameSettings.migrate_inputs()
	assert_array(changed).contains([&"move_left"])
	var ml: Array = store.get_config(GameSettings.INPUT_SECTION, "move_left", [])
	assert_int(ml.size()).override_failure_message("GG's A kept, the arrow gone").is_equal(1)


func test_the_grimoire_cursor_moves_on_the_arrows() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/ui/skill_tree_screen.gd")
	assert_str(src).contains("KEY_LEFT, KEY_A:\n\t\t\t\tmove_cursor(-1, 0)")
	assert_str(src).contains("KEY_RIGHT, KEY_D:\n\t\t\t\tmove_cursor(1, 0)")
