extends GdUnitTestSuite
## Run 10 lane B (docs/design/FEEL_SPECS.md B2, B3, B5):
##   B2 Ember Greaves = speed boots: 240 px/s for the first 0.3 s, then the cap climbs to 360 px/s (top at about 0.75 s); a swing and a jump
##      keep the speed; a reversal drops it; Events.greaves_top_speed fires once on and off; no heel fire; dust only at top speed.
##   B3 the Veil's warp: unseen for 4 ticks, 112 px, comes out at run speed, no blink sheets at either end, a streak, warp_out / warp_in.
##   B5 parry: perfect 10 f, late 12 f by default, a 12 f press buffer, the parry box catches a gold shot 30 px in front, the nova plays,
##      PARRY V10 OFF gives the Run 09 6 f window; a value saved at the old default takes the new one (the saved-settings migration).

var _hero: Hero
var _events: Array = []


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	_events.clear()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Projectile.clear_pool()
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wear(id: StringName) -> void:
	Loadout.test_mode = true
	Inventory.buy(id)
	assert_bool(Inventory.equip(id)).is_true()


func _on_top(on: bool) -> void:
	_events.append(on)


# ------------------------------------------------------------------ B2 greaves
func _greaves_rows(holds: Dictionary, length: int) -> Array[Dictionary]:
	_wear(&"ember_greaves")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds, {"preset": "crisp"}))


func test_greaves_build_up_to_360_and_keep_it_through_a_swing_and_a_jump() -> void:
	Events.greaves_top_speed.connect(_on_top)
	var rows: Array[Dictionary] = await _greaves_rows({"move_right": [[10, 160]], "attack_a": [[80, 82]], "jump": [[110, 114]]}, 160)
	Events.greaves_top_speed.disconnect(_on_top)
	var at: int = MoveKit.first(rows, 10, func(r: Dictionary) -> bool: return absf(float(r["vx"])) >= 359.0)
	var curve: Array = []
	for i: int in range(10, 70, 5):
		curve.append(roundi(float(rows[i]["vx"])))
	print("R10B2 greaves curve (every 5 ticks from the press): ", curve, "; top 360 at tick ", at - 10)
	assert_float(absf(float(rows[25]["vx"]))).override_failure_message("the first 0.3 s are the normal run").is_equal_approx(240.0, 1.0)
	assert_int(at - 10).is_between(38, 52)
	for i: int in range(at + 1, 155):
		assert_float(absf(float(rows[i]["vx"]))).override_failure_message("tick %d (%s): the swing or the jump slowed him" % [i, rows[i]["state"]]).is_greater_equal(359.0)
	assert_array(_events).contains([true])
	var fx: AccessoryFx = _hero.find_child("AccessoryFx", true, false) as AccessoryFx
	assert_int(fx.greaves_fire_ticks).override_failure_message("no heel fire any more").is_equal(0)
	assert_int(fx.greaves_dust_total).override_failure_message("dust at top speed").is_greater(2)


func test_greaves_reversal_drops_the_speed_and_no_dust_below_top() -> void:
	var rows: Array[Dictionary] = await _greaves_rows({"move_right": [[10, 80]], "move_left": [[81, 110]]}, 110)
	assert_float(absf(float(rows[96]["vx"]))).override_failure_message("after a reversal he runs at 240 again (until it builds up again)").is_equal_approx(240.0, 1.0)
	assert_bool(bool(rows[96]["gt"])).is_false()


func test_greaves_build_up_off_gives_the_speed_at_once() -> void:
	F2Tunables.set_value(&"r10b_greaves", false)
	var rows: Array[Dictionary] = await _greaves_rows({"move_right": [[10, 40]]}, 40)
	assert_float(absf(float(rows[24]["vx"]))).is_equal_approx(360.0, 1.0)  # Run 12 A1: 360 on the 13th tick of the run-up (was row 20)


