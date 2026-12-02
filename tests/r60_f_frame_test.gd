extends GdUnitTestSuite
## Run 60 F (UI > R60 FRAME, R60Scope.frame()): pinned ON and OFF in every case.
## M1: the Preloader waits while the title's eye intro plays (row ON); the hero warm moves under the ink before CHAPTER 1.
## U3: a player's Esc menu: RESUME, SETTINGS, RESTART ROOM (where it is safe), TITLE (asks once), QUIT; TITLE and RESTART ROOM hidden while an
## ink is up; RESTART ROOM never in a boss arena. OFF: Run 59's rows exactly.
## U4: the first boot's window (no window key saved): fullscreen on an exact 640x360 multiple, else the biggest windowed whole scale that fits
## (a faked 1366x768 gives 2x); a saved choice always wins and nothing is written to the settings.

var _menu: PauseMenu = null
var _ink: StoryInk = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R58Scope.register_f2()
	GameSettings.reset_store(ConfigStore.new("", false))
	GameSettings.reset_window_boot()
	GameSettings.r60_first_boot_applied = []
	R60Frame.fake_screen = Vector2i.ZERO
	R60Frame.fake_usable = Vector2i.ZERO
	R60Frame.log.clear()
	R60Frame.fake_scene = "res://rooms/forest/forest.tscn"  # a place (the runner's own scene has no path)
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_menu):
		_menu.free()
	_menu = null
	if is_instance_valid(_ink):
		_ink.free()
	_ink = null
	StoryInk.current = null
	GameSettings.force_live = false
	GameSettings.reset_store()
	GameSettings.reset_window_boot()
	GameSettings.r60_first_boot_applied = []
	R60Frame.fake_screen = Vector2i.ZERO
	R60Frame.fake_usable = Vector2i.ZERO
	R60Frame.fake_scene = ""
	get_tree().paused = false
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R60Scope.ROW_FRAME, on)
	assert_bool(R60Scope.frame()).is_equal(on)


func _new_menu() -> PauseMenu:
	_menu = PauseMenu.new()
	add_child(_menu)
	return _menu


# ------------------------------------------------------------------ M1
func test_the_preloader_waits_out_the_intro_with_the_row_on() -> void:
	var t: ShowcaseTitle = ShowcaseTitle.new()
	var p: Preloader = Preloader.new()
	t.add_child(p)
	t.card = &"title"
	t.card_f = 3
	_row(true)
	assert_bool(p._r60_hold()).is_true()
	t.card_f = ShowcaseTitle.INTRO_F
	assert_bool(p._r60_hold()).is_false()
	t.card = &"name"
	t.card_f = 0
	assert_bool(p._r60_hold()).is_false()
	t.sky.free()  # the title's own members, made with it and never added (it never entered the tree)
	t._face.free()
	t.free()


# ------------------------------------------------------------------ U3
func test_a_players_menu_has_restart_room_and_title_with_the_row_on() -> void:
	_row(true)
	var ids: Array[StringName] = _new_menu().item_ids()
	assert_bool(ids.has(&"title")).is_true()
	assert_int(ids.find(&"title")).is_equal(ids.find(&"quit") - 1)
	assert_bool(ids.has(&"restart")).is_true()
	var labels: Array[String] = []
	for r: Dictionary in _menu.rows():
		labels.append(String(r["label"]))
	assert_array(labels).contains(["TITLE", "RESTART ROOM"])


func test_with_the_row_off_the_menu_is_run_59s() -> void:
	_row(false)
	var ids: Array[StringName] = _new_menu().item_ids()
	assert_bool(ids.has(&"title")).is_false()
	var labels: Array[String] = []
	for r: Dictionary in _menu.rows():
		labels.append(String(r["label"]))
	assert_array(labels).contains(["SHRINE RESTART"])
	assert_array(labels).not_contains(["TITLE", "RESTART ROOM"])


