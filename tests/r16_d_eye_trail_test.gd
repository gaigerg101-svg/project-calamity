extends GdUnitTestSuite
## Run 16 lane D (GG, 11-12 Nov: "Aura: remove it from the body entirely. Keep only an eye aura, a glow trail coming off his eye", opal
## white-silver). The eye trail (game/fx/eye_trail.gd): his eye is lit (a 2 x 2 opal core, in front of him) and ONE ribbon streams from it,
## all of it behind his body; short at rest, 18 px at most on the ground, long on a dash or a fall, opposite to his motion, always curved,
## near-white and neutral; always on, whatever he wears; no body aura from any accessory; the old AURA rows are gone from F2.
## Session 3: the rules of the Build 2 critic (never in front of his face, 12 px showing at most on the ground, always curved, a lit eye core).

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body GG plays (the test kit starts on the old rig, which has no sockets per drawing)
	EyeTrail.register_f2()
	F2Tunables.set_value(EyeTrail.OPAL_ROW, false)  # Run 18 B: this suite pins Run 16's silver 2 x 2 eye (now the OFF row); the opal eye: tests/r18b_eye_test.gd


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _trail(ticks: int) -> EyeTrail:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(ticks)
	return EyeTrail.of(_hero)


func _wear(id: StringName) -> void:
	Loadout.test_mode = true
	if not Inventory.owns(id):
		Inventory.buy(id)
	Inventory.equip(id)


func test_every_drawing_with_a_head_has_an_eye_on_the_drawing() -> void:
	var seen: int = 0
	for clip: String in ["idle", "run", "dash", "dash_air", "jump_rise", "jump_fall", "double_jump", "fall_idle", "fall_dive", "fall_drift", "fall_flare", "fall_reel", "fall_tumble", "hurt"]:
		var strip: String = "res://assets/approved/hero_pl/%s.png" % clip
		assert_bool(PaperDoll.has_strip(strip)).override_failure_message("%s has no sockets" % clip).is_true()
		var tex: Texture2D = load(strip) as Texture2D
		var img: Image = tex.get_image()
		var i: int = 0
		while true:
			var d: Dictionary = PaperDoll.drawing_sockets(strip, i)
			if d.is_empty():
				break
			if d.has("head"):
				assert_bool(d.has("eye")).override_failure_message("%s #%d has no eye" % [clip, i]).is_true()
				var e: Array = d["eye"] as Array
				var cell: Vector2i = (PaperDoll._index[PaperDoll.index_key(strip)] as Dictionary)["cell"]
				assert_bool(int(e[0]) >= 0 and int(e[0]) < cell.x and int(e[1]) >= 0 and int(e[1]) < cell.y).is_true()
				assert_float(img.get_pixel(i * cell.x + int(e[0]), int(e[1])).a).override_failure_message("%s #%d: the eye %s is off the drawing" % [clip, i, e]).is_greater(0.5)
				seen += 1
			i += 1
	assert_int(seen).is_greater(60)


func test_the_trail_is_always_there_and_no_accessory_gives_a_body_aura() -> void:
	var e: EyeTrail = await _trail(8)
	assert_object(e).override_failure_message("no eye trail with nothing worn").is_not_null()
	assert_bool(e.visible).is_true()
	assert_bool(e.from_socket).override_failure_message("the eye did not come from the socket of the drawing").is_true()
	assert_object(Aura.of(_hero)).is_null()
	for id: StringName in [&"seraph_wings", &"veil_hollow", &"storm_choker", &"ember_greaves"]:
		_wear(id)
		await _wait(3)
		assert_object(Aura.of(_hero)).override_failure_message("%s gave him a body aura" % id).is_null()
		assert_object(EyeTrail.of(_hero)).is_not_null()
		assert_bool(EyeTrail.of(_hero).visible).is_true()
	assert_int(_hero.find_children("Aura*", "", true, false).size()).is_equal(0)


