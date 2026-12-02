extends GdUnitTestSuite
## Run 19 lane B: the Bottom, the choice and both endings (EndingShot; the brief, section 6).
##   * the choice: two prompts; holding attack 1.5 s kills, holding grapple 1.5 s spares; letting go drains the bar;
##   * the kill: 25-40 s after the choice; the blade goes in; his hair goes fully white (GameState.hair_whiteness 1) strand by strand
##     (the whitening rank climbs in many small steps); his eye lights brighter; its halo-shape forms; the card; it ends by itself;
##   * the spare: 25-40 s; his hair stays dark; it sets to amber; the sun comes out; the card; it ends by itself.

func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	GameState.reset()
	CinemaShot.seen.clear()
	EndingShot.auto_choice = &""


func after_test() -> void:
	for a: StringName in [&"attack_a", &"grapple"]:
		Input.action_release(a)
	EndingShot.auto_choice = &""
	CinemaShot.seen.clear()
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_holding_attack_kills_and_letting_go_drains() -> void:
	var s: EndingShot = EndingShot.play(get_tree())
	var n: int = 0
	while not s.prompts and n < 400:
		await _wait(1)
		n += 1
	assert_bool(s.prompts).override_failure_message("no prompts").is_true()
	Input.action_press(&"attack_a")
	await _wait(40)
	Input.action_release(&"attack_a")
	await _wait(2)
	assert_float(s.kill_k).is_less(0.45)
	await _wait(30)
	assert_float(s.kill_k).is_equal(0.0)
	assert_str(String(s.result)).is_equal("")
	Input.action_press(&"attack_a")
	await _wait(EndingShot.HOLD_F + 4)
	Input.action_release(&"attack_a")
	assert_str(String(s.result)).is_equal("killed")
	s.skip()


func test_holding_grapple_spares() -> void:
	var s: EndingShot = EndingShot.play(get_tree())
	var n: int = 0
	while not s.prompts and n < 400:
		await _wait(1)
		n += 1
	Input.action_press(&"grapple")
	await _wait(EndingShot.HOLD_F + 4)
	Input.action_release(&"grapple")
	assert_str(String(s.result)).is_equal("spared")
	s.skip()


func _run(choice: StringName) -> Dictionary:
	EndingShot.auto_choice = choice
	var s: EndingShot = EndingShot.play(get_tree())
	var out: Dictionary = {"chosen_at": -1, "ticks": 0, "hair_steps": {}, "amber": false, "eye_bright": false, "halo": 0.0, "blade": -1, "card": 0.0, "sun": false}
	var fin: Array[bool] = [false]
	s.finished.connect(func() -> void: fin[0] = true)
	var n: int = 0
	while not fin[0] and n < 3600:
		await _wait(1)
		n += 1
		if not is_instance_valid(s):
			break
		if s.result != &"" and int(out["chosen_at"]) < 0:
			out["chosen_at"] = n
		(out["hair_steps"] as Dictionary)[s.hair_limit] = true
		if s.amber_k >= 1.0:
			out["amber"] = true
		if s.eye_bright:
			out["eye_bright"] = true
		out["halo"] = maxf(float(out["halo"]), s.halo_k)
		out["blade"] = s.blade_tick
		out["card"] = maxf(float(out["card"]), s.card_k)
		if s.sky_mode == 2 and s.sky_k > 0.5:
			out["sun"] = true
	out["ticks"] = n
	out["done"] = fin[0]
	return out


func test_the_kill_is_cut_and_his_hair_goes_white() -> void:
	var r: Dictionary = await _run(&"killed")
	assert_bool(bool(r["done"])).override_failure_message("the kill never ended").is_true()
	var after: float = float(int(r["ticks"]) - int(r["chosen_at"])) / 60.0
	assert_float(after).override_failure_message("the kill lasts %.1f s" % after).is_between(25.0, 40.0)
	assert_int(int(r["blade"])).is_greater(0)
	assert_int((r["hair_steps"] as Dictionary).size()).override_failure_message("the hair whitened in %d steps" % (r["hair_steps"] as Dictionary).size()).is_greater(20)
	assert_float(GameState.hair_whiteness()).is_equal(1.0)
	assert_bool(bool(r["eye_bright"])).is_true()
	assert_float(float(r["halo"])).is_greater(0.5)
	assert_float(float(r["card"])).is_equal(1.0)
	assert_str(String(GameState.desire_result)).is_equal("killed")


func test_the_spare_keeps_his_hair_dark_and_sets_it_to_amber() -> void:
	var r: Dictionary = await _run(&"spared")
	assert_bool(bool(r["done"])).override_failure_message("the spare never ended").is_true()
	var after: float = float(int(r["ticks"]) - int(r["chosen_at"])) / 60.0
	assert_float(after).override_failure_message("the spare lasts %.1f s" % after).is_between(25.0, 40.0)
	assert_int((r["hair_steps"] as Dictionary).size()).is_equal(1)  # only 0: dark
	assert_float(GameState.hair_whiteness()).is_equal(0.0)
	assert_bool(bool(r["amber"])).is_true()
	assert_bool(bool(r["sun"])).is_true()
	assert_float(float(r["card"])).is_equal(1.0)
	assert_str(String(GameState.desire_result)).is_equal("spared")
