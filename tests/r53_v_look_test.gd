extends GdUnitTestSuite
## Run 53 lane V: R53Look (game/world/r53/r53_look.gd), F2 WORLD > R53 LOOK.
## - the haze goes on the painted bands the data names (far, mid), keeps a lit band's light (glow_surface's gain), never touches someone else's material (the sky's dissolve);
## - the grade is set on the room's OWN PostGrade only (the ink, the vignette, the mood), never on one outside the room;
## - a room's file wins over the area's defaults key by key;
## - rows OFF: R53Overlay adds no R53Look (R53Scope.force = the Snow).

var _room: Node2D = null
var _outside: PostGrade = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	R53Look.last = null
	R53Scope.force = -1


func after_test() -> void:
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	if _outside != null and is_instance_valid(_outside):
		_outside.free()
	_outside = null
	R53Look.last = null
	R53Scope.force = -1
	F2Tunables.end_test()


func _band(kind: String, mat: Material) -> Sprite2D:
	var h: Node2D = Node2D.new()
	h.name = "Band_%s_0" % kind
	_room.add_child(h)
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "trail_%s" % kind
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.25, 0.4, 1.0))
	sp.texture = ImageTexture.create_from_image(img)
	sp.material = mat
	h.add_child(sp)
	return sp


func _make_room() -> Dictionary:
	_room = Node2D.new()
	_room.name = "R53LookTestRoom"
	add_child(_room)
	var dissolve: ShaderMaterial = ShaderMaterial.new()
	dissolve.shader = load("res://game/shaders/snow_dissolve.gdshader") as Shader
	var lit: ShaderMaterial = ShaderMaterial.new()
	lit.shader = load(R53Look.SURFACE_SHADER) as Shader
	lit.set_shader_parameter(&"gain", 1.6)
	var pg: PostGrade = PostGrade.new()
	pg.name = "PostGrade"
	pg.grade_only_glow = true
	_room.add_child(pg)
	return {"sky": _band("sky", dissolve), "far": _band("far", null), "mid": _band("mid", null), "near": _band("near", lit), "pg": pg, "dissolve": dissolve}


func test_haze_on_the_named_bands_only() -> void:
	var r: Dictionary = _make_room()
	R53Look.apply(_room, "snow", "test", {"haze": {"colour": "5f6890", "far": [0.2, 0.5], "mid": [0.1, 0.3], "near": [0.0, 0.1]}, "grade": {}})
	var far: Sprite2D = r["far"] as Sprite2D
	var mid: Sprite2D = r["mid"] as Sprite2D
	var near: Sprite2D = r["near"] as Sprite2D
	assert_object(R53Look.last).is_not_null()
	assert_str((far.material as ShaderMaterial).shader.resource_path).is_equal(R53Look.HAZE_SHADER)
	assert_float(float((far.material as ShaderMaterial).get_shader_parameter(&"k_base"))).is_equal_approx(0.5, 0.0001)
	assert_float(float((mid.material as ShaderMaterial).get_shader_parameter(&"k_top"))).is_equal_approx(0.1, 0.0001)
	assert_str((near.material as ShaderMaterial).shader.resource_path).is_equal(R53Look.HAZE_LIT_SHADER)  # a lit band keeps its light
	assert_float(float((near.material as ShaderMaterial).get_shader_parameter(&"gain"))).is_equal_approx(1.6, 0.0001)
	assert_object((r["sky"] as Sprite2D).material).is_same(r["dissolve"])  # the sky's dissolve is someone else's
	assert_int(int(R53Look.last.hazed.get("far", 0))).is_equal(1)
	assert_bool(R53Look.last.hazed.has("sky")).is_false()


func test_grade_on_the_rooms_own_post_grade_only() -> void:
	var r: Dictionary = _make_room()
	_outside = PostGrade.new()
	add_child(_outside)
	var outside_amt: float = float(_outside.mat.get_shader_parameter(&"shadow_amt"))
	R53Look.apply(_room, "snow", "test", {"grade": {"shadow_amt": 0.18, "vig_1": 0.05, "vig_2": 0.1, "sat": 1.04, "contrast": 1.08, "tint": [0.98, 1.0, 1.03]}})
	var pg: PostGrade = r["pg"] as PostGrade
	assert_bool(R53Look.last.graded).is_true()
	assert_float(float(pg.mat.get_shader_parameter(&"shadow_amt"))).is_equal_approx(0.18, 0.0001)
	assert_float(float(pg.mat.get_shader_parameter(&"vig_2"))).is_equal_approx(0.1, 0.0001)
	assert_float(float(pg.mat.get_shader_parameter(&"mood_contrast"))).is_equal_approx(1.08, 0.0001)
	assert_float(float(_outside.mat.get_shader_parameter(&"shadow_amt"))).is_equal_approx(outside_amt, 0.0001)


