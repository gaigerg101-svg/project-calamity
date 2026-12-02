extends GdUnitTestSuite
## Run 18 lane B (GG, 12 Nov: "the eye isn't centred (maybe off by a pixel); more colours that shift and a real glow"):
##   * every drawing of every hero clip has its eye socket ON the drawing (an opaque pixel of the head) and within reach of its head;
##   * the lit eye is CENTRED on that pixel: the glyph's pixels are symmetric round the socket pixel in both facings (the Run 16 2 x 2 core
##     sat half a pixel forward and up);
##   * the opal cycle runs silver-white, cyan, violet, rose and has no gold in it; the centre is drawn over 1.0 (the glow blooms it);
##   * the eye's light is on, in the hue, on his eye.

const GOLD: Array[Color] = [Color8(255, 201, 52), Color8(224, 138, 20), Color8(255, 240, 138), Color8(242, 169, 59), Color8(176, 141, 87)]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_every_eye_socket_is_on_its_drawing() -> void:
	var dir: String = "res://data/anim/hero_pl/sockets/"
	var checked: int = 0
	var bad: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with("_sockets.json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + f)) as Dictionary
		var default_cell: Array = d.get("cell_size", [64, 64]) as Array
		for strip: Variant in (d["strips"] as Dictionary).keys():
			var sd: Dictionary = (d["strips"] as Dictionary)[strip] as Dictionary
			var png: String = "res://assets/approved/hero_pl/%s.png" % String(strip)
			if not FileAccess.file_exists(png):
				continue
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(png))
			var cw: int = int((sd.get("cell", default_cell) as Array)[0])
			for dr: Variant in sd["drawings"] as Array:
				var dd: Dictionary = dr as Dictionary
				if not dd.has("eye"):
					continue
				var e: Array = dd["eye"]
				var x: int = int(dd["i"]) * cw + int(e[0])
				var y: int = int(e[1])
				checked += 1
				if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() or img.get_pixel(x, y).a < 0.5:
					bad.append("%s[%d] %s" % [strip, int(dd["i"]), e])
					continue
				# Run 18 B: where the drawing paints its own eye light (a warm near-white) within 3 px, the socket IS that pixel (centred)
				var near_light: bool = false
				for oy: int in range(-3, 4):
					for ox: int in range(-3, 4):
						var cx: int = x + ox
						var cy: int = y + oy
						if cx >= int(dd["i"]) * cw and cx < (int(dd["i"]) + 1) * cw and cy >= 0 and cy < img.get_height() and _warm_light(img.get_pixel(cx, cy)):
							near_light = true
				if near_light and not _warm_light(img.get_pixel(x, y)):
					bad.append("%s[%d] %s: off its drawn eye light" % [strip, int(dd["i"]), e])
	print("r18b eye: %d eye sockets checked, %d off the drawing" % [checked, bad.size()])
	assert_int(checked).is_greater(1000)
	assert_int(bad.size()).override_failure_message("eyes off the drawing: %s" % [bad.slice(0, 12)]).is_equal(0)


func _glyph_is_centred(e: EyeTrail) -> bool:
	var c: Vector2 = e.eye.round()
	var pts: Dictionary = {}
	for p: Vector2 in e._fp:
		pts[p - c] = true
	for p: Vector2 in e._bp:
		if (p - c).length() <= 2.01:
			pts[p - c] = true
	if not pts.has(Vector2.ZERO):
		return false
	for q: Variant in pts.keys():
		var o: Vector2 = q as Vector2
		if absf(o.x) + absf(o.y) <= 1.0 and not pts.has(Vector2(-o.x, o.y)):
			return false  # the centre and its arms are left-right symmetric (the ring dithers: only its arms are pinned)
		if absf(o.x) + absf(o.y) <= 1.0 and not pts.has(Vector2(o.x, -o.y)):
			return false
	return true


func test_the_lit_eye_is_centred_on_its_pixel_in_both_facings_and_glows() -> void:
	F2Tunables.set_value(EyeTrail.INSIDE_ROW, false)  # Run 19 B: this pins Run 18's bloom + face light, now the OFF row (r19b_step0 pins the ON look)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(12)
	var e: EyeTrail = EyeTrail.of(_hero)
	assert_object(e).is_not_null()
	assert_bool(EyeTrail.opal_on()).is_true()
	assert_bool(_glyph_is_centred(e)).override_failure_message("facing right: %s round %s" % [e._fp, e.eye]).is_true()
	assert_float(e._fc[0].r).override_failure_message("the centre is not over 1.0: no glow").is_greater(1.0)
	assert_bool(e.light != null and e.light.visible).is_true()
	assert_vector(e.light.global_position.floor()).is_equal(e.eye.round())
	Input.action_press(&"move_left")
	await _wait(6)
	Input.action_release(&"move_left")
	await _wait(4)
	assert_int(_hero.facing).is_equal(-1)
	assert_bool(_glyph_is_centred(e)).override_failure_message("facing left: %s round %s" % [e._fp, e.eye]).is_true()


func test_the_opal_cycle_shifts_through_four_hues_and_has_no_gold() -> void:
	F2Tunables.set_value(EyeTrail.OPAL_ROW, true)
	var seen: Dictionary = {}
	for t: int in range(0, EyeTrail.HUE_F * 4, 4):
		var h: Array = EyeTrail.opal_at(t)
		seen[(h[1] as Color).to_html()] = true
		for c: Variant in h:
			for g: Color in GOLD:
				assert_bool((c as Color).is_equal_approx(g)).override_failure_message("gold in the eye").is_false()
			var col: Color = c as Color
			assert_bool(col.r > 0.8 and col.g > 0.5 and col.b < 0.45).override_failure_message("a gold-ish eye colour %s" % col.to_html()).is_false()
	assert_int(seen.size()).is_equal(4)


func _warm_light(c: Color) -> bool:
	return c.a > 0.5 and minf(c.r8, minf(c.g8, c.b8)) >= 170 and c.r8 >= c.g8 and c.g8 >= c.b8


func test_the_title_eye_goes_out_once_the_rule_is_drawn() -> void:
	# Run 18 B (the Build 1 critic: "remove the bright dot at the underline's left end"): F2 MENU > TITLE: EYE GOES OUT
	var t: ShowcaseTitle = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle
	add_child(t)
	await _wait(ShowcaseTitle.INTRO_F + 40)
	await get_tree().process_frame
	assert_int(t.ribbon_px()).is_greater_equal(ShowcaseTitle.RULE_HALF * 2)
	assert_bool(t._face.eye_out).override_failure_message("the eye dot still sits at the rule's left end").is_true()
	t.queue_free()
