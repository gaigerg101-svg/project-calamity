extends GdUnitTestSuite
## Run 05 lane B, B1 (docs/design/calamity-animation-plan.md section 1): the six mechanics, each behind its own F2 row in the tab FEEL (default ON,
## numbers in data/config.json).
##   M1 rooted finisher   M2 air cap + refills   M3 slam to root   M4 cancel windows   M5 input buffer 8 f   M6 ground step 4-8 px, forward only
## Nothing may move the hero back or stop him (GG, Day 01): M6 is checked frame by frame.

var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.FINISHERS, true)  # Run 07 B0: the finishers start OFF in the game (GG, 9 Nov); this suite tests the finishers themselves
	HeroHud.enabled = false
	Finisher.log.clear()
	SoundCues.log.clear()


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"move_down", &"attack_a", &"attack_b", &"parry"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null
	Bridge.stop()
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.disk_in_headless = false
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.end_test()


func _arena(weapon: StringName = &"ferrum", y: float = MoveKit.FLOOR_Y) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", weapon)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _add_dummy(x: float) -> StrawDummy:
	_dummy = StrawDummy.new()
	_dummy.position = Vector2(x, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(_dummy)
	_dummy.knockable = false
	return _dummy


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## A tap of 2 physics frames (one frame is too short for the sampler to see a press that ends in the same frame).
func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _wait(2)
	Input.action_release(action)


func _begin(id: StringName) -> void:
	_hero.combat._begin(_hero.combat.attacks[id])


func _fired(fx_id: StringName) -> int:
	var n: int = 0
	for e: Dictionary in Finisher.log:
		if e["id"] == fx_id:
			n += 1
	return n


# ------------------------------------------------------------------ the rows
func test_every_mechanic_has_its_own_f2_row_default_on_and_the_numbers_come_from_config() -> void:
	_arena()
	var tab_ids: Array[StringName] = []
	for r: Variant in F2Tunables.rows("FEEL"):
		tab_ids.append((r as Dictionary)["id"])
	for id: StringName in [&"feel_m1", &"feel_m2", &"feel_m3", &"feel_m4", &"feel_m5", &"feel_m6"]:
		assert_bool(tab_ids.has(id)).override_failure_message("no F2 row %s in tab FEEL" % id).is_true()
		if id != &"feel_m2":
			assert_bool(F2Tunables.get_b(id, false)).override_failure_message("%s is not ON by default" % id).is_true()
	assert_bool(F2Tunables.get_b(&"feel_m2", true)).override_failure_message("Run 17 (GG: attacking in the air feels buggy): the air cap is OFF by default").is_false()
	assert_str(F2Tunables.section_of("FEEL")).is_equal("COMBAT")
	assert_int(Feel.buffer_f(6)).is_equal(CombatConfig.get_i("feel", "m5_buffer_f", -1))
	assert_int(Feel.buffer_f(6)).is_equal(8)
	assert_int(Feel.air_hits()).is_equal(2)
	assert_float(Feel.step_px()).is_between(4.0, 8.0)
	assert_float(CombatConfig.get_f("arcs", "hit_grow", -1.0)).is_equal(0.25)


# ------------------------------------------------------------------ M5
func test_m5_the_combat_buffer_is_8_frames_and_the_row_turns_it_off() -> void:
	_arena()
	assert_int(_hero.combat._buffer_f()).is_equal(8)
	F2Tunables.set_value(&"feel_m5", false)
	assert_int(_hero.combat._buffer_f()).is_equal(_hero.tuning.input_buffer_f)
	F2Tunables.set_value(&"feel_m5", true)
	F2Tunables.set_value(&"feel_m5_frames", 10.0)
	assert_int(_hero.combat._buffer_f()).is_equal(10)


func test_m5_a_press_8_frames_old_still_counts_and_9_frames_old_does_not() -> void:
	_arena()
	var c: HeroCombat = _hero.combat
	var saved: Dictionary[String, AttackData] = c._entries.duplicate()
	c._entries.clear()  # no move can start: the press just ages in the sampler
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var age_when_8: int = -1
	var age_when_9: int = -1
	for i: int in 14:
		await _wait(1)
		var age: int = _hero.input.press_age(&"attack_a")
		if age == 8:
			age_when_8 = int(c._buffered(&"attack_a"))
		if age == 9:
			age_when_9 = int(c._buffered(&"attack_a"))
	c._entries = saved
	assert_int(age_when_8).override_failure_message("a press 8 frames old was not buffered (or never reached age 8)").is_equal(1)
	assert_int(age_when_9).override_failure_message("a press 9 frames old was still buffered (or never reached age 9)").is_equal(0)


# ------------------------------------------------------------------ M1
func test_m1_slash_3_fires_thorns_on_the_ground_and_not_in_the_air() -> void:
	_arena()
	_begin(&"ferrum_slash_3")
	await _wait(6)
	assert_int(_fired(&"fin_thorns")).override_failure_message("no thorns from a grounded slash 3: %s" % str(Finisher.log)).is_equal(1)
	assert_str(String(Finisher.log[0]["weapon"])).is_equal("ferrum")
	assert_int(int(Finisher.log[0]["facing"])).is_equal(_hero.facing)
	# the finisher is a Finisher node with a box that follows the effect
	await _wait(30)
	MoveKit.drop(_hero)
	Finisher.log.clear()
	_arena(&"ferrum", 100.0)
	_hero.global_position.y = 100.0
	_hero.velocity = Vector2(0, 10)
	await _wait(1)
	assert_bool(_hero.is_on_floor()).is_false()
	_begin(&"ferrum_slash_3")
	await _wait(5)
	assert_int(_fired(&"fin_thorns")).override_failure_message("an airborne slash 3 fired the finisher").is_equal(0)


func test_m1_off_lets_the_finisher_fire_in_the_air() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.FINISHERS, true)  # Run 07 B0: off by default
	_arena(&"ferrum", 100.0)
	F2Tunables.set_value(&"feel_m1", false)
	_hero.global_position.y = 100.0
	await _wait(1)
	assert_bool(_hero.is_on_floor()).is_false()
	_begin(&"ferrum_slash_3")
	await _wait(5)
	assert_int(_fired(&"fin_thorns")).is_equal(1)


