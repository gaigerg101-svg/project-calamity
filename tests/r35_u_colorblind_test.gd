extends GdUnitTestSuite
## Run 35 lane U, item 4 (Run 34's honest list: "the HUD health bar's red fill turns khaki under protanopia / deuteranopia"): the bar reads apart from the well and from the trim by BRIGHTNESS
## (a cream gloss row on top of a light red row) and by SHAPE (a tick per hit point, 2 px wide up to 12), never by gold. The simulation is ColorblindCheck (Machado 2009 matrices).

const WELL: Color = Color("0b0912")  ## the bar's empty well (bar_hp.png)
const BRASS: Color = Color("b08d57")  ## the HUD's trim (HeroHud.BRASS)
const LEATHER: Color = Color("6b4230")  ## the bar's frame (bar_hp.png)
const VIEWS: Array[StringName] = [&"deuteranopia", &"protanopia"]


func _rows() -> Array[Color]:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/hud/fill_hp.png"))  # the file itself, not the import cache
	var out: Array[Color] = []
	for y: int in img.get_height():
		out.append(img.get_pixel(0, y))
	return out


func test_a_the_fill_is_brighter_than_the_trim_and_far_brighter_than_the_well_in_both_views() -> void:
	var rows: Array[Color] = _rows()
	assert_int(rows.size()).is_equal(6)
	for v: StringName in VIEWS:
		assert_float(ColorblindCheck.ratio(rows[0], BRASS, v)).override_failure_message("%s: gloss row vs brass trim" % v).is_greater_equal(2.0)
		assert_float(ColorblindCheck.ratio(rows[0], LEATHER, v)).override_failure_message("%s: gloss row vs leather frame" % v).is_greater_equal(3.0)
		for y: int in [2, 3]:  # the body
			assert_float(ColorblindCheck.ratio(rows[y], WELL, v)).override_failure_message("%s: body row %d vs well" % [v, y]).is_greater_equal(3.0)
		assert_float(ColorblindCheck.ratio(rows[1], WELL, v)).is_greater_equal(6.0)
		var mean: float = 0.0
		for c: Color in rows:
			mean += ColorblindCheck.luminance(ColorblindCheck.simulate(c, v))
		mean /= float(rows.size())
		assert_float((mean + 0.05) / (ColorblindCheck.luminance(WELL) + 0.05)).override_failure_message("%s: the whole fill vs the well" % v).is_greater_equal(4.0)


func test_b_the_fill_never_wears_gold() -> void:
	for c: Color in _rows():
		assert_bool(c.is_equal_approx(Color("ffc934")) or c.is_equal_approx(Color("fff08a")) or c.is_equal_approx(Color("e08a14"))).is_false()


func test_c_the_ticks_are_a_shape_two_px_wide_up_to_twelve_hit_points() -> void:
	assert_float(HeroHud.tick_width(6)).is_equal(2.0)
	assert_float(HeroHud.tick_width(12)).is_equal(2.0)
	assert_float(HeroHud.tick_width(13)).is_equal(1.0)
	for hp: int in range(2, 13):  # the segments between ticks stay readable
		assert_float(float(HeroHud.BAR_W) / float(hp) - HeroHud.tick_width(hp)).override_failure_message("%d hp: segment too narrow" % hp).is_greater_equal(4.0)


func test_d_the_simulation_matches_the_python_tool() -> void:
	# tools/r34/colorblind.py: crimson e0314a under deuteranopia has luminance ratio 5.32 over the well, under protanopia 3.14
	assert_float(ColorblindCheck.ratio(Color("e0314a"), WELL, &"deuteranopia")).is_equal_approx(5.32, 0.05)
	assert_float(ColorblindCheck.ratio(Color("e0314a"), WELL, &"protanopia")).is_equal_approx(3.14, 0.05)
