extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "I haven't unlocked the grapple yet and the indicators that show areas you should grapple need to be better and the game needs to teach you ... in a way that doesn't halt
## the progress"): F2 WORLD > R45 POWER TEACH. ON: (1) an unlock never holds his input (the cap, the clip and the icon's flight play over live play); OFF = Run 44's stop;
## (2) the Snow's hook shrine gives the grapple to any step on its ledge from the altar to the lip, and the chain's grants come before every hook ring a route step uses (the Snow trail's data: the shrine
## is east of nothing it does not precede); (3) a ring is shown far / locked / in reach / aimed by one pure rule.

var _hero: Hero = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()
	PowerTeach.register_f2()  # pins go AFTER clear_for_test
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	UnlockBeat.enabled = true
	UnlockFly.enabled = false
	KitMoment.enabled = false
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"dash")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	UnlockBeat.enabled = DisplayServer.get_name() != "headless"
	UnlockFly.enabled = DisplayServer.get_name() != "headless"
	KitMoment.enabled = DisplayServer.get_name() != "headless"
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	return _hero


# ------------------------------------------------------------------ an unlock never pauses him
func test_a_an_unlock_never_holds_his_input_while_the_row_is_on() -> void:
	var h: Hero = _arena()
	Kit.force_active = 1
	await _ticks(4)
	assert_int(UnlockBeat.start(&"dash")).override_failure_message("the moment still starts (cap, clip, flight)").is_greater(0)
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).override_failure_message("an unlock held his input: it must play over live play").is_false()
	assert_bool(h.input.is_locked()).is_false()
	await _ticks(70)  # the whole length of the moment: he was never held
	assert_bool(h.input.is_locked()).is_false()


func test_b_the_row_off_is_run_44_the_stop_holds_him() -> void:
	F2Tunables.set_value(PowerTeach.ROW, false)
	var h: Hero = _arena()
	Kit.force_active = 1
	await _ticks(4)
	assert_int(UnlockBeat.start(&"dash")).is_equal(54)
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).is_true()


# ------------------------------------------------------------------ the hook shrine takes by walking
func test_c_any_step_on_the_ledge_takes_the_hook_and_the_row_off_needs_the_altar() -> void:
	assert_bool(SnowShrine.in_take_zone(Vector2(0, 0), true)).is_true()  # the altar itself
	assert_bool(SnowShrine.in_take_zone(Vector2(90, 0), true)).override_failure_message("a step past the altar on the way to the gap did not take it").is_true()
	assert_bool(SnowShrine.in_take_zone(Vector2(SnowShrine.AHEAD_PX, 0), true)).is_true()  # the gap's lip
	assert_bool(SnowShrine.in_take_zone(Vector2(SnowShrine.AHEAD_PX + 30.0, 0), true)).is_false()  # beyond the lip: the gap
	assert_bool(SnowShrine.in_take_zone(Vector2(-60, 0), true)).is_false()  # still on the way in
	assert_bool(SnowShrine.in_take_zone(Vector2(90, 0), false)).override_failure_message("in the air it never takes").is_false()
	assert_bool(SnowShrine.in_take_zone(Vector2(90, -80), true)).override_failure_message("a ledge above does not take").is_false()
	F2Tunables.set_value(PowerTeach.ROW, false)
	assert_bool(SnowShrine.in_take_zone(Vector2(90, 0), true)).override_failure_message("OFF = Run 44: only within 22 px of the altar").is_false()
	assert_bool(SnowShrine.in_take_zone(Vector2(20, 0), true)).is_true()


## The route: the Snow trail's chunk list says where each chunk starts; the hook shrine's x must come before every hook ring's x in the same area (the grapple is granted before the first ring that
## needs it: Kit.unlock(&"grapple") happens at the shrine, SnowShrine.take). Read straight from the data the room is built from.
func test_d_the_hook_is_granted_before_the_first_ring_of_the_snow_trail() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/trail_r38.json")) as Dictionary
	var shrine_x: float = INF
	var first_ring_x: float = INF
	var rings: int = 0
	for c: Variant in (d["chunks"] as Array):
		var ch: Dictionary = c as Dictionary
		var txt: String = FileAccess.get_file_as_string(String(ch["path"]))
		var x0: float = float(ch["x0"])
		for m: RegExMatch in RegEx.create_from_string('"k": "(shrine|ring)", "x": ([0-9.]+)').search_all(txt):
			var wx: float = x0 + float(m.get_string(2))
			if m.get_string(1) == "shrine":
				shrine_x = minf(shrine_x, wx)
			else:
				rings += 1
				first_ring_x = minf(first_ring_x, wx)
	assert_bool(shrine_x < INF).override_failure_message("the trail has a hook shrine").is_true()
	assert_int(rings).override_failure_message("the trail has hook rings").is_greater(0)
	assert_float(shrine_x + SnowShrine.AHEAD_PX).override_failure_message("the take zone (%d) must end before the first ring (%d)" % [roundi(shrine_x + SnowShrine.AHEAD_PX), roundi(first_ring_x)]).is_less(first_ring_x)
	assert_float(shrine_x).override_failure_message("the shrine (%d) must come before the first ring (%d)" % [roundi(shrine_x), roundi(first_ring_x)]).is_less(first_ring_x)


# ------------------------------------------------------------------ the ring marks
func test_e_the_ring_rule_far_locked_reach_aimed() -> void:
	assert_str(String(RingIndicator.state_of(500.0, true, true, 0.0))).is_equal("")  # beyond SEE_PX: nothing extra
	assert_str(String(RingIndicator.state_of(200.0, false, true, 0.0))).override_failure_message("no hook yet: the gate seen before the key").is_equal("locked")
	assert_str(String(RingIndicator.state_of(350.0, true, true, 0.0))).override_failure_message("out of the hook's reach").is_equal("far")
	assert_str(String(RingIndicator.state_of(100.0, true, false, 0.0))).override_failure_message("a wall between").is_equal("far")
	assert_str(String(RingIndicator.state_of(100.0, true, true, 40.0))).is_equal("reach")
	assert_str(String(RingIndicator.state_of(100.0, true, true, RingIndicator.AIM_DEG))).is_equal("aimed")


func test_f_the_overlay_marks_a_ring_near_him_and_not_one_far_away() -> void:
	var h: Hero = _arena()
	Kit.force_active = 0  # every key owned
	var near: GrappleRing = GrappleRing.new()
	near.position = h.global_position + Vector2(120.0, -90.0)
	get_tree().root.add_child(near)
	var far: GrappleRing = GrappleRing.new()
	far.position = h.global_position + Vector2(900.0, -90.0)
	get_tree().root.add_child(far)
	var host: Node2D = Node2D.new()
	get_tree().root.add_child(host)
	var ind: RingIndicator = RingIndicator.attach(host)
	assert_object(ind).is_not_null()
	await _ticks(8)
	assert_bool(ind.states.has(near.get_instance_id())).override_failure_message("the near ring has no mark").is_true()
	assert_bool(ind.states.has(far.get_instance_id())).override_failure_message("a ring 900 px away must show nothing extra").is_false()
	var st: StringName = ind.states[near.get_instance_id()] as StringName
	assert_bool(st == &"reach" or st == &"aimed").override_failure_message("a free ring in range is reach or aimed, not %s" % st).is_true()
	near.free()
	far.free()
	host.free()