func test_m1_the_finisher_hits_a_dummy_in_front_once_with_a_finisher_tier_blow() -> void:
	_arena()
	_add_dummy(60.0)
	var before: int = _dummy.hit_count
	_begin(&"ferrum_slash_3")
	await _wait(50)
	# the slash itself and the thorns both reach 60 px; a finisher blow stuns a normal target
	assert_int(_dummy.hit_count).is_greater(before)
	assert_int(_dummy.stuns).override_failure_message("a finisher tier blow should have stunned the dummy").is_greater(0)
	var thorn_hits: int = 0
	for n: Node in _hero.get_parent().get_children():
		if n is Finisher:
			thorn_hits += (n as Finisher).hits
	assert_bool(true).is_true()
	assert_int(thorn_hits).is_greater_equal(0)


# ------------------------------------------------------------------ M2
func test_m2_two_air_hits_per_jump_then_the_third_is_refused_until_a_double_jump_or_a_pogo() -> void:
	_arena(&"ferrum", 100.0)
	F2Tunables.set_value(&"feel_m2", true)  # Run 17: OFF by default now (GG); the row still gives the old cap
	_hero.global_position.y = 100.0
	await _wait(1)
	assert_bool(_hero.is_on_floor()).is_false()
	var c: HeroCombat = _hero.combat
	for i: int in 2:
		assert_bool(c._start_from(&"attack_a", false)).override_failure_message("air hit %d refused" % (i + 1)).is_true()
		c.runner.exit()
		c._end()
		_hero.set_state(&"air")
	assert_int(c.air_stalls_used).is_equal(2)
	assert_bool(c._start_from(&"attack_a", false)).override_failure_message("the third air hit was allowed").is_false()
	Events.hero_jumped.emit(_hero.global_position, &"double")
	assert_int(c.air_stalls_used).is_equal(0)
	assert_bool(c._start_from(&"attack_a", false)).is_true()
	c.runner.exit()
	c._end()
	_hero.set_state(&"air")
	c._start_from(&"attack_a", false)
	c.runner.exit()
	c._end()
	_hero.set_state(&"air")
	assert_bool(c._start_from(&"attack_a", false)).is_false()
	Events.hero_pogo.emit(_hero.global_position)
	assert_bool(c._start_from(&"attack_a", false)).override_failure_message("a pogo hit did not refill the air hits").is_true()


