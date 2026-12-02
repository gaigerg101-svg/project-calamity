extends GdUnitTestSuite
## Run 56 lane A, BUGS_A A1 (= the lead's BUGS L1; the lead's slow walk at 15:46: 491 x "Invalid type in function 'hit_hero' in base 'GDScript'. The
## Object-derived class of argument 3 (previously freed) is not a subclass of the expected argument class." in the Forest's first meetings): a hazard
## whose thrower is killed while it is live handed ForestHazards.hit_hero a FREED owner, so its tick aborted every frame (no hit, a SCRIPT ERROR a tick).
## Run 55's rule for a hazard whose thrower died (tests/r55_d_glob_owner_test.gd, rimefang_hazards.gd, prayer_bell.gd): it goes on and still works, with
## no owner (attacker = null); a parried shot whose thrower died flies back to where it was thrown from and ends. A defect fix: not behind a row.
## Kinds: the Mawroot's root row (RootSpikes), the Gold Bloom's seed (GoldSeed, hit + parried), the Lantern Bloom's / serpent's WarnedShot, the
## Sapheart's Spore, Spike and Pod (parried) (game/bosses/forest/forest_hazards.gd; its Lance, Seedling and Bud take the same one-line guard).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"forest_hazard"):
		if is_instance_valid(n):
			n.free()
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


## The hero at x 0 on the floor, and a thrower beside him that the test kills.
func _setup() -> Node2D:
	_hero = MoveKit.arena(get_tree(), Vector2(0.0, FLOOR_Y), "crisp")
	var thrower: Node2D = Node2D.new()
	thrower.name = "Thrower"
	thrower.position = Vector2(-120.0, FLOOR_Y)
	_hero.get_parent().add_child(thrower)
	_made.append(thrower)
	return thrower


func _hold(ticks: int, at: Vector2 = Vector2(0.0, FLOOR_Y)) -> void:
	for _i: int in ticks:
		await get_tree().physics_frame
		if is_instance_valid(_hero):
			_hero.global_position = at
			_hero.velocity = Vector2.ZERO


func test_the_mawroots_root_row_still_hurts_after_the_stump_died() -> void:
	var thrower: Node2D = _setup()
	var r: RootSpikes = RootSpikes.spawn(_hero.get_parent(), Vector2(-92.0, FLOOR_Y), 1, {"xs": [62, 92, 122, 152], "warn_f": 20, "gap_f": 8, "active_f": 14}, thrower)
	var hp0: int = _hero.hp
	thrower.free()  # killed while its row is live
	await _hold(80)
	assert_int(r.hits if is_instance_valid(r) else -1).override_failure_message("the row's second spike still lands with no stump").is_equal(1)
	assert_int(hp0 - _hero.hp).is_equal(1)


func test_the_gold_blooms_seed_still_hurts_after_the_bloom_died() -> void:
	var thrower: Node2D = _setup()
	var s: GoldSeed = GoldSeed.spawn(_hero.get_parent(), Vector2(-60.0, FLOOR_Y - 20.0), Vector2(0.0, FLOOR_Y - 20.0), 40, 1, thrower, 5)
	var hp0: int = _hero.hp
	thrower.free()
	await _hold(60)
	assert_int(hp0 - _hero.hp).override_failure_message("the seed lands with no Bloom (one hit)").is_equal(1)
	assert_bool(is_instance_valid(s)).override_failure_message("the seed burst on him").is_false()


func test_a_seed_parried_after_the_bloom_died_flies_back_and_ends() -> void:
	var thrower: Node2D = _setup()
	var s: GoldSeed = GoldSeed.spawn(_hero.get_parent(), Vector2(-60.0, FLOOR_Y - 20.0), Vector2(0.0, FLOOR_Y - 20.0), 40, 1, thrower, 5)
	await _hold(10, Vector2(200.0, FLOOR_Y))
	thrower.free()
	s.on_parried(null)
	await _hold(30, Vector2(200.0, FLOOR_Y))
	assert_bool(is_instance_valid(s)).override_failure_message("the parried seed went back to its throw point and ended").is_false()


func test_a_warned_shot_still_hurts_after_its_shooter_died() -> void:
	var thrower: Node2D = _setup()
	var s: WarnedShot = WarnedShot.spawn(_hero.get_parent(), Vector2(-60.0, FLOOR_Y - 20.0), Vector2(2.0, 0.0), 0.0, 14, 1, thrower, FLOOR_Y,
			Rect2(-1000.0, -1000.0, 3000.0, 3000.0))  # the floor is at y 448: inside the shot's bounds
	var hp0: int = _hero.hp
	thrower.free()
	await _hold(70)
	assert_int(hp0 - _hero.hp).override_failure_message("the shot lands with no shooter (one hit)").is_equal(1)
	assert_bool(is_instance_valid(s)).is_false()


func test_a_spore_and_a_spike_still_hurt_after_their_owner_died() -> void:
	var thrower: Node2D = _setup()
	var sp: ForestHazards.Spore = ForestHazards.Spore.spawn(_hero.get_parent(), Vector2(-60.0, FLOOR_Y - 20.0), Vector2(2.0, 0.0), {"home_f": 0}, thrower)
	sp.arena = Rect2(-1000.0, -1000.0, 3000.0, 3000.0)  # the floor is at y 448: inside the spore's arena
	var hp0: int = _hero.hp
	thrower.free()
	await _hold(60)
	assert_int(hp0 - _hero.hp).override_failure_message("the spore lands with no owner").is_equal(1)
	assert_bool(is_instance_valid(sp)).is_false()
	var thrower2: Node2D = Node2D.new()
	_hero.get_parent().add_child(thrower2)
	_made.append(thrower2)
	_hero.invulnerable = false
	await _hold(90)  # let his hurt time pass
	var hp1: int = _hero.hp
	var sk: ForestHazards.Spike = ForestHazards.Spike.spawn(_hero.get_parent(), 0.0, FLOOR_Y, 20, {}, thrower2)
	thrower2.free()
	await _hold(40)
	assert_int(sk.hits if is_instance_valid(sk) else -1).override_failure_message("the spike lands with no owner").is_equal(1)
	assert_int(hp1 - _hero.hp).is_equal(1)


func test_a_pod_parried_after_its_owner_died_goes_back_and_ends() -> void:
	var thrower: Node2D = _setup()
	var p: ForestHazards.Pod = ForestHazards.Pod.spawn(_hero.get_parent(), Vector2(-60.0, FLOOR_Y - 30.0), Vector2(200.0, FLOOR_Y), {}, thrower)
	await _hold(8, Vector2(200.0, FLOOR_Y))
	thrower.free()
	p.on_parried(null)
	await _hold(20, Vector2(200.0, FLOOR_Y))
	assert_bool(is_instance_valid(p)).override_failure_message("the parried pod went back and ended").is_false()
