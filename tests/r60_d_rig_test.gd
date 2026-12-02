extends GdUnitTestSuite
## Run 60 lane D (X2): the Headmaster on the rig (game/bosses/r59/r59_art_rig.gd + assets/bosses/r59/headmaster.png/.json, baked by
## tools/r60d/rig60.py) behind R59StandinArt's API, as B's fight code calls it (B's contract, 01:05 + 01:50): every pose B names exists in the
## sheet; at B's spans no drawing is held more than 12 ticks; wind-ups have >= 4 drawings, strikes 2-3, recoveries >= 4; the crimson cast and
## release carry no gold pixel and the gold cast carries gold and no crimson; the sheet's alpha is 0 / 255; body_rect() is the drawn robe (not the
## crook) and mirrors with facing; set_crimson(true) plays the phase-2 twin; lantern_local() follows the drawing. Reads no row (art only).

const SPANS: Dictionary = {&"reap": 46, &"reap_strike": 8, &"sweep_rec": 34, &"raise": 44, &"slam": 8, &"slam_rec": 34, &"cast": 42,
	&"cast_red": 42, &"release": 8, &"release_red": 10, &"cast_rec": 30, &"blink": 12, &"kneel": 60, &"parried": 60, &"death": 40}
const WINDUPS: Array[StringName] = [&"reap", &"raise", &"cast", &"cast_red"]
const STRIKES: Array[StringName] = [&"reap_strike", &"slam", &"release", &"release_red"]
const RECOVERIES: Array[StringName] = [&"sweep_rec", &"slam_rec", &"cast_rec"]
const LOOPS: Array[StringName] = [&"stand", &"walk", &"plea"]


func before_test() -> void:
	R59RigArt.reset_rig_for_test()


func _clips() -> Dictionary:
	return R59RigArt.rig().get("clips", {}) as Dictionary


func test_every_pose_b_calls_is_drawn() -> void:
	var c: Dictionary = _clips()
	assert_bool(c.is_empty()).override_failure_message("the rig sheet did not load").is_false()
	for p: StringName in SPANS.keys():
		assert_bool(c.has(p)).override_failure_message("missing pose %s" % p).is_true()
	for p: StringName in LOOPS + [&"hurt"]:
		assert_bool(c.has(p)).override_failure_message("missing pose %s" % p).is_true()


func test_drawing_counts_and_holds() -> void:
	var c: Dictionary = _clips()
	for p: StringName in WINDUPS + RECOVERIES:
		assert_int(((c[p] as Dictionary)["frames"] as Array).size()).override_failure_message("%s < 4 drawings" % p).is_greater_equal(4)
	for p: StringName in STRIKES:
		var n: int = ((c[p] as Dictionary)["frames"] as Array).size()
		assert_bool(n >= 2 and n <= 3).override_failure_message("%s has %d drawings" % [p, n]).is_true()
	for p: StringName in SPANS.keys():
		var n: int = ((c[p] as Dictionary)["frames"] as Array).size()
		var longest: int = int(ceil(float(SPANS[p]) / float(n)))
		assert_int(longest).override_failure_message("%s: %d ticks a drawing at span %d" % [p, longest, SPANS[p]]).is_less_equal(12)
	for p: StringName in LOOPS:
		for h: Variant in ((c[p] as Dictionary)["holds"] as Array):
			assert_int(int(h)).override_failure_message("%s hold %d" % [p, int(h)]).is_less_equal(12)


func _is_gold(col: Color) -> bool:
	return col.r > 0.85 and col.g > 0.7 and col.b < 0.6 and col.r - col.b > 0.4


func _is_crimson(col: Color) -> bool:
	return col.r > 0.7 and col.g < 0.4 and col.b > 0.25


func _count(pose: StringName) -> Vector2i:
	var r: Dictionary = R59RigArt.rig()
	var sheet: Image = (load(R59RigArt.RIG_SHEET) as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var gold: int = 0
	var red: int = 0
	for i: Variant in ((r["clips"] as Dictionary)[pose] as Dictionary)["frames"]:
		var reg: Rect2 = ((r["tex"] as Array)[int(i)] as AtlasTexture).region
		var img: Image = sheet.get_region(Rect2i(reg))
		for y: int in img.get_height():
			for x: int in img.get_width():
				var col: Color = img.get_pixel(x, y)
				if col.a < 0.5:
					continue
				if _is_gold(col):
					gold += 1
				if _is_crimson(col):
					red += 1
	return Vector2i(gold, red)


func test_gold_only_on_the_gold_question() -> void:
	for p: StringName in [&"cast_red", &"release_red", &"reap", &"reap_strike", &"raise", &"slam", &"stand", &"stand_p2", &"walk_p2", &"kneel_p2"]:
		assert_int(_count(p).x).override_failure_message("gold on %s" % p).is_equal(0)
	var g: Vector2i = _count(&"cast")
	assert_int(g.x).override_failure_message("no gold on the gold cast").is_greater(0)
	assert_int(g.y).override_failure_message("crimson on the gold cast").is_equal(0)
	assert_int(_count(&"cast_red").y).override_failure_message("no crimson on cast_red").is_greater(0)
	assert_int(_count(&"stand_p2").y).override_failure_message("phase 2's lantern is not crimson").is_greater(0)


func test_sheet_alpha_is_whole() -> void:
	var sheet: Image = (load(R59RigArt.RIG_SHEET) as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var half: int = 0
	for y: int in range(0, sheet.get_height(), 3):
		for x: int in range(0, sheet.get_width(), 3):
			var a: float = sheet.get_pixel(x, y).a
			if a > 0.0 and a < 1.0:
				half += 1
	assert_int(half).is_equal(0)


func test_body_rect_is_the_robe_and_mirrors() -> void:
	var art: R59RigArt = auto_free(R59RigArt.new())
	add_child(art)
	art.global_position = Vector2(500.0, 296.0)
	art.set_facing(1)
	art.set_pose(&"stand", 0)
	var r: Rect2 = art.body_rect()
	assert_bool(r.size.y >= 70.0 and r.size.y <= 90.0).override_failure_message("height %s" % r.size).is_true()
	assert_bool(r.size.x >= 20.0 and r.size.x <= 40.0).override_failure_message("width %s" % r.size).is_true()
	assert_float(r.end.y).is_equal_approx(297.0, 2.0)
	art.set_facing(-1)
	var l: Rect2 = art.body_rect()
	assert_float(l.get_center().x - 500.0).is_equal_approx(-(r.get_center().x - 500.0), 1.0)
	assert_object(art.sprite.texture).is_not_null()


func test_crimson_twin_and_lantern() -> void:
	var art: R59RigArt = auto_free(R59RigArt.new())
	add_child(art)
	art.set_pose(&"stand", 0)
	var rest: Vector2 = art.lantern_local()
	assert_bool(rest.y < -40.0 and rest.x > 0.0).override_failure_message("lantern %s" % rest).is_true()
	art.set_pose(&"cast", 41, 42)
	assert_float(art.lantern_local().y).override_failure_message("the cast lifts the lantern").is_less(rest.y - 10.0)
	art.set_crimson(true)
	art.set_pose(&"stand", 0)
	assert_str(String(art.clip_name)).is_equal("stand_p2")
	art.set_pose(&"cast", 10, 42)
	assert_str(String(art.clip_name)).is_equal("cast")
	art.set_pose(&"no_such_pose", 0)
	assert_str(String(art.clip_name)).is_equal("stand_p2")
