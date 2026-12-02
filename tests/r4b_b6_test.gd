extends GdUnitTestSuite
## Run 04B B6: (1) the window is kept across room changes; (2) every cheat and test row of the v3-n2-final menu is still there
## (tests/data/v3_n2_final_menu_ids.json lists them), and the F2 menu has a search box, a favourites row and bigger rows.
## The real window is checked by tools/window_keep_check.gd (a headless run has no window).

const IDS_FILE: String = "res://tests/data/v3_n2_final_menu_ids.json"
const TEST_FAVS: String = "user://r4b_b6_test_favs.cfg"

var _hero: Hero
var _menu: PlaytestMenu


func before_test() -> void:
	GameSettings.reset_store(ConfigStore.new("", false))
	GameSettings.reset_window_boot()
	F2Tunables.clear_for_test()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	GameSettings.force_live = false
	GameSettings.reset_store()
	GameSettings.reset_window_boot()
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.queue_free()
	_menu = null
	get_tree().paused = false
	GameSettings.reset_to_default_inputs()
	Bridge.playtest = {}
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	if FileAccess.file_exists(TEST_FAVS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FAVS))
	F2Tunables.end_test()


func _key(code: Key, unicode: int = 0) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.unicode = unicode
	e.pressed = true
	return e


func _type(text: String) -> void:
	for i: int in text.length():
		_send(_key(OS.find_keycode_from_string(text[i].to_upper()), text.unicode_at(i)))


func _send(e: InputEvent) -> void:
	_menu._unhandled_input(e)


func _setup(favs: ConfigStore = null) -> PlaytestMenu:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	F2Tunables.clear_for_test()
	_r61_pin_rows()  # Run 62 gate: re-pinned after this clear (as r3_b1_menus_test's _setup)
	_menu = PlaytestMenu.new()
	_menu.fav_store = favs if favs != null else ConfigStore.new("", false)
	_hero.get_parent().add_child(_menu)
	return _menu


func _row_index(m: PlaytestMenu, id: StringName) -> int:
	for i: int in m.rows().size():
		if m.rows()[i]["id"] == id:
			return i
	return -1


