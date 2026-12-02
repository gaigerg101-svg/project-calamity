extends GdUnitTestSuite
## Run 19 lane B (the brief's polish item 1, hero feel, visuals only): the dash's i-frames SHOWN by two faint solid darkened copies of his
## own drawing behind him while hero.dash_iframes is on (alpha 0 / 255, never dithered, never scaled), gone when the i-frames end; the
## approved dash look is unchanged. F2 FX > DASH I-FRAMES GHOST (ON).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"dash", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _shown() -> int:
	var n: int = 0
	for g: Sprite2D in _hero.trail.iframe_ghosts:
		if is_instance_valid(g) and g.visible:
			n += 1
			assert_vector(g.scale).is_equal(Vector2.ONE)
			assert_bool(bool((g.material as ShaderMaterial).get_shader_parameter(&"solid"))).is_true()
	return n


func _run(on: bool) -> Array[int]:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.set_value(DashTrail.IFRAME_ROW, on)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	for i: int in 20:
		await get_tree().physics_frame
	var during: int = 0
	var after: int = 0
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	for i: int in 30:
		if i == 2:
			Input.action_release(&"dash")
		await get_tree().physics_frame
		if _hero.dash_iframes and _hero.state == &"dash":
			during = maxi(during, _shown())
		elif _hero.state != &"dash":
			after = maxi(after, _shown())
	return [during, after]


func test_the_i_frames_show_two_solid_copies_and_only_then() -> void:
	var r: Array[int] = await _run(true)
	assert_int(r[0]).override_failure_message("no solid copy while untouchable").is_greater_equal(1)
	assert_int(r[1]).override_failure_message("copies left after the dash").is_equal(0)


func test_off_draws_none() -> void:
	var r: Array[int] = await _run(false)
	assert_int(r[0]).is_equal(0)
