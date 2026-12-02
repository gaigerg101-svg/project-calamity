extends GdUnitTestSuite
## Run 22 lane A (item 4, GG_WANTS A11/F5: "pixelfx much more, for attacks AND upgrades"): F2 FX > R22 BIG + SPECIAL HIT LOOKS.
## The combo's last hit and the charged shot land a ring-less starburst in the weapon's colour (calamity/big-hit), the bow has a third look (a puncture),
## every special has its own hit look, none of them gold. OFF = Run 21. The numbers: distinct bursts / effect frames over 20 hits per weapon and per special.

const WEAPONS: Dictionary = {
	"ferrum": ["ferrum_slash_1", "ferrum_slash_3"],
	"arcanum": ["arcanum_bolt_r", "arcanum_beam_charge"],
	"sagitta": ["sagitta_draw", "sagitta_charge"],
}
const SPECIAL_PATHS: Array[String] = ["res://data/attacks/special/%s_pl.tres", "res://data/attacks/special/%s.tres", "res://data/attacks/alt/%s.tres"]


func before_test() -> void:
	HitVariety.force_old_for_test = true  # Run 41 E: this suite pins Run 21-23's hit looks; the lead's Run 41 picks (data/config.json r41e hit_picks) are OFF here and tested in r41_e_hit_picks_test
	F2Tunables.clear_for_test()
	HitVariety.reset_for_test()
	F2Tunables.set_value(HitVariety.R23_BIG_ROW, false)  # RETIRE_LIST R23-A1: this suite pins Run 22's starburst, the OFF side of R23 BIG HIT SHAPES


func after_test() -> void:
	HitVariety.force_old_for_test = false
	F2Tunables.clear_for_test()
	HitVariety.reset_for_test()


func _data(id: String) -> AttackData:
	return load("res://data/attacks/%s.tres" % id) as AttackData


func _special(id: String) -> AttackData:
	for p: String in SPECIAL_PATHS:
		if ResourceLoader.exists(p % id):
			return load(p % id) as AttackData
	return null


## 20 normal hits of the weapon: [distinct ids, distinct frames shown].
func _twenty(id: String) -> Array:
	var d: AttackData = _data(id)
	var seen: Dictionary = {}
	var frames: int = 0
	for i: int in 20:
		var f: StringName = HitVariety.pick(d.impact_id(), d)
		if not seen.has(f):
			seen[f] = true
			frames += int(FxSpawner.fx_entry(f).get("frames", 0))
	return [seen.size(), frames]


func test_the_big_burst_is_the_ring_less_starburst_and_off_is_run_21() -> void:
	for w: String in WEAPONS.keys():
		var d: AttackData = _data(WEAPONS[w][1])
		assert_str(String(HitVariety.pick(d.impact_id(), d))).is_equal("hit_r22a_%s_big" % w)
		F2Tunables.set_value(HitVariety.R22_ROW, false)
		assert_str(String(HitVariety.pick(d.impact_id(), d))).is_equal(String(HitVariety.BIG[StringName(w)]))
		F2Tunables.set_value(HitVariety.R22_ROW, true)


## The PixelLab body's hit 3 is a crit by data (ferrum_slash_3_pl.tres crit = true): its base is the crit star, and the big burst must still replace it (found in the live capture).
func test_a_finisher_that_lands_as_a_crit_shows_the_big_burst_and_a_plain_crit_keeps_its_star() -> void:
	var pl3: AttackData = load("res://data/attacks/ferrum_slash_3_pl.tres") as AttackData
	assert_bool(pl3.crit).is_true()
	var star: StringName = Impact.crit_fx_for(&"ferrum")
	assert_str(String(HitVariety.pick(star, pl3))).is_equal("hit_r22a_ferrum_big")
	var light: AttackData = load("res://data/attacks/ferrum_slash_1_pl.tres") as AttackData
	assert_str(String(HitVariety.pick(star, light))).is_equal(String(star))  # a plain crit keeps the star
	F2Tunables.set_value(HitVariety.R22_ROW, false)
	assert_str(String(HitVariety.pick(star, pl3))).is_equal(String(star))  # OFF = Run 21


