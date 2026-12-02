extends GdUnitTestSuite
## Run 05 lane C, C3 (session 2): the path finisher and status art. Every id the upgrade paths name exists in the fx catalog, its sheet loads, it is small
## enough for a 48 px hero and short enough for a finisher (under 0.75 s), it grows with the tier, the tier 8 sheets are gold, and every finisher has
## hit rects (data/arc_rects.json) so lane B's Finisher boxes follow the art. The right finisher id comes back for every tier of every path.

const WEAPON_PATH: Dictionary = {&"ferrum": [&"a", &"b"], &"arcanum": [&"a", &"b"]}
const MAX_CELL_W: int = 140
const MAX_CELL_H: int = 110
const MAX_SECONDS: float = 0.75
const GOLD: PackedStringArray = ["8a4410", "e08a14", "ffc934", "fff08a"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	UpgradePaths.register_f2()
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	ArcRects.reload()


func after_test() -> void:
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()
	F2Tunables.end_test()


func _ids_of(row: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in (row["finisher"] as Dictionary).keys():
		out.append(String((row["finisher"] as Dictionary)[k]))
	return out


func test_every_finisher_id_in_the_data_has_a_sheet() -> void:
	var seen: int = 0
	for w: StringName in WEAPON_PATH:
		for p: StringName in WEAPON_PATH[w]:
			for id: String in _ids_of((UpgradePaths.row_of(w)[String(p)]) as Dictionary):
				seen += 1
				assert_bool(FxSpawner.has_fx(StringName(id))).override_failure_message("no catalog entry for " + id).is_true()
				var e: Dictionary = FxSpawner.fx_entry(StringName(id))
				assert_object(load(String(e["sprite_frames"]))).is_not_null()
				assert_object(load(String(e["sheet"]))).is_not_null()
	assert_int(seen).is_equal(20)  # 2 weapons x 2 paths x 5 sizes (tiers 4 to 8)
	assert_bool(FxSpawner.has_fx(&"path_smite")).is_true()


func test_sizes_and_lengths_suit_a_48_px_hero() -> void:
	var ids: Array[String] = ["path_smite"]
	for w: StringName in WEAPON_PATH:
		for p: StringName in WEAPON_PATH[w]:
			ids.append_array(_ids_of((UpgradePaths.row_of(w)[String(p)]) as Dictionary))
	for id: String in ids:
		var e: Dictionary = FxSpawner.fx_entry(StringName(id))
		var size: Array = e["size"] as Array
		assert_int(int(size[0])).override_failure_message("%s is %s px wide" % [id, size[0]]).is_less_equal(MAX_CELL_W)
		assert_int(int(size[1])).override_failure_message("%s is %s px tall" % [id, size[1]]).is_less_equal(MAX_CELL_H)
		var secs: float = float(e["frames"]) / float(e["fps"])
		assert_float(secs).override_failure_message("%s lasts %.2f s" % [id, secs]).is_less_equal(MAX_SECONDS)
		assert_bool(bool(e.get("loop", false))).is_false()
		assert_int(60 % int(e["fps"])).is_equal(0)


func test_the_finisher_grows_with_the_tier() -> void:
	# a bigger finisher by a larger baked size or more in it: the sheet's pixel count never shrinks from tier 4 to 7, and tier 8 is the biggest
	for w: StringName in WEAPON_PATH:
		for p: StringName in WEAPON_PATH[w]:
			var ids: Array[String] = _ids_of((UpgradePaths.row_of(w)[String(p)]) as Dictionary)
			ids.sort_custom(func(a: String, b: String) -> bool: return _tier_rank(a) < _tier_rank(b))
			var prev: int = 0
			for id: String in ids:
				var px: int = _opaque_pixels(StringName(id))
				assert_int(px).override_failure_message("%s has %d pixels, less than the tier before (%d)" % [id, px, prev]).is_greater_equal(prev)
				prev = px


func _tier_rank(id: String) -> int:
	if id.ends_with("_t8") or id.ends_with("_pillar"):
		return 8
	for g: int in [1, 2, 3]:
		if id.ends_with("_g%d" % g):
			return 4 + g
	return 4


func _opaque_pixels(id: StringName) -> int:
	var e: Dictionary = FxSpawner.fx_entry(id)
	var img: Image = (load(String(e["sheet"])) as Texture2D).get_image()
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				n += 1
	return n


func test_tier_8_is_gold_and_lower_tiers_are_not() -> void:
	for w: StringName in WEAPON_PATH:
		for p: StringName in WEAPON_PATH[w]:
			for id: String in _ids_of((UpgradePaths.row_of(w)[String(p)]) as Dictionary):
				var gold: int = _count_colours(StringName(id), GOLD)
				if _tier_rank(id) == 8:
					assert_int(gold).override_failure_message(id + " should be gold").is_greater(40)
				elif p == &"b":
					continue  # Ember's fire and Starfall's star heads already use gold-like colours at every tier; Blood and Storm are the clean test
				else:
					assert_int(gold).override_failure_message("%s has gold pixels before tier 8: %d" % [id, gold]).is_less(40)


func _count_colours(id: StringName, hexes: PackedStringArray) -> int:
	var e: Dictionary = FxSpawner.fx_entry(id)
	var img: Image = (load(String(e["sheet"])) as Texture2D).get_image()
	var want: Dictionary = {}
	for h: String in hexes:
		want[Color(h).to_html(false)] = true
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and want.has(c.to_html(false)):
				n += 1
	return n


func test_every_finisher_has_hit_rects_that_follow_the_art() -> void:
	for w: StringName in WEAPON_PATH:
		for p: StringName in WEAPON_PATH[w]:
			for id: String in _ids_of((UpgradePaths.row_of(w)[String(p)]) as Dictionary):
				assert_bool(ArcRects.has(StringName(id))).override_failure_message("no rects for " + id).is_true()
				var hf: PackedInt32Array = ArcRects.hit_frames(StringName(id))
				assert_int(hf.size()).is_greater_equal(2)
				var r: Rect2 = ArcRects.frame_rect(StringName(id), 0.0, hf[0])
				assert_bool(r.has_area()).override_failure_message("%s: empty box on its first hit frame" % id).is_true()
	assert_bool(ArcRects.has(&"path_smite")).is_true()


func test_the_right_finisher_comes_back_for_every_tier() -> void:
	var want: Dictionary = {
		&"ferrum": {&"a": ["path_blood", "path_blood_g1", "path_blood_g2", "path_blood_g3", "path_blood_t8"], &"b": ["path_ember", "path_ember_g1", "path_ember_g2", "path_ember_g3", "path_ember_pillar"]},
		&"arcanum": {&"a": ["path_storm", "path_storm_g1", "path_storm_g2", "path_storm_g3", "path_storm_t8"], &"b": ["path_starfall", "path_starfall_g1", "path_starfall_g2", "path_starfall_g3", "path_starfall_t8"]},
	}
	for w: StringName in want:
		for p: StringName in (want[w] as Dictionary):
			UpgradePaths.pick(w, p)
			for t: int in range(1, 9):
				WeaponTiers.forced[w] = t
				var got: StringName = UpgradePaths.finisher(w, &"base_fin")
				if t < 4:
					assert_str(String(got)).is_equal("base_fin")
				else:
					assert_str(String(got)).is_equal(String(((want[w] as Dictionary)[p] as Array)[t - 4]))
				assert_bool(UpgradePaths.finisher_extras(w).has(&"path_ichor_sigil")).is_equal(t == 8)  # Run 12 D: pick 49 B replaced path_smite (F2 FX > ICHOR SIGIL OFF)
