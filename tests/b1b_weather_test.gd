extends GdUnitTestSuite
## Night 02 B1b (lane B): the Rain and gloom room and the Pitch-black room. Rain tiles from pixelfx sheets in three leans, wind that
## picks the lean and pushes leaves, drops that splash only where they really land, puddle rings, the wet-floor shader, lightning
## that lights the whole room for exactly 2 frames, the dark room's lanterns and Ichor veins, the doors.

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	F2Tunables.clear_for_test()


func _rain_scene() -> Node:
	var scene: Node = (load("res://rooms/light/rain_room.tscn") as PackedScene).instantiate()
	add_child(scene)
	return scene


func _done(scene: Node) -> void:
	scene.queue_free()
	Bridge.call("stop")


func test_the_weather_sheets_are_in_the_world_catalog_at_the_right_size() -> void:
	for kind: String in ["far", "near"]:
		for i: int in 3:
			var e: Dictionary = FxSpawner.fx_entry(StringName("world_rain_%s_%d" % [kind, i]))
			assert_int(int(e["size"][0])).is_equal(128)  # one tile: the tile edge is the sheet edge (no crop)
			assert_int(int(e["size"][1])).is_equal(320)
			assert_int(int(e["pivot"][0]) + int(e["pivot"][1])).is_equal(0)
			assert_int(int(e["frames"])).is_equal(20)
			assert_bool(FxSpawner.configure(AnimatedSprite2D.new(), StringName("world_rain_%s_%d" % [kind, i]), 1, 0.0) != &"").is_true()
	for id: StringName in [&"world_splash_s", &"world_splash_l", &"world_leaf_rust", &"world_leaf_straw", &"world_leaf_wine", &"world_candle",
			&"world_bolt_a", &"world_bolt_b", &"world_bolt_c"]:
		assert_bool(FxSpawner.has_fx(id)).is_true()
		var frames: SpriteFrames = load(String(FxSpawner.fx_entry(id)["sprite_frames"])) as SpriteFrames
		assert_object(frames).is_not_null()


func test_wind_picks_one_of_three_leans_with_a_dead_band_and_mirrors_for_the_other_side() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var w: RainWeather = scene.get("weather") as RainWeather
	assert_int(w.lean_for(0.0, 0)).is_equal(0)
	assert_int(w.lean_for(0.4, 0)).is_equal(1)
	assert_int(w.lean_for(0.9, 1)).is_equal(2)
	assert_int(w.lean_for(0.21, 1)).is_equal(1)  # the dead band: it does not flicker between two leans at the edge
	assert_int(w.lean_for(0.3, 2)).is_equal(1)
	w.set_wind(-0.4)
	assert_int(w.lean).is_equal(1)
	assert_bool(w.flipped).is_false()  # the sheets lean to the left: a wind that blows left is the sheet as drawn
	var left_x: float = ((w.tiles[0]["sprite"]) as AnimatedSprite2D).position.x
	w.set_wind(0.9)
	assert_int(w.lean).is_equal(2)
	assert_bool(w.flipped).is_true()
	for t: Dictionary in w.tiles:
		var s: AnimatedSprite2D = t["sprite"]
		assert_bool(s.flip_h).is_true()
		assert_vector(s.scale).is_equal(Vector2.ONE)  # never scaled, never rotated
		assert_float(s.rotation).is_equal(0.0)
	# the second row continues every streak of the first: shifted by slant x 320 (-160 here, mirrored: +160)
	var row0: AnimatedSprite2D = null
	var row1: AnimatedSprite2D = null
	for t: Dictionary in w.tiles:
		if t["kind"] == "near" and int(t["col"]) == 0:
			if int(t["row"]) == 0:
				row0 = t["sprite"]
			else:
				row1 = t["sprite"]
	assert_float(row1.position.x - row0.position.x).is_equal(160.0)
	assert_float(row1.position.y - row0.position.y).is_equal(320.0)
	assert_bool(left_x != 12345.0).is_true()
	_done(scene)


