extends GdUnitTestSuite
## Run 10 lane D (contract 3): the drawn HUD. Its nodes by name, the hit flash and the lost chunk, the low-health pulse, the toasts
## (Events.hud_toast, never stacked twice), the flight meter (hidden on the ground), the F2 OFF row. Pictures: proofs/r10/d/hud_*.png.

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroHud.card_seen = true


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	HeroHud.card_seen = false
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hud() -> HeroHud:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return HeroHud.attach(_hero)


func test_the_contract_nodes_exist_by_name() -> void:
	var hud: HeroHud = _hud()
	for n: String in ["Root/HealthBar", "Root/ManaBar", "Root/IchorCounter", "Root/WeaponIcon", "Root/SpecialIcon", "Root/SpecialIcon/Cooldown",
			"Root/FlightMeter", "Root/Toasts", "Root/LowHealthPulse"]:
		assert_object(hud.get_node_or_null(n)).override_failure_message("missing HeroHud/%s" % n).is_not_null()
	await _wait(2)
	assert_bool(hud.get_node(^"Root").visible).is_true()


func test_a_hit_flashes_the_bar_and_leaves_a_ghost_that_drains() -> void:
	var hud: HeroHud = _hud()
	await _wait(2)
	_hero.hp = 3
	await _wait(1)
	assert_int(hud.hit_f).is_greater(0)
	assert_int(hud.ghost_px).is_equal(80)  # the chunk from 5 of 5 (80 px) down to 3 of 5 (48 px) stays light
	await _wait(HeroHud.GHOST_HOLD_F + 30)
	assert_int(hud.hit_f).is_equal(0)
	assert_int(hud.ghost_px).override_failure_message("the ghost drains away").is_equal(0)


func test_low_health_pulses_and_full_health_does_not() -> void:
	var hud: HeroHud = _hud()
	assert_bool(hud.low_health()).is_false()
	_hero.hp = 1
	await _wait(5)
	assert_bool(hud.low_health()).is_true()
	assert_int(hud.pulse_f).is_greater(0)
	_hero.hp = 0
	assert_bool(hud.low_health()).override_failure_message("no pulse once dead").is_false()


func test_toasts_show_from_the_event_and_never_stack_the_same_line() -> void:
	var hud: HeroHud = _hud()
	Events.hud_toast.emit("ICHOR +2", &"gain")
	Events.hud_toast.emit("ICHOR +2", &"gain")
	Events.hud_toast.emit("SLOT LOCKED", &"warn")
	assert_int(hud.toasts.size()).is_equal(2)
	for i: int in 5:
		hud.toast("LINE %d" % i)
	assert_int(hud.toasts.size()).is_equal(HeroHud.TOAST_MAX)
	await _wait(HeroHud.TOAST_F + 2)
	assert_int(hud.toasts.size()).is_equal(0)


func test_the_flight_meter_hides_on_the_ground() -> void:
	var hud: HeroHud = _hud()
	await _wait(3)
	assert_bool(hud.flight_shown()).is_false()


func test_the_death_moment_dims_until_the_respawn() -> void:
	var hud: HeroHud = _hud()
	assert_int(hud.dead_f).is_equal(-1)
	Events.hero_died.emit(Vector2.ZERO)
	await _wait(5)
	assert_int(hud.dead_f).is_greater(0)
	Events.hero_respawned.emit(Vector2.ZERO)
	assert_int(hud.dead_f).is_equal(-1)
	assert_bool(HeroHud.death_dim_on()).is_true()


func test_the_room_card_counts_down_and_has_an_off_row() -> void:
	var hud: HeroHud = _hud()
	assert_bool(HeroHud.room_card_on()).is_true()
	hud.room_title = "The Training Hall"
	hud.room_f = HeroHud.ROOM_F
	await _wait(10)
	assert_int(hud.room_f).is_less(HeroHud.ROOM_F)
	await _wait(HeroHud.ROOM_F)
	assert_int(hud.room_f).is_equal(0)
	assert_object(hud.get_node(^"Root/RoomCard").material).is_not_null()


func test_the_f2_menu_and_pause_have_their_off_rows_registered_by_the_hud() -> void:
	assert_bool(HeroHud.r10_on()).is_true()  # registers the HUD, F2 and pause style rows (the menus never register while drawing)
	assert_bool(PlaytestMenu.r10_on() and PauseMenu.r10_on()).is_true()
