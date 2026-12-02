extends GdUnitTestSuite
## Night 02 B4 (lane B): polish. Pixel light (narrow bands, a faint outer ring, an ordered-dither step between bands), Desire's time stop
## made visible (the pixelfx clock, the 2-tick negative, the held tint, the stepped release), rain that stops at the first floor,
## and the boss name cards.

const ARENA: String = "res://rooms/boss/desire_arena.tscn"


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()


func after_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Engine.time_scale = 1.0


# ------------------------------------------------------------------ pixel light
func test_the_band_edges_are_an_ordered_dither_of_the_two_neighbouring_levels() -> void:
	var r: int = 64
	var img: Image = BandedLight.band_texture(r, 3).get_image()
	var w: float = BandedLight.dither_px()
	var edge: float = BandedLight.band_edge(1, 3) * float(r)
	var c: float = (float(r * 2 + BandedLight.PAD * 2) - 1.0) * 0.5
	var inner: int = roundi(BandedLight.band_level(1, 3, BandedLight.outer_level()) * 255.0)
	var outer: int = roundi(BandedLight.band_level(2, 3, BandedLight.outer_level()) * 255.0)
	var seen: Dictionary = {}
	for y: int in r * 2 + BandedLight.PAD * 2:
		for x: int in r * 2 + BandedLight.PAD * 2:
			var d: float = sqrt((float(x) - c) * (float(x) - c) + (float(y) - c) * (float(y) - c))
			if absf(d - edge) < w:
				seen[roundi(img.get_pixel(x, y).r * 255.0)] = true
			elif d < edge - w - 1.0 and d > BandedLight.band_edge(0, 3) * float(r) + w + 1.0:
				assert_int(roundi(img.get_pixel(x, y).r * 255.0)).is_equal(inner)  # away from the edge: one flat level
			elif d > edge + w + 1.0 and d < BandedLight.band_edge(2, 3) * float(r) - w - 1.0:
				assert_int(roundi(img.get_pixel(x, y).r * 255.0)).is_equal(outer)
	assert_bool(seen.has(inner)).is_true()  # inside the edge zone both levels show: that is the dither
	assert_bool(seen.has(outer)).is_true()
	assert_int(seen.size()).is_equal(2)  # and nothing else (no in-between grey)
	assert_float(w).is_less_equal(2.0)  # a 1-2 px step


func test_the_outermost_band_is_very_faint_and_lights_are_smaller() -> void:
	assert_float(BandedLight.band_level(2, 3, BandedLight.outer_level())).is_less(0.2)
	assert_float(BandedLight.band_level(0, 3, BandedLight.outer_level())).is_equal(1.0)
	assert_float(F2Tunables.get_f(&"light_lantern_radius", 64.0)).is_less_equal(64.0)
	# the bands are narrow towards the centre: the core ends at 30 % of the radius, each band wider than the one inside it
	assert_float(BandedLight.band_edge(0, 3)).is_equal_approx(0.3, 0.001)
	assert_float(BandedLight.band_edge(1, 3) - BandedLight.band_edge(0, 3)).is_less(BandedLight.band_edge(2, 3) - BandedLight.band_edge(1, 3))
	var off: BandedLight = BandedLight.make(40, 3, Color.WHITE, 1.0, false)  # the sun keeps even bands
	assert_int(off.levels().size()).is_equal(3)
	assert_float(off.levels()[0]).is_equal_approx(1.0 / 3.0, 0.001)
	off.free()


