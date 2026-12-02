extends GdUnitTestSuite
## Run 49 lane F: the den's ported brain (R49Selector = a behaviour tree + game-ai-kit's utility scoring, in place of R46Selector): same interface, tells untouched, a far hero
## is not vetoed (the brain decides, POSITION repositions), a refused tell never picked, never the same move twice, the Waiter's grace after the anti-hug back leap,
## the seeded draw replays.

var boss: RimefangR46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)
	RimefangR46.seen.clear()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	RimefangR46._den_active = false
	RimefangR46.seen.clear()
	F2Tunables.end_test()


func _table() -> Dictionary:
	return RimefangR46.r49_data()["moves"] as Dictionary


func _sel(seed_v: int = 3, table: Dictionary = {}) -> R49Selector:
	return R49Selector.new(table if not table.is_empty() else _table(), seed_v, RimefangR46.r49_data().get("den", {}) as Dictionary)


func _ctx(dx: float, dy: float = 0.0, forced: StringName = &"", prev: StringName = &"", now: int = 1000) -> Dictionary:
	return {"phase": 1, "now": now, "dx": dx, "dy": dy, "forced": forced, "chain_prev": prev, "has_walls": true, "span": 1600.0, "high_anchor": true, "high_dy": 90.0,
		"run_px_f": 6.5, "hero_faces": 1, "off_foot": false}


func test_the_den_table_is_the_r46_table_with_the_r49_file_laid_over_it() -> void:
	var t: Dictionary = RimefangR46.r49_data()
	assert_bool(t.has("den") and (t["den"] as Dictionary).has("grace_f")).is_true()
	var r46: Dictionary = RimefangR46.r46_data()
	assert_bool(r46 != t).override_failure_message("the shaft keeps its own table").is_true()
	assert_int(int(((t["moves"] as Dictionary)["claw_string"] as Dictionary)["tell"][0])).override_failure_message("tells keep Run 46's numbers").is_equal(int(((r46["moves"] as Dictionary)["claw_string"] as Dictionary)["tell"][0]))
	assert_float(float((t["floors"] as Dictionary)["tell_first"])).is_equal(30.0)


func test_a_far_hero_is_not_vetoed_the_brain_picks_and_position_runs_to_it() -> void:
	var s: R49Selector = _sel()
	var id: StringName = s.pick(_ctx(1100.0))
	assert_bool(id != &"" and id != R49Selector.WAIT).override_failure_message("a hero 1100 px away still gets a move, got '%s'" % id).is_true()
	assert_bool(s.row(id).get("attack", true) as bool).is_true()


func test_it_scores_the_move_it_needs_least_running_for_higher() -> void:
	var s: R49Selector = _sel(5)
	s.pick(_ctx(20.0))  # in the claws' band (30-170 px) almost, far from the pounce's (110-440): 90 px of running
	var sc: Dictionary = s.scores_last
	assert_bool(float(sc.get(&"claw_string", 0.0)) > float(sc.get(&"line_pounce", 0.0))).override_failure_message("at 20 px the claws beat the pounce, got %s" % str(sc)).is_true()
	assert_bool(float(sc.get(&"line_pounce", 0.0)) > 0.0).override_failure_message("but the pounce is graded, not vetoed (the brain decides, POSITION runs)").is_true()
	var far: R49Selector = _sel(5)
	far.pick(_ctx(900.0))
	assert_float(float(far.scores_last.get(&"line_pounce", 1.0))).override_failure_message("460 px out of the pounce's band is more than 60 ticks of running: vetoed").is_equal(0.0)


func test_never_the_same_move_twice_and_never_a_third_of_one_tag() -> void:
	var s: R49Selector = _sel(7)
	var last: StringName = &""
	var now: int = 1000
	for i: int in 60:
		var id: StringName = s.pick(_ctx(200.0, 0.0, &"", &"", now))
		assert_bool(id != R49Selector.WAIT).is_true()
		assert_bool(id != last).override_failure_message("pick %d repeated %s" % [i, id]).is_true()
		last = id
		now += 400  # every cooldown has run out
	var run: int = 0
	var prev_tag: String = ""
	for p: Dictionary in s.picks:
		var tags: Array = s.row(StringName(String(p["id"]))).get("tags", []) as Array
		var t: String = String(tags[0]) if not tags.is_empty() else ""
		run = run + 1 if t == prev_tag else 1
		prev_tag = t
		assert_int(run).override_failure_message("three of the tag %s in a row" % t).is_less(3)


func test_a_move_whose_tell_is_under_the_floor_is_refused_and_never_picked() -> void:
	var t: Dictionary = _table().duplicate(true)
	(t["ground_slam"] as Dictionary)["tell"] = [20, 10]
	var s: R49Selector = _sel(5, t)
	assert_bool(s.refused.has(&"ground_slam")).is_true()
	var now: int = 1000
	for i: int in 80:
		var id: StringName = s.pick(_ctx(150.0, 0.0, &"", &"", now))
		assert_bool(id != &"ground_slam").override_failure_message("the refused slam was picked at pick %d" % i).is_true()
		now += 400
	assert_int(_sel().refused.size()).override_failure_message("Run 46's own table has no move under its floors").is_equal(0)


