extends GdUnitTestSuite
## Run 16 B (GG: "a brief animation when firing the hook"): on Events.hook_fired his arm is flung out along the throw for 10 ticks (standing,
## running or in the air; aimed with the hook), then he is back in his own drawing. The grapple emits the signal when the hook leaves.

var _hero: Hero
var _fired: int = 0


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_fired = 0
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.test_mode = true


func after_test() -> void:
	if Events.hook_fired.is_connected(_count):
		Events.hook_fired.disconnect(_count)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _count(_pos: Vector2, _dir: Vector2) -> void:
	_fired += 1


func _v() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _frames(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func test_a_throw_on_the_ground_shows_the_arm_out_then_hands_back() -> void:
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	await _frames(6)
	Events.hook_fired.emit(_hero.global_position + Vector2(10.0, -28.0), Vector2.RIGHT)
	await _frames(2)
	assert_str(String(_v().hook_throw_clip())).is_equal("magic_cast_r")
	assert_str(String(_v().sprite.animation)).is_equal("magic_cast_r")
	assert_int(_v().sprite.frame).is_less_equal(2)  # the wind-up: the hand is still back on the first ticks
	await _frames(4)
	assert_int(_v().sprite.frame).is_between(2, 5)  # the arm is out
	await _frames(5)
	assert_int(_v().sprite.frame).is_equal(6)  # the recoil: the arm bends back in
	await _frames(6)
	assert_str(String(_v().hook_throw_clip())).is_equal("")
	assert_bool(String(_v().sprite.animation).begins_with("magic_cast")).is_false()


func test_the_throw_follows_the_aim_and_has_its_own_drawing_in_the_air() -> void:
	await _frames(6)
	Events.hook_fired.emit(_hero.global_position + Vector2(10.0, -28.0), Vector2(0.7, -0.7).normalized())
	await _frames(2)
	assert_str(String(_v().hook_throw_clip())).is_equal("magic_cast_r_upfwd")
	await _frames(HeroPLVisual.HOOK_THROW_TICKS + 3)
	_hero.global_position.y -= 70.0
	_hero.velocity = Vector2(0.0, -200.0)
	await _frames(2)
	assert_bool(_hero.is_on_floor()).is_false()
	Events.hook_fired.emit(_hero.global_position + Vector2(10.0, -28.0), Vector2.RIGHT)
	await _frames(2)
	assert_str(String(_v().hook_throw_clip())).is_equal("magic_cast_r_air")
	assert_str(String(_v().sprite.animation)).is_equal("magic_cast_r_air")


func test_the_switch_and_a_far_hook_leave_him_alone() -> void:
	await _frames(6)
	Events.hook_fired.emit(_hero.global_position + Vector2(600.0, 0.0), Vector2.RIGHT)  # someone else's hook
	await _frames(2)
	assert_str(String(_v().hook_throw_clip())).is_equal("")
	F2Tunables.set_value(HeroPLVisual.HOOK_ROW, false)
	Events.hook_fired.emit(_hero.global_position + Vector2(10.0, -28.0), Vector2.RIGHT)
	await _frames(2)
	assert_str(String(_v().hook_throw_clip())).is_equal("")
	assert_bool(String(_v().sprite.animation).begins_with("magic_cast")).is_false()


func test_the_grapple_emits_the_signal_when_the_hook_leaves() -> void:
	await _frames(6)
	Events.hook_fired.connect(_count)
	_hero.grapple.call(&"_throw")
	assert_int(_fired).is_equal(1)
	await _frames(2)
	assert_bool(String(_v().hook_throw_clip()).begins_with("magic_cast_r")).is_true()
