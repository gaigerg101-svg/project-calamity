extends GdUnitTestSuite
## Run 21 lane C (GG's APPROVE item 4, GG_WANTS A11/F5): the hero's hits per weapon cycle 2-3 bursts in the weapon's ramp, the combo's last
## hit / the charged shot is a bigger one; F2 FX > R21 HIT VARIETY OFF = Run 20 (one burst per weapon). The numbers: distinct bursts and
## distinct effect frames shown over 20 hits per weapon, before (OFF) and after (ON).

const WEAPONS: Dictionary = {
	"ferrum": ["ferrum_slash_1", "ferrum_slash_3"],
	"arcanum": ["arcanum_bolt_r", "arcanum_beam_charge"],
	"sagitta": ["sagitta_draw", "sagitta_charge"],
}


func before_test() -> void:
	HitVariety.force_old_for_test = true  # Run 41 E: this suite pins Run 21-23's hit looks; the lead's Run 41 picks (data/config.json r41e hit_picks) are OFF here and tested in r41_e_hit_picks_test
	F2Tunables.clear_for_test()
	HitVariety.reset_for_test()
	F2Tunables.set_value(HitVariety.R22_ROW, false)  # Run 22 A (RETIRE_LIST R22-A2): this suite pins Run 21's looks; the Run 22 looks are pinned by tests/r22_a_fx_test.gd


func after_test() -> void:
	HitVariety.force_old_for_test = false
	F2Tunables.clear_for_test()
	HitVariety.reset_for_test()


func _data(id: String) -> AttackData:
	return load("res://data/attacks/%s.tres" % id) as AttackData


## 20 normal hits of the weapon: [distinct ids, distinct frames shown, repeats in a row].
func _twenty(id: String) -> Array:
	var d: AttackData = _data(id)
	var seen: Dictionary = {}
	var frames: int = 0
	var repeats: int = 0
	var last: StringName = &""
	for i: int in 20:
		var f: StringName = HitVariety.pick(d.impact_id(), d)
		if f == last:
			repeats += 1
		last = f
		if not seen.has(f):
			seen[f] = true
			frames += int(FxSpawner.fx_entry(f).get("frames", 0))
	return [seen.size(), frames, repeats]


func test_twenty_hits_per_weapon_show_more_bursts_than_run20() -> void:
	var lines: Array[String] = []
	for w: String in WEAPONS.keys():
		F2Tunables.set_value(HitVariety.ROW, false)
		var before: Array = _twenty(WEAPONS[w][0])
		F2Tunables.set_value(HitVariety.ROW, true)
		HitVariety.reset_for_test()
		var after: Array = _twenty(WEAPONS[w][0])
		lines.append("%-8s distinct bursts %d -> %d   distinct frames %d -> %d   same twice in a row %d -> %d" % [w, before[0], after[0], before[1], after[1], before[2], after[2]])
		assert_int(int(before[0])).is_equal(1)
		assert_int(int(after[0])).override_failure_message("%s: %d bursts" % [w, after[0]]).is_greater_equal(2)
		assert_int(int(after[1])).is_greater(int(before[1]))
		assert_int(int(after[2])).is_equal(0)
	print("R21C hit variety (20 hits per weapon, OFF -> ON):\n  " + "\n  ".join(lines))


func test_last_hit_and_charged_shot_land_the_big_burst() -> void:
	for w: String in WEAPONS.keys():
		var d: AttackData = _data(WEAPONS[w][1])
		assert_bool(HitVariety.is_big(d)).override_failure_message(WEAPONS[w][1]).is_true()
		assert_str(String(HitVariety.pick(d.impact_id(), d))).is_equal(String(HitVariety.BIG[StringName(w)]))
		F2Tunables.set_value(HitVariety.ROW, false)
		assert_str(String(HitVariety.pick(d.impact_id(), d))).is_equal(String(d.impact_id()))
		F2Tunables.set_value(HitVariety.ROW, true)
	assert_bool(HitVariety.is_big(_data("ferrum_slash_1"))).is_false()


func test_bursts_exist_draw_behind_him_and_are_never_gold() -> void:
	var ids: Array[StringName] = []
	for w: StringName in HitVariety.POOLS.keys():
		for v: Variant in (HitVariety.POOLS[w] as Array):
			ids.append(v as StringName)
		ids.append(HitVariety.BIG[w])
	for id: StringName in ids:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("missing " + String(id)).is_true()
		assert_bool(FxSpawner.draws_behind_hero(id)).is_true()
		var img: Image = (load(String(FxSpawner.fx_entry(id)["sheet"])) as Texture2D).get_image()
		var gold: int = 0
		var mid_alpha: int = 0
		for y: int in range(0, img.get_height(), 2):
			for x: int in range(0, img.get_width(), 2):
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0 and c.a < 1.0:
					mid_alpha += 1
				if c.a > 0.5 and c.r > 0.78 and c.g > 0.59 and c.b < 0.43:
					gold += 1
		assert_int(gold).override_failure_message("%s has %d gold pixels" % [id, gold]).is_equal(0)
		assert_int(mid_alpha).is_equal(0)


func test_a_special_impact_or_a_crit_is_left_alone() -> void:
	var d: AttackData = _data("ferrum_slash_1")
	assert_str(String(HitVariety.pick(&"hit_impact_steel", d))).is_equal("hit_impact_steel")
	assert_str(String(HitVariety.pick(&"crit_hit", d))).is_equal("crit_hit")
