extends GdUnitTestSuite
## Run 28 lane F: the Logroller (game/enemies/forest/logroller.gd + rolling_log.gd), the Forest's JUMP / DASH teacher.
##   * the heave is a >= 30-tick red tell (dodge, never parryable); the log rolls along the floor at <= the hero's speed + 1 px/tick;
##   * the log is 20 px tall: a jump clears it; standing in its path costs 1 hit (once a roll);
##   * empty-handed he takes x2; a finisher-class blow during the heave drops the log on him (a 70-tick stagger);
##   * a punish window >= 30 ticks: he walks back to the log at 22 px/s.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/forest/logroller.tscn"

var _hero: Hero
var _l: Logroller


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if n is RollingLog:
			n.free()
	if is_instance_valid(_l):
		_l.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_l = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(gap: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_l = (load(SCENE) as PackedScene).instantiate() as Logroller
	_l.position = Vector2(gap, FLOOR_Y)
	_hero.get_parent().add_child(_l)
	await _wait(2)


func test_the_data_a_long_red_tell_and_a_log_a_jump_clears() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"forest_logroller")
	var heave: Dictionary = (d["attacks"] as Dictionary)["heave"] as Dictionary
	assert_int(int(heave["tell_f"])).is_greater_equal(30)
	assert_str(String(heave["tell"])).is_equal("red")
	assert_int(RollingLog.H).is_less_equal(24)  # a normal jump clears it by a body
	assert_float(float(d["log_speed_px_f"])).is_less_equal(4.5)
	assert_float(float(d["empty_dmg_mult"])).is_equal(2.0)


func test_he_heaves_the_log_rolls_and_hits_a_hero_standing_in_its_path() -> void:
	await _setup(150.0)
	var hp0: int = _hero.hp
	var tell_ticks: int = 0
	for i: int in 200:
		await _wait(1)
		if _l.state == &"tell" and _l.atk_id == &"heave":
			tell_ticks += 1
		if _hero.hp < hp0:
			break
	print("R28F logroller: heave tell %d ticks, throws %d, hero hp %d -> %d, has_log %s" % [tell_ticks, _l.throws, hp0, _hero.hp, str(_l.has_log)])
	assert_int(_l.throws).is_equal(1)
	assert_int(tell_ticks).is_greater_equal(30)
	assert_int(_hero.hp).is_less(hp0)
	assert_bool(_l.has_log).is_false()
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.team = &"hero"
	assert_int(_l._modify_damage(info)).is_equal(6)  # empty-handed: x2


func test_a_heavy_blow_during_the_heave_drops_the_log_on_him() -> void:
	await _setup(150.0)
	for i: int in 120:
		await _wait(1)
		if _l.state == &"tell":
			break
	assert_str(String(_l.state)).is_equal("tell")
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.team = &"hero"
	info.tier = Impact.FINISHER
	_l._modify_damage(info)
	assert_int(_l.drops).is_equal(1)
	assert_str(String(_l.state)).is_equal("stagger")
	assert_bool(_l.has_log).is_false()
	assert_int(_l.throws).is_equal(0)
