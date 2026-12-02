extends GdUnitTestSuite
## Run 22 lane A (item 1, GG_WANTS A1: "the running swings' foot re-plants pop 9-12 px, idle -> hit 1 12 px"): F2 BODY > R22 PLANT SLIDE and
## R22 SOFTER STRIKES. The audit (tools/r22/a_moves_audit.tscn + a_moves_pops.py, proofs/r22/a/ranked_{off,on}.json): Run 21 (both rows OFF) 12 pops, worst pop 10 px,
## 5 snaps; now 0 pops, 2 snaps, no hold over 12 ticks. This suite pins the logic (the slide, the cap, the table, OFF = Run 21) and the saved audit's numbers.

const RANKED_ON: String = "res://proofs/r22/a/ranked_on.json"
const RANKED_OFF: String = "res://proofs/r22/a/ranked_off.json"

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"attack_a")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _visual() -> HeroPLVisual:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	return _hero.visual as HeroPLVisual


func test_the_slide_lets_the_lag_fall_a_few_px_a_tick() -> void:
	assert_float(HeroPLVisual.r22_slide_shown(11.0, 3.0, 3.0)).is_equal(8.0)  # an 8 px re-plant takes 3 ticks
	assert_float(HeroPLVisual.r22_slide_shown(8.0, 7.0, 3.0)).is_equal(7.0)  # the planted lag is growing again: it wins
	assert_float(HeroPLVisual.r22_slide_shown(2.0, 5.0, 3.0)).is_equal(5.0)  # a rising lag is never held back
	assert_float(HeroPLVisual.r22_slide_shown(9.0, 0.0, 8.0)).is_equal(1.0)  # step 8 = Run 21's step, about


## The running chain (run, three swings): the biggest tick-to-tick change of the held-back lag while the swing's drawing is on screen. Run 21 re-planted 8-11 px in one tick.
func _biggest_lag_step(slide_on: bool) -> float:
	F2Tunables.set_value(HeroPLVisual.R22_SLIDE_ROW, slide_on)
	var v: HeroPLVisual = _visual()
	_hero.combat.set_slot(&"a", &"ferrum")
	for _i: int in 30:
		await get_tree().physics_frame
	Input.action_press(&"move_right")
	for _i2: int in 25:
		await get_tree().physics_frame
	var worst: float = 0.0
	var last: float = 0.0
	var was_held: bool = false
	for t: int in 3 * 16:
		if t % 16 == 0:
			Input.action_press(&"attack_a")
		elif t % 16 == 2:
			Input.action_release(&"attack_a")
		await get_tree().physics_frame
		var held: bool = bool(v.get(&"_held"))
		var lag: float = float(v.get(&"_att_lag"))
		if held and was_held:
			worst = maxf(worst, absf(lag - last))
		last = lag
		was_held = held
	Input.action_release(&"move_right")
	return worst


func test_a_running_chain_never_re_plants_more_than_a_few_px_in_a_tick() -> void:
	var on: float = await _biggest_lag_step(true)
	MoveKit.drop(_hero)
	_hero = null
	var off: float = await _biggest_lag_step(false)
	print("R22A running chain, biggest lag step: OFF %.0f px, ON %.0f px" % [off, on])
	assert_float(on).override_failure_message("ON: %.0f px" % on).is_less_equal(5.0)
	assert_float(off).override_failure_message("OFF should keep Run 21's step: %.0f px" % off).is_greater_equal(7.0)


func test_a_lunge_into_the_blow_is_cut_to_the_cap_and_melts_home() -> void:
	var v: HeroPLVisual = _visual()
	for _i: int in 3:
		await get_tree().physics_frame
	v.show_drawing(&"sword_hit2", 1)
	v.show_drawing(&"sword_hit2", 2)  # windup -> smear: the body jumps 9 px forward in the drawings
	var cap: float = F2Tunables.get_f(HeroPLVisual.R22_STRIKE_CAP_ROW, 4.0)
	var j: Array = (HeroPLVisual.r22_jumps()["strikes"] as Dictionary)["sword_hit2:1>sword_hit2:2"] as Array
	assert_float(v._r21e_d.x).is_equal(-(absf(float(j[0])) - cap))  # the drawing starts (jump - cap) behind: 9 - 4 on screen
	for _k: int in 6:
		await get_tree().physics_frame
		v.show_drawing(&"sword_hit2", 2)
	assert_float(v._r21e_d.length()).is_equal(0.0)  # home in a few ticks


func test_off_is_run_21() -> void:
	F2Tunables.set_value(HeroPLVisual.R22_STRIKE_ROW, false)
	var v: HeroPLVisual = _visual()
	await get_tree().physics_frame
	v.show_drawing(&"sword_hit2", 1)
	v.show_drawing(&"sword_hit2", 2)
	assert_float(v._r21e_d.length()).is_equal(0.0)  # Run 21 left the lunge into the smear alone


func test_the_table_has_the_standing_hit_1_entry_beyond_the_run_21_search() -> void:
	var t: Dictionary = HeroPLVisual.r22_jumps()
	var e: Array = (t["entries"] as Dictionary)["idle:3>sword_hit1:0"] as Array
	assert_float(absf(float(e[0]))).is_greater_equal(18.0)  # Run 21 searched +-14 and left 8 px
	assert_dict(t["loco"] as Dictionary).contains_keys(["skid:0>skid:1"])


func test_the_rows_are_registered_on_setup() -> void:
	_visual()
	for id: StringName in [HeroPLVisual.R22_SLIDE_ROW, HeroPLVisual.R22_STRIKE_ROW, HeroPLVisual.R22_SLIDE_STEP_ROW, HeroPLVisual.R22_STRIKE_CAP_ROW]:
		assert_dict(F2Tunables.row(id)).override_failure_message(String(id)).is_not_empty()
	assert_bool(F2Tunables.get_b(HeroPLVisual.R22_SLIDE_ROW, false)).is_true()
	assert_bool(F2Tunables.get_b(HeroPLVisual.R22_STRIKE_ROW, false)).is_true()


## The saved audit (tools/r22/a_moves_audit.tscn): Run 21 = both rows OFF; now = both ON. worst pop <= 6, snaps at most half of Run 21's 5, no hold > 12 ticks.
func test_the_saved_audit_meets_the_acceptance() -> void:
	var off: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(RANKED_OFF)) as Dictionary)["summary"] as Dictionary
	var on: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(RANKED_ON)) as Dictionary)["summary"] as Dictionary
	print("R22A audit OFF (Run 21): %s\nR22A audit ON: %s" % [str(off), str(on)])
	assert_int(int(off["snaps"])).is_equal(5)
	assert_int(int(off["pops"])).is_greater_equal(11)
	assert_int(int(on["worst_pop"])).is_less_equal(6)
	assert_int(int(on["snaps"])).is_less_equal(int(off["snaps"]) / 2)
	assert_int(int(on["worst_hold"])).is_less_equal(12)