func test_room_file_wins_over_area_defaults() -> void:
	var m: Dictionary = R53Look.merged("snow", {"haze": {"far": [0.9, 0.9]}})
	var hz: Dictionary = m.get("haze", {}) as Dictionary
	assert_float(float((hz["far"] as Array)[0])).is_equal_approx(0.9, 0.0001)
	assert_bool(hz.has("colour")).is_true()  # the area's colour stays under the room's far
	assert_bool(m.has("grade")).is_true()


func test_rows_off_add_nothing() -> void:
	_make_room()
	R53Scope.force = 1
	F2Tunables.set_value(F2Tunables.R53_LOOK, false)
	R53Overlay.apply(_room, "snow", "trail")
	assert_object(_room.get_node_or_null(^"R53Look")).is_null()
	F2Tunables.set_value(F2Tunables.R53_LOOK, true)
	R53Overlay.apply(_room, "snow", "trail")
	assert_object(_room.get_node_or_null(^"R53Look")).is_not_null()


func test_hide_and_add_bands() -> void:
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar far_layers: Array[Node2D] = []\nvar far_factors: Array[float] = []\n"
	s.reload()
	_room = Node2D.new()
	_room.set_script(s)
	_room.name = "R53LookBandRoom"
	add_child(_room)
	var old: Node2D = Node2D.new()
	old.name = "Band_mid_0"
	_room.add_child(old)
	R53Look.apply(_room, "snow", "test", {"hide": ["mid"], "haze": {"mid": []}, "grade": {}, "flakes": {"n": 0},
		"bands": [{"kind": "mid", "path": "res://art/arenas/snow/mountain/mid_r53.png", "scroll": 0.2, "x": -64, "y": -272}]})
	assert_bool(old.visible).is_false()  # the strata wall is hidden
	var h: Node2D = _room.get_node_or_null(^"Band_mid_r530") as Node2D
	assert_object(h).is_not_null()  # the new band is added after the hide: it draws
	assert_bool(h.visible).is_true()
	assert_int(h.z_index).is_equal(-85)
	assert_bool((_room.get("far_layers") as Array).has(h)).is_true()  # the room moves it with its other bands
	assert_float(float((_room.get("far_factors") as Array)[0])).is_equal_approx(0.2, 0.0001)
	assert_int(R53Look.last.hidden_bands.size()).is_equal(1)


func test_lights_gated_on_flow_and_front_sinks() -> void:
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar added: Array = []\nfunc _add_source(d: Dictionary) -> void:\n\tadded.append(d)\n"
	s.reload()
	_room = Node2D.new()
	_room.name = "R53LookLightRoom"
	add_child(_room)
	var sl: Node2D = Node2D.new()
	sl.set_script(s)
	sl.name = "SnowLights"
	_room.add_child(sl)
	R53Scope.force = 1
	F2Tunables.set_value(F2Tunables.R53_FLOW, false)
	R53Look.apply(_room, "snow", "test", {"grade": {}, "flakes": {"n": 0}, "haze": {},
		"lights": [{"kind": "fire", "x": 980, "y": 93}, {"kind": "lantern", "x": 11262, "y": -389, "when": "r53_flow"}]})
	assert_int((sl.get("added") as Array).size()).is_equal(1)  # lane F's lantern is not there with R53 FLOW off: no light for it
	assert_str(String(((sl.get("added") as Array)[0] as Dictionary)["kind"])).is_equal("fire")
	F2Tunables.set_value(F2Tunables.R53_FLOW, true)
	R53Look.last.queue_free()
	R53Look.apply(_room, "snow", "test", {"grade": {}, "flakes": {"n": 0}, "haze": {}, "lights": [{"kind": "lantern", "x": 11262, "y": -389, "when": "r53_flow"}]})
	assert_int((sl.get("added") as Array).size()).is_equal(2)


func test_rim_on_play_pictures_keeps_their_gain() -> void:
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar chunks_host: Node2D = null\n"
	s.reload()
	_room = Node2D.new()
	_room.set_script(s)
	_room.name = "R53LookRimRoom"
	add_child(_room)
	var host: Node2D = Node2D.new()
	_room.add_child(host)
	_room.set("chunks_host", host)
	var chunk: Node2D = Node2D.new()
	host.add_child(chunk)
	var play: Sprite2D = Sprite2D.new()
	play.name = "Play"
	var lit: ShaderMaterial = ShaderMaterial.new()
	lit.shader = load(R53Look.SURFACE_SHADER) as Shader
	lit.set_shader_parameter(&"gain", 1.6)
	play.material = lit
	chunk.add_child(play)
	R53Look.apply(_room, "snow", "test", {"grade": {}, "flakes": {"n": 0}, "haze": {}, "rim": {"colour": "86d0c4", "top": 0.5}})
	assert_int(R53Look.last.rimmed).is_equal(1)
	var m: ShaderMaterial = play.material as ShaderMaterial
	assert_str(m.shader.resource_path).is_equal(R53Look.RIM_SHADER)
	assert_float(float(m.get_shader_parameter(&"gain"))).is_equal_approx(1.6, 0.0001)  # the room's pools still light the picture
	var chunk2: Node2D = Node2D.new()  # a chunk streamed in later gets it too (its Play made before it enters)
	var play2: Sprite2D = Sprite2D.new()
	play2.name = "Play"
	play2.material = lit
	chunk2.add_child(play2)
	host.add_child(chunk2)
	assert_object(play2.material).is_same(m)