func test_a_chain_follows_the_links_and_ends_when_none_passes() -> void:
	var s: R49Selector = _sel(9)
	var links: Array = s.row(&"claw_string").get("links", []) as Array
	for i: int in 30:
		var s2: R49Selector = _sel(40 + i)
		s2.last_id = &"claw_string"
		var id: StringName = s2.pick(_ctx(150.0, 0.0, &"", &"claw_string", 2000))
		assert_bool(id == &"" or links.has(String(id))).override_failure_message("'%s' is not a link of the claws" % id).is_true()
	var cd: R49Selector = _sel(9)
	for k: Variant in cd.moves.keys():
		cd.cooldown_until[StringName(String(k))] = 99999  # every link on cooldown: the chain ends
	assert_str(String(cd.pick(_ctx(150.0, 0.0, &"", &"claw_string", 2000)))).override_failure_message("no link passes: the chain ends (empty)").is_equal("")


func test_the_hug_leap_is_followed_by_a_waiter_grace_then_the_claws() -> void:
	var s: R49Selector = _sel(11)
	assert_str(String(s.pick(_ctx(30.0, 0.0, &"hug", &"", 1000)))).is_equal("back_leap")
	assert_bool(s.grace_on).is_true()
	var waits: int = 0
	var id: StringName = &""
	var now: int = 1000
	while now < 1060:
		now += 1
		id = s.pick(_ctx(30.0, 0.0, &"", &"", now))
		if id != R49Selector.WAIT:
			break
		waits += 1
	assert_int(waits).override_failure_message("the grace is the Waiter's 20 ticks, got %d" % waits).is_between(18, 21)
	assert_bool(id != R49Selector.WAIT and id != &"").is_true()
	assert_bool(s.grace_on).is_false()
	# time frozen (hit-stop): the wait does not run out
	var s3: R49Selector = _sel(12)
	s3.pick(_ctx(30.0, 0.0, &"hug", &"", 500))
	for _i: int in 100:
		assert_str(String(s3.pick(_ctx(30.0, 0.0, &"", &"", 501)))).is_equal(String(R49Selector.WAIT))


func test_the_seeded_draw_replays() -> void:
	var a: Array[String] = []
	var b: Array[String] = []
	for run: int in 2:
		var s: R49Selector = _sel(21)
		var now: int = 1000
		for i: int in 25:
			var id: StringName = s.pick(_ctx(120.0 + float(i * 37 % 400), 0.0, &"", &"", now))
			(a if run == 0 else b).append(String(id))
			now += 400
	assert_array(a).is_equal(b)


func test_forced_kite_and_camp_picks_come_from_the_tag_else_a_random_closer() -> void:
	for i: int in 40:
		var s: R49Selector = _sel(60 + i)
		var id: StringName = s.pick(_ctx(900.0, 0.0, &"kite", &"", 3000))
		var tags: Array = s.row(id).get("tags", []) as Array
		assert_bool(tags.has("closer")).override_failure_message("a kite pick '%s' must be a closer" % id).is_true()
		var s2: R49Selector = _sel(90 + i)
		var id2: StringName = s2.pick(_ctx(300.0, 0.0, &"camp", &"", 3000))
		assert_bool((s2.row(id2).get("tags", []) as Array).has("area")).override_failure_message("a camp pick '%s' must be an area move" % id2).is_true()


func test_only_a_boss_in_a_den_uses_the_ported_brain() -> void:
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	assert_bool(boss.sel is R49Selector).override_failure_message("the shaft / old hall keep R46Selector").is_false()
	assert_bool(boss.is_den()).is_false()
	boss.free()
	boss = null
	# a stand-in arena that answers is_den() (lane A's Arena49 does)
	var den: DenStub = DenStub.new()
	add_child(den)
	boss = RimefangR46.make_for(den) as RimefangR46
	add_child(boss)
	assert_bool(boss.is_den()).is_true()
	assert_bool(boss.sel is R49Selector).is_true()
	assert_bool(RimefangR46.r46_data().has("den")).override_failure_message("while he fights in the den the table is the merged one").is_true()
	boss.free()
	boss = null
	den.free()
	assert_bool(RimefangR46.r46_data().has("den")).override_failure_message("and the shaft's table again after").is_false()


func test_the_boss_asks_again_on_a_wait_and_a_forced_pick_is_not_used_up() -> void:
	var den: DenStub = DenStub.new()
	add_child(den)
	boss = RimefangR46.make_for(den) as RimefangR46
	add_child(boss)
	boss.force_next = &"hug"
	assert_str(String(boss.decide())).is_equal("back_leap")
	assert_bool((boss.sel as R49Selector).grace_on).is_true()
	boss.force_next = &"kite"
	var chains0: int = boss.chains
	assert_str(String(boss.decide())).override_failure_message("the Waiter's grace answers WAIT").is_equal(String(R49Selector.WAIT))
	assert_str(String(boss.force_next)).override_failure_message("a WAIT leaves the forced pick for the next ask").is_equal("kite")
	assert_int(boss.chains).override_failure_message("and counts no new chain").is_equal(chains0)
	boss.free()
	boss = null
	den.free()


class DenStub:
	extends Node2D

	func is_den() -> bool:
		return true

	func perches(_n: int) -> Array:
		return [{"pos": [960, 1000], "kind": "floor", "x0": 32, "x1": 1888}]

	func segment_rect(_n: int) -> Rect2:
		return Rect2(0, 0, 1920, 1080)
