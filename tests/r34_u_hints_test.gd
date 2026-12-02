extends GdUnitTestSuite
## Run 34 lane U, item 1 (GG's class playtest 18 Nov: "too many words on screen"; hints floated in the air): the one hint table, data/ui/hints.json.
## Every hint is <= 3 words plus its key glyph, stands on the floor, and the old strings are the F2 FEEL > R34 SHORT HINTS OFF side.

var _nodes: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()


func after_test() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	HintTable.reload()
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _off() -> void:
	F2Tunables.set_value(HintTable.ROW, false)


func _floor(y: float, x0: float = -400.0, w: float = 2000.0) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.collision_layer = Actor.L_WORLD
	b.position = Vector2(x0, y)
	var cs: CollisionShape2D = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(w, 40.0)
	cs.shape = r
	cs.position = Vector2(w * 0.5, 20.0)  # the floor's top edge is y
	b.add_child(cs)
	get_tree().root.add_child(b)
	_nodes.append(b)
	return b


func _stub(at: Vector2) -> Node2D:
	var n: Node2D = Node2D.new()
	n.position = at
	get_tree().root.add_child(n)
	_nodes.append(n)
	return n


func _prompt(avoid: Node2D) -> OpeningKeyPrompt:
	var kp: OpeningKeyPrompt = StoryKeyPrompt.new()
	kp.avoid = avoid
	get_tree().root.add_child(kp)
	_nodes.append(kp)
	return kp


# ------------------------------------------------------------------ the table

func test_every_hint_is_three_words_or_fewer_with_a_glyph() -> void:
	var problems: Array[String] = HintTable.problems()
	assert_array(problems).override_failure_message("the hint table has problems: %s" % [problems]).is_empty()
	assert_int(HintTable.max_words()).is_equal(3)
	assert_bool(HintTable.section("caps").size() >= 14).is_true()
	for id: Variant in HintTable.section("caps"):
		assert_bool(HintTable.cap_keys(String(id)).size() >= 1).override_failure_message("cap %s has no glyph" % id).is_true()
		assert_int(HintTable.word_count(HintTable.cap_words(String(id)))).is_between(1, 3)


func test_a_four_word_hint_fails_the_table_check() -> void:
	var caps: Dictionary = HintTable.data()["caps"] as Dictionary
	caps["too_long"] = {"keys": ["jump"], "words": "ONE TWO THREE FOUR", "stand": "plant"}
	caps["in_the_air"] = {"keys": ["jump"], "words": "JUMP", "stand": "head"}
	var p: String = " ".join(HintTable.problems())
	assert_str(p).contains("cap too_long")
	assert_str(p).contains("cap in_the_air")  # a stand that is not on the floor fails too


func test_the_word_rule_counts_words_not_numbers_or_glyphs() -> void:
	assert_int(HintTable.word_count("WELL STONE 2: +20 MANA")).is_equal(3)
	assert_int(HintTable.word_count("GRAPPLE {grapple}")).is_equal(1)
	assert_int(HintTable.word_count("ANCHOR GREAVES: IN THE GRIMOIRE, TAB")).is_equal(6)


func test_the_table_covers_every_lesson_the_old_tables_taught() -> void:
	for id: Variant in OpeningKeyPrompt.LESSONS:
		assert_bool(HintTable.has_cap(String(id))).override_failure_message("opening lesson %s is not in the table" % id).is_true()
		assert_str(HintTable.cap_words(String(id))).is_equal(String((OpeningKeyPrompt.LESSONS[id] as Array)[1]))
	for id: Variant in StoryKeyPrompt.R28_LESSONS:
		assert_bool(HintTable.has_cap(String(id))).override_failure_message("story lesson %s is not in the table" % id).is_true()
		assert_str(HintTable.cap_words(String(id))).is_equal(String((StoryKeyPrompt.R28_LESSONS[id] as Array)[1]))
	for k: Variant in KitMoment.CAPS:
		assert_bool(HintTable.has_cap(String(KitMoment.TABLE_ID[k]))).is_true()


func test_the_row_is_registered_and_on_by_default() -> void:
	assert_bool(F2Tunables.has(HintTable.ROW)).is_true()
	assert_bool(HintTable.on()).is_true()