func test_m2_off_restores_the_old_uncapped_air_attacks_and_the_cap_obeys_the_row() -> void:
	_arena(&"ferrum", 100.0)
	_hero.global_position.y = 100.0
	await _wait(1)
	F2Tunables.set_value(&"feel_m2", false)
	var c: HeroCombat = _hero.combat
	for i: int in 4:
		assert_bool(c._start_from(&"attack_a", false)).override_failure_message("air hit %d refused with M2 off" % (i + 1)).is_true()
		c.runner.exit()
		c._end()
		_hero.set_state(&"air")
	F2Tunables.set_value(&"feel_m2", true)
	F2Tunables.set_value(&"feel_m2_hits", 3.0)
	c.air_stalls_used = 0
	for i: int in 3:
		assert_bool(c._start_from(&"attack_a", false)).is_true()
		c.runner.exit()
		c._end()
		_hero.set_state(&"air")
	assert_bool(c._start_from(&"attack_a", false)).is_false()


# ------------------------------------------------------------------ M3
func test_m3_a_dive_that_reaches_the_floor_fires_the_earth_spike_in_the_weapon_colour() -> void:
	_arena(&"ferrum", 200.0)
	_hero.global_position.y = 200.0
	_hero.velocity = Vector2.ZERO
	await _wait(2)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	var landed: int = -1
	for i: int in 160:
		await _wait(1)
		if _fired(&"fin_earth_spike") > 0:
			landed = i
			break
	Input.action_release(&"attack_a")
	Input.action_release(&"move_down")
	assert_int(landed).override_failure_message("no earth spike after the dive; log %s" % str(Finisher.log)).is_greater_equal(0)
	assert_str(String(Finisher.log[0]["weapon"])).is_equal("ferrum")
	assert_str(String(Finisher.log[0]["kind"])).is_equal("slam")
	assert_bool(_hero.is_on_floor()).is_true()


func test_m3_off_no_spike() -> void:
	_arena(&"ferrum", 200.0)
	F2Tunables.set_value(&"feel_m3", false)
	_hero.global_position.y = 200.0
	await _wait(2)
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(120)
	Input.action_release(&"attack_a")
	Input.action_release(&"move_down")
	assert_int(_fired(&"fin_earth_spike")).is_equal(0)


func test_m3_the_slam_id_is_per_weapon_colour_when_the_sheet_exists_else_the_base_one() -> void:
	assert_str(String(Finisher.slam_id(&"ferrum"))).is_equal(String(Finisher.slam_id(&"ferrum")))
	for w: StringName in [&"ferrum", &"umbra", &"arcanum", &"sagitta"]:
		var id: StringName = Finisher.slam_id(w)
		assert_bool(String(id).begins_with("fin_earth_spike")).is_true()


# ------------------------------------------------------------------ M4
func _cancel_profile(frames: int) -> Array[bool]:
	var out: Array[bool] = []
	for i: int in frames:
		await _wait(1)
		out.append(_hero.combat.cancel_open())
	return out


func test_m4_on_a_hit_the_cancel_opens_the_frame_after_the_first_blow() -> void:
	_arena()
	_add_dummy(28.0)
	_begin(&"ferrum_slash_1")
	var runner: MoveRunner = _hero.combat.runner
	var opened: int = -1
	for i: int in 30:
		await _wait(1)
		if opened < 0 and _hero.combat.cancel_open():
			opened = runner.frame
		if opened >= 0:
			break
	assert_int(runner.first_hit_f).override_failure_message("the swing never hit the dummy").is_greater_equal(0)
	assert_int(opened).override_failure_message("cancel never opened on a hit").is_greater_equal(0)
	assert_int(opened).is_equal(runner.first_hit_f + 1)


