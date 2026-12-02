extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "I actually am a big fan of those trees coming up on the side ... the sprite needs to look better ... make it brown, smoky, a dirt color"; the lead, 14:50: keep the Run 44 mossy trunk and a
## second copy rising 5-8 ticks later: two trunks closing in; the smoke billows low, clods fall with gravity, mostly gone by ~45 ticks): F2 WORLD > R45 ARENA LOCKS (ON by default since the lead's look). A RootGate (the
## Deep's arena gate) closes as TWO trunks (the Run 44 drawing, the second mirrored) that GROW up out of the floor over at least 20 ticks (the telegraph), the lead first and the other 6 ticks later, with a dirt burst at each foot and a heavy camera
## shake, the collider is on at once; it opens by sinking, the collider off at once, a light shake and a smaller burst. The dirt strip is whole-pixel (alpha 0 / 255) and soil brown only (never gold, never crimson); the
## low billow stays under ~30 px and everything is gone by 46 ticks; clods fall with gravity. Row OFF = Run 44 (no LockTrunk).

var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	LockTrunk.register_f2()  # pins go AFTER clear_for_test
	F2Tunables.set_value(LockTrunk.ROW, true)  # ON by default now; pinned so a later default change does not decide these look tests
	Juice.reset()
	_host = Node2D.new()
	add_child(_host)


func after_test() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"lock_dirt"):
		n.free()
	for n2: Node in get_tree().get_nodes_in_group(&"lock_dust"):
		n2.free()
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null
	Juice.reset()
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _gate(open_first: bool) -> RootGate:
	var g: RootGate = RootGate.new()
	g.start_open = open_first
	g.position = Vector2(100.0, 320.0)
	_host.add_child(g)
	return g


func _trunk(g: RootGate) -> LockTrunk:
	for c: Node in g.get_children():
		if c is LockTrunk:
			return c as LockTrunk
	return null


func test_a_close_grows_the_trunks_with_dirt_and_a_heavy_shake_and_the_collider_is_on_at_once() -> void:
	var g: RootGate = _gate(true)
	await _ticks(3)
	var t: LockTrunk = _trunk(g)
	assert_object(t).override_failure_message("the new look must own a LockTrunk").is_not_null()
	assert_float(t.shown).is_equal(0.0)
	g.close()
	await _ticks(3)  # the second foot's burst waits 6 ticks (its node exists at once)
	assert_int(get_tree().get_nodes_in_group(&"lock_dirt").size()).override_failure_message("a dirt burst at each of the two feet while it rises").is_equal(2)
	assert_int(get_tree().get_nodes_in_group(&"lock_dust").size()).override_failure_message("one low billow node").is_equal(1)
	assert_float(t.px_of(0)).override_failure_message("the lead has left the ground").is_greater(0.0)
	assert_float(t.px_of(1)).override_failure_message("the second trunk is 6 ticks behind: still under the floor at tick 3").is_equal(0.0)
	assert_bool(g.get_child_count() > 0 and not g.is_open).is_true()
	var has_cs: bool = false
	for c: Node in g.get_children():
		if c is CollisionShape2D and not (c as CollisionShape2D).disabled:
			has_cs = true
	assert_bool(has_cs).override_failure_message("the collider must be on at once").is_true()
	var seen: Array[float] = []
	for i: int in 12:
		await _ticks(2)
		seen.append(t.shown)
	for i: int in range(1, seen.size()):
		assert_float(seen[i]).override_failure_message("the trunk must only grow while it rises: %s" % [seen]).is_greater_equal(seen[i - 1])
	assert_float(seen[0]).is_less(t.full_h)
	await _ticks(RootGate.GROW_F + LockTrunk.RISE_F)
	assert_float(t.shown).is_equal(t.full_h)
	for i: int in LockTrunk.IDS.size():
		assert_float(t.px_of(i)).override_failure_message("trunk %d must stand at its own height" % i).is_equal(roundf(t.full_h * LockTrunk.HEIGHTS[i]))
	assert_int(LockTrunk.RISE_F).override_failure_message("the rise is the telegraph: at least 20 ticks").is_greater_equal(20)
	var heavy: bool = false
	for e: Dictionary in Juice.log:
		if e["kind"] == "shake_w" and String(e["source"]) == "w_heavy":
			heavy = true
	assert_bool(heavy).override_failure_message("a heavy camera shake as they rise").is_true()


func test_b_open_sinks_and_the_collider_goes_at_once() -> void:
	var g: RootGate = _gate(false)  # an exit gate: closed from the start
	await _ticks(3)
	var t: LockTrunk = _trunk(g)
	assert_float(t.shown).is_equal(t.full_h)
	g.open()
	await _ticks(2)
	var disabled_all: bool = true
	for c: Node in g.get_children():
		if c is CollisionShape2D and not (c as CollisionShape2D).disabled:
			disabled_all = false
	assert_bool(disabled_all).override_failure_message("the collider must go at once").is_true()
	await _ticks(LockTrunk.SINK_F + 4)
	assert_float(t.shown).is_equal(0.0)


