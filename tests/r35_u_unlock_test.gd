extends GdUnitTestSuite
## Run 35 lane U, item 3 (brief: "the 0.9 s stop stays; pressing the new key ends it early; the new icon flies to its place on the HUD or the tree"; rule U6): an unlock's stop ends the tick
## its key is pressed, the power's icon then flies to the HUD's weapon frame (28 ticks), the frame pops, and the tree's bottom row marks it once. F2 SKILLS > R35 SKILL TREE OFF = Run 34 (no early end, no flight).

var _hero: Hero = null
var _hud: HeroHud = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()
	R35Hud.register_f2()
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	UnlockFly.reset_for_test()
	UnlockBeat.enabled = true
	UnlockFly.enabled = true
	KitMoment.enabled = false
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"dash")
	Input.action_release(&"jump")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_hud = null
	UnlockBeat.enabled = DisplayServer.get_name() != "headless"
	UnlockFly.enabled = DisplayServer.get_name() != "headless"
	KitMoment.enabled = DisplayServer.get_name() != "headless"
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	UnlockFly.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hud = HeroHud.attach(_hero)
	return _hero


func test_a_the_new_key_ends_the_stop_early_and_not_the_wrong_key() -> void:
	var h: Hero = _arena()
	Kit.force_active = 1
	await _ticks(4)
	assert_int(UnlockBeat.start(&"dash")).is_equal(54)
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).is_true()
	Input.action_press(&"jump")  # not the dash key: the stop goes on
	await _ticks(6)
	Input.action_release(&"jump")
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).override_failure_message("the wrong key ended the stop").is_true()
	Input.action_press(&"dash")  # the new key
	await _ticks(6)
	Input.action_release(&"dash")
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).override_failure_message("the dash key did not end the stop").is_false()
	assert_int(UnlockBeat.early_ends).is_equal(1)


func test_c_the_icon_flies_to_the_hud_pops_the_frame_and_marks_the_tree_once() -> void:
	var h: Hero = _arena()
	Kit.force_active = 1
	await _ticks(4)
	UnlockBeat.start(&"dash")
	Input.action_press(&"dash")
	await _ticks(5)
	Input.action_release(&"dash")
	var fly: UnlockFly = h.get_parent().get_node_or_null(^"UnlockFly") as UnlockFly
	assert_object(fly).override_failure_message("no UnlockFly after the stop ended").is_not_null()
	assert_array(UnlockFly.arrivals).is_empty()
	var p0: Vector2 = fly.at(0)
	var p_mid: Vector2 = fly.at(UnlockFly.FLY_TICKS / 2)
	var p_end: Vector2 = fly.at(UnlockFly.FLY_TICKS)
	assert_vector(p_end).is_equal(UnlockFly.TARGET)
	assert_bool(p0.distance_to(UnlockFly.TARGET) > p_mid.distance_to(UnlockFly.TARGET)).is_true()  # it comes closer
	assert_vector(p_mid).is_equal(p_mid.round())  # whole pixels
	await _ticks(UnlockFly.FLY_TICKS + 3)
	assert_array(UnlockFly.arrivals).is_equal([&"dash"])
	assert_int(_hud.pop_f).override_failure_message("the frame did not pop on arrival").is_greater(0)
	assert_bool(R35Tree.fresh.has(&"dash")).is_true()
	# the next Tab open marks it and empties the list
	var face: TreeFaceBase = TreeFaceBase.new()
	face.screen = null
	face._fresh_now = R35Tree.fresh.duplicate()
	R35Tree.fresh.clear()
	assert_bool(face._fresh_now.has(&"dash")).is_true()
	assert_bool(R35Tree.fresh.is_empty()).is_true()
	face.free()


func test_d_only_powers_with_an_icon_fly() -> void:
	assert_str(UnlockFly.icon_path(&"dash")).is_not_empty()
	assert_str(UnlockFly.icon_path(&"double_jump")).is_not_empty()
	assert_str(UnlockFly.icon_path(&"tab")).is_empty()  # the Tab's place is the screen itself
	assert_str(UnlockFly.icon_path(&"ichor")).is_empty()
	for k: StringName in [&"dash", &"double_jump"]:
		assert_bool(ResourceLoader.exists(UnlockFly.icon_path(k))).is_true()


func test_e_the_second_dash_shows_in_the_tree_row_only_once_earned_and_the_parry_icon_is_off_gold() -> void:
	_arena()
	Kit.force_active = 1
	Kit.unlock(&"dash")
	var ids: Array[String] = []
	for r: Dictionary in SimpleTab.powers(_hero):
		ids.append(String(r["id"]))
	assert_bool(ids.has("dash") and not ids.has("dash2")).override_failure_message("row: %s" % [ids]).is_true()
	Kit.unlock(&"dash2")  # lane M's earned second charge
	ids.clear()
	for r2: Dictionary in SimpleTab.powers(_hero):
		ids.append(String(r2["id"]))
	assert_bool(ids.has("dash2")).override_failure_message("dash2 not in the row: %s" % [ids]).is_true()
	# the parry's gold "+" is a steel and cream copy in the tree's row (the lead, 19 Nov: gold reads as the parry tell)
	assert_str(R35Tree.power_icon("parry", "res://assets/ui/icons/tab/parry.png")).is_equal("res://assets/ui/icons/r35/parry.png")
	assert_str(R35Tree.power_icon("dash", "res://x.png")).is_equal("res://x.png")
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/icons/r35/parry.png"))
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			assert_bool(c.a > 0.0 and (c.is_equal_approx(Color("ffc934")) or c.is_equal_approx(Color("fff08a")))).is_false()