func test_the_arena_has_three_lanterns_not_a_wall_of_discs() -> void:
	var scene: Node = (load(ARENA) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	assert_int((scene.get("lanterns") as Array).size()).is_equal(3)
	for l: Lantern in (scene.get("lanterns") as Array):
		assert_int(l.light.radius_px).is_less_equal(64)
		assert_int(l.light.bands).is_between(2, 3)  # Run 10 E: the lantern default is 2 bands now (critic b4: the pools were the loudest shapes)
	scene.queue_free()
	Bridge.call("stop")


# ------------------------------------------------------------------ time stop
func test_the_time_stop_flashes_the_negative_two_ticks_holds_a_tint_and_releases_in_steps() -> void:
	var scene: Node = (load(ARENA) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var fx: Node2D = scene.get("time_fx") as Node2D
	assert_object(fx).is_not_null()
	assert_bool(fx.visible).is_false()  # no grade while the world runs
	assert_int(fx.get_index()).is_less(scene.get_node("Hero").get_index())  # under the hero: he is never graded
	assert_int(fx.get_index()).is_less((scene.get("desire") as Node).get_index())  # and under her
	var grade: ShaderMaterial = fx.get("grade") as ShaderMaterial
	Events.time_stop.emit(true)
	assert_bool(fx.visible).is_true()
	var inverted: int = 1 if float(grade.get_shader_parameter(&"invert")) > 0.5 else 0
	for i: int in 6:
		await get_tree().physics_frame
		if float(grade.get_shader_parameter(&"invert")) > 0.5:
			inverted += 1
	assert_int(inverted).is_equal(2)  # exactly two looks at the negative (the one at the signal and one tick later)
	assert_float(float(grade.get_shader_parameter(&"tint_k"))).is_greater(0.0)  # then the flat tint of the held world
	assert_float(float(grade.get_shader_parameter(&"desat"))).is_greater(0.0)
	assert_object(grade.shader).is_not_null()
	# release: 2 ticks of white, then three flat steps of 4 ticks, then nothing
	Events.time_stop.emit(false)
	var whites: int = 1 if float(grade.get_shader_parameter(&"flash")) > 0.3 else 0
	var tints: Dictionary = {}
	for i: int in 30:
		await get_tree().physics_frame
		if float(grade.get_shader_parameter(&"flash")) > 0.3:
			whites += 1
		var tk: float = float(grade.get_shader_parameter(&"tint_k"))
		if tk > 0.0:
			tints[snappedf(tk, 0.001)] = true
	assert_int(whites).is_equal(2)
	assert_int(tints.size()).is_less_equal(4)  # flat levels only: the flash tick's tint plus three steps, never a ramp
	assert_bool(fx.visible).is_false()  # and the room is back
	assert_float(float(grade.get_shader_parameter(&"tint_k"))).is_equal(0.0)
	scene.queue_free()
	Bridge.call("stop")


func test_the_pixelfx_clock_springs_open_with_the_stop_and_bursts_on_release() -> void:
	var scene: Node = (load(ARENA) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var fx: Node2D = scene.get("time_fx") as Node2D
	var clock: AnimatedSprite2D = fx.get("clock") as AnimatedSprite2D
	assert_object(clock).is_not_null()
	assert_bool(clock.visible).is_false()
	GameState.music_cue.emit(&"desire_stop")  # her arms open: the clock springs open behind her
	assert_bool(clock.visible).is_true()
	assert_bool(clock.is_playing()).is_true()
	assert_bool(clock.show_behind_parent).is_true()
	assert_vector(clock.scale).is_equal(Vector2.ONE)  # never scaled
	assert_float(clock.rotation).is_equal(0.0)
	var frames: SpriteFrames = clock.sprite_frames
	assert_int(frames.get_frame_count(clock.animation)).is_greater(8)  # the pixelfx arcane/time-stop clock, 33 ticks of it
	Events.time_stop.emit(true)
	Events.time_stop.emit(false)  # time runs again: the second half (crack, shatter) plays and the clock is gone after it
	assert_str(String(fx.get("clock_state"))).is_equal("out")
	for i: int in 90:
		await get_tree().physics_frame
	assert_bool(clock.visible).is_false()
	scene.queue_free()
	Bridge.call("stop")


# ------------------------------------------------------------------ rain stops at the floor
func test_rain_is_cut_at_the_first_platform_or_floor_in_every_column() -> void:
	var scene: Node = (load("res://rooms/light/rain_room.tscn") as PackedScene).instantiate()
	add_child(scene)
	for i: int in 6:
		await get_tree().physics_frame
	var weather: RainWeather = scene.get("weather") as RainWeather
	assert_int(weather.clip_ys.size()).is_equal(640)
	var solid: TileMapLayer = scene.get_node("Solid") as TileMapLayer
	var oneway: TileMapLayer = scene.get_node("OneWay") as TileMapLayer
	var plank_cols: int = 0
	var open_cols: int = 0
	for x: int in range(0, 640, 5):
		var col: int = x / 16
		var want: int = 368 + 8  # nothing under it: the bottom of the room
		for row: int in range(1, 23):
			var cell: Vector2i = Vector2i(col, row)
			if solid.get_cell_source_id(cell) != -1:
				want = 0 if row == 1 else row * 16  # a wall column, or the floor / a block
				break
			if oneway.get_cell_source_id(cell) != -1:
				want = row * 16
				plank_cols += 1
				break
		if want == 376:
			open_cols += 1
		assert_int(weather.clip_ys[x]).is_equal(want)
	assert_int(plank_cols).is_greater(10)  # the test did cross the planks
	assert_int(weather.clip_ys[8]).is_equal(0)  # the wall
	assert_int(weather.clip_ys[320]).is_less(376)  # the floor stops the rain mid-room
	var mat: ShaderMaterial = weather.clip_mat
	assert_float(float(mat.get_shader_parameter(&"clip_on"))).is_equal(1.0)
	assert_object(mat.get_shader_parameter(&"clip_map")).is_not_null()
	for t: Dictionary in weather.tiles:
		assert_object((t["sprite"] as CanvasItem).material).is_same(mat)  # every tile, far and near, is cut by the same map
		assert_vector((t["sprite"] as Node2D).scale).is_equal(Vector2.ONE)
	# Run 22 (R22-L10): WEATHER > RAIN CLIP retired (always on): no OFF check
	scene.queue_free()
	Bridge.call("stop")


# ------------------------------------------------------------------ boss name cards
class StubBoss extends Node:
	var started: bool = false
	var state: StringName = &"idle"
	var health: Health = null


func test_the_boss_name_card_plays_once_for_a_second_and_a_half_when_the_fight_starts() -> void:
	BossBar.register_f2()
	F2Tunables.set_value(BossBar.ROW_ONE_TITLE, false)  # Run 29 D: R29 ONE TITLE (ON) drops this plate; its OFF side is the Run 16 plate this test pins
	var boss: StubBoss = StubBoss.new()
	add_child(boss)
	var bar: BossBar = BossBar.new()
	bar.boss = boss
	bar.title = "THE CASTOFF"
	add_child(bar)
	for i: int in 5:
		bar._physics_process(0.0)
	assert_int(bar.card_f).is_equal(-1)  # not before the fight starts
	assert_bool(bar.card_visible()).is_false()
	boss.started = true
	var shown: int = 0
	var rule_max: int = 0
	var first_rule: int = -1
	for i: int in 100:
		bar._physics_process(0.0)
		if bar.card_visible():
			shown += 1
			assert_bool(bar._card.visible).is_true()
			rule_max = maxi(rule_max, bar.card_rule_len())
			if first_rule < 0:
				first_rule = bar.card_rule_len()
	assert_int(bar.card_f).is_equal(BossBar.card_len())  # 90 ticks = 1.5 s, once
	assert_int(BossBar.card_len()).is_equal(90)
	F2Tunables.set_value(&"boss_card_s", 0.0)
	assert_int(BossBar.card_len()).is_equal(0)  # the F2 row turns the card off
	F2Tunables.set_value(&"boss_card_s", 1.5)
	assert_int(shown).is_between(80, 90)  # a 2-tick flicker in and out takes a few ticks off (alpha is 0 or 255, never a fade)
	assert_int(first_rule).is_less(BossBar.CARD_RULE_HALF)  # the rules grow from the middle
	assert_int(rule_max).is_equal(BossBar.CARD_RULE_HALF)
	assert_bool(bar._card.visible).is_false()  # and it is gone
	assert_str(bar._card.text).is_equal("THE CASTOFF")
	assert_int(bar._card.get_theme_font_size(&"font_size")).is_equal(16)  # the pixel font at its native size
	assert_vector(bar._card.scale).is_equal(Vector2.ONE)
	bar.queue_free()
	boss.queue_free()


func test_each_boss_arena_names_its_card() -> void:
	var d: Node = (load(ARENA) as PackedScene).instantiate()
	add_child(d)
	await get_tree().physics_frame
	assert_str((d.get("bar") as BossBar).title).is_equal("DESIRE")
	d.queue_free()
	Bridge.call("stop")
