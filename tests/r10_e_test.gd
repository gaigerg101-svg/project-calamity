extends GdUnitTestSuite
## Run 10 lane E: light, weather, the final grade.
##   E1 LightRig (/World/Lighting in every room): the hero key (lift + fill + rim on his own material copy, the labs' world dimmed),
##      glow lights from group light_sources (a point light per bolt / arrow, a capsule light along a beam), lantern glow, the labs'
##      lightable back wall at z -20; each part has one F2 OFF row that gives back the Run 09 look.
##   E2 AmbientMotes (/World/WeatherBack): behind the play band, palette colours only, a fixed pool.
##   E3 PostGrade (CanvasLayer 38): a fixed colour map, light colours untouched, under the HUD.
##   The new rows reach a saved settings file that never had them (ON).

const ROOMS: Array[String] = ["res://rooms/test/movement_lab.tscn", "res://rooms/combat/combat_lab.tscn", "res://rooms/light/rain_room.tscn",
	"res://rooms/light/bright_room.tscn", "res://rooms/light/pitch_room.tscn"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	F2Tunables.end_test()
	HeroHud.enabled = true


func _room(path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	add_child(scene)
	for i: int in 3:
		await get_tree().physics_frame
	return scene


func _leave(scene: Node) -> void:
	scene.queue_free()
	await get_tree().process_frame
	GameState.reset()


func _palette() -> Dictionary:
	var out: Dictionary = {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var stack: Array = [d]
	while not stack.is_empty():
		var v: Variant = stack.pop_back()
		if v is Dictionary:
			stack.append_array((v as Dictionary).values())
		elif v is Array:
			stack.append_array(v as Array)
		elif v is String and (v as String).begins_with("#") and (v as String).length() == 7:
			out[(v as String).to_lower()] = true
	return out


# ------------------------------------------------------------------ E1 hero key
func test_every_room_has_the_lane_e_nodes() -> void:
	for path: String in ROOMS:
		var room: Node = await _room(path)
		assert_bool(room.get_node_or_null(^"Lighting") is LightRig).override_failure_message(path).is_true()
		var pg: PostGrade = room.get_node_or_null(^"PostGrade") as PostGrade
		assert_bool(pg != null and pg.layer == 38).override_failure_message(path).is_true()
		await _leave(room)


func test_the_lab_hero_is_lifted_rimmed_and_the_world_dimmed() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var rig: LightRig = room.get_node(^"Lighting") as LightRig
	var hero: Hero = room.get_node(^"Hero") as Hero
	assert_object(hero.material).is_same(rig.hero_mat)
	assert_float(float(rig.hero_mat.get_shader_parameter(&"lift"))).is_greater(0.1)
	assert_float(float(rig.hero_mat.get_shader_parameter(&"rim_strength"))).is_equal(1.0)
	assert_float(rig.canvas_mod.color.r).is_less(0.8)  # the world (tiles, dummies) is dimmed
	# his fill gives the darkness back: ambient x comp = 1 on every channel
	var comp: Vector3 = rig.hero_mat.get_shader_parameter(&"fill_comp")
	assert_float(rig.canvas_mod.color.r * comp.x).is_equal_approx(1.0, 0.01)
	assert_float(rig.canvas_mod.color.b * comp.z).is_equal_approx(1.0, 0.01)
	# the back wall sits behind everything and shows light
	assert_object(rig.back_wall).is_not_null()
	assert_int(rig.back_wall.z_index).is_equal(-20)
	assert_bool(rig.back_wall.material is ShaderMaterial).is_true()
	await _leave(room)


func test_in_a_light_room_only_the_hero_gets_the_lift() -> void:
	var room: Node = await _room("res://rooms/light/rain_room.tscn")
	var rig: LightRig = room.get_node(^"Lighting") as LightRig
	var light: LightRoom = rig.room_light
	assert_object(light).is_not_null()
	assert_float(float(rig.hero_mat.get_shader_parameter(&"lift"))).is_greater(0.2)
	var room_lift: Variant = light.material.get_shader_parameter(&"lift")
	assert_float(float(room_lift) if room_lift != null else 0.0).is_equal(0.0)  # the dummies keep the room's own light
	assert_bool(light.is_lit(room.get_node(^"Hero"))).is_true()  # his copy still counts as the room's light
	await _leave(room)


# ------------------------------------------------------------------ E1 glow lights
class FakeGlow:
	extends Node2D
	var light_color: Color = Color("2ed0be")
	var light_energy: float = 0.6
	var light_radius_px: int = 18


func test_a_light_source_gets_one_pooled_light_that_follows_it() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var rig: LightRig = room.get_node(^"Lighting") as LightRig
	var g: FakeGlow = FakeGlow.new()
	room.add_child(g)
	g.global_position = Vector2(300.5, 200.0)
	g.add_to_group(&"light_sources")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(rig.used).is_equal(1)
	assert_bool(rig.lights[0].enabled).is_true()
	assert_vector(rig.lights[0].global_position).is_equal(Vector2(300.5, 200.0).round())
	assert_bool(rig.lights[0].color.is_equal_approx(Color("2ed0be"))).is_true()
	g.global_position = Vector2(340, 210)
	await get_tree().physics_frame
	assert_vector(rig.lights[0].global_position).is_equal(Vector2(340, 210))
	g.remove_from_group(&"light_sources")
	await get_tree().physics_frame
	assert_bool(rig.lights[0].enabled).is_false()
	g.queue_free()
	await _leave(room)


func test_a_beam_gets_one_capsule_light_along_its_length() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var rig: LightRig = room.get_node(^"Lighting") as LightRig
	var b: Beam = Beam.new()
	b.origin = Vector2(100, 280)
	b.dir = Vector2.RIGHT
	b.end_point = Vector2(500, 280)
	b.length = 400.0
	b.light_color = Color("2ed0be")
	b.light_energy = 1.2
	b.light_radius_px = 48
	b.spec = BeamSpec.new()
	b.spec.life_f = 600
	room.add_child(b)
	b.add_to_group(&"light_sources")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(rig.beams_used).is_equal(1)
	var l: PointLight2D = rig.beam_lights[0]
	assert_bool(l.enabled).is_true()
	assert_int(l.texture.get_width()).is_greater_equal(370)
	assert_float(l.global_position.y).is_equal(280.0)
	assert_float(l.global_position.x).is_greater(280.0)  # its middle is past the beam's middle: it starts after the muzzle
	b.queue_free()
	await _leave(room)


func test_the_capsule_texture_is_flat_bands_alpha_255() -> void:
	var tex: Texture2D = BandedLight.capsule_texture(100, 20, 3)
	var img: Image = tex.get_image()
	assert_int(img.get_width()).is_equal(112 + 40 + BandedLight.PAD * 2)
	assert_int(img.get_height()).is_equal(40 + BandedLight.PAD * 2)
	var levels: Dictionary = {}
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			assert_float(c.a).is_equal(1.0)
			levels[roundi(c.r * 255.0)] = true
	assert_int(levels.size()).is_less_equal(4)  # 3 bands + nothing: never a gradient
	# the middle row is the brightest, the centre line the same all along
	assert_float(img.get_pixel(60 + BandedLight.PAD, 19 + BandedLight.PAD).r).is_equal(1.0)
	assert_float(img.get_pixel(100 + BandedLight.PAD, 19 + BandedLight.PAD).r).is_equal(1.0)


# ------------------------------------------------------------------ E2 motes
func test_motes_sit_behind_the_play_band_in_palette_colours() -> void:
	var pal: Dictionary = _palette()
	for k: StringName in AmbientMotes.KINDS.keys():
		var spec: Dictionary = AmbientMotes.KINDS[k]
		for key: String in ["bright", "dim"]:
			for c: Color in spec[key]:
				assert_bool(pal.has("#" + c.to_html(false).to_lower())).override_failure_message("%s %s" % [k, c.to_html(false)]).is_true()
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var m: AmbientMotes = room.get_node(^"WeatherBack") as AmbientMotes
	assert_int(m.z_index).is_equal(-8)
	assert_bool(m.z_as_relative).is_false()
	var n: int = m.pos.size()
	for i: int in 30:
		await get_tree().physics_frame
	assert_int(m.pos.size()).is_equal(n)  # a fixed pool
	await _leave(room)


# ------------------------------------------------------------------ E3 grade
func test_the_grade_keeps_light_colours_and_inks_the_darks() -> void:
	for hex: String in ["f8f2e0", "ffc934", "2ed0be", "b5b4d0"]:
		var c: Color = Color(hex)
		assert_bool(PostGrade.grade(c).is_equal_approx(c)).override_failure_message(hex).is_true()
	var navy: Color = Color(0.11, 0.12, 0.16)
	var g: Color = PostGrade.grade(navy)
	assert_bool(g.is_equal_approx(PostGrade.grade(navy))).is_true()  # a fixed map
	# leans to the ink: red up against green, about the same lightness
	assert_float(g.r - g.g).is_greater(navy.r - navy.g)
	assert_float(absf((g.r * 0.299 + g.g * 0.587 + g.b * 0.114) - (navy.r * 0.299 + navy.g * 0.587 + navy.b * 0.114))).is_less(0.01)


# ------------------------------------------------------------------ settings


# ------------------------------------------------------------------ E4 room iris (row 32)
func test_the_iris_closes_then_changes_the_room_once() -> void:
	var calls: Array[int] = [0]
	var iris: RoomIris = RoomIris.run(get_tree(), func() -> void: calls[0] += 1)
	assert_object(iris).is_not_null()
	assert_int(iris.layer).is_equal(45)
	var min_r: float = 1000.0
	var n: int = 0
	while iris.phase != &"black" and n < 200:
		await get_tree().process_frame
		min_r = minf(min_r, iris.radius)
		n += 1
	assert_int(n).is_greater_equal(RoomIris.frames(&"close") + RoomIris.frames(&"breathe") + RoomIris.frames(&"shut") - 2)  # it takes its time (Run 11 D: QUICK IRIS)
	assert_int(calls[0]).is_equal(0)  # nothing changes while he can still be seen
	assert_float(minf(min_r, iris.radius)).is_less_equal(1.0)
	n = 0
	while calls[0] == 0 and n < 60:
		await get_tree().process_frame
		n += 1
	assert_int(calls[0]).is_equal(1)
	assert_float(iris.radius).is_equal(0.0)  # under the ink
	for i: int in 5:
		await get_tree().process_frame
	assert_int(calls[0]).is_equal(1)  # once
	# a second door press while it runs does not start a second iris
	assert_object(RoomIris.run(get_tree(), func() -> void: calls[0] += 1)).is_same(iris)
	iris.queue_free()
	await get_tree().process_frame


func test_the_iris_shader_draws_only_whole_palette_pixels() -> void:
	var code: String = (load(RoomIris.SHADER_PATH) as Shader).code
	for banned: String in ["mix(", "smoothstep", "SCREEN_TEXTURE", "hint_screen_texture", "textureLod"]:
		assert_bool(code.contains(banned)).override_failure_message(banned).is_false()
	assert_bool(code.contains("COLOR = vec4(0.0);")).is_true()


func test_a_lab_effect_in_the_gold_ramp_gets_a_light() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var rig: LightRig = room.get_node(^"Lighting") as LightRig
	var base: int = rig.used
	var spr: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), &"arcanum_fizzle", Vector2(300, 200), 1)
	assert_object(spr).is_not_null()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(rig.used).is_greater(base)
	assert_bool(rig.lights[base].color.is_equal_approx(LightRoom.VIOLET_LIGHT)).is_true()
	await _leave(room)


func test_no_glow_light_reaches_his_body() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var rig: LightRig = room.get_node(^"Lighting") as LightRig
	var hero: Hero = room.get_node(^"Hero") as Hero
	var g: FakeGlow = FakeGlow.new()
	room.add_child(g)
	g.add_to_group(&"light_sources")
	g.global_position = hero.global_position + Vector2(20.0, -24.0)  # at his bow hand: its light would cover him
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(rig.used).is_equal(0)
	g.global_position = hero.global_position + Vector2(60.0, -24.0)  # it has left him
	await get_tree().physics_frame
	assert_int(rig.used).is_equal(1)
	g.queue_free()
	await _leave(room)
