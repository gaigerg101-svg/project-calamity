extends GdUnitTestSuite
## Run 58 lane B, item 1a: the Iron Procession's moves that almost never landed (docs/goal57/BOSS_DESIGN.md 13, 03:56): vent_burst CUT (no phase
## picks it), charge_stomp CUT (its string dropped: P3 plays the plain ram), leg_sweep REBUILT backward under the belly and started only while he
## stands in its lane (the UNDER sweep: its own rig pose, a wave from the rear foot forward under the belly), the ram kept (the gold beat). Pins: R57 WASTELAND BOSS ON, R57 MOONSHOT OFF (after F2Tunables.clear_for_test()).
## Seen red: test_no_phase_picks_the_cut_moves and test_p3_plays_the_ram on the Run 57 data (vent_burst in P2/P3, charge_stomp in P3, the ram P1-P2).

var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R57ProbeKit.release_all()
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	Kit.force_active = -1
	Kit.reset_story()
	F2Tunables.end_test()


func _make() -> R57Boss:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	b.global_position = Vector2(700.0, b.floor_y)
	b.facing = -1
	return b


func test_no_phase_picks_the_cut_moves() -> void:
	var b: R57Boss = await _make()
	for ph: int in [1, 2, 3]:
		b.phase = ph
		if ph >= 3:
			for k: Variant in b.parts.keys():
				(b.parts[k] as Dictionary)["broken"] = true
		var ids: Array[StringName] = b.available_moves()
		assert_bool(ids.has(&"vent_burst")).override_failure_message("vent_burst in P%d" % ph).is_false()
		assert_bool(ids.has(&"charge_stomp")).override_failure_message("charge_stomp in P%d" % ph).is_false()


func test_p3_plays_the_ram() -> void:
	var b: R57Boss = await _make()
	b.phase = 3
	for k: Variant in b.parts.keys():
		(b.parts[k] as Dictionary)["broken"] = true
	assert_bool(b.available_moves().has(&"ram")).is_true()
	assert_bool(b.available_moves().has(&"leap_slam")).is_true()


func test_the_under_sweep_starts_only_in_its_lane() -> void:
	var b: R57Boss = await _make()
	b.phase = 2
	var h: Hero = _room.hero
	h.global_position = Vector2(690.0, 296.0)  # under the belly (the lane runs from the rear foot at 754 to 604)
	assert_bool(b._r58b_in_sweep_lane()).is_true()
	h.global_position = Vector2(560.0, 296.0)  # 140 px in front: past the lane's end
	assert_bool(b._r58b_in_sweep_lane()).is_false()
	b.only_moves = [&"leg_sweep"]
	b.rng.seed = 5
	assert_str(String(b._pick_move())).is_equal("")  # out of the lane: no sweep
	h.global_position = Vector2(690.0, 296.0)
	assert_str(String(b._pick_move())).is_equal("leg_sweep")


func test_the_under_sweep_mark_lies_under_the_belly() -> void:
	var b: R57Boss = await _make()
	R57ProbeKit.start(_room, &"leg_sweep", 700.0, 10.0, 2)
	for i: int in 12:
		await get_tree().physics_frame
	var found: bool = false
	for m: Dictionary in b.danger_marks():
		if m["shape"] == &"sweep":
			found = true
			var r: Rect2 = m["rect"] as Rect2
			assert_float(r.end.x).is_equal_approx(754.0, 1.0)  # from the near rear foot ...
			assert_float(r.position.x).is_equal_approx(604.0, 1.0)  # ... forward under the belly and past the front feet (wave_px 150)
	assert_str(String(b.drawn_pose())).is_equal("sweep")  # its own drawing (the rig's row)
	assert_bool(found).is_true()


## Balance head 2 (the lead's 10:53 reading: the leap 6 of 14 deaths): the end-pocket rule holds with R57 MOONSHOT OFF too: at its end clamp (x 339 / 1405)
## the leap lands away from the seal (west landing from x >= 420, east landing to x <= 1324). Seen red: on head 1 the OFF row leapt in place (309..429).
func test_at_an_end_the_leap_lands_away_with_the_wreck_row_off() -> void:
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)
	for side: int in [-1, 1]:
		var bx: float = 339.0 if side < 0 else 1405.0
		_room = R57ProbeKit.make(get_tree())
		await get_tree().physics_frame
		await get_tree().physics_frame
		R57ProbeKit.start(_room, &"leap_slam", bx, -30.0 if side < 0 else 30.0, 3)
		var b: R57Boss = _room.boss
		var land: Rect2 = Rect2()
		for t: int in 40:
			await get_tree().physics_frame
			for m: Dictionary in b.danger_marks():
				if m["shape"] == &"landing":
					land = m["rect"] as Rect2
		if side < 0:
			assert_float(land.position.x).override_failure_message("west landing %s" % str(land)).is_greater_equal(420.0)
		else:
			assert_float(land.end.x).override_failure_message("east landing %s" % str(land)).is_less_equal(1324.0)
		_room.free()
		_room = null
		R57ProbeKit.release_all()
