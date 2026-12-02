extends GdUnitTestSuite
## Run 12 C5 (GG shot 5: "a huge spike from a down-air that barely touches the ground makes no sense"): the earth spike is a slam FROM HEIGHT.
## A sword down-air started 24 px over the floor lands with no spike (and stays fast); one started 120 px up roots the spike as before.
## F2 FEEL > SPIKE ONLY FROM HEIGHT OFF = the low dive spikes too (Run 05).

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.FINISHERS, true)
	HeroHud.enabled = false
	Finisher.log.clear()


func after_test() -> void:
	for a: StringName in [&"move_down", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _dive_from(drop: float) -> int:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - drop), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.velocity = Vector2.ZERO
	Finisher.log.clear()
	await _wait(1)
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	for i: int in 80:
		await _wait(1)
	Input.action_release(&"move_down")
	var n: int = 0
	for e: Dictionary in Finisher.log:
		if e["kind"] == &"slam":
			n += 1
	MoveKit.drop(_hero)
	_hero = null
	await _wait(2)
	return n


func test_a_low_down_air_never_spikes_a_high_dive_does() -> void:
	var low: int = await _dive_from(24.0)
	var high: int = await _dive_from(120.0)
	print("r12c slam: dive from 24 px -> %d spikes, from 120 px -> %d spikes (min drop %d px)" % [low, high, int(HeroCombat.SLAM_MIN_DROP_PX)])
	assert_int(low).is_equal(0)
	assert_int(high).is_equal(1)


func test_off_row_spikes_the_low_dive_too() -> void:
	F2Tunables.set_value(&"r12c_slam_high", false)
	var low: int = await _dive_from(24.0)
	assert_int(low).is_equal(1)
