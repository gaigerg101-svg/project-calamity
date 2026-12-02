extends GdUnitTestSuite
## Night 02 B1a (lane B): the light core and the Bright room. Banded lights, the character light material, effect lights,
## the sunset sky from palette bands, the doors and the F2 LIGHT tab.

var _hero: Hero


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null


func _world_with_light() -> LightRoom:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	var light: LightRoom = LightRoom.new()
	light.sun_pos = Vector2(100, 100)
	_hero.get_parent().add_child(light)
	return light


func test_banded_texture_has_flat_levels_only() -> void:
	var tex: Texture2D = BandedLight.band_texture(40, 4)
	assert_int(tex.get_width()).is_equal(80 + BandedLight.PAD * 2)  # 2 x radius + the black margin (Run 11 E-1), one texel = one pixel, never scaled
	var img: Image = tex.get_image()
	var levels: Dictionary = {}
	for y: int in img.get_height():
		for x: int in img.get_width():
			levels[roundi(img.get_pixel(x, y).r * 255.0)] = true
	var got: Array = levels.keys()
	got.sort()
	# outside + exactly 4 flat levels (the dither between two bands only ever picks one of the two): no gradient
	var want: Array = [0]
	for k: int in range(3, -1, -1):
		want.append(roundi(BandedLight.band_level(k, 4, BandedLight.outer_level()) * 255.0))
	assert_array(got).is_equal(want)
	assert_int(roundi(img.get_pixel(40 + BandedLight.PAD, 40 + BandedLight.PAD).r * 255.0)).is_equal(255)  # the centre is the brightest band
	# the outermost band is very faint (B4): no more than a fifth of the centre
	assert_int(int(want[1])).is_less(52)
	assert_int(roundi(img.get_pixel(0, 0).r * 255.0)).is_equal(0)  # the square's corner is outside the circle


func test_banded_light_is_one_cached_texture_per_size() -> void:
	assert_object(BandedLight.band_texture(32, 3)).is_same(BandedLight.band_texture(32, 3))
	var l: BandedLight = BandedLight.make(32, 3, Color.WHITE, 0.5)
	assert_int(l.levels().size()).is_equal(3)
	assert_int(l.blend_mode).is_equal(Light2D.BLEND_MODE_ADD)
	assert_vector(l.scale).is_equal(Vector2.ONE)
	l.free()


func test_character_material_goes_on_the_hero_and_on_a_dummy() -> void:
	var light: LightRoom = _world_with_light()
	var dummy: StrawDummy = StrawDummy.new()
	dummy.add_to_group(LightRoom.LIT_GROUP)
	_hero.get_parent().add_child(dummy)
	await get_tree().physics_frame
	light.scan_actors()
	assert_bool(_hero.is_in_group(LightRoom.LIT_GROUP)).is_true()
	assert_bool(light.is_lit(_hero)).is_true()  # through Hero.set_light_material
	assert_bool(light.is_lit(dummy)).is_true()  # fallback: its sprite got the material
	assert_object(dummy.sprite.material).is_same(light.material)
	assert_int(light.lit.size()).is_equal(2)


func test_material_params_follow_the_room_and_f2() -> void:
	var light: LightRoom = _world_with_light()
	light.key_color = Color("ffb870")
	light.rim_color = Color("ffc890")
	await get_tree().physics_frame
	assert_object(light.material.get_shader_parameter(&"rim_color")).is_equal(Color("ffc890"))
	F2Tunables.set_value(&"light_rim_strength", 0.5)
	F2Tunables.set_value(&"light_ambient", 0.5)
	await get_tree().physics_frame
	assert_float(float(light.material.get_shader_parameter(&"rim_strength"))).is_equal(0.5)
	assert_float(light.canvas_mod.color.r).is_equal_approx(light.ambient.r * 0.5, 0.001)
	F2Tunables.reset_tab(LightRoom.TAB)


func test_shader_is_pixel_exact_by_construction() -> void:
	var code: String = (load("res://game/shaders/char_light.gdshader") as Shader).code
	assert_bool(code.contains("shader_type canvas_item")).is_true()
	assert_bool(code.contains("COLOR = vec4(rgb, base.a);")).is_true()  # alpha is never touched
	for banned: String in ["textureLod", "mix(texture", "rotate", "SCREEN_TEXTURE", "blur"]:
		assert_bool(code.contains(banned)).is_false()
	var mat: ShaderMaterial = load("res://game/shaders/char_light_material.tres") as ShaderMaterial
	assert_object(mat).is_not_null()
	assert_object(mat.shader).is_not_null()


func test_gold_and_violet_effects_get_a_light_and_others_do_not() -> void:
	var light: LightRoom = _world_with_light()
	await get_tree().physics_frame
	var gold: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"parry_flash", Vector2(40, 40), 1)
	var violet: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"arcanum_sigil_burst", Vector2(80, 40), 1)
	var crimson: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"ferrum_slash_arc", Vector2(120, 40), 1)
	assert_int(light.fx_lit_total).is_equal(2)
	var gl: BandedLight = _find_light(gold)
	var vl: BandedLight = _find_light(violet)
	assert_object(gl).is_not_null()
	assert_object(vl).is_not_null()
	assert_object(_find_light(crimson)).is_null()  # crimson (Ferrum) is neither gold nor violet
	assert_float(gl.color.r).is_greater(0.9)  # gold: red high, blue low
	assert_float(gl.color.b).is_less(0.4)
	assert_float(vl.color.b).is_greater(0.8)  # violet
	assert_int(gl.bands).is_equal(3)
	assert_vector(gl.scale).is_equal(Vector2.ONE)
	F2Tunables.reset_tab(LightRoom.TAB)