# ------------------------------------------------------------------ the cut text

## Words on the card: every segment's first token is its key cap ("LMB", "SPACE", "1-3"), not a word.
func _card_words(lines: Array[String]) -> int:
	var n: int = 0
	for ln: String in lines:
		for seg: String in ln.split("   ", false):
			n += HintTable.word_count(seg.substr(seg.get_slice(" ", 0).length()))
	return n


func test_the_keys_card_is_cut_and_its_old_text_is_the_off_side() -> void:
	var on_lines: Array[String] = HeroHud.card_lines(25.0)
	var words: int = _card_words(on_lines)
	assert_int(words).override_failure_message("the keys card is %d words: %s" % [words, on_lines]).is_less_equal(10)
	assert_str(" ".join(on_lines)).not_contains("HOLD TO KEEP SWINGING")
	assert_str(" ".join(on_lines)).not_contains("COSTS")
	_off()
	var old: Array[String] = HeroHud.card_lines(25.0)
	assert_str(old[0]).is_equal("LMB ATTACK   HOLD TO KEEP SWINGING")
	assert_int(_card_words(old)).is_greater(15)


func test_the_unlock_cards_are_name_and_key_and_off_is_run_33() -> void:
	assert_str(HintTable.card("anchor_greaves", "OLD")).is_equal("ANCHOR GREAVES: SLAM")
	assert_str(BigMoment.card_for(&"anchor_greaves", &"grimoire")).is_equal("ANCHOR GREAVES: %s" % OpeningKeyPrompt.glyph(&"skills"))
	assert_str(HintTable.card("weapon_grapple", "OLD")).is_equal("GRAPPLE %s" % OpeningKeyPrompt.glyph(&"grapple"))
	assert_str(HintTable.card("right_click", "RIGHT CLICK: SPIN", "SPIN")).is_equal("SPIN")
	_off()
	assert_str(BigMoment.card_for(&"anchor_greaves", &"grimoire")).is_equal("ANCHOR GREAVES: IN THE GRIMOIRE, TAB")
	assert_str(HintTable.card("weapon_grapple", "LEVIATHAN LINE: GRAPPLE, E")).is_equal("LEVIATHAN LINE: GRAPPLE, E")


# ------------------------------------------------------------------ on the floor

func test_the_floor_reader_finds_the_surface_under_a_point() -> void:
	_floor(200.0)
	await _ticks(2)
	var y: float = HintTable.floor_y(get_tree().root.get_world_2d(), 100.0, 150.0, Actor.L_WORLD, [], -1.0)
	assert_float(y).is_equal_approx(200.0, 0.6)
	assert_float(HintTable.floor_y(get_tree().root.get_world_2d(), 100.0, 250.0, Actor.L_WORLD, [], -1.0)).is_equal(-1.0)  # nothing below 250


func test_a_cap_stands_on_the_floor_ahead_of_him_not_over_his_head() -> void:
	_floor(200.0)
	var hero: Node2D = _stub(Vector2(300.0, 200.0))
	await _ticks(2)
	var kp: OpeningKeyPrompt = _prompt(hero)
	for id: String in ["jump", "combo", "air_attack", "hold_jump", "move"]:
		kp.show_lesson(id)
		kp._place()
		var r: Rect2 = kp.plate_rect()
		assert_float(r.end.y).override_failure_message("%s: the plate's bottom %.1f is not on the floor (200)" % [id, r.end.y]).is_equal_approx(200.0, 0.6)
		var bh: float = HintTable.body_half()
		assert_float(r.get_center().x).is_greater_equal(300.0 + HintTable.plant_px() - 0.5)
		assert_bool(r.grow(HintTable.clear_px()).intersects(Rect2(300.0 - bh, 146.0, bh * 2.0, 54.0))).override_failure_message("%s: the plate is within %.0f px of his body" % [id, HintTable.clear_px()]).is_false()


