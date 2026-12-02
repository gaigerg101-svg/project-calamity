extends GdUnitTestSuite
## Run 15 lane D: the three boots (game/relics/boots.gd) on the real hero (Crisp), measured from Bridge tape logs.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	Loadout.test_mode = false
	F2Tunables.end_test()


func _play(length: int, holds: Dictionary, gear: Array = [], ledge: bool = false, x: float = 0.0) -> Array[Dictionary]:
	Loadout.test_mode = true
	for id: Variant in gear:
		Inventory.buy(StringName(String(id)))
		Inventory.equip(StringName(String(id)))
	_hero = MoveKit.arena(get_tree(), Vector2(x, FLOOR_Y), "crisp", ledge)
	return await MoveKit.play(get_tree(), MoveKit.tape(length, holds))


func _air_dashes(rows: Array[Dictionary]) -> int:
	var n: int = 0
	for i: int in range(1, rows.size()):
		if String(rows[i]["state"]) == "dash" and String(rows[i - 1]["state"]) != "dash" and not rows[i]["floor"]:
			n += 1
	return n


func test_the_three_boots_are_boots_with_a_dye_and_help() -> void:
	for id: StringName in Boots.IDS:
		var it: Dictionary = Inventory.item(id)
		assert_str(String(it.get("slot", ""))).is_equal("boots")
		assert_dict((it.get("stats", {}) as Dictionary)).is_empty()  # not one of them is a speed stat
		assert_bool(((it.get("look", {}) as Dictionary).get("dye", {}) as Dictionary).has("boots")).is_true()
		assert_bool(ResourceLoader.exists(String(it.get("icon", "")))).is_true()


func _two_dash_holds() -> Dictionary:
	return {"move_right": [[0, 90]], "jump": [[2, 30]], "dash": [[8, 10], [24, 26]]}


func test_gale_boots_give_a_second_air_dash() -> void:
	var plain: Array[Dictionary] = await _play(90, _two_dash_holds())
	var plain_n: int = _air_dashes(plain)
	after_test()
	before_test()
	var gale: Array[Dictionary] = await _play(90, _two_dash_holds(), ["gale_boots"])
	print("R15D gale: landing tick %d" % MoveKit.first(gale, 12, func(r: Dictionary) -> bool: return r["floor"]))
	assert_int(plain_n).is_equal(1)
	assert_int(_air_dashes(gale)).is_equal(2)


func test_gale_boots_never_change_run_speed() -> void:
	var rows: Array[Dictionary] = await _play(60, {"move_right": [[0, 60]]}, ["gale_boots"])
	assert_float(float(rows[50]["vx"])).is_equal_approx(_hero.tuning.run_speed_px_s, 0.5)


func test_anchor_slam_drops_shocks_and_bounces() -> void:
	var shocks: int = AnchorShock.log.size()
	var rows: Array[Dictionary] = await _play(90, {"jump": [[2, 20]], "move_down": [[24, 30]], "dash": [[24, 26]]}, ["anchor_greaves"])
	var fall: int = MoveKit.first(rows, 24, func(r: Dictionary) -> bool: return float(r["vy"]) >= 599.0)
	assert_int(fall).is_between(25, 34)  # the hitch, then the straight drop
	assert_float(float(rows[fall]["vx"])).is_equal_approx(0.0, 0.01)
	assert_int(AnchorShock.log.size()).is_equal(shocks + 1)
	var up: int = MoveKit.first(rows, fall, func(r: Dictionary) -> bool: return float(r["vy"]) < -100.0)
	assert_int(up).is_greater(fall)  # the bounce
	assert_bool(rows[up + 2]["floor"]).is_false()


func test_down_alone_is_still_the_fast_fall_with_the_greaves() -> void:
	var shocks: int = AnchorShock.log.size()
	await _play(80, {"jump": [[2, 20]], "move_down": [[24, 60]]}, ["anchor_greaves"])
	assert_int(AnchorShock.log.size()).is_equal(shocks)


func test_veilwalkers_run_on_air_off_a_ledge() -> void:
	var rows: Array[Dictionary] = await _play(80, {"move_right": [[0, 80]]}, ["veilwalkers"], true, 120.0)
	var off: int = MoveKit.first(rows, 1, func(r: Dictionary) -> bool: return not r["floor"])
	assert_int(off).is_greater(0)
	assert_float(float(rows[off + 20]["y"])).is_equal_approx(FLOOR_Y, 1.0)  # still level 20 ticks after the edge
	assert_str(String(rows[off + 20]["state"])).is_equal("run")
	assert_float(float(rows[off + 40]["y"])).is_greater(FLOOR_Y + 4.0)  # then he falls


func test_without_the_veilwalkers_he_falls_off_the_ledge() -> void:
	var rows: Array[Dictionary] = await _play(80, {"move_right": [[0, 80]]}, [], true, 120.0)
	var off: int = MoveKit.first(rows, 1, func(r: Dictionary) -> bool: return not r["floor"])
	assert_float(float(rows[off + 20]["y"])).is_greater(FLOOR_Y + 4.0)