# ------------------------------------------------------------------ B3 warp
func test_warp_hides_him_four_ticks_crosses_112_px_and_comes_out_running() -> void:
	_wear(&"veil_hollow")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var outs: Array = []
	var ins: Array = []
	var on_out: Callable = func(p: Vector2, _d: Vector2) -> void: outs.append(p)
	var on_in: Callable = func(p: Vector2) -> void: ins.append(p)
	Events.warp_out.connect(on_out)
	Events.warp_in.connect(on_in)
	var before: int = int(DashLook.spawned.get(&"dash_blink_out", 0)) + int(DashLook.spawned.get(&"dash_blink_in", 0))
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(80, {"move_right": [[10, 80]], "dash": [[40, 42]]}, {"preset": "crisp"}))
	Events.warp_out.disconnect(on_out)
	Events.warp_in.disconnect(on_in)
	var d0: int = MoveKit.first(rows, 30, func(r: Dictionary) -> bool: return r["state"] == "dash")
	var hidden: int = 0
	for i: int in range(d0, d0 + 8):
		if not bool(rows[i]["vis"]):
			hidden += 1
	var moved: float = float(rows[d0 + 3]["x"]) - float(rows[d0 - 1]["x"])
	print("R10B3 warp: hidden %d ticks, moved %.1f px in 4 ticks, exit vx %.0f" % [hidden, moved, float(rows[d0 + 6]["vx"])])
	assert_int(hidden).is_equal(DashModes.WARP_F)
	assert_float(moved).is_equal_approx(DashModes.WARP_PX + 4.0 * 0.0, 8.0)
	assert_float(float(rows[d0 + 6]["vx"])).override_failure_message("he comes out running").is_greater_equal(239.0)
	assert_bool(bool(rows[d0 + 6]["vis"])).is_true()
	var after: int = int(DashLook.spawned.get(&"dash_blink_out", 0)) + int(DashLook.spawned.get(&"dash_blink_in", 0))
	assert_int(after - before).override_failure_message("no blink sheets at either end").is_equal(0)
	assert_int(outs.size()).is_equal(1)
	assert_int(ins.size()).is_equal(1)
	assert_int(int(WarpLook.spawned.get(&"streak", 0))).is_greater(0)


func test_warp_off_is_the_old_blink() -> void:
	F2Tunables.set_value(&"r10b_warp", false)
	_wear(&"veil_hollow")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var before: int = int(DashLook.spawned.get(&"dash_blink_out", 0))
	await MoveKit.play(get_tree(), MoveKit.tape(40, {"dash": [[10, 12]]}, {"preset": "crisp"}))
	assert_int(int(DashLook.spawned.get(&"dash_blink_out", 0)) - before).is_equal(1)


# ------------------------------------------------------------------ B5 parry
func _parry_setup() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.facing = 1
	await get_tree().physics_frame
	await get_tree().physics_frame


func _press_parry() -> void:
	Input.action_press(&"parry")
	await get_tree().physics_frame
	Input.action_release(&"parry")


func test_parry_windows_are_10_and_12_and_off_gives_6() -> void:
	await _parry_setup()
	var base: AttackData = _hero.combat.attacks[&"ferrum_parry"] as AttackData
	var d: AttackData = _hero.combat.call(&"_parry_runtime", base) as AttackData
	assert_int(d.parry_perfect_f).is_equal(10)
	assert_int(d.active_f).is_equal(22)
	assert_int(_hero.combat.parry_freeze_f()).is_equal(8)
	F2Tunables.set_value(&"r10b_parry", false)
	var old: AttackData = _hero.combat.call(&"_parry_runtime", base) as AttackData
	assert_int(old.parry_perfect_f).is_equal(6)
	assert_int(old.active_f).is_equal(14)
	assert_int(_hero.combat.parry_freeze_f()).is_equal(4)


func test_parry_box_catches_a_gold_shot_in_front_and_sends_it_back() -> void:
	await _parry_setup()
	var shot: Projectile = Projectile.spawn(get_tree(), &"gold", _hero.global_position + Vector2(36.0, -26.0), Vector2(-1.0, 0.0), 1, null)
	await _press_parry()
	for i: int in 4:
		await get_tree().physics_frame
	assert_int(_hero.parry_ward.catches).override_failure_message("the parry box (40 px in front) should catch it").is_equal(1)
	assert_str(String(shot.team)).is_equal("hero")
	assert_int(_hero.combat.perfect_parries).is_equal(1)
	assert_int(_hero.combat.nova_spawned).is_equal(1)


func test_parry_press_is_buffered_12_ticks() -> void:
	await _parry_setup()
	assert_int(_hero.combat.parry_buffer_f()).is_equal(12)
	_hero.add_hitstop(10)  # a freeze: the press waits for it
	await _press_parry()
	for i: int in 12:
		await get_tree().physics_frame
	assert_str(String(_hero.combat.guard_window())).override_failure_message("the guard goes up after the freeze").is_not_equal("")


