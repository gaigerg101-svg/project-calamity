extends GdUnitTestSuite
## Run 37 lane E (rules S1-S8, docs/goal37/SNOW_FIGHT_RULES.md): Rimefang's attack table is held by a test.
##   * every tell >= tell_min_f (30 ticks: a first-met tell), every string link >= link_min_f (20), every pant >= pant_min_f (30), every gap >= gap_min_f (30);
##   * the danger colour shows by tick 8, gold only on the two parry moves (claw rake's 2nd swipe, the gold ember roll), the gold window is >= 20 ticks;
##   * phase 2 shortens the gaps and the pants, never the tells (the file has one tell per move);
##   * the baked drawings are zero-mixel (alpha 0 or 255) and the gold ramp (#ffc934 / #fff08a) is only in files named *gold*;
##   * the table (tell, strike, pant, colour, zone) is printed for docs/goal37/ITER_E.md.

const ART: String = "res://assets/bosses/rimefang/"
const GOLDS: Array[Color] = [Color("ffc934"), Color("fff08a")]


func before_test() -> void:
	F2Tunables.clear_for_test()
	Rimefang.use_data(Rimefang.DATA_PATH)  # Run 46 lead: an earlier suite's boss (_ready) may have pointed the shared table at another file
	Rimefang.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func test_every_tell_link_pant_and_gap_meets_the_numbers() -> void:
	var d: Dictionary = Rimefang.data()
	var tell_min: int = int(d.get("tell_min_f", 30))
	var link_min: int = int(d.get("link_min_f", 20))
	var pant_min: int = int(d.get("pant_min_f", 30))
	var gap_min: int = int(d.get("gap_min_f", 30))
	assert_int(tell_min).is_equal(30)
	var moves: Dictionary = d["moves"] as Dictionary
	assert_int(moves.size()).is_between(6, 8)
	var lines: Array[String] = []
	for k: Variant in moves.keys():
		var j: Dictionary = moves[k] as Dictionary
		var tell: int = int(j.get("tell_f", 0))
		var from_c: int = int(j.get("red_from_f", j.get("colour_from_f", 8)))
		lines.append("%s tell %d (%.2f s) colour from %d zone %s weight %s" % [String(k), tell, float(tell) / 60.0, from_c, str(j.get("zone", [])), str(j.get("weight", []))])
		assert_int(tell).override_failure_message("%s tell %d < %d" % [String(k), tell, tell_min]).is_greater_equal(tell_min)
		assert_int(from_c).override_failure_message("%s colour from tick %d (must be <= 8)" % [String(k), from_c]).is_less_equal(8)
		assert_int(int(j.get("damage", 1))).is_greater_equal(1)
		assert_bool((j.get("zone", []) as Array).is_empty()).is_false()
		for lk: String in ["link_f"]:
			if j.has(lk):
				assert_int(int(j[lk])).override_failure_message("%s %s %d < %d" % [String(k), lk, int(j[lk]), link_min]).is_greater_equal(link_min)
	var rake: Dictionary = moves["claw_rake"] as Dictionary
	assert_int(int(rake["swipe2_f"]) - int(rake["swipe1_f"])).is_greater_equal(link_min)  # the 2nd swipe is a string link
	assert_int(int(rake["swipe2_f"]) - int(rake["gold_from_f"])).override_failure_message("the gold window before the 2nd swipe is < 20 ticks").is_greater_equal(20)
	var pants: Array = d["pant_f"] as Array
	assert_int(int(pants[0])).is_greater_equal(pant_min)
	assert_int(int(pants[1])).is_greater_equal(pant_min)
	assert_int(int(pants[1])).is_less(int(pants[0]))  # phase 2's pant is shorter
	assert_int(int(d["pant_parried_f"])).is_greater(int(pants[0]))  # a parry earns the longest
	var g1: Array = d["gap_f"] as Array
	var g2: Array = d["p2_gap_f"] as Array
	for g: Variant in g1 + g2:
		assert_int(int(g)).is_greater_equal(gap_min)
	assert_int(int(g2[0])).is_less(int(g1[0]))
	assert_int(int(g2[1])).is_less_equal(int(g1[1]))
	for l: String in lines:
		print("R37E TABLE %s" % l)


func test_colours_one_answer_gold_only_on_the_two_parry_moves() -> void:
	var moves: Dictionary = Rimefang.data()["moves"] as Dictionary
	var gold_ids: Array[String] = []
	for k: Variant in moves.keys():
		var j: Dictionary = moves[k] as Dictionary
		for key: String in j.keys():
			if str(j[key]) == "gold" and not gold_ids.has(String(k)):
				gold_ids.append(String(k))
	gold_ids.sort()
	assert_array(gold_ids).is_equal(["claw_rake", "ember_roll_gold"])
	assert_str(String((moves["ember_roll_red"] as Dictionary)["colour"])).is_equal("red")
	assert_str(String((moves["ember_roll_gold"] as Dictionary)["colour"])).is_equal("gold")
	# the opening teaches each colour alone: the rake (gold on the 2nd swipe), a crimson roll, a gold roll
	var opening: Array = Rimefang.data()["opening_moves"] as Array
	assert_array(opening).is_equal(["claw_rake", "ember_roll_red", "ember_roll_gold"])
	# the roll's two colours share every number but the colour (one question, only the answer differs)
	var a: Dictionary = (moves["ember_roll_red"] as Dictionary).duplicate()
	var b: Dictionary = (moves["ember_roll_gold"] as Dictionary).duplicate()
	for k2: String in ["colour", "weight"]:
		a.erase(k2)
		b.erase(k2)
	assert_dict(a).is_equal(b)


func test_baked_drawings_are_zero_mixel_and_gold_stays_in_the_gold_files() -> void:
	var anchors: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(ART + "anchors.json")) as Dictionary)["anchors"] as Dictionary
	assert_int(anchors.size()).is_greater(30)
	var dir: DirAccess = DirAccess.open(ART)
	assert_object(dir).is_not_null()
	var files: PackedStringArray = dir.get_files()
	var checked: int = 0
	for f: String in files:
		if not f.ends_with(".png"):
			continue
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(ART + f))
		assert_object(img).is_not_null()
		img.convert(Image.FORMAT_RGBA8)
		var gold_ok: bool = f.contains("gold") or f.begins_with("ball_gold")
		var bad_alpha: int = 0
		var gold_px: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.01 and c.a < 0.99:
					bad_alpha += 1
				if c.a > 0.5:
					for gcol: Color in GOLDS:
						if absi(roundi(c.r * 255.0) - roundi(gcol.r * 255.0)) <= 1 and absi(roundi(c.g * 255.0) - roundi(gcol.g * 255.0)) <= 1 and absi(roundi(c.b * 255.0) - roundi(gcol.b * 255.0)) <= 1:
							gold_px += 1
		assert_int(bad_alpha).override_failure_message("%s has %d translucent pixels" % [f, bad_alpha]).is_equal(0)
		if not gold_ok:
			assert_int(gold_px).override_failure_message("%s carries %d gold pixels (gold is the parry only)" % [f, gold_px]).is_equal(0)
		checked += 1
	assert_int(checked).is_greater(40)
