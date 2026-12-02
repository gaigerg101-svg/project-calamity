extends GdUnitTestSuite
## Run 63 R (L1, GG 1 Dec ~22:00): the credits open with THANK YOU TO OUR AME 294 CLASS, then A GAME BY STUDIO HAVOC, GAIGE GERACI (and what he
## did), ALEX KATSNELSON (and what he did), THIS STORY IS UNFINISHED, then the licences (data/credits.json). The title's entry reads
## CREDITS (USE FOR GRADING) in the opal teal of SKIP ROOM (never gold), fits the 640 x 360 frame and is clickable along its words.
## No row: it ships plain.

const OPENING: Array[String] = ["THANK YOU TO OUR AME 294 CLASS", "A GAME BY STUDIO HAVOC", "GAIGE GERACI", "ALEX KATSNELSON", "THIS STORY IS UNFINISHED"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _titles() -> Array[String]:
	var out: Array[String] = []
	for s: Variant in (R60Credits.data().get("sections", []) as Array):
		out.append(String((s as Dictionary).get("title", "")))
	return out


func test_the_card_opens_with_the_class_the_studio_and_the_makers_in_order() -> void:
	var t: Array[String] = _titles()
	assert_int(t.size()).is_greater(OPENING.size())
	for i: int in OPENING.size():
		assert_str(t[i]).is_equal(OPENING[i])
	var lines: Array[String] = R60Credits.lines()
	assert_str(lines[0]).is_equal(OPENING[0])  # the very first words the card shows


func test_each_maker_says_what_he_did() -> void:
	var all: String = "\n".join(R60Credits.lines())
	assert_bool(all.contains("DESIGN, BUILD, ART DIRECTION, SOUND")).is_true()
	assert_bool(all.contains("80 %")).is_false()  # Run 64 R (P7, GG 2 Dec: "remove that i built 80%"): the share line is gone (tests/r64r_credits_test.gd)
	assert_bool(all.contains("STORY, CHARACTERS, WORLD")).is_true()


func test_the_licences_follow_the_opening() -> void:
	var t: Array[String] = _titles()
	var eng: int = t.find("ENGINE AND CODE")
	assert_int(eng).is_greater(t.find("THIS STORY IS UNFINISHED"))
	var all: String = "\n".join(R60Credits.lines())
	for n: String in ["Godot Engine", "Helton Yan", "jeti", "Hewett Tsoi", "Daniel Linssen", "Kenney"]:
		assert_bool(all.contains(n)).override_failure_message("%s missing" % n).is_true()


func test_no_empty_made_by_row_and_the_card_is_read_slowly() -> void:
	assert_bool(R60Credits.lines().has(R60Credits.R61_MADE_BY)).is_false()  # the names are data now: no empty hook row
	assert_float(R60Credits.secs()).is_equal(40.0)


func test_every_card_title_fits_the_frame() -> void:
	for s: String in _titles():
		assert_int(UiStyle.width(s, UiStyle.title(), UiStyle.TITLE_SIZE)).override_failure_message("%s too wide" % s).is_less(600)


func test_the_grading_entry_label_and_colour() -> void:
	assert_str(ShowcaseTitle.r63_label(ShowcaseTitle.R60_CREDITS)).is_equal("CREDITS (USE FOR GRADING)")
	assert_str(ShowcaseTitle.r63_label("QUIT")).is_equal("QUIT")
	for lit: bool in [true, false]:
		var c: Color = ShowcaseTitle.r63_teal(lit)
		assert_bool(c.is_equal_approx(UiStyle.GOLD) or c.is_equal_approx(UiStyle.GOLD_MID) or c.is_equal_approx(UiStyle.GOLD_HI)).is_false()
		assert_bool(c.b > c.r and c.g > c.r).override_failure_message("not teal: %s" % c).is_true()
	assert_bool(ShowcaseTitle.r63_teal(true).is_equal_approx(R61Menu.SKIP_EDGE)).is_true()


func test_the_grading_entry_fits_640_with_its_frame() -> void:
	var w: int = UiStyle.width(ShowcaseTitle.R63_CREDITS_LABEL)
	assert_int(w + 56).is_less(640 - 32)  # the frame (words + 56) with a 16 px gutter each side


func test_the_entry_is_clickable_along_its_words() -> void:
	var t: ShowcaseTitle = ShowcaseTitle.new()
	t.shown = ["NEW GAME", "CONTINUE", "SETTINGS", ShowcaseTitle.R60_CREDITS, "QUIT"] as Array[String]
	var y: int = t.r59_entry_y(3)
	var half: int = UiStyle.width(ShowcaseTitle.R63_CREDITS_LABEL) / 2
	assert_int(t.entry_at(Vector2(320.0 + float(half) - 2.0, float(y)))).is_equal(3)
	assert_int(t.entry_at(Vector2(320.0 - float(half) + 2.0, float(y)))).is_equal(3)
	t.sky.free()  # Run 64 R: the title's two member nodes join the tree only in _ready: freed here (they were the suite's 2 orphans)
	t._face.free()
	t.free()