func test_a_saved_old_parry_default_takes_the_new_one() -> void:
	# a file written by Run 09 (the window's default was 6, the freeze's 4; GG never touched them) meets today's defaults (10, 8)
	var path: String = OS.get_temp_dir().path_join("calamity_r10b_migration_%d.cfg" % Time.get_ticks_usec())
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("meta", "version", F2Tunables.SAVE_VERSION)
	for pair: Array in [["parry_perfect_f", 6.0], ["parry_late_f", 8.0], ["parry_freeze_f", 4.0]]:
		cf.set_value("f2", pair[0], pair[1])
		cf.set_value("f2_defaults", pair[0], pair[1])
	assert_int(cf.save(path)).is_equal(OK)
	F2Tunables.end_test()
	F2Tunables.save_path = path
	F2Tunables.disk_in_headless = true
	HeroCombat.register_parry_f2()
	var got: Array = [F2Tunables.get_f(&"parry_perfect_f", -1.0), F2Tunables.get_f(&"parry_late_f", -1.0), F2Tunables.get_f(&"parry_freeze_f", -1.0), F2Tunables.get_b(&"r10b_parry", false)]
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.disk_in_headless = false
	DirAccess.remove_absolute(path)
	assert_array(got).is_equal([10.0, 12.0, 8.0, true])


# ------------------------------------------------------------------ B6 air jumps
func _apex_after_air_jump(id: StringName) -> float:
	if id != &"":
		_wear(id)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(110, {"jump": [[10, 22], [28, 34]]}, {"preset": "crisp"}))
	var y0: float = float(rows[28]["y"])
	var top: float = y0
	for i: int in range(28, 110):
		top = minf(top, float(rows[i]["y"]))
	MoveKit.drop(_hero)
	_hero = null
	await get_tree().physics_frame
	return y0 - top


func test_quill_is_a_low_hop_and_the_anklet_a_tall_jump() -> void:
	var quill: float = await _apex_after_air_jump(&"gale_quill")
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	var anklet: float = await _apex_after_air_jump(&"skystep_anklet")
	print("R10B6 air jump rise: Gale Quill %.1f px, Skystep Anklet %.1f px" % [quill, anklet])
	assert_float(anklet).is_greater(quill * 1.3)


# ------------------------------------------------------------------ B6 Storm Choker look
func test_storm_choker_clap_is_pick_17_behind_him() -> void:
	_wear(&"storm_choker")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var fx: AccessoryFx = _hero.find_child("AccessoryFx", true, false) as AccessoryFx
	Events.parried.emit(_hero, HitInfo.new(), true)
	await get_tree().physics_frame
	assert_int(fx.storm_claps).is_equal(1)
	assert_bool(AccessoryFx.sheet_allowed(&"lightning_thunderclap")).override_failure_message("the old thunderclap sheet is replaced").is_false()
	F2Tunables.set_value(&"r10b_storm_look", false)
	assert_bool(AccessoryFx.sheet_allowed(&"lightning_thunderclap")).is_true()


func test_a_parry_pressed_just_after_a_gold_shot_touched_him_still_parries_it() -> void:
	await _parry_setup()
	var shot: Projectile = Projectile.spawn(get_tree(), &"gold", _hero.global_position + Vector2(10.0, -26.0), Vector2(-2.0, 0.0), 1, null)
	var hp0: int = _hero.hp
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(_hero.parry_ward.graced).override_failure_message("the shot is held at the contact").is_equal(1)
	await _press_parry()
	for i: int in 3:
		await get_tree().physics_frame
	assert_int(_hero.parry_ward.saves).is_equal(1)
	assert_int(_hero.hp).is_equal(hp0)
	assert_str(String(shot.team)).is_equal("hero")


func test_without_a_press_the_held_shot_lands_after_the_grace() -> void:
	await _parry_setup()
	Projectile.spawn(get_tree(), &"gold", _hero.global_position + Vector2(10.0, -26.0), Vector2(-2.0, 0.0), 1, null)
	var hp0: int = _hero.hp
	for i: int in 10:
		await get_tree().physics_frame
	assert_int(_hero.hp).is_equal(hp0 - 1)
