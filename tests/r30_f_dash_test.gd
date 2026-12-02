extends GdUnitTestSuite
## Run 30 F (GG note 10): F2 FX > R30 OPAL DASH (ON): a dash leaves SOLID copies of his own drawing (never dithered), each one flat colour of
## the opal cycle (silver-white, cyan, violet, rose) in turn; OFF = Run 29's streak alone. And the dash (with its trail) is not his before
## Kit's dash in a story run with nothing, and is after.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	DashLook.opal_spawned = 0


func after_test() -> void:
	for a: StringName in [&"dash", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.force_active = -1
	Kit.leave()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _new_hero() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")
	await _wait(20)


func _dash() -> Array[Color]:
	var inks: Array[Color] = []
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	for i: int in 12:
		if i == 2:
			Input.action_release(&"dash")
		await get_tree().physics_frame
		for g: Sprite2D in _hero.trail.images:
			if is_instance_valid(g) and g.has_meta(&"solid"):
				var mat: ShaderMaterial = g.material as ShaderMaterial
				assert_float(float(mat.get_shader_parameter(&"fade"))).override_failure_message("never dithered").is_equal(0.0)
				var c: Color = mat.get_shader_parameter(&"ink") as Color
				if inks.is_empty() or not inks[inks.size() - 1].is_equal_approx(c):
					inks.append(c)
	Input.action_release(&"move_right")
	return inks


func test_the_opal_trail_is_solid_and_cycles() -> void:
	await _new_hero()
	var inks: Array[Color] = await _dash()
	assert_int(DashLook.opal_spawned).is_greater_equal(3)
	assert_bool(inks.size() >= 2).override_failure_message("more than one opal colour: %s" % [inks]).is_true()
	for c: Color in inks:
		var known: bool = false
		for o: Color in DashLook.OPAL:
			known = known or o.is_equal_approx(c) or o.darkened(0.3).is_equal_approx(c)
		assert_bool(known).override_failure_message("an opal colour, never the old purple: %s" % c).is_true()


func test_off_is_run_29() -> void:
	F2Tunables.set_value(DashLook.OPAL_ROW, false)
	await _new_hero()
	await _dash()
	assert_int(DashLook.opal_spawned).is_equal(0)


func test_no_dash_before_kit_gives_it() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	await _new_hero()
	var x0: float = _hero.global_position.x
	Input.action_press(&"dash")
	await _wait(3)
	Input.action_release(&"dash")
	await _wait(6)
	assert_bool(_hero.state == &"dash").is_false()
	assert_int(DashLook.opal_spawned).override_failure_message("no trail before the dash is his").is_equal(0)
	Kit.unlock(&"dash")
	await _dash()
	assert_int(DashLook.opal_spawned).override_failure_message("the trail comes with the dash").is_greater_equal(3)
	assert_float(_hero.global_position.x).is_greater(x0)
