extends GdUnitTestSuite
## Run 22 lane B (item 4, GG F4): Ichor feedback. Where the HUD shows its Ichor counter a shard flies to the COUNTER (not his chest), lands there inside
## its flight time, the counter hops and counts up to the purse with one soft tick; with F2 SKILLS > R22 ICHOR TO THE COUNTER off it is Run 21 (his chest, the
## pickup flash on him, the number at once).

var _hero: Hero
var _hud: HeroHud


func before_test() -> void:
	Loadout.xp_in_headless = true  # the bar is inert in a headless run unless a test opts in (one shared process)
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	SoundCues.log.clear()
	EnemyIchor.paid_total = 0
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
	F2Tunables.end_test()


func _tick(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_target_is_the_counter_where_it_is_shown_and_his_chest_otherwise() -> void:
	await _tick(2)
	assert_bool(IchorTarget.counter_shown(_hero)).is_true()
	var want: Vector2 = _hero.get_viewport().get_canvas_transform().affine_inverse() * IchorTarget.COUNTER
	assert_vector(IchorTarget.aim(_hero)).is_equal_approx(want, Vector2(0.01, 0.01))
	assert_vector(IchorTarget.COUNTER).override_failure_message("on the counter's icon (HeroHud.AT_ICHOR + 5, 4)").is_equal(HeroHud.AT_ICHOR + Vector2(5.0, 4.0))
	F2Tunables.add_toggle("SKILLS", IchorTarget.ROW, "R22 ICHOR TO THE COUNTER", "probe", true)
	F2Tunables.set_value(IchorTarget.ROW, false)
	assert_bool(IchorTarget.counter_shown(_hero)).is_false()
	assert_vector(IchorTarget.aim(_hero)).is_equal(_hero.global_position + IchorTarget.CHEST)


func test_a_shard_lands_on_the_counter_in_time_and_the_number_counts_up_with_one_tick() -> void:
	await _tick(2)
	Loadout.ichor = 10
	EnemyIchor.spawn(get_tree(), _hero.global_position + Vector2(120.0, -40.0), 6)
	var landed_at: int = -1
	for i: int in 80:
		await _tick(1)
		if landed_at < 0 and Inventory.ichor() == 16:
			landed_at = i
			assert_int(_hud.ichor_pop_f).override_failure_message("the counter hops as it lands").is_greater(0)
			assert_int(_hud.ichor_disp).override_failure_message("the count has not jumped: it steps up").is_less(16)
			assert_object(_hero.get_node_or_null(^"Ichor_pickup")).override_failure_message("no flash on his chest: it landed on the counter").is_null()
	assert_int(landed_at).override_failure_message("a shard lands within hang %d + fly %d ticks" % [EnemyIchor.HANG_F, EnemyIchor.FLY_MAX_F]).is_between(0, EnemyIchor.HANG_F + EnemyIchor.FLY_MAX_F + 3)
	assert_int(_hud.ichor_disp).override_failure_message("the count reaches the purse").is_equal(16)
	assert_int(SoundCues.log.count(&"ichor_tick")).override_failure_message("one soft tick for the count").is_equal(1)
	assert_int(Loadout.xp).override_failure_message("it also fills the level bar").is_equal(6)


func test_a_spend_drops_the_number_at_once() -> void:
	await _tick(2)
	Loadout.ichor = 10
	await _tick(2)
	assert_str(_hud.ichor_text()).is_equal("10")
	Inventory.add_ichor(-4)
	assert_str(_hud.ichor_text()).is_equal("6")


func test_off_is_run_21_the_chest_the_flash_and_the_number_at_once() -> void:
	F2Tunables.add_toggle("SKILLS", IchorTarget.ROW, "R22 ICHOR TO THE COUNTER", "probe", true)
	F2Tunables.set_value(IchorTarget.ROW, false)
	await _tick(2)
	Loadout.ichor = 10
	EnemyIchor.spawn(get_tree(), _hero.global_position + Vector2(40.0, -40.0), 4)
	var flashed: bool = false
	for i: int in 60:
		await _tick(1)
		if _hero.get_node_or_null(^"Ichor_pickup") != null:
			flashed = true
		if Inventory.ichor() == 14:
			assert_str(_hud.ichor_text()).override_failure_message("OFF: the number is the purse at once").is_equal("14")
	assert_bool(flashed).override_failure_message("OFF: the pickup flash plays on his chest").is_true()
	assert_int(SoundCues.log.count(&"ichor_tick")).is_equal(0)