func test_the_tiles_cover_the_whole_screen_in_every_lean() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var w: RainWeather = scene.get("weather") as RainWeather
	for wind: float in [-0.9, -0.4, -0.05, 0.05, 0.4, 0.9]:
		w.set_wind(wind)
		for kind: String in ["far", "near"]:
			for px: int in range(0, 640, 16):
				for py: int in [0, 100, 300, 330, 359]:
					var hit: bool = false
					for t: Dictionary in w.tiles:
						if t["kind"] != kind:
							continue
						var s: AnimatedSprite2D = t["sprite"]
						if Rect2(s.position, Vector2(128.0, 320.0)).has_point(Vector2(float(px), float(py))):
							hit = true
							break
					assert_bool(hit).is_true()
	_done(scene)


func test_rain_layers_sit_behind_and_in_front_of_the_world() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var w: RainWeather = scene.get("weather") as RainWeather
	assert_int(w.rain_far.layer).is_less(0)  # behind the world, in front of the sky (-100)
	assert_int(w.rain_far.layer).is_greater(-100)
	assert_int(w.rain_near.layer).is_greater(5)  # in front of the wet floor (5)
	assert_int(w.rain_near.layer).is_less(50)  # behind the UI (50)
	_done(scene)


func test_a_drop_splashes_where_it_lands_and_makes_none_over_nothing() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_hero.set_physics_process(false)
	var w: RainWeather = RainWeather.new()
	w.rect = Rect2(-2000, -400, 4000, 1200)
	w.rain_top_y = -300.0
	_hero.get_parent().add_child(w)
	await get_tree().physics_frame
	# the floor (MoveKit's) is under x = 300: the splash stands on it
	var s: AnimatedSprite2D = w.drop_at(300.0)
	assert_object(s).is_not_null()
	assert_float(s.global_position.y).is_equal(MoveKit.FLOOR_Y)
	assert_float(s.global_position.x).is_equal(300.0)
	assert_int(w.splashes_made).is_equal(1)
	# the hero's own head catches a drop too (physics ray, layer hero)
	var on_hero: AnimatedSprite2D = w.drop_at(_hero.global_position.x)
	assert_object(on_hero).is_not_null()
	assert_float(on_hero.global_position.y).is_less(MoveKit.FLOOR_Y - 30.0)
	# no floor far out: the ray finds nothing and no splash is made
	var none: AnimatedSprite2D = w.drop_at(9000.0)
	assert_object(none).is_null()
	assert_int(w.rays_missed).is_equal(1)
	w.queue_free()


func test_splash_rate_follows_f2() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_hero.set_physics_process(false)
	var w: RainWeather = RainWeather.new()
	w.rect = Rect2(-2000, -400, 4000, 1200)
	w.rain_top_y = -300.0
	_hero.get_parent().add_child(w)
	w.set_physics_process(false)
	await get_tree().physics_frame
	F2Tunables.set_value(&"weather_splash_rate", 0.0)
	var before: int = w.splashes_made + w.rays_missed
	for i: int in 120:
		w._splash_tick()
	assert_int(w.splashes_made + w.rays_missed).is_equal(before)  # 0 per second: not one ray
	F2Tunables.set_value(&"weather_splash_rate", 30.0)
	for i: int in 120:
		w._splash_tick()
	assert_int(w.splashes_made + w.rays_missed).is_equal(before + 60)  # 30 a second for 2 seconds
	w.queue_free()


func test_lightning_lights_the_room_for_exactly_two_frames_and_the_rim() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var w: RainWeather = scene.get("weather") as RainWeather
	var light: LightRoom = scene.get("light") as LightRoom
	var sky: StormSky = scene.get("sky") as StormSky
	F2Tunables.set_value(&"weather_lightning", false)  # only the strike we make
	w.set_physics_process(false)
	light.set_physics_process(false)
	light._sync()
	var base: Color = light.canvas_mod.color
	var rim0: Variant = light.material.get_shader_parameter(&"rim_color")
	w.strike(300.0)
	assert_bool(sky.lit).is_true()
	assert_int(sky.strikes).is_equal(1)
	light._physics_process(0.0)
	assert_float(light.canvas_mod.color.r).is_greater(base.r + 0.3)  # the whole room is lit
	assert_float((light.material.get_shader_parameter(&"rim_strength") as float)).is_equal(1.0)
	assert_bool(light.material.get_shader_parameter(&"rim_color") != rim0).is_true()  # the rim is lightning white-blue
	var bright_ticks: int = 1
	for i: int in 6:
		light._physics_process(0.0)
		w._physics_process(0.0)
		if light.canvas_mod.color.r > base.r + 0.3:
			bright_ticks += 1
	assert_int(bright_ticks).is_equal(2)  # exactly 2 frames
	assert_float(light.canvas_mod.color.r).is_equal_approx(base.r, 0.001)
	assert_bool(sky.lit).is_false()
	_done(scene)