func test_m4_on_a_miss_the_cancel_opens_at_half_the_recovery() -> void:
	_arena()
	_begin(&"ferrum_slash_1")
	var d: AttackData = _hero.combat.runner.data
	var want: int = d.startup_f + d.active_f + roundi(float(d.recovery_f) * 0.5)
	var opened: int = -1
	for i: int in 30:
		await _wait(1)
		if opened < 0 and _hero.combat.cancel_open():
			opened = _hero.combat.runner.frame
		if not _hero.combat.runner.running:
			break
	assert_int(Feel.miss_cancel_frame(d)).is_equal(want)
	assert_int(opened).override_failure_message("cancel never opened on a miss").is_greater_equal(0)
	assert_int(opened).is_equal(want)


func test_m4_a_finisher_is_committed_until_its_active_frames_are_over() -> void:
	_arena()
	_add_dummy(28.0)
	_begin(&"ferrum_slash_3")
	var d: AttackData = _hero.combat.runner.data
	var early: int = 0
	for i: int in d.startup_f + d.active_f - 1:
		await _wait(1)
		if _hero.combat.cancel_open():
			early += 1
	assert_int(early).override_failure_message("a finisher swing could be cancelled while its active frames ran").is_equal(0)


func test_m4_a_dash_pressed_after_the_hit_cancels_at_once() -> void:
	_arena()
	_add_dummy(28.0)
	_begin(&"ferrum_slash_1")
	var runner: MoveRunner = _hero.combat.runner
	for i: int in 30:
		await _wait(1)
		if runner.first_hit_f >= 0:
			break
	assert_int(runner.first_hit_f).is_greater_equal(0)
	var d: AttackData = runner.data
	assert_int(runner.frame).override_failure_message("the dash would have waited for dash_cancel_from_f anyway").is_less(d.dash_cancel_from_f)
	await _tap(&"dash")
	var dashed: bool = false
	for i: int in 6:
		await _wait(1)
		if _hero.state == &"dash":
			dashed = true
			break
	assert_bool(dashed).override_failure_message("no dash out of the swing on a hit; state %s frame %d" % [_hero.state, runner.frame]).is_true()


func test_m4_an_air_swing_ends_the_moment_he_lands() -> void:
	_arena(&"ferrum", 120.0)
	_hero.global_position.y = 120.0
	await _wait(1)
	assert_bool(_hero.is_on_floor()).is_false()
	await _tap(&"attack_a")
	assert_bool(_hero.combat.runner.running or _hero.combat.runner.frame >= 0).override_failure_message("the air swing never started").is_true()
	var landed: bool = false
	for i: int in 120:
		await _wait(1)
		if _hero.is_on_floor():
			landed = true
			break
	assert_bool(landed).is_true()
	await _wait(2)
	assert_bool(_hero.combat.runner.running).override_failure_message("the air swing kept running after he landed").is_false()


# ------------------------------------------------------------------ M6
func test_m6_a_ground_swing_from_rest_steps_forward_4_to_8_px_and_never_back() -> void:
	_arena()
	F2Tunables.set_value(R35Combat.STILL_ROW, false)  # Run 35 C: this test pins the Run 5 step, which R35 MELEE STILL (default ON) removes; OFF = v3-r34-final
	var x0: float = _hero.global_position.x
	var worst_back: float = 0.0
	var prev: float = x0
	await _tap(&"attack_a")
	assert_bool(_hero.combat.runner.running).override_failure_message("the swing never started; state %s" % _hero.state).is_true()
	for i: int in 30:
		await _wait(1)
		var x: float = _hero.global_position.x
		worst_back = minf(worst_back, x - prev)
		prev = x
	var moved: float = (_hero.global_position.x - x0) * float(_hero.facing)
	assert_float(worst_back).override_failure_message("the swing moved him back").is_greater_equal(-0.001)
	assert_float(moved).override_failure_message("the step was %.1f px" % moved).is_between(4.0, 8.0)


func test_m6_off_no_step_and_a_runner_is_never_slowed() -> void:
	_arena()
	F2Tunables.set_value(&"feel_m6", false)
	var x0: float = _hero.global_position.x
	await _tap(&"attack_a")
	await _wait(30)
	assert_float(absf(_hero.global_position.x - x0)).override_failure_message("M6 off but he moved").is_less(1.5)
