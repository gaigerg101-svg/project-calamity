extends GdUnitTestSuite
## Run 61 F (N7 / N8, STORY > R61 MENU, R61Scope.menu(): pinned ON and OFF in every case). GG 1 Dec: "when you press espape it shoule not
## have all the lab stuff and jump to that ... a concise menu resume settings meain menu ect, save game, but at the main menu theres a
## cheat/lab toggle ... it should start turned off". The title: CHEATS / LAB: OFF before QUIT (TEST MODE); THE LAB only when it is ON. Esc:
## RESUME, SETTINGS, SAVE GAME, MAIN MENU, QUIT; the lab's rows only with the toggle ON. SAVE GAME writes the checkpoint now. A saved TEST MODE
## is turned OFF once (loadout.cfg's r61_migrated; MIGRATIONS[24]'s companion). OFF: Run 60's menus.

const CHAIN: String = "user://tests/r61f_chain.cfg"
const LOADOUT: String = "user://tests/r61f_loadout.cfg"

var _test_was: bool = false
var _path_was: String = ""
var _active_was: bool = false
var _purse_was: int = 0
var _menu: PauseMenu = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R61Scope.register_f2()
	_test_was = Loadout.test_mode
	_path_was = Chain.chain_path
	_active_was = Chain.active
	_purse_was = Inventory.ichor()
	Chain.chain_path = CHAIN
	DirAccess.make_dir_recursive_absolute("user://tests")
	if FileAccess.file_exists(CHAIN):
		DirAccess.remove_absolute(CHAIN)
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if is_instance_valid(_menu):
		_menu.free()
	_menu = null
	Loadout.test_mode = _test_was
	Chain.chain_path = _path_was
	Chain.active = _active_was
	Chain._set_purse(_purse_was)
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R61Scope.ROW_MENU, on)
	assert_bool(R61Scope.menu()).is_equal(on)


func test_the_title_has_the_toggle_and_no_lab_while_it_is_off() -> void:
	_row(true)
	Loadout.test_mode = false
	var e: Array[String] = ShowcaseTitle.r59_entries()
	assert_bool(e.has(R61Menu.TOGGLE_OFF)).is_true()
	for w: String in ["THE LAB", "THE HALL", "OPENING", "TRIALS"]:
		assert_bool(e.has(w)).override_failure_message("%s on a player's main menu" % w).is_false()
	assert_int(e.find(R61Menu.TOGGLE_OFF)).is_equal(e.find("QUIT") - 1)
	assert_bool(ShowcaseTitle.r59_dev_keys()).is_false()  # F1 / F2 / F3 / F9 / H dead
	R61Menu.flip()
	assert_bool(Loadout.test_mode).is_true()
	e = ShowcaseTitle.r59_entries()
	assert_bool(e.has(R61Menu.TOGGLE_ON)).is_true()
	assert_int(e.find("THE LAB")).is_equal(e.find(R61Menu.TOGGLE_ON) + 1)
	assert_bool(e.has("THE HALL")).is_true()
	assert_bool(ShowcaseTitle.r59_dev_keys()).is_true()
	_row(false)  # OFF: Run 60's title (THE LAB always, no toggle)
	Loadout.test_mode = false
	e = ShowcaseTitle.r59_entries()
	assert_bool(e.has("THE LAB")).is_true()
	assert_bool(e.has(R61Menu.TOGGLE_OFF)).is_false()


func test_esc_is_the_concise_menu_and_the_lab_rows_need_the_toggle() -> void:
	_menu = PauseMenu.new()
	_row(true)
	Loadout.test_mode = false
	var ids: Array[StringName] = _menu.item_ids()
	assert_array(ids).contains_exactly([&"resume", &"settings", R61Menu.SAVE_ID, R61Menu.TITLE_ID, &"quit"])
	_menu.page = &"main"
	_menu._rebuild()
	var labels: Array[String] = []
	for r: Dictionary in _menu.rows():
		labels.append(String(r["label"]))
	assert_array(labels).contains_exactly(["RESUME", "SETTINGS", "SAVE GAME", "MAIN MENU", "QUIT"])
	Loadout.test_mode = true
	ids = _menu.item_ids()
	assert_bool(ids.has(&"cheats")).is_true()
	assert_bool(ids.has(&"jump")).is_true()
	assert_bool(ids.has(&"lab")).is_true()
	_menu.page = &"settings"
	_menu._rebuild()
	for r2: Dictionary in _menu.rows():
		assert_str(String(r2["label"])).is_not_equal("TEST MODE")  # the toggle lives on the main menu
	_row(false)
	Loadout.test_mode = false
	ids = _menu.item_ids()
	assert_bool(ids.has(R61Menu.SAVE_ID)).is_false()


