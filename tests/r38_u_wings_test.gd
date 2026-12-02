extends GdUnitTestSuite
## Run 38 lane U, item 3 (GG 20 Nov: "why do wings look so bad and clip into ground"): F2 AIR > R38 WINGS. Two wings (the far wing is drawn too), the joint at the shoulder blades, folded and
## tucked UP when he stands, runs, dashes on the ground or has just landed: no wing pixel below his feet's line while he is grounded (Run 36's fold hung straight down, its tip through the
## floor). The flight numbers are not touched here (tests/r35_m_wings_test.gd, r9_b2_wings_test.gd pin them). OFF = Run 37's wings.

const SHEET: String = "res://assets/gear_r38/seraph_wings_pale_r38.png"
const JSON_R38: String = "res://data/anim/hero_pl/gear/seraph_wings_pale_r38.json"
const JSON_R36: String = "res://data/anim/hero_pl/gear/seraph_wings_pale_r36.json"
var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	R34Feel.register_f2()  # AIR > R36 WINGS and the R35 rows
	R38Wings.register_f2()
	assert_bool(F2Tunables.get_b(R38Wings.ROW, false)).override_failure_message("R38 WINGS ships ON (main 20 Nov)").is_true()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _wing_layer() -> Dictionary:
	for d: Node in _hero.find_children("*", "", true, false):
		if d is PaperDoll:
			for L: Dictionary in ((d as PaperDoll)._layers as Array):
				if L.has("pose"):
					return L
	return {}


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


## The lowest opaque row of cell `i` of the sheet, relative to the joint (the root pixel).
func _below_root(path_json: String, i: int) -> int:
	var d: Dictionary = _json(path_json)
	var tex: Texture2D = load(String(d["png"])) as Texture2D
	var cell: Array = d["cell"] as Array
	var root: Array = d["root"] as Array
	return R38Wings.lowest_row(tex, Vector2i(int(cell[0]), int(cell[1])), i) - int(root[1])


func test_a_the_grounded_drawings_stay_above_the_joint_the_old_fold_did_not() -> void:
	var cells: Dictionary = _json(JSON_R38)["cells"] as Dictionary
	for nm: String in ["fold", "land", "dash"]:
		var below: int = _below_root(JSON_R38, int(cells[nm]))
		assert_int(below).override_failure_message("r38 %s: %d px below the joint (the joint is ~24 px above the feet; a grounded drawing must stay within 10)" % [nm, below]).is_less_equal(10)
	# the same rule on Run 36's drawings: its fold and its landing hung 40+ px below the joint (through the floor): the rule has teeth
	var old: Dictionary = _json(JSON_R36)["cells"] as Dictionary
	assert_int(_below_root(JSON_R36, int(old["fold"]))).override_failure_message("Run 36's fold is the bug this rule catches").is_greater(30)
	assert_int(_below_root(JSON_R36, int(old["land"]))).is_greater(30)


func test_b_two_wings_are_drawn_in_every_cell_near_and_far() -> void:
	var d: Dictionary = _json(JSON_R38)
	var tex: Texture2D = load(String(d["png"])) as Texture2D
	var img: Image = tex.get_image()
	var cell: Array = d["cell"] as Array
	var cw: int = int(cell[0])
	var ch: int = int(cell[1])
	var names: Array = d["poses"] as Array
	assert_int(names.size()).is_greater_equal(15)
	for i: int in names.size():
		var near_px: int = 0
		var far_px: int = 0
		for y: int in ch:
			for x: int in cw:
				var c: Color = img.get_pixel(i * cw + x, y)
				if c.a == 0.0:
					continue
				assert_bool(c.a == 1.0).override_failure_message("%s: alpha %.2f (rule: 0 or 255)" % [names[i], c.a]).is_true()
				# the near wing's leading edge is the cream edge colour, the far wing is cloth blue (tools/r38u/wings.py NEAR / FAR)
				if c.to_html(false) == "f8f2e0" or c.to_html(false) == "b5b4d0":
					near_px += 1
				elif c.to_html(false) == "4a4166" or c.to_html(false) == "2e2742":
					far_px += 1
		assert_int(near_px).override_failure_message("%s: no near wing" % names[i]).is_greater(8)
		assert_int(far_px).override_failure_message("%s: no far wing" % names[i]).is_greater(8)


func _stand_run_dash_land(rows: Array[Dictionary]) -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(8)
	var sample: Callable = func(tag: String) -> void:
		var L: Dictionary = _wing_layer()
		if L.is_empty():
			return
		var n: Sprite2D = L["node"] as Sprite2D
		var low: int = R38Wings.lowest_row(n.texture, L["cell"] as Vector2i, int(L["cell_i"]))
		rows.append({"tag": tag, "variant": String(L.get("variant", "")), "pose": String(L.get("pose_name", "")), "floor": _hero.is_on_floor(), "gap": _hero.global_position.y - (n.global_position.y + float(low))})
	for i: int in 20:
		await _wait(1)
		sample.call("stand")
	Input.action_press(&"move_right")
	for i2: int in 40:
		await _wait(1)
		sample.call("run")
	Input.action_release(&"move_right")
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	for i3: int in 14:
		await _wait(1)
		sample.call("dash")
		Input.action_release(&"dash")
	Input.action_release(&"move_right")
	Input.action_press(&"jump")
	for i4: int in 40:
		await _wait(1)
		sample.call("air")
	Input.action_release(&"jump")
	for i5: int in 160:
		await _wait(1)
		sample.call("fall")
		if _hero.is_on_floor():
			break
	for i6: int in 14:
		await _wait(1)
		sample.call("land")


func test_c_no_wing_pixel_is_below_his_feet_while_he_is_grounded() -> void:
	var rows: Array[Dictionary] = []
	await _stand_run_dash_land(rows)
	var grounded: int = 0
	var worst: float = 1000.0
	for r: Dictionary in rows:
		assert_str(String(r["variant"])).override_failure_message("%s: the r38 sheet is not the one in use" % r["tag"]).is_equal("r38")
		if bool(r["floor"]):
			grounded += 1
			worst = minf(worst, float(r["gap"]))
			assert_float(float(r["gap"])).override_failure_message("%s: a wing pixel is %.0f px below the feet line (pose %s)" % [r["tag"], -float(r["gap"]), r["pose"]]).is_greater_equal(0.0)
	assert_int(grounded).override_failure_message("never grounded").is_greater(40)
	assert_float(worst).override_failure_message("the wing should clear the floor by a margin (%.0f px)" % worst).is_greater(6.0)


func test_d_off_is_run_37s_wings() -> void:
	F2Tunables.set_value(R38Wings.ROW, false)
	assert_bool(R38Wings.on()).is_false()
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(10)
	var L: Dictionary = _wing_layer()
	assert_str(String(L.get("variant", ""))).override_failure_message("OFF must leave the Run 36 / 35 wing").is_not_equal("r38")
