extends GdUnitTestSuite
## Run 55 lane D, RULES R5 (BUGS_D row D1, Run 54's open Q3 / seed row 3): a knock stops at an edge outside the Snow too. The hero stands 18 px from a
## ledge's lip (MoveKit.arena ledge: the upper floor ends at x 200, the lower one 160 px below); a Wasteland Trooper's lunge blow and a Grenadier's glob
## hit him from the left, toward the lip.
##   OFF (Run 54): he is thrown off the ledge (lands on the lower floor).  ON (F2 WORLD > R55 ATTACK SETS): he stays on the ledge (the same hit, the same damage).
## RULES R6: the icicle is a hazard: ON it never takes his last heart and its knock stops at the lip; OFF (Run 54) it can.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const LIP_X: float = 200.0

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	R54Scope.force = -1
	R55Scope.force = -1
	R55AttackSets.clear()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	for s: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		s.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R54Scope.force = -1
	R55Scope.force = -1
	R55AttackSets.clear()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _setup(on: bool, from_lip: float = 18.0) -> void:
	F2Tunables.set_value(F2Tunables.R55_ATTACK_SETS, on)
	R54Scope.force = 2
	R55Scope.force = 2
	_hero = MoveKit.arena(get_tree(), Vector2(LIP_X - from_lip, FLOOR_Y), "crisp", true)
	await _wait(6)
	_hero.max_hp = 9
	_hero.hp = 9
	_hero.facing = -1


## Where he ends up 70 ticks after the blow: true = still on the upper ledge.
func _on_ledge() -> bool:
	for _i: int in 70:
		await _wait(1)
	return _hero.global_position.y <= FLOOR_Y + 4.0 and _hero.global_position.x <= LIP_X + 8.0


func _trooper_blow() -> int:
	var e: IchorEnemy = (load("res://game/enemies/wasteland/trooper.tscn") as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(LIP_X - 60.0, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	await _wait(3)
	e.cooldown_f = 100000
	e.facing = 1
	e.atk = e.attack_data(&"lunge")
	var hp0: int = _hero.hp
	e.strike(_hero.combat.hurtbox, 1, &"red", _hero.global_position + Vector2(0.0, -20.0))
	return hp0 - _hero.hp


func _glob_hit() -> int:
	var hp0: int = _hero.hp
	AcidGlob.spawn(get_tree(), null, _hero.global_position + Vector2(-50.0, -22.0), Vector2(5.0, 0.0), 0.0)
	for _i: int in 20:
		await _wait(1)
		if _hero.hp < hp0:
			break
	return hp0 - _hero.hp


func test_off_a_trooper_blow_throws_him_off_the_ledge() -> void:
	await _setup(false)
	var d: int = await _trooper_blow()
	assert_int(d).is_equal(1)
	assert_bool(await _on_ledge()).override_failure_message("OFF (Run 54): the blow carries him off the lip (%s)" % _hero.global_position).is_false()


func test_on_a_trooper_blow_stops_at_the_edge() -> void:
	await _setup(true)
	var d: int = await _trooper_blow()
	assert_int(d).override_failure_message("the same damage").is_equal(1)
	assert_bool(await _on_ledge()).override_failure_message("ON: he stays on his ledge (%s)" % _hero.global_position).is_true()


func test_off_a_glob_throws_him_off_and_on_it_does_not() -> void:
	await _setup(false, 4.0)  # a glob pushes less (140 px/s): he stands 4 px from the lip
	var d0: int = await _glob_hit()
	assert_int(d0).override_failure_message("the glob hits").is_equal(1)
	var off_ledge: bool = await _on_ledge()
	MoveKit.drop(_hero)
	_hero = null
	await _wait(2)
	await _setup(true, 4.0)
	var d1: int = await _glob_hit()
	assert_int(d1).override_failure_message("the glob hits ON too").is_equal(1)
	var on_ledge: bool = await _on_ledge()
	assert_bool(off_ledge).override_failure_message("OFF: the glob knocks him off").is_false()
	assert_bool(on_ledge).override_failure_message("ON: the glob's knock stops at the lip (%s)" % _hero.global_position).is_true()


func test_the_icicle_never_takes_the_last_heart_on() -> void:
	await _setup(true)
	_hero.hp = 1
	R55AttackSets.icicle_hit(_hero, _hero.global_position + Vector2(-2.0, -40.0))
	await _wait(2)
	assert_int(_hero.hp).override_failure_message("ON: a hazard leaves him his last heart").is_greater_equal(1)
	_hero.hp = 5
	await _wait(80)
	var hp0: int = _hero.hp
	R55AttackSets.icicle_hit(_hero, _hero.global_position + Vector2(-2.0, -40.0))
	assert_int(hp0 - _hero.hp).override_failure_message("one heart").is_equal(1)
	assert_bool(await _on_ledge()).override_failure_message("ON: the icicle's knock stops at the lip").is_true()
