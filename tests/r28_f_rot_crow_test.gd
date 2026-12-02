extends GdUnitTestSuite
## Run 28 lane F: the Rot Crow (game/enemies/forest/rot_crow.gd), the Forest's AIR enemy.
##   * a >= 30-tick tell, the line locks 12 ticks before the dive (the crimson shows from the lock);
##   * standing still under it costs a hit; stepping 48 px off the line after the lock is safe (the safe gap);
##   * it crashes and is stuck >= 30 ticks (x2), then flies back to its perch.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/forest/rot_crow.tscn"

var _hero: Hero
var _c: RotCrow


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)  # Run 35 C: this suite pins the Run 28 crow (perch, dive, crash, stuck, home); the vulture is tests/r35_c_crow_test.gd
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_c):
		_c.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_c = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_c = (load(SCENE) as PackedScene).instantiate() as RotCrow
	_c.position = Vector2(60, FLOOR_Y - 96.0)
	_hero.get_parent().add_child(_c)
	_c.cooldown_f = 70  # the hero's arrival grace (his spawn i-frames) runs out first
	await _wait(2)


func test_the_data() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"forest_rot_crow")
	var dive: Dictionary = (d["attacks"] as Dictionary)["dive"] as Dictionary
	assert_int(int(dive["tell_f"])).is_greater_equal(30)
	assert_int(int(dive["tell_f"]) - int(d["lock_f"])).is_greater_equal(10)
	assert_int(int(dive["recover_f"])).is_greater_equal(30)


func test_standing_under_it_is_hit_then_it_is_stuck_then_flies_home() -> void:
	await _setup()
	var hp0: int = _hero.hp
	var stuck_ticks: int = 0
	for i: int in 260:
		await _wait(1)
		if _c.state == &"recover":
			stuck_ticks += 1
	print("R28F crow: dives %d crashes %d, hero hp %d -> %d, stuck %d, home %s at %s" % [_c.dives, _c.crashes, hp0, _hero.hp, stuck_ticks, str(_c.home), str(_c.global_position)])
	assert_int(_c.dives).is_greater_equal(1)
	assert_int(_hero.hp).is_less(hp0)
	assert_int(stuck_ticks).is_greater_equal(30)
	assert_float(_c.global_position.distance_to(_c.home)).is_less(2.5)


func test_stepping_off_the_line_after_the_lock_is_safe() -> void:
	await _setup()
	var hp0: int = _hero.hp
	for i: int in 120:
		await _wait(1)
		if _c.state == &"tell" and _c.state_f >= int(_c.data.get("lock_f", 26)) + 1:
			break
	_hero.global_position.x -= 48.0  # two or three steps off the line
	for i: int in 80:
		await _wait(1)
	print("R28F crow: stepped off, hero hp %d -> %d, crashes %d" % [hp0, _hero.hp, _c.crashes])
	assert_int(_hero.hp).is_equal(hp0)
	assert_int(_c.crashes).is_equal(1)