func test_it_starts_on_his_eye_in_both_facings() -> void:
	var e: EyeTrail = await _trail(20)
	var right: Vector2 = e.eye - _hero.global_position
	assert_float(right.y).is_between(-47.0, -38.0)  # his eye, 48 px of him above his feet
	assert_float(right.x).is_between(0.0, 6.0)  # in front of his middle, facing right
	assert_vector(e._pts[0]).is_equal(e.eye)
	Input.action_press(&"move_left")
	await _wait(30)
	Input.action_release(&"move_left")
	await _wait(40)
	var left: Vector2 = e.eye - _hero.global_position
	assert_float(left.x).override_failure_message("facing left the eye is at %s" % left).is_between(-7.0, 0.0)
	assert_float(left.y).is_between(-47.0, -38.0)


func test_short_at_rest_capped_on_the_ground_long_on_a_dash_or_a_fall() -> void:
	var e: EyeTrail = await _trail(90)
	assert_float(e.length_px).override_failure_message("at rest it is %.1f px" % e.length_px).is_between(EyeTrail.REST_PX - 1.5, EyeTrail.REST_PX + 1.5)
	for i: int in EyeTrail.N:
		assert_float(e._pts[i].distance_to(e.eye)).is_less(EyeTrail.REST_PX * 1.1 + 1.0)
	assert_float(e.target_length(EyeTrail.RUN_SPEED, false, true)).is_equal(EyeTrail.RUN_PX)
	assert_float(e.target_length(900.0, false, true)).override_failure_message("on the ground it is longer than 18 px").is_equal(EyeTrail.RUN_PX)
	assert_float(e.target_length(EyeTrail.FAST_SPEED, false, false)).is_greater_equal(30.0)  # a fall
	assert_float(e.target_length(0.0, true, true)).is_equal(EyeTrail.MAX_PX)  # a dash, on the ground too (GG: long when he dashes)
	assert_float(e.target_length(520.0, false)).is_less_equal(EyeTrail.MAX_PX)
	Input.action_press(&"move_right")
	await _wait(50)
	var run_len: float = e.length_px
	var tip: Vector2 = e._pts[EyeTrail.N - 1]
	var reach: float = 0.0
	for i2: int in EyeTrail.N:
		reach = maxf(reach, e._pts[i2].distance_to(e.eye))
	Input.action_release(&"move_right")
	assert_float(run_len).override_failure_message("on a run it is %.1f px" % run_len).is_between(EyeTrail.REST_PX, EyeTrail.RUN_PX + 0.5)
	assert_float(reach).override_failure_message("on a run it reaches %.1f px from his eye" % reach).is_less(EyeTrail.RUN_PX * 1.1 + 1.0)
	assert_float(tip.x).override_failure_message("running right, the tip is not behind the eye").is_less(e.eye.x - 4.0)
	F2Tunables.set_value(EyeTrail.LEN_ROW, 2.0)
	assert_float(e.target_length(0.0, true)).is_equal(EyeTrail.MAX_PX * 2.0)


func test_it_never_draws_on_his_face_and_costs_little() -> void:
	var e: EyeTrail = await _trail(30)
	e.eye = Vector2(100, 100)
	e._face = 1
	assert_bool(e._on_face(Vector2i(101, 102))).is_true()  # his cheek
	assert_bool(e._on_face(Vector2i(102, 100))).is_true()  # the brow in front of the eye
	assert_bool(e._on_face(Vector2i(98, 100))).is_false()  # behind the eye: his hair
	assert_bool(e._on_face(Vector2i(100, 97))).is_false()  # above it
	e._face = -1
	assert_bool(e._on_face(Vector2i(99, 102))).is_true()
	assert_bool(e._on_face(Vector2i(102, 100))).is_false()
	await _wait(4)
	assert_int(e.step_usec).is_less(2000)
	assert_int(e.z_index).is_less(0)  # the ribbon: behind his body
	assert_int(e.z_index + e.front.z_index).is_greater(0)  # his lit eye: in front


