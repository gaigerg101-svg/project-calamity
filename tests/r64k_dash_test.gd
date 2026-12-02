extends GdUnitTestSuite
## Run 64 K (P6, GG 2 Dec 07:56: "it should also work if you double press a or d"): with FEEL > R64 POLISH ON and SETTINGS > DOUBLE-TAP DASH ON a
## double press dashes again, tighter than Run 35: the same direction within 10 ticks, a press that turns him never starts a pair, no jump pressed in
## the 6 ticks before the second press. OFF (the row or the setting): the dash on its key only (FEEL > R62 DASH KEY ONLY), as in Run 63.
## Seen red: before the hunks R35Move.dash_dir returned 0 for every double-tap with R62 DASH KEY ONLY ON. Pins: R64 POLISH, R62 DASH KEY ONLY, R35 DASH.

var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R35Move.register_f2()
	R62Scope.register_f2()
	R64Scope.register_f2()
	F2Tunables.set_value(R35Move.DASH_ROW, true)
	F2Tunables.set_value(R62Scope.ROW_DASH_KEY, true)
	R64KDash.force_setting = -1
	R64KDash.window_override = -1
	R64KDash.jump_guard_override = -1
	GameSettings.reset_store(ConfigStore.new("", false))


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R64KDash.force_setting = -1
	R64KDash.window_override = -1
	R64KDash.jump_guard_override = -1
	GameSettings.reset_store()
	F2Tunables.end_test()


func test_the_rule_is_on_only_with_the_row_and_the_setting() -> void:
	F2Tunables.set_value(R64Scope.ROW_POLISH, false)
	assert_bool(R64KDash.on()).is_false()
	F2Tunables.set_value(R64Scope.ROW_POLISH, true)
	assert_bool(R64KDash.on()).is_true()  # the setting's default is ON
	GameSettings.set_value(R64KDash.SETTING, false)
	assert_bool(R64KDash.on()).is_false()
	GameSettings.set_value(R64KDash.SETTING, true)
	assert_bool(R64KDash.on()).is_true()


## The detector, pure: same direction within 10 ticks pairs; 11 does not; a turning first press never arms; a jump 6 ticks before blocks.
func test_the_tight_detector() -> void:
	var m: R35Move = R35Move.new()
	assert_int(m.r64k_feed(100, 1, 1)).is_equal(0)
	assert_int(m.r64k_feed(110, 1, 1)).is_equal(1)  # 10 ticks: a pair
	m.reset()
	assert_int(m.r64k_feed(200, 1, 1)).is_equal(0)
	assert_int(m.r64k_feed(211, 1, 1)).is_equal(0)  # 11 ticks: no pair (this press arms a new one)
	m.reset()
	assert_int(m.r64k_feed(300, -1, 1)).is_equal(0)  # the press turned him: it never starts a pair
	assert_int(m.r64k_feed(305, -1, -1)).is_equal(0)  # so this is only the first of a pair
	assert_int(m.r64k_feed(310, -1, -1)).is_equal(-1)
	m.reset()
	assert_int(m.r64k_feed(400, 1, 1)).is_equal(0)
	assert_int(m.r64k_feed(404, -1, -1)).is_equal(0)  # the other direction breaks the pair
	m.reset()
	m.r64k_jump_tick = 500
	assert_int(m.r64k_feed(498, 1, 1)).is_equal(0)
	assert_int(m.r64k_feed(506, 1, 1)).is_equal(0)  # a jump 6 ticks before the second press: refused
	assert_int(m.r64k_jump_blocked).is_equal(1)
	m.reset()
	m.r64k_jump_tick = 500
	assert_int(m.r64k_feed(503, 1, 1)).is_equal(0)
	assert_int(m.r64k_feed(507, 1, 1)).is_equal(1)  # 7 ticks after the jump: a pair


## A real hero on a floor: two fresh presses of RIGHT 6 ticks apart dash with the row ON; with it OFF (R62 DASH KEY ONLY ON) he only walks.
func test_a_real_double_tap_dashes_on_and_never_off() -> void:
	var got: Dictionary = {}
	for on: bool in [true, false]:
		F2Tunables.set_value(R64Scope.ROW_POLISH, on)
		_hero = MoveKit.arena(get_tree(), Vector2(0.0, MoveKit.FLOOR_Y - 30.0), "crisp", false)
		Kit.force_active = -1
		for _i: int in 80:  # on the floor, a dash charge ready
			await get_tree().physics_frame
		_hero.facing = 1
		var dashed: bool = false
		for t: int in 40:
			if t == 1:
				Input.action_press(&"move_right")
			if t == 3:
				Input.action_release(&"move_right")
			if t == 7:
				Input.action_press(&"move_right")
			if t == 10:
				Input.action_release(&"move_right")
			await get_tree().physics_frame
			if _hero.state == &"dash":
				dashed = true
		got[on] = dashed
		Input.action_release(&"move_right")
		MoveKit.drop(_hero)
		_hero = null
	assert_bool(bool(got[true])).override_failure_message("ON: a double-tap did not dash").is_true()
	assert_bool(bool(got[false])).override_failure_message("OFF: a double-tap dashed (R62 DASH KEY ONLY)").is_false()


## The settings page shows DOUBLE-TAP DASH only with the row ON; its saved value lives in settings.cfg (a store at user://tests/, never his).
func test_the_settings_row_and_its_saved_value() -> void:
	var path: String = "user://tests/r64k_settings.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameSettings.reset_store(ConfigStore.new(path, true))
	assert_bool(bool(GameSettings.value(R64KDash.SETTING))).is_true()  # a fresh profile: ON
	GameSettings.set_value(R64KDash.SETTING, false)
	GameSettings.reset_store(ConfigStore.new(path, true))
	assert_bool(bool(GameSettings.value(R64KDash.SETTING))).is_false()  # read back from the file
	F2Tunables.set_value(R64Scope.ROW_POLISH, true)
	assert_bool(R64KDash.shown()).is_true()
	F2Tunables.set_value(R64Scope.ROW_POLISH, false)
	assert_bool(R64KDash.shown()).is_false()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## His saved settings (a COPY of the step-0 backup) have no key: the double-tap reads ON there too, and nothing else he saved changes.
func test_his_settings_copy_reads_on() -> void:
	var src: String = "C:/Users/gaige/calamity-saves-backup/r64_start/settings.cfg"
	if not FileAccess.file_exists(src):
		return
	var dst: String = "user://tests/r64k_gg_settings.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	DirAccess.copy_absolute(src, ProjectSettings.globalize_path(dst))
	var before: String = FileAccess.get_file_as_string(dst)
	GameSettings.reset_store(ConfigStore.new(dst, true))
	assert_bool(bool(GameSettings.value(R64KDash.SETTING))).is_true()
	assert_str(FileAccess.get_file_as_string(dst)).is_equal(before)  # a read writes nothing
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dst))