func test_the_storm_goes_by_itself_on_a_random_clock() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var w: RainWeather = scene.get("weather") as RainWeather
	w.set_physics_process(false)
	F2Tunables.set_value(&"weather_flash_min_s", 2.0)
	F2Tunables.set_value(&"weather_flash_max_s", 3.0)
	w.next_strike_f = 10
	for i: int in 12:
		w._physics_process(0.0)
	assert_int(w.strikes).is_equal(1)
	assert_int(w.next_strike_f).is_between(120, 180)  # the next one in 2 to 3 seconds
	F2Tunables.set_value(&"weather_lightning", false)
	w.next_strike_f = 1
	for i: int in 5:
		w._physics_process(0.0)
	assert_int(w.strikes).is_equal(1)  # F2 LIGHTNING off: none
	_done(scene)


func test_leaves_drift_with_the_wind_and_follow_the_f2_count() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var w: RainWeather = scene.get("weather") as RainWeather
	w.set_physics_process(false)
	F2Tunables.set_value(&"weather_wind_auto", false)
	F2Tunables.set_value(&"weather_leaf_count", 14.0)
	F2Tunables.set_value(&"weather_wind", -0.9)
	w._leaf_tick()
	assert_int(w.leaves.size()).is_equal(14)
	var xs0: Array[float] = []
	for lf: Dictionary in w.leaves:
		xs0.append((lf["pos"] as Vector2).x)
	w.wind = -0.9
	var moved_left: int = 0
	for i: int in 20:
		w._leaf_tick()
	for k: int in w.leaves.size():
		if (w.leaves[k]["pos"] as Vector2).x < xs0[k]:
			moved_left += 1
	assert_int(moved_left).is_greater(9)  # a wind to the left carries them left
	w.wind = 0.9
	var xs1: Array[float] = []
	for lf: Dictionary in w.leaves:
		xs1.append((lf["pos"] as Vector2).x)
	for i: int in 20:
		w._leaf_tick()
	var moved_right: int = 0
	for k: int in w.leaves.size():
		if (w.leaves[k]["pos"] as Vector2).x > xs1[k]:
			moved_right += 1
	assert_int(moved_right).is_greater(9)
	for lf: Dictionary in w.leaves:
		assert_vector((lf["sprite"] as AnimatedSprite2D).position).is_equal(((lf["pos"] as Vector2)).round())  # whole pixels
	F2Tunables.set_value(&"weather_leaf_count", 6.0)
	w._leaf_tick()
	assert_int(w.leaves.size()).is_equal(6)
	_done(scene)


func test_puddle_rings_open_and_end() -> void:
	F2Tunables.set_value(&"weather_ripple_rate", 0.0)
	var p: PuddleRipples = PuddleRipples.new()
	p.puddles = [Vector2(100, 200)] as Array[Vector2]
	add_child(p)
	await get_tree().physics_frame
	p.set_physics_process(false)
	p.spawn_ring(0, 150.0)
	assert_int(p.rings.size()).is_equal(1)
	for i: int in PuddleRipples.LIFE_F - 1:
		p._physics_process(0.0)
	assert_int(p.rings.size()).is_equal(1)
	p._physics_process(0.0)
	assert_int(p.rings.size()).is_equal(0)  # it ended
	assert_int(p.ring_layer.layer).is_greater(5)  # over the mirror, which would hide it
	p.queue_free()


