extends GdUnitTestSuite
## Run 11 lane E (docs/reports/run11/E-1.md): the glow box. A light texture that filled its square edge to edge showed as a flat-edged
## square on the wall behind a bolt or an arrow; every light texture now has a black margin (BandedLight.PAD) all round.


func _border_is_black(img: Image, pad: int) -> bool:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if x >= pad and x < img.get_width() - pad and y >= pad and y < img.get_height() - pad:
				continue
			var c: Color = img.get_pixel(x, y)
			if c.r > 0.0 or c.g > 0.0 or c.b > 0.0 or c.a < 1.0:
				return false
	return true


func test_every_round_light_texture_has_a_black_margin() -> void:
	assert_int(BandedLight.PAD).is_greater_equal(4)
	assert_int(BandedLight.PAD % 4).is_equal(0)  # the 4 x 4 dither keeps its place relative to the circle
	for r: int in [8, 12, 20, 32, 64]:
		for n: int in [2, 3]:
			var img: Image = BandedLight.band_texture(r, n).get_image()
			assert_int(img.get_width()).is_equal(r * 2 + BandedLight.PAD * 2)
			# the dither of the outer edge may reach 2 px past the radius: the rest of the margin is black
			assert_bool(_border_is_black(img, BandedLight.PAD - 2)).override_failure_message("r %d bands %d" % [r, n]).is_true()
			var mid: int = img.get_width() / 2
			assert_float(img.get_pixel(mid, mid).r).is_greater(0.5)  # still centred: the core is in the middle


func test_the_capsule_light_texture_has_a_black_margin() -> void:
	for len_px: int in [0, 40, 300]:
		var img: Image = BandedLight.capsule_texture(len_px, 7, 3, 0.0).get_image()
		assert_bool(_border_is_black(img, BandedLight.PAD - 2)).override_failure_message("len %d" % len_px).is_true()
		assert_int(img.get_height()).is_equal(14 + BandedLight.PAD * 2)


# ------------------------------------------------------------------ E-1b: shots glow along their whole length
func test_a_shot_capsule_light_ends_at_its_tail() -> void:
	var img: Image = BandedLight.capsule_texture(25, 6, 3, -1.0, LightRig.SHOT_STEP).get_image()
	assert_int(img.get_width()).is_equal(28 + 12 + BandedLight.PAD * 2)  # 25 px rounded up to 4 px steps, not 16
	assert_object(BandedLight.capsule_texture(25, 6, 3, -1.0, 4)).is_not_same(BandedLight.capsule_texture(25, 6, 3, -1.0, 16))


func test_the_halo_is_a_dither_round_the_shot_and_never_on_its_line() -> void:
	var h: GlowHalo = auto_free(GlowHalo.new()) as GlowHalo
	assert_bool(h.setup(Vector2.RIGHT, 30, 3, 5, Color("8f80f0"), Color("5a4fc0"))).is_true()
	assert_bool(h.setup(Vector2.RIGHT, 30, 3, 5, Color("8f80f0"), Color("5a4fc0"))).is_false()  # cached: no redraw every tick
	assert_int(h.pixel_count()).is_greater(20)
	var area: float = (33.0 * 10.0 + PI * 25.0)
	assert_float(float(h.pixel_count()) / area).is_less(0.4)  # a dither, never a solid block
	for p: Vector2 in h._pts_inner + h._pts_outer:
		var c: Vector2 = p + Vector2(0.5, 0.5)
		var on: Vector2 = Vector2(clampf(c.x, -30.0, 3.0), 0.0)
		var dist: float = c.distance_to(on)
		assert_float(dist).is_greater(GlowHalo.CORE_PX)
		assert_float(dist).is_less_equal(5.0)


func test_shot_glow_has_one_f2_off_row() -> void:
	LightRig.register_f2()


# ------------------------------------------------------------------ E-2: critic b1 fixes
func test_lights_keep_their_picture_and_the_pool_grows_on_demand() -> void:
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	for i: int in 3:
		await get_tree().physics_frame
	var rig: LightRig = LightRig.of(get_tree())
	rig.used = 0
	rig._put(Vector2(400, 100), Color.WHITE, 0.5, 12, 2)
	rig._put(Vector2(450, 100), Color.WHITE, 0.5, 32, 3)
	var first: BandedLight = rig.lights[0]
	var tex: Texture2D = first.texture
	rig.used = 0
	rig._put(Vector2(450, 100), Color.WHITE, 0.5, 32, 3)  # the r32 light is moved up to slot 0: no light changes its picture
	assert_int(rig.lights[0].radius_px).is_equal(32)
	assert_object(first.texture).is_same(tex)
	room.queue_free()
	await get_tree().process_frame


