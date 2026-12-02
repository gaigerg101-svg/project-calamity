extends GdUnitTestSuite
## Run 64 R (P7, GG 2 Dec 07:56: "remove that i built 80% of game that wasnt supposed to be literal and make our name a differnt color me and
## alex to contrast"): no line of the credits says a share; GAIGE GERACI and ALEX KATSNELSON are drawn as "maker" rows in the opal cyan
## (R61Menu.SKIP_EDGE, the title's CREDITS teal; never gold, never the section titles' steel, never the lines' cream), each with his role under
## it in the cream of every line; every other section title stays a "title" row. Plain, no row.

const MAKERS: Array[String] = ["GAIGE GERACI", "ALEX KATSNELSON"]


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func test_no_line_says_a_share() -> void:
	for l: String in R60Credits.lines():
		assert_bool(l.contains("%")).override_failure_message("a share in the credits: %s" % l).is_false()
		assert_bool(l.contains("80")).override_failure_message("a share in the credits: %s" % l).is_false()
	var raw: String = FileAccess.get_file_as_string(R60Credits.DATA)
	assert_bool(raw.contains("ABOUT 80 % OF THE GAME")).is_false()


func test_each_maker_keeps_his_role_under_his_name() -> void:
	var lines: Array[String] = R60Credits.lines()
	var g: int = lines.find("GAIGE GERACI")
	var a: int = lines.find("ALEX KATSNELSON")
	assert_int(g).is_greater(-1)
	assert_int(a).is_greater(g)
	assert_str(lines[g + 1]).is_equal("DESIGN, BUILD, ART DIRECTION, SOUND")
	assert_int(a).is_equal(g + 2)  # his one role line, then Alex
	assert_str(lines[a + 1]).is_equal("STORY, CHARACTERS, WORLD")


func test_the_two_names_are_maker_rows_and_nothing_else_is() -> void:
	var c: R60Credits = R60Credits.new()
	c._layout()
	var kinds: Array[String] = c.row_kinds()
	var makers: Array[String] = []
	for i: int in kinds.size():
		if kinds[i] == "maker":
			makers.append(String(c._rows[i][1]))
			assert_str(kinds[i + 1]).override_failure_message("the row under %s is not his role line" % c._rows[i][1]).is_equal("line")
	assert_array(makers).is_equal(MAKERS)
	c.free()


func test_the_makers_colour_contrasts_and_is_never_gold() -> void:
	var m: Color = R60Credits.colour_of("maker")
	assert_bool(m.is_equal_approx(R61Menu.SKIP_EDGE)).is_true()
	for g: Color in [UiStyle.GOLD, UiStyle.GOLD_MID, UiStyle.GOLD_HI, UiStyle.GOLD_LOW]:
		assert_bool(m.is_equal_approx(g)).is_false()
	assert_bool(m.b > m.r and m.g > m.r).override_failure_message("not cyan: %s" % m).is_true()
	# its own colour: apart from the section titles (steel) and the role lines (cream) by hue and by at least 0.25 in one channel
	for other: Color in [R60Credits.colour_of("title"), R60Credits.colour_of("line")]:
		var d: float = maxf(absf(m.r - other.r), maxf(absf(m.g - other.g), absf(m.b - other.b)))
		assert_float(d).override_failure_message("the makers' colour is too close to %s" % other).is_greater(0.25)
	assert_bool(R60Credits.colour_of("title").is_equal_approx(UiStyle.SOFT)).is_true()
	assert_bool(R60Credits.colour_of("line").is_equal_approx(UiStyle.CREAM)).is_true()