func test_save_game_writes_the_checkpoint_now() -> void:
	_row(true)
	Chain.active = true
	Chain._set_purse(5)
	Chain.save_checkpoint({"step": "place", "place": "res://rooms/forest/forest.tscn"})
	Chain._set_purse(40)
	assert_bool(R61Menu.save_game()).is_true()
	var cp: Dictionary = Chain.load_checkpoint()
	assert_str(String(cp.get("step", ""))).is_equal("place")
	assert_str(String(cp.get("place", ""))).is_equal("res://rooms/forest/forest.tscn")
	assert_int(int(cp.get("ichor", -1))).is_equal(40)
	Chain.active = false
	assert_bool(R61Menu.save_game()).is_false()  # outside a BEGIN chain: nothing to save
	Chain.active = true
	Chain.save_checkpoint({"step": "finale"})
	assert_bool(R61Menu.save_game()).is_false()  # never over the finale


func test_a_saved_test_mode_is_turned_off_once() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("loadout", "test_mode", true)
	assert_bool(R61Menu.migrate_loadout(cf, "loadout")).is_true()
	assert_bool(bool(cf.get_value("loadout", "test_mode", true))).is_false()
	assert_int(int(cf.get_value("loadout", R61Menu.MIGRATED_KEY, 0))).is_equal(R61Menu.MIGRATION)
	cf.set_value("loadout", "test_mode", true)  # he turns it ON again with the main menu's toggle: it stays
	assert_bool(R61Menu.migrate_loadout(cf, "loadout")).is_false()
	assert_bool(bool(cf.get_value("loadout", "test_mode", false))).is_true()


func test_the_loadout_file_reset_runs_with_the_row_on_only() -> void:
	var path_was: String = Loadout.save_path
	var migrated_was: int = Loadout.r61_migrated
	var autoapply_was: bool = Loadout.autoapply  # Run 62 gate: load_saved() sets autoapply; left true, every later hero took Loadout.weapon (hero_rig_visual_test held the bow)
	var weapon_was: StringName = Loadout.weapon
	for on: bool in [false, true]:
		_row(on)
		var cf: ConfigFile = ConfigFile.new()
		cf.set_value("loadout", "test_mode", true)
		cf.set_value("loadout", "weapon", String(Loadout.weapon))
		cf.save(LOADOUT)
		Loadout.save_path = LOADOUT
		Loadout.load_saved()
		assert_bool(Loadout.test_mode).override_failure_message("row %s" % on).is_equal(not on)
	Loadout.save_path = path_was
	Loadout.r61_migrated = migrated_was
	Loadout.autoapply = autoapply_was
	Loadout.weapon = weapon_was
	DirAccess.remove_absolute(LOADOUT)


func test_a_saved_zero_says_sound_is_off() -> void:
	var m: float = float(GameSettings.value(&"master"))
	var mu: float = float(GameSettings.value(&"music"))
	GameSettings.set_value(&"master", 0.0)
	assert_str(R61Menu.sound_off_line()).starts_with("SOUND IS OFF")
	GameSettings.set_value(&"master", 0.6)
	GameSettings.set_value(&"music", 0.0)
	assert_str(R61Menu.sound_off_line()).starts_with("MUSIC IS OFF")
	GameSettings.set_value(&"music", 0.7)
	assert_str(R61Menu.sound_off_line()).is_equal("")
	GameSettings.set_value(&"master", m)
	GameSettings.set_value(&"music", mu)

func test_the_grant_card_gives_each_key_one_job() -> void:
	Kit.reset_for_test()
	Kit.force_active = 1
	_row(true)
	var on: Array[String] = R60Frame.missing_moves()
	var joined: String = " | ".join(on)
	assert_bool(joined.contains("DASH WARP")).is_false()
	assert_bool(joined.contains("SKILL")).is_false()
	assert_bool(joined.contains("HOLD") and joined.contains("GLIDE")).override_failure_message(joined).is_true()
	_row(false)
	assert_bool(" | ".join(R60Frame.missing_moves()).contains("DASH WARP")).is_true()  # OFF: Run 60's card
	Kit.force_active = -1
	Kit.reset_for_test()


func test_main_menu_asks_say_where_continue_starts_in_a_fight() -> void:
	_row(true)
	assert_str(R61Menu.main_ask(null)).is_equal(R61Menu.MAIN_ASK)
	assert_str(R61Menu.saved_line(null)).is_equal(R61Menu.SAVED)


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_concise"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false