func test_a_cap_of_a_thing_stands_on_the_floor_beside_that_thing() -> void:
	_floor(260.0)
	var hero: Node2D = _stub(Vector2(300.0, 260.0))
	await _ticks(2)
	var kp: OpeningKeyPrompt = _prompt(hero)
	kp.plant_at = Vector2(420.0, 260.0)  # the Mawroot's / the lip's floor point
	kp.show_lesson("parry")
	kp._place()
	assert_float(kp.plate_rect().end.y).is_equal_approx(260.0, 0.6)
	assert_float(kp.plate_rect().get_center().x).is_equal_approx(420.0, 1.0)
	assert_str(HintTable.stand_of("parry")).is_equal("thing")
	assert_str(HintTable.stand_of("dash")).is_equal("lip")


func test_no_floor_near_him_keeps_the_old_head_placement() -> void:
	var hero: Node2D = _stub(Vector2(300.0, 200.0))  # no floor anywhere: a fall
	await _ticks(2)
	var kp: OpeningKeyPrompt = _prompt(hero)
	kp.show_lesson("jump")
	kp._place()
	assert_bool(kp._plant.is_finite()).is_false()
	assert_bool(kp.plate_rect().end.y <= 200.0 - OpeningKeyPrompt.HERO_H).is_true()  # over his head, as in Run 33


func test_off_is_the_head_placement_even_with_a_floor() -> void:
	_floor(200.0)
	var hero: Node2D = _stub(Vector2(300.0, 200.0))
	await _ticks(2)
	_off()
	var kp: OpeningKeyPrompt = _prompt(hero)
	kp.show_lesson("jump")
	kp._place()
	assert_bool(kp._plant.is_finite()).is_false()
	assert_bool(kp.plate_rect().end.y <= 200.0 - OpeningKeyPrompt.HERO_H).is_true()


## The lead (head 1): the Forest's DASH cap said "L", the keys card said SHIFT. A cap's glyph is the keys card's key.
func test_a_cap_shows_the_key_the_keys_card_shows() -> void:
	InputPrompts.last = &"key"
	for a: StringName in [&"dash", &"jump", &"parry", &"grapple", &"skills", &"move_down", &"attack_a", &"attack_b"]:
		var want: String = HeroHud.binding(a, a == &"attack_a" or a == &"attack_b", KEY_SHIFT if a == &"dash" else 0)
		assert_str(OpeningKeyPrompt.glyph(a)).override_failure_message("%s: cap %s, card %s" % [a, OpeningKeyPrompt.glyph(a), want]).is_equal(want)


func test_the_esc_lines_are_cut_and_the_off_side_and_the_test_rows_are_untouched() -> void:
	assert_str(HintTable.esc("cheats", "free mode, showcase start, god mode, mana, test mode")).is_equal("test tools")
	assert_str(HintTable.esc("footer_page", "OLD")).is_equal("UP/DOWN PICK   LEFT/RIGHT CHANGE   ESC BACK")
	for id: String in ["jump", "jump_restart", "talk", "record", "open_doors"]:  # lane T's rows and the pinned ones: no entry, their own desc
		assert_str(HintTable.esc(id, "KEEP")).override_failure_message("%s was cut" % id).is_equal("KEEP")
	_off()
	assert_str(HintTable.esc("cheats", "free mode, showcase start, god mode, mana, test mode")).is_equal("free mode, showcase start, god mode, mana, test mode")
	var longest: int = 0
	for id: Variant in HintTable.section("esc"):
		longest = maxi(longest, HintTable.word_count(String(HintTable.section("esc")[id])))
	assert_int(longest).is_less_equal(6)



## Item 5: the colour-blind tool checks the game's own danger and parry colours (palette.json), so a palette change cannot slip past it.
func test_the_colour_blind_tool_checks_the_palettes_danger_and_parry_colours() -> void:
	var pal: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var hexes: Dictionary = {}
	for c: Variant in ((pal as Dictionary).get("master", []) as Array):
		hexes[String((c as Dictionary)["name"])] = String((c as Dictionary)["hex"])
	var tool_text: String = FileAccess.get_file_as_string("res://tools/r34/colorblind.py")
	for n: String in ["ferrum_3", "danger_red", "ichor_3", "ichor_4"]:
		assert_bool(tool_text.contains(String(hexes[n]))).override_failure_message("colorblind.py does not check %s %s" % [n, hexes[n]]).is_true()
