extends GdUnitTestSuite
## Run 57 lane W: the new boss's numbers against its fairness rules (data/bosses/r57_boss.json; docs/goal57/BOSS_DESIGN.md sections 4, 7, 8.2, 11).
## F1 every tell >= 30 and >= the lead's 00:05 amendment (mark or lock + 30 + the escape <= the first live tick); F2 marks from tick 8; damage 1 everywhere; each
## (pose, shape, kind) of the tells table names ONE tell (the reader's key) and every move named there exists; gold only on the ram and the bolt (F9);
## the mark colours are the shared danger ramp (WarnedShot's: F17); movement <= 7.5 px/tick.
## Seen red: not yet (written with the data; ITER_W says so): the amendment rows were checked by hand against the json.

const MIN_TELL: Dictionary = {"sweep": 58, "bolt": 40, "mortar": 46, "ram": 40, "stomp": 46, "belly_drop": 52, "vent_burst": 46, "leg_sweep": 42, "leap_slam": 36, "vent_fan": 58}


func before_test() -> void:
	R57Boss.reset_for_test()


func after_test() -> void:
	R57Boss.reset_for_test()


func _moves() -> Dictionary:
	return R57Boss.data().get("moves", {}) as Dictionary


func test_tells_meet_the_amendment() -> void:
	for k: String in MIN_TELL.keys():
		var d: Dictionary = _moves().get(k, {}) as Dictionary
		assert_bool(d.is_empty()).override_failure_message("missing move " + k).is_false()
		assert_int(int(d.get("tell_f", 0))).override_failure_message(k).is_greater_equal(int(MIN_TELL[k]))
		assert_int(int(d.get("tell_f", 0))).is_greater_equal(30)
	var lands: Array = (_moves()["mortar"] as Dictionary)["lands_f"] as Array
	assert_int(int(lands[0])).is_greater_equal(46)
	var fan: Array = (_moves()["vent_fan"] as Dictionary)["lands_f"] as Array
	assert_int(int(fan[0])).is_greater_equal(58)
	assert_int(int((_moves()["charge_stomp"] as Dictionary).get("stomp_tell_f", 0))).is_greater_equal(46)


func test_marks_from_tick_8_and_damage_1() -> void:
	for k: String in _moves().keys():
		var d: Dictionary = _moves()[k] as Dictionary
		if d.has("mark_from"):
			assert_int(int(d["mark_from"])).override_failure_message(k).is_greater_equal(8)
		if d.has("damage"):
			assert_int(int(d["damage"])).override_failure_message(k).is_equal(1)


func test_each_tell_triple_is_unique_and_names_a_real_move() -> void:
	var seen: Dictionary = {}
	var tells: Dictionary = R57Boss.data().get("tells", {}) as Dictionary
	for tn: String in tells.keys():
		var td: Dictionary = tells[tn] as Dictionary
		var key: String = "%s|%s|%s" % [String(td["pose"]), String(td["shape"]), String(td["kind"])]
		assert_bool(seen.has(key)).override_failure_message("two tells share " + key).is_false()
		seen[key] = tn
		assert_bool(_moves().has(String(td["move"]))).override_failure_message(tn).is_true()


func test_gold_only_on_the_ram_and_the_bolt() -> void:
	var tells: Dictionary = R57Boss.data().get("tells", {}) as Dictionary
	for tn: String in tells.keys():
		var td: Dictionary = tells[tn] as Dictionary
		if String(td["kind"]) == "gold":
			assert_bool(String(td["move"]) in ["ram", "bolt"]).override_failure_message(tn).is_true()


func test_the_marks_use_the_shared_danger_ramp_and_moves_cap_at_7_5() -> void:
	assert_object(R57Boss.RED_HOT).is_equal(WarnedShot.RED_HOT)
	assert_object(R57Boss.RED_MID).is_equal(WarnedShot.RED_MID)
	var ws: Array = R57Boss.data().get("walk_px_tick", []) as Array
	for v: Variant in ws:
		assert_float(float(v)).is_less_equal(7.5)
	assert_float(float((_moves()["ram"] as Dictionary)["speed_px_tick"])).is_less_equal(7.5)
	assert_float(float((_moves()["leap_slam"] as Dictionary)["max_dx_tick"])).is_less_equal(7.5)