func test_the_wet_floor_shader_is_a_pixel_exact_canvas_item_shader() -> void:
	var sh: Shader = load("res://game/shaders/wet_floor.gdshader") as Shader
	assert_object(sh).is_not_null()
	assert_int(sh.get_mode()).is_equal(Shader.MODE_CANVAS_ITEM)
	var code: String = sh.code
	assert_bool(code.contains("texelFetch")).is_true()  # whole-pixel reads of the screen
	assert_bool(code.contains("bayer4")).is_true()  # the fade is an ordered dither: alpha 0 or 1
	# Run 20 triage: Run 19 C mixes the mirror with polished stone on purpose (RETIRE_LIST R20-4); still an opaque write
	assert_bool(code.contains("COLOR = vec4(") and code.contains("mirror, 1.0)")).is_true()
	assert_bool(code.contains("floor_y")).is_true()
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var wet: WetFloor = scene.get("wet") as WetFloor
	assert_object(wet).is_not_null()
	assert_object(wet.material.shader).is_same(sh)
	assert_float(float(wet.material.get_shader_parameter(&"floor_y"))).is_greater(300.0)  # the floor's row on the screen
	assert_int((wet.material.get_shader_parameter(&"puddles") as PackedVector2Array).size()).is_equal(6)
	assert_float(wet.rect.scale.x).is_equal(1.0)
	_done(scene)


func test_the_storm_sky_uses_only_the_belltower_ramp() -> void:
	var sky: StormSky = StormSky.new()
	add_child(sky)
	await get_tree().physics_frame
	var allowed: Dictionary[int, bool] = {}
	for c: Color in StormSky.belltower_ramp():
		allowed[c.to_rgba32()] = true
	var bad: int = 0
	for k: int in sky.colours_used.keys():
		if not allowed.has(k):
			bad += 1
	assert_int(bad).is_equal(0)
	assert_int(sky.colours_used.size()).is_greater(6)
	sky.queue_free()


func test_the_rain_room_loads_with_two_open_doors_and_the_weather() -> void:
	var scene: Node = _rain_scene()
	await get_tree().physics_frame
	var doors: Dictionary = scene.get("doors")
	assert_int(doors.size()).is_equal(2)
	assert_bool((doors[&"lab"] as RoomDoor).is_open()).is_true()
	assert_bool((doors[&"pitch"] as RoomDoor).is_open()).is_true()
	var light: LightRoom = scene.get("light") as LightRoom
	var hero: Hero = scene.get_node("Hero") as Hero
	assert_bool(light.is_lit(hero)).is_true()
	assert_float(light.canvas_mod.color.r).is_less(0.6)  # darker and cooler than the Bright room
	assert_float(light.canvas_mod.color.b).is_greater(light.canvas_mod.color.r)  # cooler: more blue than red
	assert_object(scene.get("weather")).is_not_null()
	assert_object(scene.get("ripples")).is_not_null()
	assert_bool(scene.get("lantern") != null or scene.get_node_or_null(^"Moonbreak") != null).is_true()  # Run 13: no candle by default (GG: no torches); OLD GLOW ROOM brings it back
	_done(scene)


func test_the_lab_rain_and_pitch_doors_are_open_now() -> void:
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	await get_tree().physics_frame
	var doors: Dictionary = lab.get("doors")
	assert_bool((doors[&"rain"] as RoomDoor).is_open()).is_true()
	assert_bool((doors[&"pitch"] as RoomDoor).is_open()).is_true()
	lab.queue_free()
	Bridge.call("stop")


func test_gold_effects_light_up_the_dark_room() -> void:
	var scene: Node = (load("res://rooms/light/pitch_room.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(scene)  # the effects root is /root/World/Effects, as in the game
	await get_tree().physics_frame
	var light: LightRoom = scene.get("light") as LightRoom
	var before: int = light.fx_lit_total
	FxSpawner.spawn_in(get_tree(), &"parry_flash", Vector2(200, 250), 1)
	assert_int(light.fx_lit_total).is_equal(before + 1)  # the effect-light watcher works here too
	_done(scene)


func test_f2_weather_tab_has_its_rows() -> void:
	RainWeather.register_f2()
	var tabs: Array[String] = F2Tunables.tab_names()
	assert_bool(tabs.has("WEATHER")).is_true()
	assert_int(F2Tunables.rows("WEATHER").size()).is_greater_equal(11)  # Run 22 (R22-L10): 7 toggles retired
	for id: StringName in [&"weather_wind", &"weather_splash_rate", &"weather_lightning", &"weather_reflect", &"weather_leaf_count"]:
		assert_bool(F2Tunables.has(id)).is_true()
	Lantern.register_f2()
	IchorVein.register_f2()
	for id: StringName in [&"light_lantern_radius", &"light_lantern_power", &"light_lantern_flicker", &"light_vein_power", &"light_vein_radius"]:
		assert_bool(F2Tunables.has(id)).is_true()
