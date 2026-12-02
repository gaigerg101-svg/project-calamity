extends GdUnitTestSuite
## Run 45 lane M (item 2): IchorPickup.burst(at, amount), the interface lane B's boss death calls: a spray of shards that fly to the counter, pay their shares, hop the counter.

var _hero: Hero
var _hud: HeroHud


func before_test() -> void:
	Loadout.xp_in_headless = true
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	IchorPickup.reset_for_test()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hud = HeroHud.attach(_hero)


func after_test() -> void:
	Loadout.xp_in_headless = false
	get_tree().paused = false
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_hud = null
	HeroHud.enabled = true
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	IchorPickup.reset_for_test()
	F2Tunables.end_test()


func _tick(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shards() -> int:
	var c: int = 0
	for n: Node in IchorDrop.layer(get_tree()).get_children():
		if n is IchorPickup:
			c += 1
	return c


func test_a_burst_pays_the_whole_amount_on_the_counter_and_the_counter_hops() -> void:
	await _tick(2)
	Loadout.ichor = 10
	var n: int = IchorPickup.burst(_hero.global_position + Vector2(120.0, -40.0), 12)
	assert_int(n).override_failure_message("a burst of 12 is several shards (a spray), not one").is_between(3, IchorPickup.MAX_SHARDS)
	assert_int(_shards()).is_equal(n)
	var hopped: bool = false
	var limit: int = IchorPickup.HANG_F + n * IchorPickup.STAGGER_F + IchorPickup.FLY_MAX_F + 6
	for i: int in limit:
		await _tick(1)
		if _hud.ichor_pop_f > 0:
			hopped = true
	assert_int(Inventory.ichor()).override_failure_message("the whole 12 is paid (every share lands)").is_equal(22)
	assert_int(IchorPickup.paid_total).is_equal(12)
	assert_int(IchorPickup.landed).override_failure_message("every shard landed").is_equal(n)
	assert_bool(hopped).override_failure_message("the counter hops as shards land").is_true()
	assert_int(_shards()).override_failure_message("no shard is left flying").is_equal(0)
	assert_object(_hero.get_node_or_null(^"Ichor_pickup")).override_failure_message("on the counter: no flash on his chest").is_null()


func test_the_shards_leave_one_after_another_not_as_one_blob() -> void:
	await _tick(2)
	var at: Vector2 = _hero.global_position + Vector2(100.0, -40.0)
	var n: int = IchorPickup.burst(at, 20)
	await _tick(IchorPickup.SPREAD_F)
	var seen: Dictionary = {}
	for node: Node in IchorDrop.layer(get_tree()).get_children():
		if node is IchorPickup:
			seen[(node as IchorPickup).position] = true
	assert_int(seen.size()).override_failure_message("%d shards sit on %d distinct pixels after the spread" % [n, seen.size()]).is_greater(n / 2)


func test_a_big_amount_is_capped_in_shards_and_still_paid_exactly() -> void:
	await _tick(2)
	Loadout.ichor = 0
	var n: int = IchorPickup.burst(_hero.global_position + Vector2(60.0, -50.0), 101)
	assert_int(n).is_equal(IchorPickup.MAX_SHARDS)
	await _tick(IchorPickup.HANG_F + n * IchorPickup.STAGGER_F + IchorPickup.FLY_MAX_F + 6)
	assert_int(Inventory.ichor()).override_failure_message("101 in 14 shares sums to 101").is_equal(101)


func test_an_amount_of_one_is_one_shard_and_zero_is_nothing() -> void:
	await _tick(2)
	assert_int(IchorPickup.burst(_hero.global_position + Vector2(40.0, -30.0), 1)).is_equal(1)
	assert_int(IchorPickup.burst(_hero.global_position, -3)).is_equal(0)


func test_amount_zero_is_a_visual_spray_that_pays_nothing_and_does_not_hop_the_counter() -> void:
	await _tick(2)
	Loadout.ichor = 7
	var n: int = IchorPickup.burst(_hero.global_position + Vector2(90.0, -40.0), 0)
	assert_int(n).override_failure_message("boss death with no payout: the spray is still there").is_equal(IchorPickup.VISUAL_SHARDS)
	await _tick(IchorPickup.HANG_F + n * IchorPickup.STAGGER_F + IchorPickup.FLY_MAX_F + 6)
	assert_int(Inventory.ichor()).override_failure_message("it pays nothing: the Run 44 area totals do not move").is_equal(7)
	assert_int(IchorPickup.paid_total).is_equal(0)
	assert_int(IchorPickup.landed).is_equal(n)
	assert_int(_hud.ichor_pop_f).override_failure_message("no counter hop for a spray that paid nothing").is_equal(0)
	assert_int(_shards()).is_equal(0)


func test_no_hero_means_it_is_paid_at_once() -> void:
	await _tick(2)
	MoveKit.drop(_hero)
	_hero = null
	_hud = null
	await _tick(2)
	Loadout.ichor = 4
	var n: int = IchorPickup.burst(Vector2(100.0, 100.0), 6)
	assert_int(n).is_equal(0)
	assert_int(Inventory.ichor()).is_equal(10)
