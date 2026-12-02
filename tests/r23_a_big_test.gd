extends GdUnitTestSuite
## Run 23 lane A, item 4: the big hit per weapon its own SHAPE (F2 FX > R23 BIG HIT SHAPES; OFF = Run 22's one starburst in three colours).
## Ferrum a forward fan of rays, Arcanum a crackling knot, Sagitta a puncture with a back-spray cone (picked by eye from 3 each:
## proofs/r23/a/fx_pick/big_<weapon>.png). Each sheet is its weapon's ramp, 0 gold pixels, alpha 0/255, and the three silhouettes differ.

const W: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]


func before_test() -> void:
	HitVariety.force_old_for_test = true  # Run 41 E: this suite pins Run 21-23's hit looks; the lead's Run 41 picks (data/config.json r41e hit_picks) are OFF here and tested in r41_e_hit_picks_test
	F2Tunables.clear_for_test()
	HitVariety.reset_for_test()


func after_test() -> void:
	HitVariety.force_old_for_test = false
	F2Tunables.clear_for_test()


func test_the_big_hit_is_the_weapons_own_shape_and_off_is_run_22() -> void:
	for w: StringName in W:
		var d: AttackData = AttackData.new()
		d.type = w
		d.impact_tier = &"finisher"
		var got: String = String(HitVariety.pick(d.impact_id(), d))
		print("R23A big hit %s: %s" % [w, got])
		assert_str(got).is_equal(("hit_r24a_%s_big" if w == &"sagitta" else "hit_r23a_%s_big") % w)  # RETIRE_LIST R24-A1: the bow goes through (Run 24 A4)
		assert_bool(FxSpawner.has_fx(StringName(got))).is_true()
		assert_bool(FxSpawner.draws_behind_hero(StringName(got))).override_failure_message("%s draws over him" % got).is_true()
		F2Tunables.set_value(HitVariety.R23_BIG_ROW, false)
		assert_str(String(HitVariety.pick(d.impact_id(), d))).is_equal("hit_r22a_%s_big" % w)
		F2Tunables.set_value(HitVariety.R23_BIG_ROW, true)


## The combo's last hit on the played body lands as a crit by data (Run 22's find): it shows the new shape too.
func test_the_played_hit_3_shows_the_new_shape() -> void:
	var pl3: AttackData = load("res://data/attacks/ferrum_slash_3_pl.tres") as AttackData
	assert_str(String(HitVariety.pick(Impact.crit_fx_for(&"ferrum"), pl3))).is_equal("hit_r23a_ferrum_big")


func test_three_shapes_no_gold() -> void:
	var masks: Array[Dictionary] = []
	for w: StringName in W:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/fx/hit_r23a_%s_big/hit_r23a_%s_big.png" % [w, w]))
		var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/approved/fx/hit_r23a_%s_big/hit_r23a_%s_big.json" % [w, w]))
		var px: Dictionary = (js["meta"] as Dictionary)["pixelfx"]
		var fw: int = int((px["frameSize"] as Array)[0])
		var fh: int = int((px["frameSize"] as Array)[1])
		var row: int = (px["angles"] as Array).find(0.0) if (px["angles"] as Array).has(0.0) else (px["angles"] as Array).find(0)
		var gold: int = 0
		var bright: Dictionary = {}  ## the union of lit cells over the first 6 frames of the 0-degree row (the silhouette)
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				assert_float(c.a).is_equal(1.0)
				if c.r > 0.55 and c.g > 0.35 and c.b < c.g * 0.75 and absf(c.h * 360.0 - 42.0) < 22.0:
					gold += 1
				if y / fh == row and x / fw < 6:
					bright[Vector2i(x % fw - int((px["pivot"] as Array)[0]), y % fh - int((px["pivot"] as Array)[1]))] = true
		print("R23A big %s: %d gold px, silhouette %d px" % [w, gold, bright.size()])
		assert_int(gold).is_equal(0)
		masks.append(bright)
	for i: int in 3:
		for j: int in range(i + 1, 3):
			var a: Dictionary = masks[i]
			var b: Dictionary = masks[j]
			var inter: int = 0
			for k: Variant in a:
				if b.has(k):
					inter += 1
			var iou: float = float(inter) / float(a.size() + b.size() - inter)
			print("R23A shapes %s vs %s: overlap %.2f" % [W[i], W[j], iou])
			assert_float(iou).override_failure_message("%s and %s are the same shape (%.2f)" % [W[i], W[j], iou]).is_less(0.5)


func test_the_row_is_registered_on_setup() -> void:
	HitVariety.register_f2()
	assert_bool(F2Tunables.has(HitVariety.R23_BIG_ROW)).is_true()
