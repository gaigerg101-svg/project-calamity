extends GdUnitTestSuite
## Run 29 lane F: F2 WORLD > R29 SAPHEART SPEC. ON (default): the Sapheart on its spec's numbers (data/bosses/sapheart.json "r29_spec"
## merged over the base; docs/goal28/BOSSES.md section 1): one volley wave of 5-6 with no speed-up, ring 12 slow, spiral 2 arms, rain 2 waves,
## phase 1 = volley + pod + slam + root row, HP 200, the resting flesh dim amber. OFF: Run 28's numbers exactly (the base, untouched).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _boss: Sapheart


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Sapheart.register_f2()
	F2Tunables.set_value(Sapheart.R31_ROW, false)  # Run 31 B: this suite pins Run 30's fight (R31 SAPHEART REBUILT OFF = Run 30)


func after_test() -> void:
	if is_instance_valid(_boss):
		_boss.free()
	if is_instance_valid(_hero):
		ForestHazards.clear(get_tree())
		MoveKit.drop(_hero)
	_hero = null
	_boss = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _raw() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Sapheart.DATA_PATH)) as Dictionary


func test_on_by_default_the_numbers_are_the_specs() -> void:
	assert_bool(Sapheart.spec_on()).is_true()
	var d: Dictionary = Sapheart.data()
	var v: Dictionary = Sapheart.move(&"volley")
	assert_int(int(v["count"]) * int(v.get("waves", 1))).is_between(5, 6)
	assert_float(float(v.get("accel_to", 0.0))).is_less_equal(float(v["speed"]))  # no speed-up in phase 1
	assert_float(float(v["speed"])).is_less_equal(1.75)  # the spec 1.4 + 25% (the lead's spec check): 1.7 puts the bot in its band (ITER_F)
	var r: Dictionary = Sapheart.move(&"ring")
	assert_int(int(r["count"]) * int(r.get("rings", 1))).is_equal(12)
	assert_float(float(r["speed"])).is_less_equal(1.1)
	assert_int(int(Sapheart.move(&"spiral")["arms"])).is_equal(2)
	assert_int(int(Sapheart.move(&"rain")["waves"])).is_equal(2)
	var p1: Array = d["p1_moves"] as Array
	assert_array(p1).contains_exactly_in_any_order(["volley", "pod", "slam", "root_row"])
	assert_int(Sapheart.max_hp()).is_equal(200)
	# the fairness numbers the moves share are the base's (the overlay only changes counts, speeds and lists)
	assert_int(int(v["tell_f"])).is_greater_equal(30)


func test_off_gives_run_28s_numbers_exactly() -> void:
	F2Tunables.set_value(Sapheart.SPEC_ROW, false)
	assert_bool(Sapheart.spec_on()).is_false()
	var base: Dictionary = _raw()
	base.erase("r29_spec")
	base.erase("r31")  # Run 31 B: the rebuilt fight's block (laid over only with its row ON)
	var d: Dictionary = Sapheart.data()
	for k: Variant in base.keys():
		assert_str(JSON.stringify(d[k], "", true)).override_failure_message("OFF differs from Run 28 at %s" % k).is_equal(JSON.stringify(base[k], "", true))
	assert_int(int(Sapheart.move(&"volley")["waves"])).is_equal(3)
	assert_int(int(Sapheart.move(&"spiral")["arms"])).is_equal(3)
	assert_int(Sapheart.max_hp()).is_equal(280)


func test_live_volley_is_one_wave_and_the_resting_flesh_is_amber() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(300.0, FLOOR_Y))
	_boss = Sapheart.new()
	_boss.name = "Sapheart"
	_boss.floor_y = FLOOR_Y
	_boss.bounds = Vector2(32.0, 608.0)
	_boss.rest = Vector2(462.0, FLOOR_Y - 172.0)
	_hero.get_parent().add_child(_boss)
	_boss._pos = _boss.rest
	_boss.intro_f = 1
	_boss.opening_left.clear()
	_boss.gap_f = 9999
	for i: int in 4:
		await get_tree().physics_frame
	assert_int(_boss.health.max_hp).is_equal(200)
	assert_str(_boss.tex[&"idle_a"].resource_path).contains("sapheart29_idle_a")
	_boss.forced_queue = [&"volley"]
	_boss.gap_f = 0
	_boss.set_state(&"idle")
	var most: int = 0
	for i: int in 120:
		await get_tree().physics_frame
		most = maxi(most, ForestHazards.count(get_tree(), "spore"))
	assert_int(most).is_between(5, 6)


func _spawn() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(300.0, FLOOR_Y))
	_boss = Sapheart.new()
	_boss.name = "Sapheart"
	_boss.floor_y = FLOOR_Y
	_boss.bounds = Vector2(32.0, 608.0)
	_boss.rest = Vector2(462.0, FLOOR_Y - 172.0)
	_hero.get_parent().add_child(_boss)
	_boss._pos = _boss.rest
	_boss.intro_f = 1
	_boss.opening_left.clear()
	_boss.gap_f = 9999
	for i: int in 4:
		await get_tree().physics_frame


## The lead's B1 walk: the hit rim read as a full white outline; it lasts 2 frames at most, whatever the freeze.
func test_the_hit_rim_lasts_two_frames_even_frozen() -> void:
	await _spawn()
	_boss.add_hitstop(10)
	_boss.feedback_flash(20, false)
	assert_bool(HitReaction.of(_boss).is_flashing()).is_true()
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(HitReaction.of(_boss).is_flashing()).is_false()


## The lead's B1 walk: crimson in every tile after the tear; the tear and the fallen heart are amber (no tell, no danger).
func test_the_tear_and_the_fall_are_amber_not_crimson() -> void:
	await _spawn()
	_boss._begin_tear()
	for i: int in 30:
		await get_tree().physics_frame
	assert_str(String(_boss.pose)).is_equal("idle")
	_boss.health.hp = 1
	_boss._begin_plea()
	for i: int in 5:
		await get_tree().physics_frame
	assert_str(String(_boss.pose)).is_equal("idle")
	assert_str(_boss.body.texture.resource_path).contains("sapheart29_idle")