func _ids(rows: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for r: Dictionary in rows:
		out.append(r["id"])
	return out


# ------------------------------------------------------------------ 1. the window
func _room_menu() -> void:
	var m: PlaytestMenu = PlaytestMenu.new()
	m.store = ConfigStore.new("", false)  # never GG's user://playtest.cfg
	m.fav_store = ConfigStore.new("", false)
	add_child(m)  # _ready runs apply_all, as every room's menu does
	m.free()


func test_room_changes_never_touch_the_window() -> void:
	GameSettings.force_live = true  # act as live play (a window, no tape); the headless guard keeps the real window untouched
	for i: int in 7:  # the lab, then doors 1-6
		_room_menu()
	assert_int(GameSettings.window_applies).override_failure_message("a room's menu changed the window").is_equal(0)


func test_a_saved_window_choice_is_applied_once_per_run_not_per_room() -> void:
	GameSettings.force_live = true
	GameSettings.reset_store(ConfigStore.new("", false))
	GameSettings.store.set_config(GameSettings.VIDEO_SECTION, "window_scale", 2)
	for i: int in 7:
		_room_menu()
	assert_int(GameSettings.window_applies).override_failure_message("saved window applied once, at the first room").is_equal(1)
	GameSettings.apply_all()
	GameSettings.apply_all()
	assert_int(GameSettings.window_applies).is_equal(1)


func test_the_settings_page_still_changes_the_window() -> void:
	GameSettings.force_live = true
	GameSettings.set_value(&"window_scale", 2)
	assert_int(GameSettings.window_applies).is_equal(1)
	GameSettings.set_value(&"fullscreen", true)
	assert_int(GameSettings.window_applies).is_equal(2)
	GameSettings.set_value(&"vsync", false)
	assert_int(GameSettings.window_applies).override_failure_message("vsync is not the window").is_equal(2)


# ------------------------------------------------------------------ 2. every v3-n2-final row exists
func _old_ids() -> Dictionary:
	var f: FileAccess = FileAccess.open(IDS_FILE, FileAccess.READ)
	assert_object(f).is_not_null()
	return JSON.parse_string(f.get_as_text()) as Dictionary


## Source text of every script that registers F2 rows (the rows other lanes add).
func _f2_source() -> String:
	var text: String = ""
	var stack: Array[String] = ["res://game"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for fn: String in DirAccess.get_files_at(dir):
			if fn.ends_with(".gd"):
				var src: String = FileAccess.get_file_as_string(dir + "/" + fn)
				if src.contains("F2Tunables.add_"):
					text += src
	return text


func test_every_v3_n2_final_menu_row_still_exists() -> void:
	var old: Dictionary = _old_ids()
	var m: PlaytestMenu = _setup()
	# rows that are hidden on purpose: Sagitta and Umbra are held back until after Dec 2 (HeroCombat.showcase_only), so their rows go too
	var hidden_on_purpose: Array[StringName] = []
	if HeroCombat.showcase_only:
		hidden_on_purpose = [&"repeat_sagitta", &"repeat_umbra", &"bow_hold_to_charge"]
	var missing: Array[String] = []
	var count: int = 0
	var builtin: Dictionary = old["builtin"] as Dictionary
	for tab_name_: Variant in builtin.keys():
		for v: Variant in (builtin[tab_name_] as Array):
			var id: StringName = StringName(String(v))
			count += 1
			if id in hidden_on_purpose:
				continue
			if id == &"go_movement" and not m._row_in_catalog(&"go_combat").is_empty():
				continue  # the WORLD page shows GO COMBAT LAB in the movement lab and GO MOVEMENT LAB in the combat lab (as at the tag)
			if m._row_in_catalog(id).is_empty():
				missing.append("%s/%s" % [tab_name_, id])
	assert_array(missing).override_failure_message("rows gone from the F2 menu: %s" % str(missing)).is_empty()
	assert_int(count).is_greater(60)
	# OPTIONS and CONTROLS moved to the Esc Settings page (Run 03 B1): they must be there
	var esc_ids: Array[StringName] = []
	esc_ids.append_array(PauseMenu.SETTINGS_ROWS)
	esc_ids.append_array(PauseMenu.MORE_ROWS)
	for v: Variant in (old["options_now_in_esc_settings"] as Array):
		assert_bool(StringName(String(v)) in esc_ids).override_failure_message("option %s left Esc > Settings" % v).is_true()
	for v: Variant in (old["rebind_actions_now_in_esc_settings"] as Array):
		assert_bool(StringName(String(v)) in GameSettings.REBIND_ACTIONS).override_failure_message("key %s cannot be rebound any more" % v).is_true()
	# the rows other scripts register: each id is still written in a script that registers F2 rows
	var src: String = _f2_source()
	var lost: Array[String] = []
	for v: Variant in (old["registered_ids"] as Array):
		if not src.contains('&"%s"' % String(v)):
			lost.append(String(v))
	assert_array(lost).override_failure_message("registered F2 rows no script adds now: %s" % str(lost)).is_empty()
	assert_int((old["registered_ids"] as Array).size() + (old.get("retired_run28_golem", []) as Array).size()).is_greater(100)  # Run 28 B: 18 Golem rows retired with it


func test_the_cheats_are_all_on_the_cheats_page() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	m.set_section("CHEATS")
	var ids: Array[StringName] = []
	for r: Dictionary in m.catalog():
		if r["page"] == "CHEATS":
			ids.append(r["id"])
	for id: StringName in [&"god", &"infinite_mana", &"refill_hp", &"no_cooldowns", &"show_hitboxes", &"input_overlay", &"aim_debug", &"frame_step"]:
		assert_bool(id in ids).override_failure_message("cheat %s missing" % id).is_true()
	# SHOW REACH stays a debug row, off by default
	assert_bool(F2Tunables.get_b(&"show_reach", false)).is_false()


func test_rooms_boss_select_and_teleports_are_all_rows_on_the_world_page() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	m.set_tab(4)
	var ids: Array[StringName] = _ids(m.rows())
	for id: StringName in [&"go_combat", &"go_bright", &"go_rain", &"go_pitch", &"go_desire", &"go_worm", &"reset_dummies", &"reset_room", &"tp_a", &"tp_l", &"tp_run"]:
		assert_bool(id in ids).override_failure_message("world row %s missing" % id).is_true()
	assert_bool(&"advanced" in ids).override_failure_message("the WORLD page lists everything, no ADVANCED fold").is_false()
	for rm: Array in PlaytestMenu.ROOMS:
		assert_bool(ResourceLoader.exists(String(rm[2]))).override_failure_message("%s is not a scene" % rm[2]).is_true()


# ------------------------------------------------------------------ 3. search
func test_search_filters_rows_across_all_pages() -> void:
	var m: PlaytestMenu = _setup()
	F2Tunables.add_number("FOREST BOSS", &"t_b6_golem_hp", "GOLEM HP", "the golem's health", 10.0, 900.0, 10.0, 300.0)
	m.set_open(true)
	_send(_key(KEY_SLASH))
	assert_bool(m.typing).is_true()
	_type("golem")
	assert_str(m.search_text).is_equal("golem")
	assert_str(String(m.view)).is_equal("search")
	var ids: Array[StringName] = _ids(m.rows())
	assert_bool(&"t_b6_golem_hp" in ids).is_true()  # a row on a registered BOSSES page
	assert_bool(&"god" in ids).override_failure_message("GOD MODE does not match golem").is_false()
	for r: Dictionary in m.rows():
		assert_str(String(r["page"])).is_not_empty()
	# more words narrow it; no match is empty; backspace widens it again
	_type(" hp")
	assert_array(_ids(m.rows())).is_equal([&"t_b6_golem_hp"])
	_type("zzz")
	assert_int(m.rows().size()).is_equal(0)
	_send(_key(KEY_BACKSPACE))
	_send(_key(KEY_BACKSPACE))
	_send(_key(KEY_BACKSPACE))
	assert_int(m.rows().size()).is_equal(1)
	# Esc clears and leaves the search; the page list is back
	_send(_key(KEY_ESCAPE))
	assert_str(String(m.view)).is_equal("page")
	assert_str(m.search_text).is_empty()
	assert_bool(m.is_open).is_true()


func test_a_label_that_starts_with_the_word_comes_first() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	m.set_search("god")
	assert_array(_ids(m.rows())).is_not_empty()
	assert_bool(m.rows()[0]["id"] == &"god").is_true()


func test_a_found_row_works_where_it_is_found() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	m.set_search("no cooldowns")
	assert_bool(m.rows()[0]["id"] == &"no_cooldowns").is_true()
	m.row_index = 0
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_false()
	_send(_key(KEY_ENTER))  # not typing: Enter does the row
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_true()
	m.start_search()
	m.set_search("no cooldowns")
	_send(_key(KEY_ENTER))  # typing: the first Enter only hands the keys to the rows
	assert_bool(m.typing).is_false()
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_true()
	m.row_index = 0
	m.reset_row()
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_false()


func test_a_click_on_the_search_box_starts_typing() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	m.click(m.search_rect().get_center())
	assert_bool(m.typing).is_true()
	_type("hit")
	assert_str(m.search_text).is_equal("hit")
	assert_bool(&"show_hitboxes" in _ids(m.rows())).is_true()
	m.click(m.section_rect(0).get_center())  # a section click leaves the search
	assert_str(String(m.view)).is_equal("page")
	assert_bool(m.typing).is_false()


# ------------------------------------------------------------------ 4. favourites
func test_favourites_start_with_the_usual_cheats_and_keys_star_a_row() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	assert_array(m.favourites()).is_equal(PlaytestMenu.DEFAULT_FAVS)
	assert_bool(m.goto_row(&"awakened")).is_true()
	assert_bool(m.is_favourite(&"awakened")).is_false()
	_send(_key(KEY_F))
	assert_bool(m.is_favourite(&"awakened")).is_true()
	assert_bool(m.favourites()[m.favourites().size() - 1] == &"awakened").is_true()
	_send(_key(KEY_F))
	assert_bool(m.is_favourite(&"awakened")).is_false()


func test_favourites_survive_a_reopen_and_a_new_menu() -> void:
	var fs: ConfigStore = ConfigStore.new(TEST_FAVS, true)
	var m: PlaytestMenu = _setup(fs)
	m.set_open(true)
	m.toggle_favourite(&"god")  # un-star a default
	m.toggle_favourite(&"awakened")
	m.set_open(false)
	m.set_open(true)  # a reopen
	assert_array(m.favourites()).is_equal([&"infinite_mana", &"no_cooldowns", &"show_hitboxes", &"awakened"])
	assert_bool(FileAccess.file_exists(TEST_FAVS)).is_true()
	m.set_open(false)
	m.queue_free()
	await get_tree().process_frame
	# a new menu (a new room) reads the file
	var m2: PlaytestMenu = PlaytestMenu.new()
	m2.fav_store = ConfigStore.new(TEST_FAVS, true)
	_hero.get_parent().add_child(m2)
	_menu = m2
	assert_array(m2.favourites()).is_equal([&"infinite_mana", &"no_cooldowns", &"show_hitboxes", &"awakened"])
	# un-starring everything is also remembered (the usual cheats do not come back)
	for id: StringName in m2.favourites().duplicate():
		m2.toggle_favourite(id)
	m2.set_open(false)
	m2.queue_free()
	await get_tree().process_frame
	var m3: PlaytestMenu = PlaytestMenu.new()
	m3.fav_store = ConfigStore.new(TEST_FAVS, true)
	_hero.get_parent().add_child(m3)
	_menu = m3
	assert_array(m3.favourites()).is_empty()


func test_a_tape_run_or_a_test_never_writes_the_favourites_file() -> void:
	var before: int = FileAccess.get_modified_time(PlaytestMenu.FAV_PATH) if FileAccess.file_exists(PlaytestMenu.FAV_PATH) else -1
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), Hero.DEFAULT_PRESET)
	F2Tunables.clear_for_test()
	_menu = PlaytestMenu.new()  # no fav_store given: the menu makes its own, and a headless run is not live play
	_hero.get_parent().add_child(_menu)
	assert_bool(_menu.fav_store.persist).override_failure_message("the default favourites store must be in memory here").is_false()
	_menu.toggle_favourite(&"awakened")
	var after: int = FileAccess.get_modified_time(PlaytestMenu.FAV_PATH) if FileAccess.file_exists(PlaytestMenu.FAV_PATH) else -1
	assert_int(after).is_equal(before)