func _find_light(n: Node) -> BandedLight:
	for c: Node in n.get_children():
		if c is BandedLight:
			return c as BandedLight
	return null


func test_effect_light_dims_in_flat_steps() -> void:
	var light: LightRoom = _world_with_light()
	await get_tree().physics_frame
	var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"parry_flash", Vector2(40, 40), 1)
	var l: BandedLight = _find_light(s)
	var seen: Dictionary = {}
	var frames: int = s.sprite_frames.get_frame_count(s.animation)
	for f: int in frames:
		s.frame = f
		s.frame_changed.emit()
		seen[snappedf(l.energy / l.base_energy, 0.01)] = true
	assert_int(seen.size()).is_less_equal(3)  # at most 3 flat steps
	assert_int(light.fx_lights.size()).is_greater(0)


func test_sky_uses_only_the_yard_ramp() -> void:
	var sky: SunsetSky = SunsetSky.new()
	add_child(sky)
	await get_tree().process_frame
	var ramp: Array[Color] = SunsetSky.yard_ramp()
	assert_int(ramp.size()).is_equal(13)
	var allowed: Dictionary = {}
	for c: Color in ramp:
		allowed[c.to_rgba32()] = true
	for k: Variant in sky.colours_used.keys():
		assert_bool(allowed.has(k)).is_true()
	var img: Image = sky.sprite.texture.get_image()
	assert_int(img.get_width()).is_equal(640)
	assert_int(img.get_height()).is_equal(360)
	sky.queue_free()


func test_a_door_with_no_room_behind_it_stays_shut() -> void:
	var d: RoomDoor = RoomDoor.new()
	d.target_scene = "res://rooms/light/not_built_yet.tscn"
	add_child(d)
	assert_bool(d.is_open()).is_false()
	assert_bool(d.enter()).is_false()
	assert_int(d.entered).is_equal(0)
	d.target_scene = "res://rooms/light/bright_room.tscn"
	assert_bool(d.is_open()).is_true()
	d.queue_free()


func test_f2_light_tab_is_registered() -> void:
	LightRoom.register_f2()
	assert_bool(F2Tunables.tab_names().has(LightRoom.TAB)).is_true()
	var ids: Array[String] = []
	for r: Variant in F2Tunables.rows(LightRoom.TAB):
		ids.append(String((r as Dictionary)["id"]))
	for need: String in ["light_key_strength", "light_rim_strength", "light_radius", "light_bands", "light_ambient"]:
		assert_bool(ids.has(need)).is_true()


func test_the_bright_room_loads_with_light_sky_rays_and_two_doors() -> void:
	var scene: Node = (load("res://rooms/light/bright_room.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	assert_object(scene.get("light")).is_not_null()
	assert_object(scene.get("sky")).is_not_null()
	var doors: Dictionary = scene.get("doors")
	assert_int(doors.size()).is_equal(2)
	assert_bool((doors[&"lab"] as RoomDoor).is_open()).is_true()
	var hero: Hero = scene.get_node("Hero") as Hero
	var light: LightRoom = scene.get("light") as LightRoom
	assert_bool(light.is_lit(hero)).is_true()
	assert_bool(light.is_lit(scene.get("dummy") as Node)).is_true()
	assert_object(scene.get("rays")).is_not_null()  # pixelfx weather/god-rays from the world catalog
	assert_float((scene.get("rect") as Rect2).size.x).is_equal(640.0)
	scene.queue_free()
	Bridge.call("stop")


func test_the_lab_has_four_doors_and_a_door_remembers_where_you_left() -> void:
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	await get_tree().physics_frame
	var doors: Dictionary = lab.get("doors")
	# Run 03 B4 added WORM, Run 11 ENEMIES, Run 12 GAUNTLET; Run 13 lane A FALL (9) and FINALE (0), lane C BEATS: every door of the table is built
	for k: String in (lab.get("DOORS") as Dictionary):
		var id: StringName = ((lab.get("DOORS") as Dictionary)[k] as Dictionary)["id"]
		assert_bool(doors.has(id)).override_failure_message("door %s is in the table but not built" % id).is_true()
	for id: StringName in [&"fall", &"finale"]:
		assert_bool((doors[id] as RoomDoor).is_open()).override_failure_message("door %s leads nowhere" % id).is_true()
	assert_bool((doors[&"worm"] as RoomDoor).is_open()).is_true()
	assert_bool((doors[&"bright"] as RoomDoor).is_open()).is_true()  # the Bright room exists
	assert_bool((doors[&"rain"] as RoomDoor).is_open()).is_true()  # built in block B1b
	assert_bool((doors[&"pitch"] as RoomDoor).is_open()).is_true()
	var d: RoomDoor = doors[&"bright"] as RoomDoor
	d.target_scene = "res://rooms/light/bright_room.tscn"
	assert_str(String(d.target_door)).is_equal("lab")  # the Bright room puts the hero at its door "lab"
	lab.queue_free()
	Bridge.call("stop")
	GameState.reset()
