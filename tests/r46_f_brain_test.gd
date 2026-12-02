extends GdUnitTestSuite
## Run 46 lane F: the new brain's rules (docs/goal46/ITER_F.md): the selector (no repeat, reach and height bands, forced picks, chains from links), the learned tempo,
## the stagger (a punished finisher opens the cyan ring), the ride's x2, and THE SOCKET: the back ring sits on a drawn pixel of every stagger / ridden frame (red team 6).

var boss: RimefangR46 = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)  # Run 49: this suite tests the R46 shaft and its fight (the R49 DEN row is the den's: tests/r49_f_*)
	RimefangR46.seen.clear()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	RimefangR46.seen.clear()
	F2Tunables.end_test()


func _sel() -> R46Selector:
	return R46Selector.new(RimefangR46.r46_data()["moves"] as Dictionary, 3)


func _ctx(dx: float, dy: float, forced: StringName = &"", prev: StringName = &"") -> Dictionary:
	return {"phase": 1, "now": 0, "dx": dx, "dy": dy, "forced": forced, "chain_prev": prev, "has_walls": true, "span": 700.0, "high_anchor": true, "high_dy": 90.0}


func test_never_the_same_move_twice_in_a_row() -> void:
	var s: R46Selector = _sel()
	var last: StringName = &""
	for i: int in 200:
		var c: Dictionary = _ctx(float(40 + (i * 37) % 400), 0.0)
		c["now"] = i * 400  # past every cooldown
		var id: StringName = s.pick(c)
		assert_bool(id != last).override_failure_message("picked %s twice in a row (pick %d)" % [id, i]).is_true()
		last = id


func test_reach_and_height_bands() -> void:
	var s: R46Selector = _sel()
	for i: int in 60:
		var c: Dictionary = _ctx(400.0, 0.0)
		c["now"] = i * 400
		var id: StringName = s.pick(c)
		assert_bool(id == &"claw_string").override_failure_message("the claws were picked 400 px away (reach 30-170)").is_false()
	for i2: int in 60:
		var c2: Dictionary = _ctx(100.0, 200.0)  # he is 200 px above her footing
		c2["now"] = i2 * 400 + 30000
		var id2: StringName = s.pick(c2)
		var h: String = String(s.row(id2).get("height", "any"))
		assert_str(h).override_failure_message("a ground move (%s) was picked at a hero 200 px up" % id2).is_not_equal("ground")


func test_forced_picks() -> void:
	var s: R46Selector = _sel()
	assert_str(String(s.pick(_ctx(20.0, 0.0, &"hug")))).is_equal("back_leap")
	for i: int in 20:
		var c: Dictionary = _ctx(600.0, 0.0, &"kite")
		c["now"] = i * 400
		var id: StringName = s.pick(c)
		assert_bool((s.row(id).get("tags", []) as Array).has("closer")).override_failure_message("a kite pick %s is not a closer" % id).is_true()
		var c2: Dictionary = _ctx(200.0, 0.0, &"camp")
		c2["now"] = i * 400 + 200
		var id2: StringName = s.pick(c2)
		assert_bool((s.row(id2).get("tags", []) as Array).has("area")).override_failure_message("a camp pick %s is not an area move" % id2).is_true()


func test_a_link_comes_from_the_last_moves_links() -> void:
	var s: R46Selector = _sel()
	for i: int in 40:
		var c: Dictionary = _ctx(150.0, 0.0, &"", &"claw_string")
		c["now"] = i * 400
		s.last_id = &"claw_string"
		var id: StringName = s.pick(c)
		if id == &"":
			continue
		assert_bool((s.row(&"claw_string").get("links", []) as Array).has(String(id))).override_failure_message("%s is not a link of claw_string" % id).is_true()


func _boss() -> RimefangR46:
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	boss = RimefangR46.make_for(null) as RimefangR46
	add_child(boss)
	boss.hurtbox.enabled = true
	boss.started = true
	boss._brain_start()
	return boss


func test_the_learned_tempo() -> void:
	var b: RimefangR46 = _boss()
	var row: Dictionary = b.sel.row(&"line_pounce")
	var tell: Array = row["tell"] as Array
	b.begin_move(&"line_pounce")
	assert_int(int(b.cur["tell_f"])).is_equal(int(tell[0]))
	RimefangR46.seen["line_pounce"] = 1
	b.begin_move(&"line_pounce")
	assert_int(int(b.cur["tell_f"])).is_between(int(tell[1]), int(tell[0]))
	RimefangR46.seen["line_pounce"] = 5
	b.begin_move(&"line_pounce")
	assert_int(int(b.cur["tell_f"])).is_equal(int(tell[1]))
	assert_int(int(tell[0])).is_greater_equal(30)
	assert_int(int(tell[1])).is_greater_equal(14)


func _hit(b: RimefangR46, dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.team = &"hero"
	b._on_hit(info)


func test_a_punished_finisher_opens_the_ring_once_per_chain() -> void:
	var b: RimefangR46 = _boss()
	b.begin_move(&"claw_string")
	b.cur["finisher"] = true
	b.fsm.change_state(&"recover")
	assert_bool(b.window_open).is_true()
	for i: int in 3:
		_hit(b, 2)
	assert_str(String(b.fsm.name_now())).override_failure_message("3 hits in the finisher's window did not stagger him").is_equal("open")
	assert_bool(b.rode_this_chain).is_true()
	b.fsm.tick()
	assert_bool(b.ring.parked).override_failure_message("the back ring did not show in OPEN").is_false()
	var bc: Color = R46BackRing.STUD_A
	assert_bool(bc.b > bc.r and bc.g > bc.r).override_failure_message("the back ring's studs are not cyan").is_true()
	b.fsm.change_state(&"recover")
	b.window_open = true
	for i2: int in 4:
		_hit(b, 2)
	assert_str(String(b.fsm.name_now())).override_failure_message("a second stagger in the same chain").is_equal("recover")


func test_ridden_hits_land_twice() -> void:
	var b: RimefangR46 = _boss()
	var hp0: int = b.health.hp
	b.fsm.change_state(&"ridden")
	_hit(b, 3)
	assert_int(hp0 - b.health.hp).override_failure_message("a hit while ridden did not land x2").is_equal(6)


func test_the_back_socket_sits_on_the_drawing() -> void:
	var b: RimefangR46 = _boss()
	var bad: Array[String] = []
	var n: int = 0
	for facing: int in [1, -1]:
		b.facing_f = facing
		for clip: String in ["stagger", "ridden"]:
			for seg: StringName in [&"tell", &"strike", &"recover"]:
				for i: int in 9:
					b.draw_seg(clip, seg, float(i) / 8.0, "", "pant")
					b.global_position = b._pos.round()
					var w: Vector2 = b.back_anchor_world()
					var cell: Vector2 = w - (b.body.global_position)
					var reg: Rect2 = b.body.region_rect
					var ok: bool = false
					for dy: int in [-1, 0, 1]:
						for dx: int in [-1, 0, 1]:
							var q: Vector2i = Vector2i(int(cell.x) + dx, int(cell.y) + dy)
							if b.look.opaque_at(b.body.texture, reg, b.body.flip_h, q):
								ok = true
					n += 1
					if not ok:
						bad.append("%s %s k%d facing %d at %s" % [clip, seg, i, facing, str(cell)])
	assert_int(n).is_greater(0)
	assert_array(bad).override_failure_message("the back ring is off the drawn body: %s" % str(bad.slice(0, 6))).is_empty()
