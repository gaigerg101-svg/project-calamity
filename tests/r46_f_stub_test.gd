extends GdUnitTestSuite
## Run 46 lane F, the stub head: the F2 row SNOW BOSS > R46 NEW FIGHT is registered at setup (Loadout.register_f2 -> RimefangR46.register_r46) and OFF by default;
## OFF the factory builds Run 45's boss exactly; THE MOVE TABLE (data/bosses/rimefang_r46.json) keeps the bar's floors; the ported state machine changes state by name.


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)  # Run 49: this suite tests the R46 shaft and its fight (the R49 DEN row is the den's: tests/r49_f_*)


func after_test() -> void:
	F2Tunables.end_test()


func test_the_row_is_registered_and_on_by_default() -> void:
	RimefangR46.register_r46()
	assert_bool(F2Tunables.has(RimefangR46.NEW_FIGHT_ROW)).override_failure_message("R46 NEW FIGHT is not registered by register_r46()").is_true()
	assert_bool(RimefangR46.on()).override_failure_message("R46 NEW FIGHT is ON by default since the lead's play (MIGRATIONS[8])").is_true()


func test_off_builds_run_45s_boss() -> void:
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, false)
	var b: Rimefang = RimefangR46.make_for(null)
	add_child(b)  # (its parts are made in member defaults and parented in _ready: freed with it only once it is in the tree)
	assert_bool(b is RimefangR46).override_failure_message("OFF must not build the new fight").is_false()
	assert_bool(b is RimefangR45).override_failure_message("OFF must build Run 45's boss (R45 RIMEFANG NEW BODY is ON by default)").is_true()
	b.free()


func test_on_builds_the_new_fight() -> void:
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	var b: Rimefang = RimefangR46.make_for(null)
	add_child(b)
	assert_bool(b is RimefangR46).is_true()
	b.free()


func test_the_move_table_keeps_the_floors() -> void:
	var d: Dictionary = RimefangR46.r46_data()
	var fl: Dictionary = d["floors"] as Dictionary
	var moves: Dictionary = d["moves"] as Dictionary
	var attacks: int = 0
	var moving_answers: int = 0
	for k: Variant in moves.keys():
		var m: Dictionary = moves[k] as Dictionary
		if not bool(m.get("attack", true)):
			continue
		attacks += 1
		var tell: Array = m["tell"] as Array
		assert_int(int(tell[0])).override_failure_message("%s: first-meeting tell %d < %d" % [k, int(tell[0]), int(fl["tell_first"])]).is_greater_equal(int(fl["tell_first"]))
		assert_int(int(tell[1])).override_failure_message("%s: learned tell %d < %d" % [k, int(tell[1]), int(fl["tell_learned"])]).is_greater_equal(int(fl["tell_learned"]))
		assert_int(int(tell[1])).override_failure_message("%s: learned tell longer than first" % k).is_less_equal(int(tell[0]))
		if bool(m.get("finisher", false)):
			assert_int(int(m["recover_f"])).override_failure_message("%s: a finisher recovers >= %d (the punish window)" % [k, int(fl["finisher_recover"])]).is_greater_equal(int(fl["finisher_recover"]))
		assert_int(int(m["recover_f"])).is_greater_equal(int(fl["recover"]))
		var counter: Array = m.get("counter", []) as Array
		assert_bool(counter.is_empty()).override_failure_message("%s has no counter" % k).is_false()
		if counter.has("dash_through") or counter.has("grapple_out"):
			moving_answers += 1
		assert_str(String(m.get("clip", ""))).override_failure_message("%s has no clip id" % k).is_not_empty()
	assert_int(attacks).override_failure_message("6-8 attacks").is_between(6, 8)
	assert_bool(moving_answers * 2 >= attacks).override_failure_message("at least half the attacks are answered by a dash through or a hook out (%d of %d)" % [moving_answers, attacks]).is_true()
	for g: Variant in (d["link_gap_f"] as Array):
		assert_int(int(g)).is_greater_equal(int(fl["link_gap"]))


class _S:
	extends R46State
	var entered: int = 0
	var next_name: StringName = &""

	func enter() -> void:
		entered += 1

	func tick() -> void:
		if next_name != &"" and t >= 2:
			fsm.go(next_name)


func test_the_state_machine_leaves_by_name_and_can_be_forced() -> void:
	var m: R46Fsm = R46Fsm.new()
	var a: _S = _S.new()
	a.name = &"plan"
	a.next_name = &"tell"
	var b: _S = _S.new()
	b.name = &"tell"
	var c: _S = _S.new()
	c.name = &"open"
	m.add(a)
	m.add(b)
	m.add(c)
	m.start(&"plan")
	m.tick()
	assert_str(String(m.name_now())).is_equal("plan")
	m.tick()
	assert_str(String(m.name_now())).is_equal("tell")
	m.change_state(&"open")
	assert_str(String(m.name_now())).is_equal("open")
	assert_int(c.entered).is_equal(1)
	assert_array(m.history).contains_exactly([&"plan", &"tell", &"open"])