func test_c_the_dirt_strip_is_whole_pixel_soil_brown() -> void:
	var img: Image = (load(LockTrunk.DIRT_PATH) as Texture2D).get_image()
	var ramp: Array[Color] = []
	for h: String in ["#2e1c17", "#4a2e22", "#6b4230", "#8f6a46", "#b8905f", "#d9bb8a"]:
		ramp.append(Color(h))
	var opaque: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			assert_bool(c.a == 0.0 or c.a == 1.0).override_failure_message("alpha %f at %d,%d" % [c.a, x, y]).is_true()
			if c.a == 1.0:
				opaque += 1
				var ok: bool = false
				for r: Color in ramp:
					if r.is_equal_approx(c):
						ok = true
				assert_bool(ok).override_failure_message("off-ramp colour %s at %d,%d" % [c.to_html(), x, y]).is_true()
	assert_int(opaque).is_greater(2000)
	assert_int(LockTrunk.dirt_frames().get_frame_count(&"burst")).is_greater_equal(14)
	assert_int(LockTrunk.dirt_frames().get_frame_count(&"burst")).override_failure_message("the burst is over in about 32 ticks, not the 74 of the first strip").is_less_equal(20)


func test_e_the_gate_has_two_trunks_the_second_follows_the_lead_by_4_to_9_ticks() -> void:
	assert_int(LockTrunk.IDS.size()).is_equal(2)
	assert_int(LockTrunk.DELAY_F[0]).is_equal(0)
	assert_int(LockTrunk.DELAY_F[1]).is_between(4, 9)
	var t: LockTrunk = LockTrunk.new()
	t.full_h = 270.0
	_host.add_child(t)
	for age: int in [1, 4, 6, 10, 20, 39]:
		t.set_age(age, true)
		assert_bool(t.px_of(0) >= t.px_of(1) or age >= 20).override_failure_message("the lead is never behind the followers early (age %d)" % age).is_true()
	t.set_age(5, true)
	assert_float(t.px_of(1)).is_equal(0.0)
	t.set_age(40, true)
	for i: int in LockTrunk.IDS.size():
		assert_float(t.px_of(i)).is_equal(roundf(270.0 * LockTrunk.HEIGHTS[i]))
	t.set_age(36, false)
	for i: int in LockTrunk.IDS.size():
		assert_float(t.px_of(i)).override_failure_message("sunk: every trunk is back under the floor").is_equal(0.0)


func test_f_the_billow_stays_low_the_clods_fall_and_all_is_gone_by_46_ticks() -> void:
	# gravity: a clod thrown up slows, turns and comes down, and rests on the floor (y = 0)
	var c: Dictionary = {"x": 0.0, "y": -4.0, "vx": 1.0, "vy": -3.0, "w": 3, "start": 0}
	var vys: Array[float] = []
	for i: int in 80:
		LockTrunk.step_clod(c)
		vys.append(float(c["vy"]))
	assert_float(float(c["y"])).override_failure_message("a clod ends on the floor").is_equal(0.0)
	assert_float(vys[3]).override_failure_message("vy grows by gravity each tick").is_greater(vys[0])
	assert_float(float(c["vy"])).is_equal(0.0)
	# the low dust: puffs never climb above 30 px (their centre + radius), the node frees itself by END_F after the last foot starts
	LockTrunk.puff(_host, Vector2(0.0, 0.0), false)
	var low: LockTrunk.LowDust = null
	for n: Node in get_tree().get_nodes_in_group(&"lock_dust"):
		low = n as LockTrunk.LowDust
	assert_object(low).is_not_null()
	var top: float = 0.0
	for tick: int in LockTrunk.END_F + LockTrunk.LowDust.END_F:
		await _ticks(1)
		if not is_instance_valid(low):
			break
		for p: Dictionary in low.puffs:
			top = minf(top, float(p["y"]) - float(int(p["r1"])))
	assert_float(top).override_failure_message("the billow rises at most ~30 px (top was %.1f)" % top).is_greater(-30.0)
	await _ticks(4)
	assert_bool(is_instance_valid(low)).override_failure_message("the low dust is gone after END_F ticks").is_false()


func test_d_the_row_off_is_run_44() -> void:
	F2Tunables.set_value(LockTrunk.ROW, false)
	var g: RootGate = _gate(true)
	await _ticks(3)
	assert_object(_trunk(g)).override_failure_message("OFF = Run 44: no LockTrunk").is_null()
	assert_bool(LockTrunk.DEFAULT_ON).override_failure_message("ON by default since the lead's look (MIGRATIONS[7] holds r45w_locks)").is_true()