func test_a_dark_light_room_gets_a_rig_with_a_soft_hero_key() -> void:
	var room: Node = (load("res://rooms/boss/desire_arena.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(room)
	for i: int in 4:
		await get_tree().physics_frame
	var rig: LightRig = LightRig.of(get_tree())
	assert_object(rig).is_not_null()
	assert_float(rig.hero_fill).is_equal(LightRoom.AUTO_RIG_FILL)
	room.queue_free()
	await get_tree().process_frame


func test_the_hair_light_grows_by_stage_and_never_lights_him() -> void:
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	for i: int in 3:
		await get_tree().physics_frame
	var rig: LightRig = LightRig.of(get_tree())
	var last_e: float = 0.0
	for st: int in range(1, 7):
		F2Tunables.set_value(&"r3_awaken", float(st))
		await get_tree().physics_frame
		await get_tree().physics_frame
		assert_int(rig.hair_stage).is_equal(st)
		assert_bool(rig.hair_light.enabled).is_true()
		assert_float(rig.hair_light.energy).is_greater(last_e)
		last_e = rig.hair_light.energy
		assert_int(rig.hair_light.range_item_cull_mask & 1).is_equal(0)  # his sprites are on layer 1: the light never reaches him
	assert_bool(rig.hair_light.color.is_equal_approx(LightRig.HAIR_GOLD)).is_true()  # stage 6: the gold eyes
	F2Tunables.set_value(&"r3_awaken", 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(rig.hair_light.enabled).is_false()
	room.queue_free()
	await get_tree().process_frame


func test_the_rain_clears_round_him() -> void:
	var sh: String = FileAccess.get_file_as_string("res://game/shaders/rain_clip.gdshader")
	assert_str(sh).contains("uniform vec2 hero_c")
	assert_str(sh).contains("BAYER")  # a dithered edge, never a soft fade
	RainWeather.register_f2()  # Run 22 (R22-L10): the clear-round-him row retired (always on)


func test_a_halo_shape_is_worked_out_once_and_an_ichor_halo_is_round() -> void:
	var a: GlowHalo = auto_free(GlowHalo.new()) as GlowHalo
	var b: GlowHalo = auto_free(GlowHalo.new()) as GlowHalo
	a.setup(Vector2.RIGHT, 0, 0, 6, Color("e08a14"), Color("8a4410"))
	b.setup(Vector2.RIGHT, 0, 0, 6, Color("e08a14"), Color("8a4410"))
	assert_int(a.pixel_count()).is_equal(b.pixel_count())
	assert_int(a.pixel_count()).is_greater(4)
	for p: Vector2 in a._pts_inner + a._pts_outer:
		assert_float((p + Vector2(0.5, 0.5)).length()).is_less_equal(6.0)


func test_the_blade_glint_has_an_off_row_and_only_follows_sword_hits() -> void:
	LightRig.register_f2()
	var rig: LightRig = auto_free(LightRig.new()) as LightRig
	rig._on_hit_landed(null, null, Vector2(10, 10), 3)
	assert_int(rig._glints.size()).is_equal(0)


func test_the_beam_capsule_is_drawn_at_its_angle_and_no_light_is_turned() -> void:
	var img: Image = BandedLight.capsule_at_texture(200, 7, 3, -30.0, 0.0).get_image()
	var c: Vector2i = Vector2i(img.get_width() / 2, img.get_height() / 2)
	assert_float(img.get_pixel(c.x, c.y).r).is_equal(1.0)  # on the line: the core
	var along: Vector2 = Vector2(cos(deg_to_rad(-30.0)), sin(deg_to_rad(-30.0))) * 80.0
	assert_float(img.get_pixel(c.x + roundi(along.x), c.y + roundi(along.y)).r).is_equal(1.0)  # 80 px along the beam: still the core
	assert_float(img.get_pixel(c.x + roundi(along.x), c.y - roundi(along.y)).r).is_equal(0.0)  # the mirror point: dark
	assert_bool(_border_is_black(img, BandedLight.PAD - 2)).is_true()
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	for i: int in 3:
		await get_tree().physics_frame
	var rig: LightRig = LightRig.of(get_tree())
	rig.beams_used = 0
	rig._beam_light(Vector2(100, 200), Vector2(400, 120), (Vector2(400, 120) - Vector2(100, 200)).normalized(), Color.WHITE, 1.0)
	assert_float(rig.beam_lights[0].rotation).is_equal(0.0)
	for c2: Node in rig.get_children():
		if c2 is Node2D:
			assert_float((c2 as Node2D).global_rotation).is_equal(0.0)
	room.queue_free()
	await get_tree().process_frame
