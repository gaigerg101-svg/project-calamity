extends GdUnitTestSuite
## Run 10 lane B, for lane C's MOVE skill REEL IN (SkillNodes mod grapple_pull): with the skill the hook latches a light body (a lab dummy)
## and drags it toward the hero (48 px over about 8 ticks, never a teleport); the hero is not pulled, moved back or stopped. Without the
## skill the hook passes the dummy and nothing is reeled.

var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	SkillNodes.forced_mods.clear()


func after_test() -> void:
	Input.action_release(&"grapple")
	SkillNodes.forced_mods.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.relics.set_on(&"line", true)
	_dummy = StrawDummy.new()
	_hero.get_parent().add_child(_dummy)
	_dummy.global_position = Vector2(120.0, MoveKit.FLOOR_Y)
	for i: int in 4:
		await get_tree().physics_frame
	_hero.grapple.aim_point = _dummy.global_position + Vector2(0.0, -20.0)


func _throw_and_watch(ticks: int) -> Array[float]:
	var xs: Array[float] = []
	Input.action_press(&"grapple")
	await get_tree().physics_frame
	Input.action_release(&"grapple")
	for i: int in ticks:
		await get_tree().physics_frame
		xs.append(_dummy.global_position.x)
	return xs


func test_reel_in_drags_a_light_body_toward_him() -> void:
	SkillNodes.forced_mods[&"grapple_pull"] = true
	await _setup()
	var x0: float = _dummy.global_position.x
	var hx0: float = _hero.global_position.x
	var xs: Array[float] = await _throw_and_watch(20)
	var biggest: float = 0.0
	for i: int in range(1, xs.size()):
		biggest = maxf(biggest, absf(xs[i] - xs[i - 1]))
	print("R10B reel: dummy %.0f -> %.0f px, biggest step %.1f px, hero moved %.1f px" % [x0, xs.back(), biggest, _hero.global_position.x - hx0])
	assert_int(_hero.grapple.reels).is_equal(1)
	assert_float(x0 - float(xs.back())).is_equal_approx(Grapple.REEL_PX, 1.0)
	assert_float(biggest).override_failure_message("not a teleport").is_less_equal(Grapple.REEL_PX / float(Grapple.REEL_F) + 0.5)
	assert_int(_hero.grapple.latches).override_failure_message("the hero is not pulled").is_equal(0)
	assert_float(absf(_hero.global_position.x - hx0)).is_less(1.0)


func test_without_the_skill_the_hook_ignores_bodies() -> void:
	await _setup()
	var x0: float = _dummy.global_position.x
	await _throw_and_watch(20)
	assert_int(_hero.grapple.reels).is_equal(0)
	assert_float(_dummy.global_position.x).is_equal(x0)
