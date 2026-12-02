extends GdUnitTestSuite
## Run 16 B, session 3: Desire's true form (pick A, the catch grown) on its own sheet, the switch to it in DesireVisual, the Grasp's
## floor claw, and the rule that nothing in Desire's base art is gold (gold means parry: only the halo arc's glow turns gold, on a tell).

const GOLDS: Array[Vector3i] = [Vector3i(255, 201, 52), Vector3i(224, 138, 20), Vector3i(255, 240, 138), Vector3i(242, 169, 59), Vector3i(232, 130, 58)]

var _v: DesireVisual


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.register_f2()
	for r: StringName in [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"]:
		F2Tunables.set_value(r, false)  # Run 47 lead: this suite pins Run 37's true form (drawing counts); the R47 rows are ON by default since the lead's look, so OFF here
	DesireVisual.reset_assets()
	_v = auto_free(DesireVisual.new()) as DesireVisual
	add_child(_v)


func after_test() -> void:
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func _img(path: String) -> Image:
	var im: Image = (load(path) as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	return im


func _count(im: Image, cols: Array[Vector3i]) -> Array[int]:
	var hit: int = 0
	var soft: int = 0
	for y: int in im.get_height():
		for x: int in im.get_width():
			var p: Color = im.get_pixel(x, y)
			if p.a8 != 0 and p.a8 != 255:
				soft += 1
			if p.a8 == 255 and cols.has(Vector3i(p.r8, p.g8, p.b8)):
				hit += 1
	return [hit, soft]


func test_the_true_form_swaps_in_and_out_with_its_clips() -> void:
	assert_str(String(_v.form)).is_equal("")
	var look_c_cell: Vector2i = _v.cell()
	assert_bool(_v.set_form(&"true")).is_true()
	assert_str(String(_v.form)).is_equal("true")
	assert_vector(Vector2(_v.cell())).is_equal(Vector2(176.0, 168.0))
	assert_str(String(_v.anim)).is_equal("idle")
	for clip: StringName in [&"idle", &"true_hover", &"true_form_shift", &"true_reach", &"true_reach_hold", &"catch", &"broken", &"final_pose"]:
		assert_bool(_v.has_anim(clip)).override_failure_message("no clip %s on the true form" % clip).is_true()
	for clip2: StringName in [&"set_amber", &"shatter"]:
		assert_bool(_v.has_anim(clip2)).override_failure_message("no clip %s on the true form" % clip2).is_true()
	for row: Array in [[&"true_form_shift", 10], [&"idle", 9], [&"true_reach", 5], [&"set_amber", 6], [&"shatter", 6]]:
		var seen: Dictionary = {}
		var run: int = 0
		var m: PackedInt32Array = _v.tickmap(row[0] as StringName)
		for i: int in m.size():
			seen[m[i]] = true
			run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
			assert_int(run).is_less_equal(6)
		assert_int(seen.size()).override_failure_message("%s has %d drawings" % [row[0], seen.size()]).is_equal(int(row[1]))
	assert_bool(_v.is_loop(&"idle")).is_true()
	assert_int(_v.anim_ticks(&"catch")).is_equal(30)  # the length the opening's catch has on look C
	assert_bool(_v.has_anim(&"lunge_windup")).is_false()  # every attack stays look C
	_v.play(&"tumble")  # a look C name some caller still asks for: the true form hovers, it never freezes on one drawing
	assert_str(String(_v.anim)).is_equal("idle")
	assert_bool(_v.set_form(&"")).is_true()
	assert_vector(Vector2(_v.cell())).is_equal(Vector2(look_c_cell))
	assert_bool(_v.has_anim(&"lunge_windup")).is_true()


func test_it_is_bigger_than_look_c_and_enters_through_the_shift() -> void:
	var rest: int = int(DesireVisual.meta().get("standing_height_px", 0))
	assert_bool(_v.enter_true_form()).is_true()
	assert_str(String(_v.anim)).is_equal("true_form_shift")
	assert_int(int(_v._im().get("standing_height_px", 0))).is_greater(rest + 20)
	for _i: int in _v.anim_ticks(&"true_form_shift") + 2:
		_v.tick()
	assert_bool(_v.finished).is_true()
	F2Tunables.set_value(DesireVisual.TRUE_ROW, false)
	var other: DesireVisual = auto_free(DesireVisual.new()) as DesireVisual
	add_child(other)
	assert_bool(other.enter_true_form()).is_false()  # the switch keeps look C
	assert_str(String(other.form)).is_equal("")


func test_no_gold_and_hard_alpha_on_both_sheets_and_only_the_arc_glows() -> void:
	for d: String in [DesireVisual.DIR_R15, DesireVisual.DIR_TRUE]:
		var body: Array[int] = _count(_img(d + "desire.png"), GOLDS)
		assert_int(body[0]).override_failure_message("%d gold pixels in %sdesire.png" % [body[0], d]).is_equal(0)
		assert_int(body[1]).is_equal(0)
		var glow: Image = _img(d + "desire_glow.png")
		assert_int(_count(glow, GOLDS)[0]).is_equal(0)
		var lit: int = 0
		for y: int in glow.get_height():
			for x: int in glow.get_width():
				if glow.get_pixel(x, y).a8 == 255:
					lit += 1
		# the arc is about 30 px a drawing: the glow sheet holds arcs and nothing else
		var drawings: int = ((JSON.parse_string(FileAccess.get_file_as_string(d + "desire.json")) as Dictionary)["frame_names"] as Array).size()
		assert_int(lit).override_failure_message("%d glow pixels on %d drawings in %s" % [lit, drawings, d]).is_less(drawings * 36)
	assert_float(DesireVisual.GOLD_GLOW.r).is_less(DesireVisual.GLOW_HDR + 0.01)  # the tell tints the arc; it does not swell it


func test_the_floor_claw_fits_its_hazard_and_is_bone_with_a_crimson_rim() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR_R15 + "floor_claw.json")) as Dictionary
	var im: Image = _img(DesireVisual.DIR_R15 + "floor_claw.png")
	var cell: Array = meta["cell"] as Array
	var frames: Array = meta["frames"] as Array
	assert_int(frames.size()).is_equal(7)
	assert_int(im.get_width()).is_equal(int(cell[0]) * frames.size())
	var shapes: Dictionary = {}
	for f: Variant in frames:
		var box: Array = (f as Dictionary)["box"] as Array
		assert_int(int(box[2])).override_failure_message("%s is %d px wide" % [(f as Dictionary)["name"], int(box[2])]).is_less_equal(32)  # Run 17: lane A's grasp_claw is 26 x 40 (hall_r17); the drawing is the hand plus its 1 px rim
		assert_int(int(box[3])).override_failure_message("%s is %d px tall (lane A's hazard is 40)" % [(f as Dictionary)["name"], int(box[3])]).is_less_equal(42)
		shapes["%s x %s" % [box[2], box[3]]] = true
	assert_int(shapes.size()).is_greater_equal(5)  # the drawings are different poses
	var c: Array[int] = _count(im, [Vector3i(224, 49, 74)])
	assert_int(c[0]).is_greater(120)  # the crimson rim
	assert_int(c[1]).is_equal(0)
	assert_int(_count(im, GOLDS)[0]).is_equal(0)
