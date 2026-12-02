extends GdUnitTestSuite
## Run 16 lane D: the Thrall Lancer, the landing room's second small enemy (it teaches dodging next to the Thrall that teaches parry).

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()  # Run 55 lane A: this suite proves Run 16's lancer clips (coil / lunge); R55 ENEMY ANIM (ON by default since Build 1) gave it _r55 twins in head 7 (held since 03:50, tools/r55a/held/): pinned OFF here so a returning twin cannot turn this red
	for r55_id: StringName in [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]:
		F2Tunables.set_value(r55_id, false)


func after_test() -> void:
	if _room != null and is_instance_valid(_room):
		_room.queue_free()
	_room = null
	Input.action_release(&"jump")
	F2Tunables.end_test()


func _lancer(hero: Hero, dx: float) -> ThrallLancer:
	var t: ThrallLancer = (load("res://game/enemies/thrall_lancer/thrall_lancer.tscn") as PackedScene).instantiate() as ThrallLancer
	t.position = Vector2(hero.position.x + dx, MoveKit.FLOOR_Y)
	hero.get_parent().add_child(t)
	return t


func test_its_tell_is_a_body_wind_up_of_30_ticks_or_more_in_red_never_gold() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"thrall_lancer")
	var a: Dictionary = (d["attacks"] as Dictionary)["lunge"]
	assert_str(String(a["tell"])).is_equal("red")  # red = dodge: HitInfo.parryable is false
	assert_int(int(a["tell_f"])).is_greater_equal(30)
	assert_str(String(a["clip_tell"])).is_equal("coil")  # the wind-up is drawings of its body, not a mark
	assert_int(int(a["recover_f"])).is_greater_equal(40)  # the open recovery
	var art: EnemyArt = EnemyArt.get_for(&"thrall_lancer", Color.WHITE)
	assert_bool(art.ok).is_true()
	assert_int(art.frame_count(&"coil")).is_equal(5)
	assert_int(art.frame_count(&"lunge")).is_equal(9)
	# no gold pixel on its sheet (gold means parry only)
	var img: Image = (load("res://assets/enemies/thrall_lancer/thrall_lancer.png") as Texture2D).get_image()
	var gold: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var p: Color = img.get_pixel(x, y)
			if p.a > 0.5 and (p.is_equal_approx(Color("ffc934")) or p.is_equal_approx(Color("e08a14")) or p.is_equal_approx(Color("fff08a")) or p.is_equal_approx(Color("b08d57"))):
				gold += 1
	assert_int(gold).is_equal(0)


func test_it_coils_then_lunges_and_a_hero_who_stands_still_is_hit_and_cannot_parry_it() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_room = hero.get_parent()
	var t: ThrallLancer = _lancer(hero, 96.0)
	var hp0: int = hero.hp
	var tell_ticks: int = 0
	var saw_coil: bool = false
	for _i: int in 140:
		await get_tree().physics_frame
		if t.state == &"tell":
			tell_ticks += 1
			saw_coil = saw_coil or t.clip == &"coil"
		if t.state == &"recover":
			break
	assert_bool(saw_coil).is_true()
	assert_int(tell_ticks).is_greater_equal(30)
	assert_int(t.lunges).is_equal(1)
	assert_float(absf(t.global_position.x - t.lunge_from_x)).is_greater(60.0)  # it travels: a lunge, not a poke
	assert_int(hero.hp).override_failure_message("a hero who stands still in front of the lunge is hit").is_less(hp0)
	assert_int(t.parried_count).is_equal(0)
	# the open recovery: it stands in the lunge and does nothing for 40 ticks or more
	var open: int = 0
	while t.state == &"recover" and open < 200:
		open += 1
		await get_tree().physics_frame
	assert_int(open).is_greater_equal(40)
	MoveKit.drop(hero)
	_room = null


func test_a_jump_clears_the_lunge() -> void:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y))
	_room = hero.get_parent()
	var t: ThrallLancer = _lancer(hero, 96.0)
	var hp0: int = hero.hp
	var jumped: bool = false
	for _i: int in 160:
		await get_tree().physics_frame
		if not jumped and t.state == &"tell" and t.state_f >= 30:
			Input.action_press(&"jump")
			jumped = true
		if t.state == &"recover" and t.state_f > 20:
			break
	Input.action_release(&"jump")
	assert_bool(jumped).is_true()
	assert_int(t.lunges).is_equal(1)
	assert_int(hero.hp).override_failure_message("a jump late in the coil clears the low blade").is_equal(hp0)
	MoveKit.drop(hero)
	_room = null


func test_the_landing_room_brings_it_in_after_the_first_thrall_and_only_while_the_switch_is_on() -> void:
	var scene: PackedScene = load("res://rooms/showcase/landing.tscn") as PackedScene
	_room = scene.instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_bool(F2Tunables.has(&"r16d_lancer")).is_true()
	var hero: Hero = _room.get("hero") as Hero
	for _i: int in 40:
		await get_tree().physics_frame
	assert_bool(bool(_room.get("lancer_met"))).is_false()  # not before the first Thrall
	_room.set("wave", 1)  # the first wave is out and (nothing spawned here) down
	for _i: int in 3:
		await get_tree().physics_frame
	assert_bool(bool(_room.get("lancer_met"))).is_equal(bool(F2Tunables.get_b(&"r16d_lancer", true)))
	if bool(_room.get("lancer_met")):
		var l: IchorEnemy = _room.get("lancer") as IchorEnemy
		assert_object(l).is_not_null()
		assert_bool(l is ThrallLancer).is_true()
		assert_float(l.global_position.x - hero.global_position.x).is_greater(100.0)
		assert_float(l.global_position.x).is_less(600.0)
		assert_bool(bool(_room.get("exit_open"))).is_false()