func test_a_click_on_the_star_of_a_row_stars_it_and_a_click_on_a_chip_uses_it() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	assert_bool(m.goto_row(&"awakened")).is_true()
	var rr: Rect2 = m.row_rect(m.row_index)
	m.click(Vector2(rr.position.x + 8.0, rr.get_center().y))
	assert_bool(m.is_favourite(&"awakened")).is_true()
	assert_bool(bool(m.value_of(&"awakened"))).override_failure_message("the star click does not also flip the row").is_false()
	# the chips: GOD is first
	var chips: Array[Dictionary] = m.chip_layout()
	assert_int(chips.size()).is_greater(3)
	assert_bool(chips[0]["row"]["id"] == &"god").is_true()
	assert_bool(bool(m.value_of(&"god"))).is_false()
	m.click((chips[0]["rect"] as Rect2).get_center())
	assert_bool(bool(m.value_of(&"god"))).is_true()
	m.click((m.chip_layout()[0]["rect"] as Rect2).get_center())
	assert_bool(bool(m.value_of(&"god"))).is_false()


func test_key_0_and_the_star_button_list_the_starred_rows() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	_send(_key(KEY_0))
	assert_str(String(m.view)).is_equal("fav")
	assert_array(_ids(m.rows())).is_equal(PlaytestMenu.DEFAULT_FAVS)
	m.row_index = 0
	_send(_key(KEY_ENTER))  # GOD MODE flips from the stars page
	assert_bool(bool(m.value_of(&"god"))).is_true()
	_send(_key(KEY_F))  # un-starring removes the row at once
	assert_bool(&"god" in _ids(m.rows())).is_false()
	_send(_key(KEY_ESCAPE))
	assert_str(String(m.view)).is_equal("page")
	m.click(m.stars_rect().get_center())
	assert_str(String(m.view)).is_equal("fav")


