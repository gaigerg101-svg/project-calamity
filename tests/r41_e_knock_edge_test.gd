extends GdUnitTestSuite
## Run 41 lane E (rule P12, F2 BOSSES > R41 KNOCK STOPS AT EDGE): a Snow enemy's blow knocks him back only as far as there is ground to land on.
## The arena's ledge: the upper floor ends at x 200, the lower floor is 160 px down. Row ON: a Pilgrim's shove on a hero 10 px from the lip does not carry him over it
## (the knock-back is cut to nothing), a hero with ground behind him is thrown as before (the full knock), a hero in the air is left alone; row OFF: Run 40's knock-back over the lip.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	SnowEnemies.register_f2()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	SnowEnemies.busy_until = 0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _stand(x: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(x, FLOOR_Y), "crisp", true)
	for _i: int in 30:
		await get_tree().physics_frame


func _pilgrim_at(x: float) -> FrozenPilgrim:
	var e: FrozenPilgrim = (load("res://game/enemies/snow/frozen_pilgrim.tscn") as PackedScene).instantiate() as FrozenPilgrim
	e.position = Vector2(x, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	e.facing = 1
	return e


func _hero_hurtbox() -> Hurtbox:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero" and is_instance_valid(_hero) and _hero.is_ancestor_of(hb):
			return hb
	return null


func test_the_knock_is_cut_at_the_lip() -> void:
	await _stand(190.0)
	assert_bool(_hero.is_on_floor()).is_true()
	F2Tunables.set_value(SnowEnemies.KNOCK_ROW, true)
	assert_float(SnowEnemies.edge_knock(_hero, 300.0, 1.0)).override_failure_message("10 px from the lip a 300 px/s knock toward it must be cut to nothing").is_equal(0.0)
	assert_float(SnowEnemies.edge_knock(_hero, -300.0, -1.0)).override_failure_message("away from the lip the knock is whole").is_equal(-300.0)
	F2Tunables.set_value(SnowEnemies.KNOCK_ROW, false)
	assert_float(SnowEnemies.edge_knock(_hero, 300.0, 1.0)).override_failure_message("row OFF = Run 40: the knock is whole").is_equal(300.0)


func test_the_knock_is_shortened_not_deleted_when_some_ground_is_left() -> void:
	await _stand(150.0)  # 50 px of floor ahead: 120 px of knock -> a quarter of it (30 px) lands
	F2Tunables.set_value(SnowEnemies.KNOCK_ROW, true)
	var v: float = SnowEnemies.edge_knock(_hero, 300.0, 1.0)
	assert_float(v).override_failure_message("a knock with 50 px of ground ahead keeps what lands on it, got %.1f" % v).is_between(1.0, 299.0)
	await _stand(-400.0)
	assert_float(SnowEnemies.edge_knock(_hero, 300.0, 1.0)).override_failure_message("ground all round: the knock is whole").is_equal(300.0)


func test_a_hero_in_the_air_is_left_alone() -> void:
	await _stand(190.0)
	F2Tunables.set_value(SnowEnemies.KNOCK_ROW, true)
	_hero.global_position = Vector2(190.0, FLOOR_Y - 60.0)
	_hero.velocity = Vector2(0.0, -200.0)
	await get_tree().physics_frame
	assert_bool(_hero.is_on_floor()).is_false()
	assert_float(SnowEnemies.edge_knock(_hero, 300.0, 1.0)).is_equal(300.0)


func test_a_real_shove_at_the_lip_throws_him_nowhere_with_the_row_on_and_over_it_with_it_off() -> void:
	await _stand(190.0)
	var e: FrozenPilgrim = _pilgrim_at(160.0)
	await get_tree().physics_frame  # the enemy finds its hero on its first physics frame
	await get_tree().physics_frame
	var hb: Hurtbox = _hero_hurtbox()
	assert_object(hb).is_not_null()
	F2Tunables.set_value(SnowEnemies.KNOCK_ROW, true)
	assert_bool(e.strike(hb, 1, &"red", _hero.global_position)).is_true()
	assert_float(absf(_hero.velocity.x)).override_failure_message("row ON: the shove must not throw him over the lip, vx=%.1f" % _hero.velocity.x).is_less(1.0)
	await _stand(190.0)
	e = _pilgrim_at(160.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	hb = _hero_hurtbox()
	F2Tunables.set_value(SnowEnemies.KNOCK_ROW, false)
	assert_bool(e.strike(hb, 1, &"red", _hero.global_position)).is_true()
	assert_float(absf(_hero.velocity.x)).override_failure_message("row OFF = Run 40: the shove throws him toward the lip, vx=%.1f" % _hero.velocity.x).is_greater(50.0)
