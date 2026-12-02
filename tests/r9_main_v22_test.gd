extends GdUnitTestSuite
## Run 09 Step 0 (audit V22, GG's lock "no attack stops or slows him"): a running bolt kept 70% of the run speed for one tick
## (240 -> 180 px/s). Now every arcanum cast keeps run_speed_mult 1.0, and the run speed is the same on every tick of a running cast.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"move_right", &"attack_a", &"attack_b"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_every_arcanum_cast_keeps_full_run_speed_in_the_data() -> void:
	for f: String in DirAccess.get_files_at("res://data/attacks/"):
		if not (f.begins_with("arcanum_") and f.ends_with(".tres")):
			continue
		var d: AttackData = load("res://data/attacks/" + f) as AttackData
		assert_float(d.run_speed_mult).override_failure_message("%s run_speed_mult %.2f" % [f, d.run_speed_mult]).is_equal(1.0)


func test_run_speed_is_the_same_on_every_tick_of_a_running_cast() -> void:
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: pins the plain run behind the SPRINT OFF row
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.combat.set_slot(&"a", &"arcanum")
	_hero.combat.mana = _hero.combat.mana_max
	await _wait(20)
	Input.action_press(&"move_right")
	await _wait(40)
	var before: float = absf(_hero.velocity.x)
	assert_float(before).is_greater(200.0)
	_hero.input.mouse_override = _hero.global_position + Vector2(200.0, -28.0)
	Input.action_press(&"attack_a")
	var speeds: Array[float] = []
	var cast_ticks: int = 0
	for i: int in 34:  # two casts (15 ticks each) while running
		await _wait(1)
		_hero.input.mouse_override = _hero.global_position + Vector2(200.0, -28.0)
		speeds.append(absf(_hero.velocity.x))
		if _hero.combat.runner.running:
			cast_ticks += 1
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	assert_int(cast_ticks).is_greater(20)
	assert_int(_hero.combat.shots).is_greater_equal(2)
	for i: int in speeds.size():
		assert_float(speeds[i]).override_failure_message("tick %d of the running cast: %.1f px/s, before %.1f (speeds %s)" % [i, speeds[i], before, str(speeds)]).is_equal_approx(before, 0.5)
	print("R9 V22 running cast speeds: before %.1f, min %.1f, max %.1f px/s over %d ticks" % [before, speeds.min(), speeds.max(), speeds.size()])
