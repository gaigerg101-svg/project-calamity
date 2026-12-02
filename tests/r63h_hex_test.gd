extends GdUnitTestSuite
## Run 63 H (B4, docs/goal63/MOMENTS_headmaster.md s. 3a-b, BOSSES > R63 WAR + HALL BOSS pinned ON and OFF): the Headmaster's HEX (R63Hex) and the
## row's numbers laid over his data (R63BossData). The seal belongs to the node that cast it; nothing is sealed outside his fight.

const HERO: String = "res://game/actors/hero.tscn"

var _holder: Node2D = null
var _owner: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R63Scope.register_f2()
	R59Boss.reset_for_test()
	R63Hex.reset_for_test()
	Kit.reset_for_test()


func after_test() -> void:
	R63Hex.reset_for_test()
	R59Boss.reset_for_test()
	for n: Node in [_holder, _owner]:
		if is_instance_valid(n):
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.free()
	_holder = null
	_owner = null
	F2Tunables.clear_for_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R63Scope.ROW_BOSS_WH, on)
	R59Boss.reset_for_test()
	assert_bool(R63Scope.boss_wh()).is_equal(on)


func _owner_in_tree() -> Node:
	_owner = Node.new()
	add_child(_owner)
	return _owner


func test_the_row_off_is_run_62s_numbers_and_on_lays_the_block_over() -> void:
	_row(false)
	assert_array(R59Boss.data().get("gap_f") as Array).is_equal([50.0, 32.0])
	assert_bool(R59Boss.data().has("r63_hex")).is_false()
	_row(true)
	assert_array(R59Boss.data().get("gap_f") as Array).is_equal([32.0, 20.0])  # readings 1-3 (docs/goal63/MOMENTS_headmaster.md s. 5)
	assert_float(float((R59Boss.data().get("r63_taken_by_weapon", {}) as Dictionary).get("arcanum", 1.0))).is_less(1.0)  # his lantern drinks spells
	assert_float(float(R59Boss.move_data(&"lantern_lines").get("drop_f", 0))).is_greater_equal(62.0)  # lock 20 + 30 + a 40 px step 12
	assert_array((R59Boss.data().get("r63_hex") as Dictionary).get("lines") as Array).is_equal([0.66, 0.33])
	assert_int(int(R59Boss.move_data(&"blink_step").get("cool_f", 0))).is_equal(270)
	assert_int(int(R59Boss.move_data(&"crook_sweep").get("tell_f", 0))).is_equal(46)  # a move the block does not name is Run 62's


func test_a_seal_lasts_its_ticks_and_ends() -> void:
	var o: Node = _owner_in_tree()
	R63Hex.tell(o, &"grapple")
	assert_str(String(R63Hex.telling())).is_equal("grapple")
	R63Hex.seal(o, &"grapple", 3)
	assert_str(String(R63Hex.sealed())).is_equal("grapple")
	assert_str(String(R63Hex.telling())).is_equal("")
	for i: int in 3:
		R63Hex.tick(o)
	assert_str(String(R63Hex.sealed())).is_equal("")


func test_nothing_is_sealed_once_its_caster_is_gone() -> void:
	var o: Node = _owner_in_tree()
	R63Hex.seal(o, &"special")
	assert_str(String(R63Hex.sealed())).is_equal("special")
	remove_child(o)
	assert_str(String(R63Hex.sealed())).override_failure_message("a seal outlived its Headmaster (a retry, a scene change)").is_equal("")
	add_child(o)
	R63Hex.clear(o)
	assert_str(String(R63Hex.sealed())).is_equal("")


func test_the_pick_never_seals_the_same_thing_twice_and_only_what_he_owns() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var none: Array[StringName] = []
	var all: Array[StringName] = R63Hex.KINDS.duplicate()
	for s: int in 20:
		rng.seed = s
		var first: StringName = R63Hex.pick(rng, all, none)
		var used: Array[StringName] = [first]
		var second: StringName = R63Hex.pick(rng, all, used)
		assert_str(String(second)).is_not_equal(String(first))
	var only_special: Array[StringName] = [&"special"]
	assert_str(String(R63Hex.pick(rng, only_special, none))).is_equal("special")
	assert_str(String(R63Hex.pick(rng, none, none))).is_equal("")


func test_one_blow_across_both_lines_queues_two_hexes_and_the_plea_clears_the_seal() -> void:
	_row(true)
	var b: R59Boss = R59Boss.new()
	_owner = b
	add_child(b)
	b.started = true
	b.health.take(int(float(b.health.max_hp) * 0.70))  # 100 % -> 30 %: crosses 66 % and 33 % in one blow (DAMAGE x10)
	b._check_lines()
	assert_int(b._r63_hex_due).override_failure_message("both lines owe a hex, cast one at a time").is_equal(2)
	R63Hex.seal(b, &"special")
	F2Tunables.set_value(BossDeath.ROW, false)  # no death film for a bare boss with no hero
	b.health.take(b.health.hp - b.health.floor_hp)
	b._check_lines()  # the plea (or, with R61 NO CHOICE, the kill): nothing stays sealed
	assert_str(String(R63Hex.sealed())).is_equal("")


func test_with_the_row_off_no_hex_is_owed() -> void:
	_row(false)
	var b: R59Boss = R59Boss.new()
	_owner = b
	add_child(b)
	b.started = true
	b.health.take(int(float(b.health.max_hp) * 0.70))
	b._check_lines()
	assert_int(b._r63_hex_due).is_equal(0)


func test_the_sealed_double_jump_and_grapple_are_gone_from_the_hero() -> void:
	_holder = Node2D.new()
	add_child(_holder)
	var h: Hero = (load(HERO) as PackedScene).instantiate() as Hero
	_holder.add_child(h)
	h.has_double_jump = true
	assert_int(h.air_jump_max()).is_greater(0)
	var o: Node = _owner_in_tree()
	R63Hex.seal(o, &"double_jump")
	assert_int(h.air_jump_max()).is_equal(0)
	R63Hex.seal(o, &"grapple")
	assert_int(h.air_jump_max()).is_greater(0)
	assert_bool(h.grapple.enabled()).is_false()
	R63Hex.clear(o)
