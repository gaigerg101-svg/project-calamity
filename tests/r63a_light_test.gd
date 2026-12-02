extends GdUnitTestSuite
## Run 63 A (A1, WORLD > R63 LIGHT; L3 the header font). The place's light on the hero is data (data/light_<area>.json "char"), read per
## scene / room / world x; the row OFF sets nothing (the shader's new uniforms stay 0: Run 62); no colour of it is gold; the header is
## alagard capitals. Pins WORLD > R63 LIGHT on both sides.

const AREAS: Array[String] = ["home", "forest", "deep", "snow", "wasteland", "cairnspire"]
const GOLD: Array[String] = ["ffc934", "fff08a", "e08a14"]


func before_test() -> void:
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_LIGHT, false)
	R63CharLight.reload()
	R63CharLight.override = {}


func after_test() -> void:
	F2Tunables.set_value(R63Scope.ROW_LIGHT, false)
	R63CharLight.override = {}


func test_every_area_has_a_char_block() -> void:
	for a: String in AREAS:
		var b: Dictionary = R63CharLight.area_block(a)
		assert_bool(b.is_empty()).override_failure_message("data/light_%s.json has no char block" % a).is_false()
		for k: String in ["ambient", "ambient_k", "rim", "rim_k"]:
			assert_bool(b.has(k)).override_failure_message("%s char has no %s" % [a, k]).is_true()


func test_scene_room_and_x_pick_the_block() -> void:
	var forest: Dictionary = R63CharLight.block_for("res://rooms/forest/forest.tscn")
	assert_str(String(forest["ambient"])).is_equal(String(R63CharLight.area_block("forest")["ambient"]))
	# the Procession's arena is the Wasteland's night, the plain by day is the day, past x 17000 the dusk
	var night: Dictionary = (R63CharLight.area_block("wasteland")["times"] as Dictionary)["night"] as Dictionary
	var dusk: Dictionary = (R63CharLight.area_block("wasteland")["times"] as Dictionary)["dusk"] as Dictionary
	assert_str(String(R63CharLight.block_for("res://rooms/boss/wasteland_r57.tscn")["ambient"])).is_equal(String(night["ambient"]))
	assert_str(String(R63CharLight.block_for("res://rooms/wasteland/place44.tscn", "", 3290.0)["ambient"])).is_equal(String(R63CharLight.area_block("wasteland")["ambient"]))
	assert_str(String(R63CharLight.block_for("res://rooms/wasteland/place44.tscn", "", 18170.0)["ambient"])).is_equal(String(dusk["ambient"]))
	# the serpent's arena is in the Deep, with its own block over the Deep's
	var serpent: Dictionary = R63CharLight.block_for("res://rooms/boss/forest_boss.tscn")
	assert_str(String(serpent["ambient"])).is_not_equal(String(R63CharLight.area_block("deep")["ambient"]))
	assert_float(float(serpent["fill"])).is_equal(float(R63CharLight.area_block("deep")["fill"]))
	# no area: nothing
	assert_bool(R63CharLight.block_for("res://tools/nowhere.tscn").is_empty()).is_true()


func test_row_follows_both_ways() -> void:
	assert_bool(R63CharLight.on()).is_false()
	F2Tunables.set_value(R63Scope.ROW_LIGHT, true)
	assert_bool(R63CharLight.on()).is_true()
	F2Tunables.set_value(R63Scope.ROW_LIGHT, false)
	assert_bool(R63CharLight.on()).is_false()


## Row OFF: the rig's hook sets nothing on his material (ambient_k / shade2 stay at the material's 0).
func test_row_off_sets_nothing() -> void:
	var rig: LightRig = auto_free(LightRig.new()) as LightRig
	rig.hero_mat = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
	R63CharLight.apply(rig, true, Color(0.5, 0.5, 0.6))
	assert_float(_f(rig.hero_mat.get_shader_parameter(&"ambient_k"))).is_equal(0.0)
	assert_float(_f(rig.hero_mat.get_shader_parameter(&"shade2_strength"))).is_equal(0.0)
	assert_bool(rig.hero_mat.get_shader_parameter(&"key_color") == load(LightRig.MATERIAL_PATH).get_shader_parameter(&"key_color")).is_true()


