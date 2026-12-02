extends GdUnitTestSuite
## Run 62 T for F (D5, UI > R62 CONCISE): the mana hint's three lines in F's words with the row ON (5 words at most, the same moments);
## Run 61's words with it OFF (the LINES table is unchanged).

const HINT: GDScript = preload("res://rooms/story/r61/r61_mana_hint.gd")


func test_concise_words_are_short_and_cover_every_moment() -> void:
	var long: Dictionary = HINT.LINES
	var short: Dictionary = HINT.R62_LINES
	assert_array(short.keys()).contains_exactly_in_any_order(long.keys())
	for k: Variant in short:
		assert_int(String(short[k]).split(" ", false).size()).is_less_equal(5)
		assert_str(String(short[k])).is_not_equal(String(long[k]))


func test_off_words_unchanged() -> void:
	assert_str(String(HINT.LINES[&"empty"])).is_equal("OUT OF MANA: HITS AND PARRIES REFILL IT")
	assert_str(String(HINT.LINES[&"boss"])).is_equal("MANA IS SCARCE: SPEND IT ON OPENINGS")
