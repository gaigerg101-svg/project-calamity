extends GdUnitTestSuite
## Run 34 lane U, item 4 (the brief: "every unlock is a moment"): the unlock table (data/ui/hints.json "unlocks", docs/goal34/UNLOCKS.md) has no empty cell, every
## power's cap exists, the stop is within 1.5 s, it holds ONLY him, never starts near an enemy, and OFF = no stop.

const POWERS: Array[String] = ["weapon", "parry", "ichor", "tab", "dash", "double_jump"]

var _hero: Hero = null
var _nodes: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	UnlockBeat.enabled = true
	KitMoment.enabled = false
	HeroHud.enabled = false


func after_test() -> void:
	for n: Node in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	UnlockBeat.enabled = DisplayServer.get_name() != "headless"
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


func test_the_table_has_no_empty_cell_and_one_named_gap() -> void:
	var t: Dictionary = HintTable.section("unlocks")
	var gaps: Array[String] = []
	for k: String in POWERS:
		assert_bool(t.has(k)).override_failure_message("no row for %s" % k).is_true()
		var row: Dictionary = t[k] as Dictionary
		for cell: String in ["given", "try", "needs"]:
			assert_str(String(row.get(cell, ""))).override_failure_message("%s: empty %s" % [k, cell]).is_not_empty()
		var cap: String = String(row.get("cap", ""))
		assert_bool(cap == "" or HintTable.has_cap(cap)).override_failure_message("%s: cap '%s' is not in the table" % [k, cap]).is_true()
		assert_int(int(row.get("stop_ticks", 0))).is_less_equal(CombatConfig.get_i("hints", "unlock_stop_max_ticks", 90))
		if bool(row.get("gap", false)):
			gaps.append(k)
	assert_array(gaps).override_failure_message("known gaps: %s" % [gaps]).is_equal(["double_jump"])  # the one honest gap (UNLOCKS.md): a place that needs it is proposed, not built


func test_the_stop_is_at_most_a_second_and_a_half() -> void:
	assert_int(CombatConfig.get_i("hints", "unlock_stop_max_ticks", 90)).is_less_equal(90)
	for k: String in POWERS:
		assert_int(UnlockBeat.stop_ticks_for(StringName(k))).is_less_equal(90)
	assert_int(UnlockBeat.stop_ticks_for(&"tab")).is_greater(0)
	assert_int(UnlockBeat.stop_ticks_for(&"parry")).is_equal(0)  # its stop is the world's: the held gold tell


func test_unlocking_a_power_holds_only_him_for_the_stop_and_then_lets_go() -> void:
	var h: Hero = _arena()
	Kit.force_active = 1
	assert_bool(Kit.unlock(&"tab")).is_true()
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).is_true()
	assert_array(UnlockBeat.started).is_equal(["tab:54"])
	await _ticks(60)
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).override_failure_message("still held after the stop").is_false()


func test_no_stop_near_a_live_enemy_and_none_with_the_row_off() -> void:
	var h: Hero = _arena()
	Kit.force_active = 1
	var e: Node2D = Node2D.new()
	e.add_to_group(&"enemies")
	e.global_position = h.global_position + Vector2(80.0, 0.0)
	get_tree().root.add_child(e)
	_nodes.append(e)
	assert_int(UnlockBeat.start(&"dash")).override_failure_message("held with an enemy 80 px away (hero %s, enemy %s, in tree %s, group %d)" % [h.global_position, e.global_position, e.is_inside_tree(), get_tree().get_nodes_in_group(&"enemies").size()]).is_equal(0)
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).override_failure_message("locked before any start: a stale lock").is_false()
	e.global_position = h.global_position + Vector2(400.0, 0.0)
	F2Tunables.set_value(HintTable.ROW, false)
	assert_int(UnlockBeat.start(&"dash")).override_failure_message("a stop with the row OFF").is_equal(0)
	F2Tunables.set_value(HintTable.ROW, true)
	assert_int(UnlockBeat.start(&"dash")).is_equal(54)
	assert_bool(h.input.is_locked(UnlockBeat.REASON)).is_true()


func test_the_weapon_cap_is_the_forests_not_the_awakenings() -> void:
	KitMoment.enabled = true
	Kit.force_active = 1
	_arena()
	assert_object(KitMoment.show_for(&"weapon")).override_failure_message("the awakening showed the weapon cap").is_null()
	var m: KitMoment = KitMoment.show_for(&"weapon", true)
	assert_object(m).is_not_null()
	assert_str(m.word).is_equal("ATTACK")
	if m != null and m.get_parent() != null:
		m.get_parent().free()