## A shader parameter never set reads null (the shader's own default, 0 for both new terms).
func _f(v: Variant) -> float:
	return float(v) if v != null else 0.0


## The shared material ships with the new terms off (every room before Run 63 draws him as Run 62).
func test_material_defaults_off() -> void:
	var m: ShaderMaterial = load(LightRig.MATERIAL_PATH) as ShaderMaterial
	var a: Variant = m.get_shader_parameter(&"ambient_k")
	assert_float(float(a) if a != null else 0.0).is_equal(0.0)
	var s: Variant = m.get_shader_parameter(&"shade2_strength")
	assert_float(float(s) if s != null else 0.0).is_equal(0.0)


func test_set_params_puts_the_block_on() -> void:
	var m: ShaderMaterial = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
	var b: Dictionary = R63CharLight.block_for("res://rooms/boss/wasteland_r57.tscn")
	R63CharLight.set_params(m, b, Color(0.5, 0.5, 0.7))
	assert_float(float(m.get_shader_parameter(&"ambient_k"))).is_equal_approx(float(b["ambient_k"]), 0.001)
	var t: Vector3 = m.get_shader_parameter(&"ambient_tint") as Vector3
	assert_float(maxf(t.x, maxf(t.y, t.z))).is_equal_approx(1.0, 0.001)  # a hue: never a dimmer on its own


## A glow source within SRC_REACH of his chest turns his rim to its colour and aims it at it; past the reach the block stands.
func test_a_glow_source_lights_him_as_he_passes() -> void:
	var root: Node2D = Node2D.new()
	get_tree().root.add_child(root)
	var hero: Node2D = Node2D.new()
	root.add_child(hero)
	hero.global_position = Vector2(100.0, 300.0)
	var l: PointLight2D = PointLight2D.new()
	l.color = Color("2ed0be")
	l.energy = 1.0
	root.add_child(l)
	l.global_position = Vector2(120.0, 274.0)  # 20 px right of his chest
	var m: ShaderMaterial = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
	var b: Dictionary = {"key": "ffffff", "key_k": 0.1, "rim": "ffffff", "rim_k": 0.5}
	R63CharLight._src_t = -1000
	R63CharLight._scan_root_for_test = root
	R63CharLight.sources(m, b, hero, get_tree(), Vector2(-0.7, -0.7))
	assert_int(R63CharLight.near_sources.size()).is_equal(1)
	assert_float((m.get_shader_parameter(&"key_dir") as Vector2).x).is_greater(0.0)  # aimed at the source on his right
	assert_float(_f(m.get_shader_parameter(&"key_strength"))).is_greater(0.1)
	l.global_position = Vector2(300.0, 274.0)  # 200 px away: nothing near, the default key comes back
	R63CharLight.sources(m, b, hero, get_tree(), Vector2(-0.7, -0.7))
	assert_int(R63CharLight.near_sources.size()).is_equal(0)
	assert_float((m.get_shader_parameter(&"key_dir") as Vector2).x).is_less(0.0)
	R63CharLight._scan_root_for_test = null
	root.free()