func test_every_tone_is_near_white_and_neutral_and_the_sheen_stays_pale() -> void:
	for c: Color in [EyeTrail.WHITE_CORE, EyeTrail.SILVER_HI, EyeTrail.SILVER]:
		var chroma: float = maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
		assert_float(chroma).override_failure_message("%s is not neutral" % c.to_html()).is_less(0.03)  # no blue, no lavender
		assert_float(minf(c.r, minf(c.g, c.b))).is_greater(0.75)  # near-white, never grey smoke
	for level: int in 4:
		for tint: Color in EyeTrail.SHEEN:
			var c2: Color = EyeTrail.SILVER_HI.lerp(tint, EyeTrail.STRENGTHS[level])
			assert_float(c2.b).override_failure_message("a blue or lavender step").is_less_equal(maxf(c2.r, c2.g) + 0.01)
			assert_float(minf(c2.r, minf(c2.g, c2.b))).override_failure_message("sheen %d is too strong" % (level + 1)).is_greater(0.68)  # always a pale tint of white


func test_the_f2_rows_are_the_eye_trail_and_the_old_aura_rows_are_gone() -> void:
	var e: EyeTrail = await _trail(4)
	assert_str(String(F2Tunables.row(EyeTrail.ROW)["label"])).is_equal("EYE TRAIL")
	assert_str(String(F2Tunables.row(EyeTrail.LEN_ROW)["label"])).is_equal("EYE TRAIL LENGTH")
	assert_str(String(F2Tunables.row(EyeTrail.SHEEN_ROW)["label"])).is_equal("EYE TRAIL SHEEN")
	assert_int(EyeTrail.sheen()).is_equal(2)
	for id: StringName in [&"r12d_aura", &"r13d_aura_smoke", &"r14c_aura_style", &"r15c_aura_look", &"r15c_aura_sheen"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is still an F2 row" % id).is_false()
	F2Tunables.set_value(EyeTrail.ROW, false)
	await _wait(3)
	assert_bool(e.visible).is_false()


## The critic's rules (Build 2): never a bar across his cap or a line across his body: the whole ribbon is behind him, only his lit eye is in
## front; and it is always curved.
func test_the_whole_ribbon_is_behind_him_only_his_eye_is_in_front_and_it_is_always_curved() -> void:
	for total: float in [12.0, 18.0, 36.0]:
		for s10: int in int(EyeTrail.ROOT_PX * 10.0):
			assert_int(EyeTrail.width_at(float(s10) / 10.0, total)).is_equal(1)
	assert_int(EyeTrail.width_at(12.0, 36.0)).is_equal(3)  # it swells behind his head
	assert_int(EyeTrail.width_at(22.0, 36.0)).is_equal(2)
	assert_int(EyeTrail.width_at(34.0, 36.0)).is_equal(1)  # and thins to its tip
	assert_int(EyeTrail.width_at(3.0, 25.0, true)).is_equal(2)  # the awakening's close-up: 2 px at its root
	var e: EyeTrail = await _trail(60)
	assert_int(e.front_px).override_failure_message("at rest %d px are in front of him" % e.front_px).is_equal(4)  # his eye, nothing else
	assert_int(e.behind_px).is_greater(3)
	assert_float(e.curve_px()).override_failure_message("at rest it is a straight line").is_greater(0.8)
	Input.action_press(&"move_right")
	await _wait(40)
	assert_int(e.front_px).override_failure_message("on a run %d px are in front of him: a bar across his cap" % e.front_px).is_equal(4)
	assert_float(e.curve_px()).override_failure_message("on a run it is a straight line").is_greater(1.5)
	for p: Vector2 in e._bp:  # running right: nothing of it in front of his face
		assert_float(p.x).is_less_equal(e.eye.x + 1.0)
	Input.action_press(&"jump")
	var longest: float = 0.0
	var lowest: float = 0.0
	for i: int in 16:
		await _wait(1)
		assert_int(e.front_px).is_equal(4)
		longest = maxf(longest, e.length_px)
		for p2: Vector2 in e._bp:
			lowest = maxf(lowest, p2.y - e.eye.y)
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	assert_float(longest).override_failure_message("a rising jump made it %.0f px long" % longest).is_less(EyeTrail.RUN_PX + 1.0)
	assert_float(lowest).override_failure_message("a slash down his back: %.0f px below his eye" % lowest).is_less(10.0)
	var long_ticks: int = 0
	var straight_ticks: int = 0
	for i2: int in 40:  # he falls back down: longer, and still curved (a straight one read as an antenna)
		await _wait(1)
		if e.length_px > 22.0:
			long_ticks += 1
			if e.curve_px() < 1.8:
				straight_ticks += 1
	# When the stream turns from level (the run) to nearly upright (the drop) the ribbon changes the side it curls to, once, and passes through
	# straight on the way: 1 or 2 ticks. More than 3 would be the antenna again.
	assert_int(long_ticks).is_greater(5)
	assert_int(straight_ticks).override_failure_message("falling, it was a straight line for %d of %d ticks" % [straight_ticks, long_ticks]).is_less_equal(3)

func test_his_eye_is_a_lit_2_by_2_core_and_the_tail_carries_the_sheen() -> void:
	var e: EyeTrail = await _trail(90)
	assert_int(e._fp.size()).is_equal(4)
	assert_bool(e._fc[0].is_equal_approx(EyeTrail.CORE_WHITE)).is_true()  # the eye itself: pure white
	assert_vector(e._fp[0]).is_equal(e.eye)
	assert_bool(e._fc[1].is_equal_approx(EyeTrail.CORE_WHITE)).is_true()  # ... and the pixel in front of it
	assert_vector(e._fp[1]).is_equal(e.eye + Vector2(float(e._face), 0.0))
	for i: int in 4:  # 2 x 2 on his eye line and the row above it (never the cheek row below), near-white
		assert_float(minf(e._fc[i].r, minf(e._fc[i].g, e._fc[i].b))).is_greater(0.85)
		assert_float(e._fp[i].y).is_less_equal(e.eye.y)
		assert_float(e._fp[i].y).is_greater_equal(e.eye.y - 1.0)
	var tinted: int = 0
	for c: Color in e._bc:
		if maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) > 0.04:
			tinted += 1
	assert_int(tinted).override_failure_message("no sheen pixel on the tail at rest").is_greater(0)
	# the pulse: under 14 px across
	assert_int(EyeTrail.PULSE_R * 2 + 1).is_less(14)
	for g: int in EyeTrail.GLINT:
		assert_int(g * 2 + 1).is_less(14)