func test_title_asks_once_then_leaves() -> void:
	_row(true)
	var went: Array[int] = [0]
	_new_menu().title_handler = func() -> void: went[0] += 1
	_menu._run(&"title")
	assert_int(went[0]).is_equal(0)
	assert_str(_menu.warning).is_equal(R60Frame.TITLE_ASK)
	_menu._run(&"title")
	assert_int(went[0]).is_equal(1)


func test_title_and_restart_are_hidden_while_an_ink_is_up() -> void:
	_row(true)
	_ink = StoryInk.new()
	_ink.k = 1.0
	StoryInk.current = _ink
	var ids: Array[StringName] = _new_menu().item_ids()
	assert_bool(ids.has(&"title")).is_false()
	assert_bool(ids.has(&"restart")).is_false()
	assert_bool(ids.has(&"quit")).is_true()


func test_restart_room_is_never_offered_in_a_boss_arena() -> void:
	for p: String in ["res://rooms/boss/forest_boss.tscn", "res://rooms/boss/wasteland_r57.tscn", "res://rooms/boss/cairnspire_r59.tscn", "res://rooms/snow/boss/rimefang_arena.tscn", "res://rooms/snow/boss49/arena49.tscn"]:
		assert_bool(R60Frame.boss_arena(p)).override_failure_message(p).is_true()
	assert_bool(R60Frame.boss_arena("res://rooms/snow/ridge.tscn")).is_false()


# ------------------------------------------------------------------ U4
func test_the_first_boot_fit() -> void:
	var cases: Array = [
		[Vector2i(1920, 1080), Vector2i(1920, 1040), 3, true],
		[Vector2i(2560, 1440), Vector2i(2560, 1400), 4, true],
		[Vector2i(3840, 2160), Vector2i(3840, 2120), 6, true],
		[Vector2i(1366, 768), Vector2i(1366, 728), 2, false],
		[Vector2i(3840, 2400), Vector2i(3840, 2340), 5, false],
		[Vector2i(1280, 800), Vector2i(1280, 760), 2, false],
		[Vector2i(1024, 768), Vector2i(1024, 728), 1, false],
	]
	for c: Array in cases:
		R60Frame.fake_screen = c[0]
		R60Frame.fake_usable = c[1]
		var fb: Array = R60Frame.first_boot()
		assert_int(int(fb[0])).override_failure_message("%s -> %s" % [str(c[0]), str(fb)]).is_equal(int(c[2]))
		assert_bool(bool(fb[1])).override_failure_message("%s -> %s" % [str(c[0]), str(fb)]).is_equal(bool(c[3]))


func test_a_saved_window_wins_and_the_first_boot_writes_nothing() -> void:
	_row(true)
	GameSettings.force_live = true
	R60Frame.fake_screen = Vector2i(1366, 768)
	R60Frame.fake_usable = Vector2i(1366, 728)
	GameSettings.apply_all()  # nothing saved: the first boot's fit
	assert_array(GameSettings.r60_first_boot_applied).is_equal([2, false])
	assert_bool(GameSettings._store().has_section_key(GameSettings.VIDEO_SECTION, "window_scale")).is_false()
	assert_bool(GameSettings._store().has_section_key(GameSettings.VIDEO_SECTION, "fullscreen")).is_false()
	GameSettings.reset_window_boot()
	GameSettings.r60_first_boot_applied = []
	GameSettings._store().set_config(GameSettings.VIDEO_SECTION, "window_scale", 3)  # GG's saved x3
	GameSettings.apply_all()
	assert_array(GameSettings.r60_first_boot_applied).is_empty()
	assert_int(GameSettings.window_applies).is_equal(1)
	assert_int(int(GameSettings._store().get_config(GameSettings.VIDEO_SECTION, "window_scale", 0))).is_equal(3)


func test_with_the_row_off_the_first_boot_does_nothing() -> void:
	_row(false)
	GameSettings.force_live = true
	GameSettings.apply_all()
	assert_array(GameSettings.r60_first_boot_applied).is_empty()
	assert_int(GameSettings.window_applies).is_equal(0)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