## Foes: the place's material on a live foe's body sprite; a glow near it gives it its own copy turned to the glow; a boss keeps its look.
func test_foes_take_the_place_light_and_a_near_glow() -> void:
	var root: Node2D = Node2D.new()
	get_tree().root.add_child(root)
	var foe_script: GDScript = GDScript.new()
	foe_script.source_code = "extends Node2D\nvar body_sprite: Sprite2D = null\n"
	foe_script.reload()
	var foes: Array[Node2D] = []
	for i: int in 2:
		var f: Node2D = Node2D.new()
		f.set_script(foe_script)
		var sp: Sprite2D = Sprite2D.new()
		f.add_child(sp)
		f.set(&"body_sprite", sp)
		root.add_child(f)
		f.add_to_group(&"enemies")
		foes.append(f)
	foes[0].global_position = Vector2(100.0, 300.0)
	foes[1].global_position = Vector2(600.0, 300.0)
	var l: PointLight2D = PointLight2D.new()
	l.color = Color("2ed0be")
	root.add_child(l)
	l.global_position = Vector2(110.0, 284.0)
	R63CharLight._scan_root_for_test = root
	R63CharLight._src_t = -1000
	var hero: Node2D = Node2D.new()
	root.add_child(hero)
	var m: ShaderMaterial = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
	var b: Dictionary = R63CharLight.block_for("res://rooms/forest/forest.tscn")
	R63CharLight.sources(m, b, hero, get_tree(), Vector2(-0.7, -0.7))  # makes the source list
	R63CharLight.light_enemies(get_tree(), b, Vector2(-0.7, -0.7))
	var m0: Material = (foes[0].get(&"body_sprite") as Sprite2D).material
	var m1: Material = (foes[1].get(&"body_sprite") as Sprite2D).material
	assert_bool(m0 != null and m1 != null).is_true()
	assert_bool(m0 != m1).override_failure_message("the foe by the glow has its own material").is_true()
	assert_int(R63CharLight.enemies_by_source).is_equal(1)
	R63CharLight.unlight_enemies(get_tree())
	assert_bool((foes[0].get(&"body_sprite") as Sprite2D).material == null).is_true()
	R63CharLight._scan_root_for_test = null
	root.free()


## The ember drum (the Wasteland's play-line light): placed on the floor, a glow source the hero's pass sees within reach.
func test_ember_drum_is_a_glow_source() -> void:
	var root: Node2D = Node2D.new()
	get_tree().root.add_child(root)
	var e: R63Ember = R63Ember.place(root, Vector2(130.0, 300.0))
	assert_bool(e.is_in_group(&"r63_glow")).is_true()
	assert_bool(e.glow_on).is_true()
	var hero: Node2D = Node2D.new()
	root.add_child(hero)
	hero.global_position = Vector2(100.0, 300.0)
	var m: ShaderMaterial = (load(LightRig.MATERIAL_PATH) as ShaderMaterial).duplicate() as ShaderMaterial
	R63CharLight._src_t = -1000
	R63CharLight._scan_root_for_test = root
	R63CharLight.sources(m, {"key": "ffffff", "rim": "ffffff"}, hero, get_tree(), Vector2(-0.7, -0.7))
	assert_int(R63CharLight.near_sources.size()).is_equal(1)
	R63CharLight._scan_root_for_test = null
	root.free()


## Gold means parry only: no colour of any char block is the gold ramp.
func test_no_gold() -> void:
	for a: String in AREAS:
		var stack: Array[Dictionary] = [R63CharLight.area_block(a)]
		while not stack.is_empty():
			var d: Dictionary = stack.pop_back()
			for k: Variant in d.keys():
				var v: Variant = d[k]
				if v is Dictionary:
					stack.append(v as Dictionary)
				elif v is String and String(k) in ["ambient", "key", "rim"]:
					assert_bool(GOLD.has(String(v).to_lower())).override_failure_message("%s %s is gold (%s)" % [a, k, v]).is_false()


## L3: the title's name in alagard capitals (the lead's pick B); the plain I is drawn for alagard only.
func test_header_is_alagard_capitals() -> void:
	assert_str(UiStyle.header_path).is_equal(UiStyle.FONT_HEADER)
	assert_bool(UiStyle.header_caps).is_true()
	assert_str(UiStyle.header_text("Project Calamity")).is_equal("PROJECT CALAMITY")
	assert_bool(UiStyle.header_font() != null).is_true()