# ------------------------------------------------------------------ 5. big rows, mouse
func test_rows_are_bigger_and_everything_fits_the_panel() -> void:
	assert_int(PlaytestMenu.ROW_H).is_greater(16)
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	for section: String in F2Tunables.SECTIONS:
		m.set_section(section)
		var sr: Rect2 = m.search_rect()
		assert_bool(PlaytestMenu.PANEL.encloses(sr)).is_true()
		assert_float(sr.end.y).is_less_equal(m.rows_top())
		assert_float(m.rows_top() + float(PlaytestMenu.VIEW_ROWS * PlaytestMenu.ROW_H)).is_less_equal(m.desc_top())
		assert_float(m.desc_top() + 34.0).is_less(PlaytestMenu.PANEL.end.y - 12.0)
		for c: Dictionary in m.chip_layout():
			assert_bool(PlaytestMenu.PANEL.encloses(c["rect"] as Rect2)).is_true()
	# a collapsed page still fits the window without scrolling
	assert_int(PlaytestMenu.MAX_ROWS + 2).is_less_equal(PlaytestMenu.VIEW_ROWS)


func test_a_mouse_click_on_a_cheat_row_flips_it() -> void:
	var m: PlaytestMenu = _setup()
	m.set_open(true)
	m.set_tab(3)
	var i: int = _row_index(m, &"no_cooldowns")
	assert_int(i).is_greater(-1)
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_false()
	m.click(m.row_rect(i).get_center())
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_true()
	assert_int(m.row_index).is_equal(i)
	m.click(m.row_rect(i).get_center())
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_false()
	# the same row from the search results
	m.set_search("cooldown")
	m.click(m.row_rect(0).get_center())
	assert_bool(bool(m.value_of(&"no_cooldowns"))).is_true()
	m.click(m.row_rect(0).get_center())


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
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
