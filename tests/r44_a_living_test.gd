extends GdUnitTestSuite
## Run 44 A (docs/goal44/ITER_A.md, F2 LIFE > R44 LIVING WORLD): the "r44" block of data/live_<place>.json merged over Run 43's data.
## OFF = Run 43 exactly (no new row, the Run 43 strips); ON = the Snow braziers' drawn fire (hiding the block flame), the Frozen Falls' water, the Deep's breathing glowcaps,
## the Wasteland's steam one grey step dimmer. Every strip it names loads, is whole pixels (alpha 0 / 255), and the steam's palest grey is under Run 43's.
## Pins go after F2Tunables.clear_for_test(); the override and the clock are restored in after_test.

const NEW_STRIPS: Array[String] = ["r44_brazier_b", "r44_falls_b", "r44_glowcap_pulse", "r44_vent_tell", "r44_vent_burst", "r44_vent_loop", "r44_vent_loop2", "r44_vent_loop3", "r44_vent_end", "r44_lm_mast", "r44_lm_nest"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	LivePlace.register_f2()
	LivePlace.override = {}
	LiveSprite.clock_override = -1


func after_test() -> void:
	LivePlace.override = {}
	LiveSprite.clock_override = -1
	F2Tunables.clear_for_test()


func _kinds(place: String) -> Dictionary:
	return LivePlace.data(place).get("kinds", {}) as Dictionary


func _rows(place: String, scene: String) -> Array:
	return (LivePlace.data(place).get("scenes_a", {}) as Dictionary).get(scene, []) as Array


func test_off_is_run43() -> void:
	F2Tunables.set_value(LivePlace.ROW_R44, false)
	assert_bool(LivePlace.r44_on()).is_false()
	assert_str(String((_kinds("snow")["brazier_flame"] as Dictionary)["strip"])).is_equal("brazier_flame")
	assert_bool((_kinds("snow")["brazier_flame"] as Dictionary).has("hide_host_draw")).is_false()
	assert_int(_rows("snow", "falls").size()).is_equal(0)
	assert_int(_rows("forest", "deep").size()).is_equal(0)
	assert_bool((_kinds("wasteland")["vent_steam"] as Dictionary).has("strips")).is_false()


func test_on_merges_the_r44_block() -> void:
	F2Tunables.set_value(LivePlace.ROW_R44, true)
	var bf: Dictionary = _kinds("snow")["brazier_flame"] as Dictionary
	assert_str(String(bf["strip"])).is_equal("r44_brazier_b")
	assert_str(String(bf["driver"])).is_equal("brazier")  # the Run 43 driver kept (merged key by key)
	assert_bool(bool(bf["hide_host_draw"])).is_true()
	assert_int(_rows("snow", "falls").size()).is_equal(1)
	var fr: Array = _rows("forest", "deep")
	assert_int(fr.size()).is_equal(1)
	assert_str(String((fr[0] as Dictionary)["kind"])).is_equal("glowcap_pulse")
	var vs: Dictionary = _kinds("wasteland")["vent_steam"] as Dictionary
	assert_str(String((vs["strips"] as Dictionary)["loop"])).is_equal("r44_vent_loop")
	assert_int(int(vs["burst_ticks"])).is_equal(28)  # Run 43's numbers kept
	# auto rows are not doubled by the merge
	assert_int((LivePlace.data("snow")["auto"] as Array).size()).is_equal(2)


func test_new_strips_load_whole_pixels() -> void:
	for k: String in NEW_STRIPS:
		var d: Dictionary = LiveSprite.load_kind(k)
		assert_bool(d.is_empty()).override_failure_message("strip %s does not load (missing .import?)" % k).is_false()
		if d.is_empty():
			continue
		var img: Image = (d["tex"] as Texture2D).get_image()
		var bad: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var a: float = img.get_pixel(x, y).a
				if a > 0.002 and a < 0.998:
					bad += 1
		assert_int(bad).override_failure_message("%s has %d half-alpha pixels" % [k, bad]).is_equal(0)


func test_new_strips_are_palette_colours() -> void:  # the glowcap overlay is the one exception: it repaints the cap picture in that picture's own colours
	var pal: Dictionary = {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	_walk_hex(v, pal)
	for k: String in NEW_STRIPS:
		if k == "r44_glowcap_pulse" or k == "r44_lm_mast" or k == "r44_lm_nest":  # both repaint in their picture's own ramps (the cap picture; the Wasteland play band's wl_paint ramps)
			continue
		var img: Image = (LiveSprite.load_kind(k)["tex"] as Texture2D).get_image()
		var off: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5 and not pal.has(c.to_html(false)):
					off += 1
		assert_int(off).override_failure_message("%s: %d pixels off art/palette.json" % [k, off]).is_equal(0)


func test_on_by_default() -> void:
	F2Tunables.clear_for_test()
	LivePlace.register_f2()
	assert_bool(LivePlace.r44_on()).is_true()


func _walk_hex(v: Variant, out: Dictionary) -> void:
	if v is String:
		var s: String = v as String
		if s.begins_with("#") and s.length() == 7:
			out[s.substr(1).to_lower()] = true
	elif v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			_walk_hex(x, out)
	elif v is Array:
		for x: Variant in (v as Array):
			_walk_hex(x, out)


func _max_lum(k: String) -> float:
	var img: Image = (LiveSprite.load_kind(k)["tex"] as Texture2D).get_image()
	var m: float = 0.0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				m = maxf(m, c.get_luminance())
	return m


func test_steam_one_step_dimmer() -> void:
	for nm: String in ["vent_tell", "vent_burst", "vent_loop", "vent_loop2", "vent_loop3", "vent_end"]:
		var old: float = _max_lum(nm)
		var nw: float = _max_lum("r44_" + nm)
		assert_float(nw).override_failure_message("%s: %.3f not under %.3f" % [nm, nw, old]).is_less(old - 0.05)
		assert_float(nw).is_less_equal(Color("8f8aa0").get_luminance() + 0.001)