func test_hearth_reads_and_lights_only_the_pictures() -> void:
	_room = Node2D.new()
	_room.name = "R53HearthRoom"
	add_child(_room)
	var f: R53Hearth = R53Hearth.make({"kind": "fire", "x": 980.4, "y": 100.0})
	_room.add_child(f)
	assert_vector(f.position).is_equal(Vector2(980.0, 100.0))  # whole pixels on the walk line
	assert_int(f.light.range_item_cull_mask).is_equal(R53Hearth.ROOM_MASK)  # the pictures only: never him, an enemy or a danger mark
	assert_int(R53Hearth.FLAMES.size()).is_equal(4)
	for fr: Variant in R53Hearth.FLAMES:
		assert_int((fr as Array).size()).is_equal(10)  # a 10 px flame on every drawing
	var s: R53Hearth = R53Hearth.make({"kind": "seep", "x": 300.0, "y": 50.0, "w": 100})
	_room.add_child(s)
	assert_str(s.kind).is_equal("seep")
	for c: Color in [R53Hearth.DEEP, R53Hearth.EMBER, R53Hearth.WARM, R53Hearth.CORE]:  # under the parry's gold: no colour as yellow or as bright as ffc934
		assert_bool(c.r > c.g and c.g > c.b).is_true()
		assert_float(c.g).is_less(Color("ffc934").g)


func test_fog_band_is_a_dither_that_drifts() -> void:
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar far_layers: Array[Node2D] = []\nvar far_factors: Array[float] = []\n"
	s.reload()
	_room = Node2D.new()
	_room.set_script(s)
	_room.name = "R53LookFogRoom"
	add_child(_room)
	R53Look.apply(_room, "snow", "test", {"grade": {}, "flakes": {"n": 0}, "haze": {}, "rim": {},
		"fog": [{"colour": "7c84ac", "y": 150, "h": 36, "dens": 0.42, "scroll": 0.3, "drift": 0.5, "w": 1024}]})
	var l: R53Look = R53Look.last
	assert_int(l.fogs.size()).is_equal(1)
	var img: Image = l.fogs[0].texture.get_image()
	assert_int(img.get_width()).is_equal(R53Look.FOG_TILE)
	var opaque: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var a: float = img.get_pixel(x, y).a
			assert_bool(a == 0.0 or a == 1.0).is_true()  # translucency by dither only
			if a == 1.0:
				opaque += 1
	assert_int(opaque).is_greater(0)
	assert_int(opaque).is_less(img.get_width() * img.get_height() / 2)  # a mist, not a wall
	assert_float(float((_room.get("far_factors") as Array).back())).is_equal_approx(0.3, 0.0001)
	var x0: float = l.fogs[0].region_rect.position.x
	for i: int in 4:
		l._fog_tick()
	assert_float(l.fogs[0].region_rect.position.x).is_not_equal(x0)  # it drifts, in whole pixels
	assert_float(l.fogs[0].region_rect.position.x).is_equal(floorf(l.fogs[0].region_rect.position.x))


func test_front_band_finds_the_floors_in_its_rows() -> void:
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar rd: Dictionary = {}\n"
	s.reload()
	_room = Node2D.new()
	_room.set_script(s)
	_room.name = "R53LookGuardRoom"
	add_child(_room)
	_room.set("rd", {"plats": [[100, 300, 64], [900, 250, 64]], "ground": [[[0, 500], [640, 500]]]})
	R53Look.apply(_room, "snow", "test", {"grade": {}, "flakes": {"n": 0}, "haze": {}})
	var l: R53Look = R53Look.last
	# a view whose top-left is (0, 0), the band from screen row 294: the plat at y 300 (x 100) is in it, the one at x 900 is off screen, the ground at 500 below
	assert_float(l._walk_top_in_band(Vector2(0.0, 0.0), 294.0)).is_equal(300.0)
	# the view moved down 100 px: the plat is now at row 200, above the band: no floor in the band's rows
	assert_float(l._walk_top_in_band(Vector2(0.0, 100.0), 294.0)).is_equal(-1.0)
	# the view 200 px down: the ground (500) is at row 300: in the band
	assert_float(l._walk_top_in_band(Vector2(0.0, 200.0), 294.0)).is_equal(300.0)
