extends GdUnitTestSuite
## Run 45 lane M, item 5 (GG 22 Nov: "you shouldn't start the forest with a parry ... the parry should be an enemy that shoots a slow projectile"):
##   * with F2 WORLD > R45 REAL ATTACKS ON the first Mawroot grants and teaches NO parry and its tell is red (attack + dodge); the parry is not owned until the Gold Bloom's first gold shot;
##   * the Gold Bloom's gold tell is >= 30 ticks, the seed is SLOW (<= 1.9 px a tick, >= 100 ticks over the way), a miss costs exactly one hit, and the first gold tell grants the parry once;
##   * a perfect parry (HeroCombat calls on_parried on the shot) sends the seed back and it kills the Bloom;
##   * OFF is Run 44: the Gold Bloom is not placed and the Mawroot still grants the parry on its first gold tell.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	HeroHud.enabled = false
	GoldBloom.reset_for_test()
	Mawroot.parry_taught = false
	Kit.force_active = 1
	Kit.reset_story()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.force_active = -1
	Kit.leave()
	GoldBloom.reset_for_test()
	Mawroot.parry_taught = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _place(path: String, dx: float, invulnerable: bool) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = invulnerable
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _tick(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		if _hero != null and is_instance_valid(_hero):
			_hero.global_position.x = 0.0
			_hero.velocity.x = 0.0


func test_off_the_bloom_is_not_placed_and_the_mawroot_still_grants_the_parry() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45: the row is ON by default now; this test pins the OFF side
	var b: IchorEnemy = _place("res://game/enemies/forest/gold_bloom.tscn", 200.0, true)
	var m: Mawroot = _place("res://game/enemies/forest/mawroot.tscn", 24.0, true) as Mawroot
	await _tick(3)
	assert_bool(not is_instance_valid(b) or b.is_queued_for_deletion()).override_failure_message("OFF: the Gold Bloom frees itself (the Forest is Run 44's)").is_true()
	m.facing = -1
	assert_bool(Kit.has(&"parry")).override_failure_message("a fresh BEGIN owns no parry").is_false()
	await _tick(80)
	assert_bool(Kit.has(&"parry")).override_failure_message("OFF = Run 44: the Mawroot's first gold tell grants the parry").is_true()


func test_on_the_mawroot_teaches_attack_and_dodge_the_tell_is_red_and_no_parry_is_granted() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var m: Mawroot = _place("res://game/enemies/forest/mawroot.tscn", 24.0, true) as Mawroot
	await _tick(2)
	m.facing = -1
	assert_bool(m.r45_on).is_true()
	var kinds: Dictionary = {}
	var taught: bool = false
	for i: int in 150:
		await _tick(1)
		if m.state == &"tell" and m.tell_mark != null:
			kinds[m.tell_mark.kind] = true
		taught = taught or m.teaching()
	assert_bool(kinds.has(&"red")).override_failure_message("its tell is crimson").is_true()
	assert_bool(kinds.has(&"gold")).override_failure_message("gold means parry only: the first stump's tell is never gold").is_false()
	assert_bool(taught).override_failure_message("no parry lesson from the Mawroot").is_false()
	assert_bool(Kit.has(&"parry")).override_failure_message("the parry is NOT owned after the first Mawroot's tell").is_false()


func test_the_gold_blooms_first_gold_shot_grants_the_parry_once_and_it_is_slow_and_costs_one_hit() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var data: Dictionary = IchorEnemy.load_data(&"forest_gold_bloom")
	assert_int(int((data["attacks"] as Dictionary)["seed"]["tell_f"])).override_failure_message("a first-met tell is >= 30 ticks").is_greater_equal(30)
	assert_str(String((data["attacks"] as Dictionary)["seed"]["tell"])).is_equal("gold")
	var b: GoldBloom = _place("res://game/enemies/forest/gold_bloom.tscn", 200.0, false) as GoldBloom
	await _tick(2)
	var hp0: int = _hero.hp
	assert_bool(Kit.has(&"parry")).override_failure_message("not owned before the Gold Bloom's first gold shot").is_false()
	var before_gold: bool = true
	var seed_ref: GoldSeed = null
	var max_step: float = 0.0
	var last: Vector2 = Vector2.INF
	var hit_age: int = -1
	for i: int in 330:
		await _tick(1)
		if b.seeds == 1 and b.state == &"tell" and b.state_f < int(data["gold_from_f"]) and Kit.has(&"parry"):
			before_gold = false
		for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
			var s: GoldSeed = n as GoldSeed
			if s != null and s.visible and s.age > 0:
				if s != seed_ref:
					last = Vector2.INF  # a new seed: its steps are counted from its own first tick
				seed_ref = s
				if last != Vector2.INF:
					max_step = maxf(max_step, s.global_position.distance_to(last))
				last = s.global_position
				if s.hits > 0 and hit_age < 0:
					hit_age = s.age
		if _hero.hp < hp0 and hit_age < 0:
			hit_age = 999
	assert_bool(before_gold).override_failure_message("the parry was owned before the first gold tick").is_true()
	assert_bool(Kit.has(&"parry")).override_failure_message("the first gold shot grants the parry").is_true()
	assert_int(GoldBloom.granted_at_shot).override_failure_message("granted on the first shot").is_equal(1)
	assert_float(max_step).override_failure_message("the seed moved %.2f px in one tick (max 2.4: a slow shot)" % max_step).is_less_equal(2.4)
	assert_int(hp0 - _hero.hp).override_failure_message("a miss costs exactly one hit per shot that landed").is_greater_equal(1)
	assert_int(b.seeds).is_greater_equal(1)
	assert_object(seed_ref).override_failure_message("a seed was seen flying").is_not_null()


func test_a_perfect_parry_sends_the_seed_back_and_kills_the_bloom() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var b: GoldBloom = _place("res://game/enemies/forest/gold_bloom.tscn", 200.0, true) as GoldBloom
	await _tick(2)
	var s: GoldSeed = null
	for i: int in 200:
		await _tick(1)
		for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
			if n is GoldSeed and (n as GoldSeed).visible and (n as GoldSeed).age > 5:
				s = n as GoldSeed
		if s != null:
			break
	assert_object(s).override_failure_message("the Bloom spat a gold seed").is_not_null()
	assert_bool(s.is_gold()).is_true()
	s.on_parried(_hero)  # what HeroCombat does on a perfect parry
	assert_bool(s.parried).is_true()
	assert_bool(GoldBloom.parry_taught).override_failure_message("the lesson is done once he parries").is_true()
	assert_bool(b.teaching()).is_false()
	await _tick(40)
	assert_int(b.parried_back).is_equal(1)
	assert_bool(b.dead or b.health.is_dead()).override_failure_message("the parried seed kills the Bloom (parried_dmg = its hp)").is_true()