func test_twenty_hits_per_weapon_show_more_frames_and_the_bow_a_third_look() -> void:
	var lines: Array[String] = []
	for w: String in WEAPONS.keys():
		F2Tunables.set_value(HitVariety.R22_ROW, false)
		HitVariety.reset_for_test()
		var before: Array = _twenty(WEAPONS[w][0])
		F2Tunables.set_value(HitVariety.R22_ROW, true)
		HitVariety.reset_for_test()
		var after: Array = _twenty(WEAPONS[w][0])
		lines.append("%-8s distinct bursts %d -> %d   distinct frames %d -> %d" % [w, before[0], after[0], before[1], after[1]])
		assert_int(int(after[0])).is_greater_equal(int(before[0]))
		if w == "sagitta" or w == "ferrum":
			assert_int(int(before[0])).is_equal(2)  # Run 21: the sword and the bow had two looks
			assert_int(int(after[0])).is_equal(3)
			assert_int(int(after[1])).is_greater(int(before[1]))
	print("R22A hit looks (20 hits per weapon, Run 21 -> now):\n  " + "\n  ".join(lines))


func test_every_special_has_its_own_look_in_its_weapons_colour() -> void:
	var seen: Dictionary = {}
	var lines: Array[String] = []
	for id: StringName in HitVariety.SPECIALS.keys():
		var d: AttackData = _special(String(id))
		assert_object(d).override_failure_message("no data for the special %s" % id).is_not_null()
		var look: StringName = HitVariety.pick(d.impact_id(), d)
		assert_str(String(look)).is_equal(String(HitVariety.SPECIALS[id]))
		assert_bool(seen.has(look)).override_failure_message("%s shares %s" % [id, look]).is_false()
		seen[look] = true
		assert_bool(FxSpawner.has_fx(look)).is_true()
		assert_bool(FxSpawner.draws_behind_hero(look)).override_failure_message(String(look) + " must draw behind him").is_true()
		lines.append("%-22s %-34s %2d frames" % [id, look, int(FxSpawner.fx_entry(look).get("frames", 0))])
		# its colour is its weapon's (ferrum / arcanum / sagitta)
		assert_str(String(look)).contains(String(id).split("_")[0])
	assert_int(seen.size()).is_equal(10)
	print("R22A specials, one distinct look each:\n  " + "\n  ".join(lines))
	# OFF = Run 21: no special look at all
	F2Tunables.set_value(HitVariety.R22_ROW, false)
	var d0: AttackData = _special("ferrum_reaper")
	assert_str(String(HitVariety.special_look(d0))).is_equal("")


## Gold means parry only: no pixel of any new look is gold (hue 30-60 degrees, saturated and bright).
func _gold_pixels(sheet: String) -> int:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(sheet))
	assert_object(img).override_failure_message("cannot read " + sheet).is_not_null()
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var h: float = c.h * 360.0
			if h >= 30.0 and h <= 60.0 and c.s >= 0.4 and c.v >= 0.7:
				n += 1
	return n


func test_no_gold_in_any_new_look() -> void:
	var ids: Array[StringName] = []
	for v: Variant in HitVariety.SPECIALS.values():
		ids.append(v as StringName)
	for v2: Variant in HitVariety.BIG_R22.values():
		ids.append(v2 as StringName)
	for v3: Variant in HitVariety.THIRD_R22.values():
		ids.append(v3 as StringName)
	var total: int = 0
	for id: StringName in ids:
		total += _gold_pixels("res://assets/approved/fx/%s/%s.png" % [id, id])
	print("R22A gold pixels in %d new looks: %d" % [ids.size(), total])
	assert_int(ids.size()).is_equal(15)
	assert_int(total).is_equal(0)


func test_the_row_is_registered_on_setup_and_on_by_default() -> void:
	HitVariety.register_f2()
	assert_dict(F2Tunables.row(HitVariety.R22_ROW)).is_not_empty()
	assert_bool(F2Tunables.get_b(HitVariety.R22_ROW, false)).is_true()
