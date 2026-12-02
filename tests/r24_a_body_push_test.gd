extends GdUnitTestSuite
## Run 24 lane A, leftover fix 4 (the playthrough's 2nd pass: the Loft probe saw him popped 8-12 px in one tick when an enemy body ended up
## on him, a Duelist spawning 14 px away, a shove in a crowd). The push out of an enemy body is spread over ticks: never more than his own
## motion + Hero.BODY_PUSH_MAX_PX in one tick; he still ends up out of the body (no walking through enemies).

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_an_enemy_on_him_never_pops_him() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.invulnerable = true
	for _i: int in 6:
		await get_tree().physics_frame
	var e: Node2D = (load("res://game/enemies/ox_carrier/ox_carrier.tscn") as PackedScene).instantiate() as Node2D
	e.position = _hero.global_position + Vector2(6.0, 0.0)  # it lands right on him (a spawn, a shove)
	_hero.get_parent().add_child(e)
	var worst: float = 0.0
	var x0: float = _hero.global_position.x
	var prev: Vector2 = _hero.global_position
	for _i: int in 40:
		await get_tree().physics_frame
		worst = maxf(worst, (_hero.global_position - prev).length())
		prev = _hero.global_position
	var apart: float = absf(_hero.global_position.x - e.global_position.x)
	print("R24A body push: the worst one-tick move %.1f px, moved %.1f px in all, apart %.1f px" % [worst, _hero.global_position.x - x0, apart])
	assert_float(worst).override_failure_message("popped %.1f px in a tick" % worst).is_less_equal(4.5)  # BODY_PUSH_MAX_PX 3 + his own floor-stick motion + whole-pixel rounding (was 27.6)
	assert_float(apart).override_failure_message("still inside the enemy's body").is_greater(12.0)
