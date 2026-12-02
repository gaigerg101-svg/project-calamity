extends GdUnitTestSuite
## Run 29 lane D: story text. Words land whole while a line types (no stray first letter: Run 28's "There you are. L").


func test_words_land_whole() -> void:
	var l: StoryLines = StoryLines.new()
	l.full = "There you are. Let me help."
	for n: int in l.full.length() + 1:
		l.shown = n
		var v: int = l.visible_chars()
		var part: String = l.full.substr(0, v)
		assert_bool(v == l.full.length() or v == 0 or l.full[v] == " ").override_failure_message("cut mid-word at %d: '%s'" % [n, part]).is_true()
	l.shown = 16
	assert_str(l.full.substr(0, l.visible_chars())).is_equal("There you are.")
	l.shown = l.full.length()
	assert_int(l.visible_chars()).is_equal(l.full.length())
	l.free()


func test_one_text_family() -> void:
	F2Tunables.clear_for_test()
	var fam: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/text_family.json")) as Dictionary
	var fonts: Array = fam.get("fonts", []) as Array
	assert_int(fonts.size()).override_failure_message("two fonts for the whole game").is_equal(2)
	for p: String in [UiStyle.FONT_BODY, UiStyle.FONT_TITLE, UiStyle.FONT_NUM, TreeLook.FONT_BODY, TreeLook.FONT_TITLE, TreeLook.FONT_SMALL, DamageNumber.FONT_PATH]:
		assert_bool(fonts.has(p)).override_failure_message("%s is outside the family" % p).is_true()
	var gold: Array[Color] = [Color("ffc934"), Color("fff08a")]
	assert_bool(gold.has(HeroHud.room_card_col())).override_failure_message("the room card is never gold").is_false()
	assert_bool(gold.has(StoryLines.DESIRE_COL)).is_false()
	BossBar.register_f2()
	assert_int(BossBar.card_len()).override_failure_message("one title: the bar's spaced name, no mid-screen plate").is_equal(0)
	F2Tunables.set_value(BossBar.ROW_ONE_TITLE, false)
	assert_int(BossBar.card_len()).is_greater(0)
	F2Tunables.clear_for_test()
