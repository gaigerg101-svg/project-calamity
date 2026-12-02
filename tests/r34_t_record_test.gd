extends GdUnitTestSuite
## Run 34 lane T item 3: Esc > CHEATS > RECORD (game/test/record_mode.gd): a clean screen for OBS. Every test overlay, toast and mark is hidden
## while it is on, shown again when it is off; the reticle is an option; a player's build (test mode off) is never affected.

var _holder: Node = null


func before_test() -> void:
	RecordMode.reset_for_test()
	Loadout.test_mode = true
	_holder = Node.new()
	get_tree().root.add_child(_holder)


func after_test() -> void:
	if is_instance_valid(_holder):
		_holder.free()
	var t: Node = get_tree().root.get_node_or_null(^"TestToast")
	if t != null:
		t.free()
	RecordMode.reset_for_test()
	Loadout.test_mode = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_it_cycles_off_clean_clean_with_aim() -> void:
	assert_str(RecordMode.label()).is_equal("OFF")
	RecordMode.cycle(1)
	assert_str(RecordMode.label()).is_equal("ON")
	RecordMode.cycle(1)
	assert_str(RecordMode.label()).is_equal("ON + AIM")
	RecordMode.cycle(1)
	assert_str(RecordMode.label()).is_equal("OFF")


func test_a_players_build_is_never_affected() -> void:
	RecordMode.state = &"clean"
	Loadout.test_mode = false
	assert_bool(RecordMode.active()).is_false()
	assert_bool(RecordMode.hides_cursor()).is_false()
	var hb: HitboxOverlay = HitboxOverlay.new()
	_holder.add_child(hb)
	RecordMode.scrub(get_tree())
	assert_bool(hb.visible).is_true()


func test_the_overlays_hide_while_on_and_come_back_when_off() -> void:
	var hb: HitboxOverlay = HitboxOverlay.new()
	var am: AimOverlay = AimOverlay.new()
	var menu: PlaytestMenu = PlaytestMenu.new()
	var hud: HeroHud = HeroHud.new()
	for n: Node in [hb, am, menu, hud]:
		_holder.add_child(n)
	hud.toasts.append({"text": "RIGHT CLICK: SPIN SLASH", "kind": &"info", "f": 100})
	TestToast.say(get_tree(), "A TEST LINE")
	var toast: CanvasLayer = get_tree().root.get_node(^"TestToast") as CanvasLayer
	RecordMode.state = &"clean"
	var n_hidden: int = RecordMode.scrub(get_tree())
	assert_int(n_hidden).is_greater_equal(4)
	assert_bool(hb.visible).is_false()
	assert_bool(am.visible).is_false()
	assert_bool(menu.visible).is_false()
	assert_bool(toast.visible).is_false()
	assert_array(hud.toasts).is_empty()
	RecordMode.state = &"off"
	RecordMode.scrub(get_tree())
	assert_bool(hb.visible).is_true()
	assert_bool(am.visible).is_true()
	assert_bool(menu.visible).is_true()
	assert_bool(toast.visible).is_true()


func test_the_f2_panel_stays_visible_while_it_is_open() -> void:
	var menu: PlaytestMenu = PlaytestMenu.new()
	_holder.add_child(menu)
	menu.set(&"is_open", true)
	RecordMode.state = &"clean"
	RecordMode.scrub(get_tree())
	assert_bool(menu.visible).is_true()
	menu.set(&"is_open", false)


func test_the_reticle_is_an_option() -> void:
	RecordMode.state = &"clean"
	assert_bool(RecordMode.hides_cursor()).is_true()
	assert_bool(RecordMode.aim_shown()).is_false()
	RecordMode.state = &"clean_aim"
	assert_bool(RecordMode.hides_cursor()).is_false()
	assert_bool(RecordMode.aim_shown()).is_true()


func test_the_fast_mark_is_hidden_in_a_clean_take() -> void:
	RecordMode.state = &"clean"
	assert_bool(RecordMode.active()).is_true()  # TestTools hides ">>" while RecordMode.active() (checked by its mark rule)


func test_a_scripted_take_needs_no_test_mode() -> void:
	Loadout.test_mode = false
	RecordMode.state = &"clean"
	assert_bool(RecordMode.active()).is_false()
	RecordMode.launched = true  # tools/record.ps1's --record
	assert_bool(RecordMode.active()).is_true()
	assert_bool(RecordMode.hides_cursor()).is_true()
