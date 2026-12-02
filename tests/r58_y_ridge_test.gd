extends GdUnitTestSuite
## Run 58 lane Y (WORLD > R58 RIDGE, docs/goal58/RIDGE_PLAN.md v2 ROW A): the row is registered at setup (OFF); it swaps ONLY the live
## ridge's band json (layers_r41 -> art/arenas/ridge58/layers.json) and only the ridge's aurora sky shader (the soft-edged variant), and
## only with R38 SNOW WHOLE ON; SnowAurora.lit_at() (the Rime Wisp's light) gives the same values ON and OFF; the new json covers the
## ridge at the live rates with no piece used more than twice; every picture keeps alpha 0 / 255. Pins r58_ridge and r38w_whole on both
## sides from its first commit, and restores them.

const TODAY: String = "res://art/arenas/snow/ridge/layers_r41.json"


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	SnowRoom.register_f2()
	R58Ridge.register_f2()
	F2Tunables.set_value(&"r58_ridge", false)
	F2Tunables.set_value(&"r58_join", false)
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)


func after_test() -> void:
	F2Tunables.end_test()


func test_registered_off_in_world() -> void:
	assert_bool(F2Tunables.has(&"r58_ridge")).is_true()
	assert_bool(bool(F2Tunables.row(&"r58_ridge").get("default", false))).override_failure_message("ON by default since Build 1 (two blind judges: 12 of 12 pairs)").is_true()  # R58: the lead's flip
	assert_bool(R58Ridge.on()).override_failure_message("before_test pins the row OFF").is_false()


func test_swaps_only_the_ridge_json_only_with_the_row_and_whole_on() -> void:
	assert_str(R58Ridge.layers_json(TODAY)).override_failure_message("OFF: today's json").is_equal(TODAY)
	F2Tunables.set_value(&"r58_ridge", true)
	assert_str(R58Ridge.layers_json(TODAY)).is_equal(R58Ridge.NEW_JSON)
	assert_str(R58Ridge.layers_json("res://art/arenas/snow/trail/layers.json")).override_failure_message("another room's json untouched").is_equal("res://art/arenas/snow/trail/layers.json")
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, false)
	assert_str(R58Ridge.layers_json(TODAY)).override_failure_message("WHOLE OFF: today exactly").is_equal(TODAY)


func test_aurora_shader_swapped_on_the_ridge_only_and_lit_at_unchanged() -> void:
	assert_object(R58Ridge.aurora_shader("ridge", SnowAurora.SKY_SHADER)).is_same(SnowAurora.SKY_SHADER)
	F2Tunables.set_value(&"r58_ridge", true)
	var sh: Shader = R58Ridge.aurora_shader("ridge", SnowAurora.SKY_SHADER)
	assert_str(sh.resource_path).is_equal(R58Ridge.AURORA_SHADER_PATH)
	assert_object(R58Ridge.aurora_shader("trail", SnowAurora.SKY_SHADER)).is_same(SnowAurora.SKY_SHADER)
	# the new shader keeps every uniform the script sets (the same colours, base_y, drapes, t, x_off, level)
	var names: Array[String] = []
	for u: Dictionary in sh.get_shader_uniform_list():
		names.append(String(u["name"]))
	for n: String in ["c_low", "c_a", "c_b", "c_hi", "base_y", "drapes", "t", "x_off", "level", "size"]:
		assert_bool(names.has(n)).override_failure_message("uniform %s kept" % n).is_true()
	# lit_at is a static of SnowAurora that reads no shader: the same values with the row ON and OFF
	var host: Node2D = Node2D.new()
	get_tree().root.add_child(host)
	var a: SnowAurora = SnowAurora.new()
	a.scene_id = "ridge"
	host.add_child(a)
	a.level = 1.0
	var on_vals: Array[float] = []
	for x: int in range(0, 2000, 97):
		on_vals.append(SnowAurora.lit_at(Vector2(float(x), 100.0)))
	F2Tunables.set_value(&"r58_ridge", false)
	for i: int in on_vals.size():
		assert_float(SnowAurora.lit_at(Vector2(float(i * 97), 100.0))).is_equal(on_vals[i])
	host.get_parent().remove_child(host)
	host.free()


func test_new_bands_cover_the_live_ridge_twice_at_most() -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R58Ridge.NEW_JSON)) as Dictionary
	var uses: Dictionary = {}
	var width: Dictionary = {}
	for lv: Variant in doc.get("layers", []) as Array:
		var d: Dictionary = lv as Dictionary
		var p: String = String(d["path"])
		uses[p] = int(uses.get(p, 0)) + 1
		var t: Texture2D = load(p) as Texture2D
		assert_object(t).override_failure_message("%s loads" % p).is_not_null()
		var kind: String = String(d["id"]).get_slice("_", 0)
		width[kind] = float(width.get(kind, 0.0)) + float(t.get_width())
		if p.begins_with("res://art/arenas/ridge58/"):
			var im: Image = t.get_image()
			im.convert(Image.FORMAT_RGBA8)
			for y: int in range(0, im.get_height(), 3):
				for x: int in range(0, im.get_width(), 3):
					var a8: int = im.get_pixel(x, y).a8
					assert_bool(a8 == 0 or a8 == 255).override_failure_message("%s alpha %d" % [p, a8]).is_true()
	for p: Variant in uses.keys():
		if String(p).begins_with("res://art/arenas/ridge58/"):
			assert_int(int(uses[p])).override_failure_message("%s used more than twice" % p).is_less_equal(2)
	assert_float(float(width.get("far", 0.0))).override_failure_message("the far covers 10,560 x 0.125 + 640").is_greater_equal(10560.0 * 0.125 + 640.0)
	assert_float(float(width.get("mid", 0.0))).override_failure_message("the mid covers 10,560 x 0.3 + 640").is_greater_equal(10560.0 * 0.3 + 640.0)


func test_join_row_swaps_only_the_join_json() -> void:
	assert_bool(F2Tunables.has(&"r58_join")).is_true()
	assert_bool(bool(F2Tunables.row(&"r58_join").get("default", true))).is_false()
	assert_str(R58Ridge.layers_json(R58Ridge.JOIN_TODAY_JSON)).override_failure_message("OFF: today's join").is_equal(R58Ridge.JOIN_TODAY_JSON)
	F2Tunables.set_value(&"r58_join", true)
	assert_str(R58Ridge.layers_json(R58Ridge.JOIN_TODAY_JSON)).is_equal(R58Ridge.JOIN_NEW_JSON)
	assert_str(R58Ridge.layers_json(TODAY)).override_failure_message("the join row never touches the ridge").is_equal(TODAY)
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R58Ridge.JOIN_NEW_JSON)) as Dictionary
	var far_w: float = 0.0
	for lv: Variant in doc.get("layers", []) as Array:
		var d: Dictionary = lv as Dictionary
		assert_object(load(String(d["path"]))).is_not_null()
		if String(d["id"]).begins_with("far"):
			far_w = float((load(String(d["path"])) as Texture2D).get_width())
	assert_float(far_w).override_failure_message("the far covers the join's 640 px of travel at 0.12").is_greater_equal(640.0 + 640.0 * 0.12)
