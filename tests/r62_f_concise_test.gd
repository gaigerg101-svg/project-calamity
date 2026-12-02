extends GdUnitTestSuite
## Run 62 F (D5, STORY > R62 CONCISE, R62Frame; pinned ON and OFF in every case that reads it). GG 1 Dec ~16:00: "game will be concise and
## easy to udnerstand ... how can we make other things more ocncise". One word table (data/ui/r62_words.json) for every UiStyle string and the
## Esc asks; the Esc page is its buttons (no PAUSED, no row line, no footer); the title loses "DEMO 3   THE SHOWCASE" and keeps "V0.1".
## No screen on the route over 12 words (Tab and SETTINGS aside). Esc > MAP (STORY > R62 MAP, lane M's R62Map) only with that row ON.

var _test_was: bool = false
var _menu: PauseMenu = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R61Scope.register_f2()
	R62Scope.register_f2()
	_test_was = Loadout.test_mode
	Loadout.test_mode = false
	R62Frame.reload()


func after_test() -> void:
	if is_instance_valid(_menu):
		_menu.free()
	_menu = null
	Loadout.test_mode = _test_was
	F2Tunables.end_test()


func _rows(concise: bool, map: bool = false) -> void:
	F2Tunables.set_value(R62Scope.ROW_CONCISE, concise)
	F2Tunables.set_value(R62Scope.ROW_MAP, map)
	F2Tunables.set_value(R61Scope.ROW_MENU, true)
	assert_bool(R62Scope.concise()).is_equal(concise)


## A word = a token with a letter in it (HintTable's rule: numbers and key glyphs are not words).
static func words(s: String) -> int:
	var n: int = 0
	for t: String in s.replace(":", " ").replace(",", " ").replace("/", " ").split(" ", false):
		for c: int in t.length():
			var ch: String = t[c]
			if ch.to_upper() != ch.to_lower():
				n += 1
				break
	return n


func test_the_word_table_acts_only_with_the_row() -> void:
	_rows(false)
	assert_str(R62Frame.w("SAVE GAME")).is_equal("SAVE GAME")
	assert_str(R62Frame.w(R61Menu.SKIP_ASK)).is_equal(R61Menu.SKIP_ASK)
	_rows(true)
	assert_str(R62Frame.w("SAVE GAME")).is_equal("SAVE")
	assert_str(R62Frame.w(R61Menu.SKIP_ASK)).is_equal("PRESS AGAIN")
	assert_str(R62Frame.w("A STRING THE TABLE DOES NOT HOLD")).is_equal("A STRING THE TABLE DOES NOT HOLD")
	assert_str(R62Frame.w("")).is_equal("")


func test_every_after_is_shorter_and_never_empty() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R62Frame.WORDS_PATH)) as Dictionary
	var rep: Dictionary = raw.get("replace", {}) as Dictionary
	var same: Dictionary = raw.get("same_word", {}) as Dictionary
	assert_bool(rep.is_empty()).override_failure_message("data/ui/r62_words.json has no replace table").is_false()
	for k: Variant in rep.keys():
		var before: String = String(k)
		var after: String = String(rep[k])
		assert_str(after).override_failure_message("%s maps to an empty string (cut a line at its source)" % before).is_not_empty()
		assert_bool(words(after) <= words(before)).override_failure_message("%s -> %s is not shorter" % [before, after]).is_true()
	for k2: Variant in same.keys():  # one name for one thing: at most one word longer
		assert_str(String(same[k2])).is_not_empty()
		assert_bool(words(String(same[k2])) <= words(String(k2)) + 1).override_failure_message("%s -> %s" % [String(k2), String(same[k2])]).is_true()
	assert_str(String(R62Frame.words().get("HOOK", ""))).is_equal("GRAPPLE")


func test_ui_style_draws_the_tables_word() -> void:
	_rows(true)
	assert_int(UiStyle.width("SAVE GAME")).is_equal(UiStyle.width("SAVE"))
	_rows(false)
	assert_bool(UiStyle.width("SAVE GAME") > UiStyle.width("SAVE")).is_true()


func test_the_esc_page_is_at_most_12_words_with_the_row_on() -> void:
	_rows(true)
	assert_bool(R62Frame.esc_lean()).is_true()
	_menu = PauseMenu.new()
	_menu.page = &"main"
	_menu._rebuild()
	var n: int = words(R62Frame.MAP_LABEL)  # the MAP row (shown where lane M's map can open)
	for r: Dictionary in _menu.rows():
		n += words(R62Frame.w(String(r["label"])))
	var longest: int = 0
	for a: String in R61Menu.ASKS + [PauseMenu.R58F_QUIT_ASK, R61Menu.SAVED, R61Menu.SAVED_FIGHT, R61Menu.NOTHING, R62Frame.MAP_REFUSED]:
		longest = maxi(longest, words(R62Frame.w(a)))
	assert_int(n + longest).override_failure_message("Esc: %d words in the buttons + %d in the longest line" % [n, longest]).is_less_equal(12)
	_rows(false)
	assert_bool(R62Frame.esc_lean()).is_false()


func test_the_title_keeps_one_version_word() -> void:
	_rows(true)
	assert_bool(R62Frame.title_lean()).is_true()
	assert_str(R62Frame.version_word("V0.1 SHOWCASE")).is_equal("V0.1")
	_rows(false)
	assert_bool(R62Frame.title_lean()).is_false()
	assert_str(R62Frame.version_word("V0.1 SHOWCASE")).is_equal("V0.1 SHOWCASE")


func test_the_map_row_needs_the_map_row() -> void:
	_rows(true, false)
	assert_bool(R62Frame.map_ok(get_tree())).is_false()
	_menu = PauseMenu.new()
	add_child(_menu)
	assert_bool(_menu.item_ids().has(R62Frame.MAP_ID)).is_false()
	_rows(true, true)
	# no hero in the test's scene: lane M's map is not available, so no row (the row needs a hero in an area of the route)
	assert_bool(_menu.item_ids().has(R62Frame.MAP_ID)).is_equal(R62Map.available(get_tree()))


func test_tab_says_what_it_is_in_three_lines() -> void:
	_rows(true)
	assert_bool(R62Frame.tab_lines_on()).is_true()
	assert_int(R62Frame.TAB_LINES.size()).is_equal(3)
	for ln: String in R62Frame.TAB_LINES:
		assert_int(words(ln)).override_failure_message("%s: over 5 words" % ln).is_less_equal(5)
	_rows(false)
	assert_bool(R62Frame.tab_lines_on()).is_false()


func test_the_tab_cue_gives_way_and_is_3_s() -> void:
	_rows(true)
	assert_int(R60Upgrades.R62_CUE_F).is_equal(180)
	R60Upgrades.r62_showing = false
	assert_bool(R60Upgrades.cue_up()).is_false()
	R60Upgrades.r62_showing = true
	assert_bool(R60Upgrades.cue_up()).is_true()
	R60Upgrades.r62_showing = false