func test_dark_then_a_spark_then_the_full_core_and_the_run_after_images_stand_down() -> void:
	var e: EyeTrail = await _trail(10)
	assert_bool(EyeTrail.burning(_hero)).is_true()
	e.lit = false
	await _wait(2)
	assert_bool(e.visible).is_false()  # step 1: dark
	assert_bool(EyeTrail.burning(_hero)).is_false()
	e.ignite()
	await _wait(2)
	assert_bool(e.visible).is_true()
	assert_bool(e.sparking()).is_true()  # step 2: a spark, one pixel, no ribbon yet
	assert_int(e.front_px).is_equal(1)
	assert_int(e.behind_px).is_equal(0)
	await _wait(EyeTrail.SPARK_F)
	assert_bool(e.sparking()).is_false()  # step 3: the full opal core, the pulse, the ribbon flares
	assert_int(e.front_px).is_greater_equal(4)
	assert_int(e.pulse_px).is_greater(0)
	await _wait(10)
	assert_float(e.length_px).override_failure_message("no flare on ignite").is_greater(EyeTrail.RUN_PX)
	var rt: RunTrail = _hero.get_node_or_null("RunTrail") as RunTrail
	assert_object(rt).is_not_null()
	Input.action_press(&"move_right")
	await _wait(70)
	Input.action_release(&"move_right")
	assert_int(rt.spawned_total).override_failure_message("violet run after-images beside the white trail").is_equal(0)
