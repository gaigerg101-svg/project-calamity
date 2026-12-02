extends GdUnitTestSuite
## Run 28 lane F: the Hanging Husk (game/enemies/forest/hanging_husk.gd).
##   * a >= 30-tick tell (the crimson drip only from tick 24); it drops only when he is within 30 px under it;
##   * standing under it costs 2; stepping 40 px out after the drip shows is safe (the safe gap);
##   * it lies burst >= 30 ticks taking x2.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/forest/hanging_husk.tscn"

var _hero: Hero
var _h: HangingHusk


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_h):
		_h.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_h = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(dx: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_h = (load(SCENE) as PackedScene).instantiate() as HangingHusk
	_h.position = Vector2(dx, FLOOR_Y - 70.0)
	_hero.get_parent().add_child(_h)
	_h.cooldown_f = 70  # his arrival grace runs out first
	await _wait(2)


func test_the_data() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"forest_hanging_husk")
	var drop: Dictionary = (d["attacks"] as Dictionary)["drop"] as Dictionary
	assert_int(int(drop["tell_f"])).is_greater_equal(30)
	assert_int(int(drop["recover_f"])).is_greater_equal(30)
	assert_int(int(d["trigger_px"])).is_less_equal(32)


func test_under_it_he_is_hit_then_it_lies_burst() -> void:
	await _setup(6.0)
	var hp0: int = _hero.hp
	var burst: int = 0
	for i: int in 200:
		await _wait(1)
		if _h.state == &"recover":
			burst += 1
	print("R28F husk under: drops %d landings %d, hero hp %d -> %d, burst %d" % [_h.drops, _h.landings, hp0, _hero.hp, burst])
	assert_int(_h.drops).is_equal(1)
	assert_int(_hero.hp).is_less(hp0)
	assert_int(burst).is_greater_equal(30)


func test_stepping_out_after_the_drip_is_safe_and_far_it_never_drops() -> void:
	await _setup(6.0)
	var hp0: int = _hero.hp
	for i: int in 140:
		await _wait(1)
		if _h.state == &"tell" and _h.state_f >= int(_h.data.get("drip_from_f", 24)):
			break
	_hero.global_position.x -= 40.0
	for i: int in 80:
		await _wait(1)
	print("R28F husk stepped out: hero hp %d -> %d, landings %d" % [hp0, _hero.hp, _h.landings])
	assert_int(_hero.hp).is_equal(hp0)
	assert_int(_h.landings).is_equal(1)
	_h.free()
	_h = (load(SCENE) as PackedScene).instantiate() as HangingHusk
	_h.position = Vector2(_hero.global_position.x + 60.0, FLOOR_Y - 70.0)
	_hero.get_parent().add_child(_h)
	for i: int in 120:
		await _wait(1)
	assert_int(_h.drops).is_equal(0)
