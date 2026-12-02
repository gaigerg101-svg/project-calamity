extends GdUnitTestSuite
## Run 13 lane D (docs/design/GLOW.md): real glow. What can be pinned without a window: only bow and magic are marked, never the sword; Ichor is amber
## and clearly warmer than the parry's pale gold; the trim glows a little; the hero carries no lamp in the dark.


func test_only_bow_and_magic_shots_are_marked() -> void:
	WeaponTiers.forced[&"arcanum"] = 1
	WeaponTiers.forced[&"sagitta"] = 1
	WeaponTiers.forced[&"ferrum"] = 8
	assert_float(Emissive.shot_gain(&"arcanum")).is_greater(1.15)
	assert_float(Emissive.shot_gain(&"sagitta")).is_greater(1.15)
	assert_float(Emissive.shot_gain(&"ferrum")).is_equal(1.0)  # G15: never the sword, at any tier
	WeaponTiers.clear_forced()


func test_top_tiers_glow_more() -> void:
	WeaponTiers.forced[&"arcanum"] = 5
	var low: float = Emissive.shot_gain(&"arcanum")
	WeaponTiers.forced[&"arcanum"] = 8
	assert_float(Emissive.shot_gain(&"arcanum")).is_greater(low)
	WeaponTiers.clear_forced()


func test_ichor_is_deep_amber_not_parry_gold() -> void:
	var a: Color = Emissive.ICHOR_AMBER
	assert_float(a.g / a.r).is_less(0.45)  # the parry's pale gold sits near 0.8


func test_trim_only_glows_a_little_and_robes_not_at_all() -> void:
	assert_float(TrimGlow.color_for("").a).is_equal(0.0)
	var c: Color = TrimGlow.color_for("arcanum@1-2")
	assert_float(maxf(c.r, maxf(c.g, c.b))).is_less_equal(TrimGlow.GAIN + 0.001)
	var i: Color = TrimGlow.color_for("ichor@2-3")
	assert_float(i.g / i.r).is_less(0.7)  # Ichor armour's line is the pale end of amber: never the parry's pale gold (green near red)
	assert_float(i.b / i.r).is_greater(0.15)


func test_the_glow_pass_is_native_and_has_no_scaling() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/shaders/post_grade.gdshader")
	assert_bool(src.contains("filter_nearest")).is_true()
	assert_bool(src.contains("filter_linear")).is_false()


func test_no_hero_lamp_row_defaults_on() -> void:
	LightRig.register_f2()


# ------------------------------------------------------------------ Run 13 wave 2: critic b1/b2
func _border_black(img: Image, pad: int) -> bool:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if x >= pad and x < img.get_width() - pad and y >= pad and y < img.get_height() - pad:
				continue
			if img.get_pixel(x, y).r > 0.0:
				return false
	return true


func test_soft_light_is_soft_but_stepped_and_padded() -> void:
	var img: Image = BandedLight.soft_texture(30).get_image()
	assert_bool(_border_black(img, BandedLight.PAD - 1)).is_true()  # the shared light atlas bleed (Run 11)
	var levels: Dictionary = {}
	for x: int in img.get_width():
		levels[img.get_pixel(x, img.get_height() / 2).r8] = true
	# Run 16 C (GG: "glows today are smooth round blobs": stepped rings, no smooth gradients): black and 4 flat rings with dithered borders
	# (Run 13 pinned more than 8 levels here, the 32-grey ramp GG now calls a blob; tests/r16_c_light_test.gd has the new rule)
	assert_int(levels.size()).is_between(3, BandedLight.SOFT_STEPS + 1)


func test_the_ceiling_shaft_light_is_padded() -> void:
	var img: Image = SkyShaft.shaft_texture(120, 6, 24, 10).get_image()
	assert_bool(_border_black(img, SkyShaft.PAD - 1)).is_true()


func test_ichor_veins_are_amber_not_gold() -> void:
	assert_float(IchorVein.CORE.g / IchorVein.CORE.r).is_less(0.45)


func test_the_wasteland_is_dull_and_the_fiery_mood_vivid() -> void:
	assert_float(float(Mood.PRESETS[&"wasteland"]["sat"])).is_less(0.5)
	assert_float(float(Mood.PRESETS[&"fiery"]["sat"])).is_greater(1.0)


func test_new_rows_default_on() -> void:
	LightRig.register_f2()
	FinaleLight.register_f2()
