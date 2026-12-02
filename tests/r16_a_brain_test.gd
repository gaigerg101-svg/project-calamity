extends GdUnitTestSuite
## Run 16 lane A: Desire's brain alone (game/bosses/desire_brain.gd; docs/design/DESIRE_FIGHT.md sections 2 and 4): the pick rules, the tempo and
## the aggression meter. No room is loaded.

var _b: DesireBrain


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireBrain.register_f2()
	DesireMoves.register_moves_f2()
	_b = DesireBrain.new()
	_b.rng.seed = 5
	_b.begin_phase(&"chamber")


func after_test() -> void:
	F2Tunables.end_test()


func _calm() -> Dictionary:
	return {"camp": false, "run": false, "above": false, "hug": false, "cornered": false}


## F7: no move more than twice in a row, at every health share, 2000 picks each.
func test_f7_no_move_three_times_in_a_row() -> void:
	for share: float in [1.0, 0.75, 0.6, 0.4, 0.1]:
		_b.begin_phase(&"chamber")
		var last: StringName = &""
		var row: int = 0
		for i: int in 2000:
			var id: StringName = _b.pick(share, _calm())
			assert_bool(id != &"").override_failure_message("no move at share %.2f, pick %d" % [share, i]).is_true()
			if id == &"":
				break
			row = row + 1 if id == last else 1
			last = id
			if row > 2:
				assert_int(row).override_failure_message("%s %d times in a row at share %.2f" % [id, row, share]).is_less_equal(2)
				break


## Research rule 1: a move passed over too often is forced, so nothing unlocked stays away for long.
func test_a_missed_move_is_forced() -> void:
	var since: Dictionary[StringName, int] = {}
	var worst: Dictionary[StringName, int] = {}
	for i: int in 2000:
		var id: StringName = _b.pick(0.4, _calm())
		for e_var: Variant in _b.table():
			var other: StringName = StringName(String((e_var as Dictionary)["id"]))
			since[other] = 0 if other == id else int(since.get(other, 0)) + 1
			worst[other] = maxi(int(worst.get(other, 0)), int(since[other]))
	for e_var: Variant in _b.table():
		var e: Dictionary = e_var
		var id2: StringName = StringName(String(e["id"]))
		assert_int(int(worst[id2])).override_failure_message("%s stayed away %d picks (cap %d)" % [id2, int(worst[id2]), int(e["miss_cap"])]).is_less_equal(int(e["miss_cap"]) + 3)
		assert_int(int(_b.picks.get(id2, 0))).is_greater(0)


## Introduce, then add: at full health only what is unlocked is picked.
func test_locked_moves_wait_for_their_health_share() -> void:
	for i: int in 300:
		var id: StringName = _b.pick(1.0, _calm())
		assert_float(float(_b.entry(id).get("unlock", 1.0))).is_greater_equal(1.0)


## What he does changes what it wants: a runner is chased (the Snatch's weight doubles).
func test_running_raises_the_chase_moves() -> void:
	var e: Dictionary = _b.entry(&"lunge")
	var calm: float = _b.weight_of(e, 1.0, _calm())
	var sit: Dictionary = _calm()
	sit["run"] = true
	assert_float(_b.weight_of(e, 1.0, sit)).is_greater(calm)
	for i: int in 130:
		_b.observe(0.0, 400.0)  # he keeps 400 px away
	assert_bool(_b.running()).is_true()
	for i: int in 160:
		_b.observe(100.0, 180.0)  # he stands on one spot
	assert_bool(_b.camping()).is_true()


## F4: while a hazard set stands it starts no second denial move.
func test_f4_no_second_denial_while_hazards_stand() -> void:
	var e: Dictionary = {"id": "grasp", "w": 2.0, "max_row": 1, "miss_cap": 5, "unlock": 1.0, "denial": true}
	assert_float(_b.weight_of(e, 1.0, _calm())).is_greater(0.0)
	_b.hazards_alive = true
	assert_float(_b.weight_of(e, 1.0, _calm())).is_equal(0.0)


## The aggression meter: it rises as he deals damage and parries, falls when he is hit, and sets the tempo (shorter breaths, bigger flurries, faster stalk).
func test_aggression_rises_with_damage_and_falls_when_he_is_hit() -> void:
	var a0: float = _b.aggr
	var calm_breath: int = _b.breath_f()
	var calm_stalk: float = _b.stalk_px()
	for i: int in 12:
		_b.on_damage(12)
	_b.on_parry()
	assert_float(_b.aggr).is_greater_equal(minf(a0 + 0.3, 1.0))  # Run 17: the base is higher (0.7), so the meter can top out at 1.0
	assert_int(_b.breath_f()).is_less(calm_breath)
	assert_float(_b.stalk_px()).is_greater(calm_stalk)
	assert_int(_b.flurry_n()).is_greater(1)
	var hot: float = _b.aggr
	_b.on_hero_hit()
	assert_float(_b.aggr).is_less(hot - 0.2)
	# and it drifts back to the phase's base
	for i: int in 60 * 120:
		_b.observe(0.0, 200.0)
	assert_float(_b.aggr).is_equal_approx(_b.base(), 0.02)


## Flurry, then a breath: inside a flurry the wait is the short link; when the flurry is spent it is the breath.
func test_flurry_then_breath() -> void:
	_b.aggr = 1.0
	_b.flurry_left = _b.flurry_n()
	var n: int = _b.flurry_left
	assert_int(n).is_between(2, 4)  # Run 17 balance pass: flurries of 2-4 (was 1-3)
	for k: int in n - 1:
		assert_int(_b.after_move()).is_equal(_b.link_f())
	var rest: int = _b.after_move()
	assert_int(rest).is_equal(_b.breath_f())
	assert_int(rest).is_greater(_b.link_f())
	assert_int(_b.breaths).is_equal(1)
	_b.aggr = 0.0
	_b.flurry_left = _b.flurry_n()
	assert_int(_b.after_move()).is_equal(_b.breath_f())  # calm: one move, then it rests


## F12: after he is hit no tell starts for the mercy ticks.
func test_f12_mercy_after_a_hit() -> void:
	for i: int in 10:
		_b.observe(0.0, 200.0)
	_b.on_hero_hit()
	assert_bool(_b.mercy()).is_true()
	var m: int = int(F2Tunables.get_f(&"brain_mercy_f", 45.0))  # F2 FINALE > MERCY (60 since Build 3's balance pass)
	assert_int(m).is_greater_equal(30)  # Run 17 balance pass: mercy 36 (was 60, then 45)
	for i: int in m - 1:
		_b.observe(0.0, 200.0)
	assert_bool(_b.mercy()).is_true()
	_b.observe(0.0, 200.0)
	assert_bool(_b.mercy()).is_false()

