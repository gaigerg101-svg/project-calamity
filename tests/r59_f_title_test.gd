extends GdUnitTestSuite
## Run 59 F (N16; GG 30 Nov 17:58: "when you open up game it should act like youre starting it like its the real game, tehre will still be a
## button to take you to the alb"): UI > R59 TITLE (`r59_title`, R59Scope.title(), on the STORY tab), pinned ON and OFF in every case.
## ON: NEW GAME, CONTINUE (dim with no save), SETTINGS, THE LAB, QUIT; THE HALL / OPENING / TRIALS only with TEST MODE; TEST MODE is reachable
## from a fresh profile: title -> SETTINGS -> TEST MODE -> F2 works; QUIT asks once; F1 / F2 / F3 / F9 / H only with TEST MODE.
## OFF: Run 58's title entries and every dev key.

const TITLE: String = "res://rooms/showcase/title.tscn"

var _t: ShowcaseTitle = null
var _handled: int = 0
var _test_mode_was: bool = false
var _chain_was: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	Loadout.register_f2()
	_test_mode_was = Loadout.test_mode
	Loadout.test_mode = false
	_chain_was = Chain.chain_path
	Chain.chain_path = "user://tests/r59_f_title_chain.cfg"
	if FileAccess.file_exists(Chain.chain_path):
		DirAccess.remove_absolute(Chain.chain_path)
	_handled = 0
	_r60_pin_rows()  # Run 60 flip proof
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	_r60_unpin_rows()  # Run 60 flip proof
	if _t != null and is_instance_valid(_t):
		_t.free()
	_t = null
	Loadout.test_mode = _test_mode_was
	Chain.chain_path = _chain_was
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R59Scope.ROW_TITLE, on)
	assert_bool(R59Scope.title()).is_equal(on)


func _title() -> ShowcaseTitle:
	_t = (load(TITLE) as PackedScene).instantiate() as ShowcaseTitle
	_t.start_handler = func() -> void: _handled += 1
	get_tree().root.add_child(_t)
	_t.card_f = ShowcaseTitle.INTRO_F  # the moment has played
	return _t


func _take(label: String) -> void:
	_t.entry = _t.shown.find(label)
	assert_int(_t.entry).is_greater_equal(0)
	_t.advance()


func test_with_the_row_off_the_title_is_run_58s() -> void:
	_row(false)
	var want: Array[String] = []
	want.append_array(ShowcaseTitle.ENTRIES)
	if WastelandRoom.title_on():
		want.append(ShowcaseTitle.WASTELAND)
	assert_array(ShowcaseTitle.entries()).is_equal(want)
	assert_bool(ShowcaseTitle.r59_dev_keys()).is_true()


func test_with_the_row_on_a_player_sees_the_real_games_menu_and_no_dev_keys() -> void:
	_row(true)
	assert_array(ShowcaseTitle.entries()).is_equal(ShowcaseTitle.R59_ENTRIES)
	assert_bool(ShowcaseTitle.r59_dev_keys()).is_false()
	Loadout.test_mode = true
	assert_bool(ShowcaseTitle.entries().has("THE HALL")).is_true()
	assert_bool(ShowcaseTitle.entries().has("TRIALS")).is_true()
	assert_bool(ShowcaseTitle.r59_dev_keys()).is_true()


func test_continue_is_dim_with_no_save_and_does_nothing() -> void:
	_row(true)
	_title()
	var i: int = _t.shown.find(ShowcaseTitle.CONTINUE)
	assert_bool(_t.r59_dim(i)).is_true()
	assert_int(_t.entry).is_not_equal(i)
	_take(ShowcaseTitle.CONTINUE)
	assert_str(String(_t.card)).is_equal("title")
	assert_int(_handled).is_equal(0)


func test_quit_asks_once() -> void:
	_row(true)
	_title()
	_take("QUIT")
	assert_bool(_t.r59_quit_armed).is_true()
	assert_int(_handled).is_equal(0)
	_take("QUIT")
	assert_int(_handled).is_equal(1)  # the second press closes the game (the handler stands in for get_tree().quit())


func test_a_fresh_profile_reaches_test_mode_from_the_titles_settings() -> void:
	_row(true)
	_title()
	assert_bool(_t.shown.has("THE HALL")).is_false()
	_take("SETTINGS")
	assert_object(_t.r59_settings).is_not_null()
	assert_str(String(_t.r59_settings.page)).is_equal("settings")
	var ids: Array[StringName] = []
	for r: Dictionary in _t.r59_settings.rows():
		ids.append(r["id"] as StringName)
	assert_bool(ids.has(PauseMenu.R59F_TEST_MODE)).is_true()
	_t.r59_settings.set_value(PauseMenu.R59F_TEST_MODE, true)
	assert_bool(Loadout.test_mode).is_true()
	assert_bool(ShowcaseTitle.r59_dev_keys()).is_true()  # F2 opens now
	_t._r59_close_settings()
	assert_bool(_t.shown.has("THE HALL")).is_true()


func test_new_game_goes_on_as_begin() -> void:
	_row(true)
	_title()
	_take("NEW GAME")
	assert_str(_t.chosen).is_equal("BEGIN")
	assert_bool(_t.card == &"name" or _handled == 1 or _t.card == &"controls").is_true()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false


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
