extends GdUnitTestSuite
## Run 03 A3 (GG, 8 Nov: "grapple like Terraria", "you must be able to grapple while attacking", "the beam cuts off, it must cover the full length of the
## screen, up to the first wall"). Measured on the real hero with injected input:
##   the hook flies fast, the pull speeds up, letting go keeps ALL the speed for 24 ticks (0.4 s) and then normal air control, a jump off the rope adds a boost
##   an attack, a cast and a second throw run while hooked and the hook STAYS (the F2 switch gives the old "an attack lets go" back)
##   the beam is as long as the distance to the first wall or the screen edge at several of the 16 aims, tiled by whole-pixel pieces, with an end burst on the wall
## The numbers it measured are written to logs/lane_a/a3_numbers.txt (the block report quotes them).

const FLOOR_Y: float = MoveKit.FLOOR_Y  ## 448
const CHEST_Y: float = FLOOR_Y - 30.0
const NUMBERS: String = "res://logs/lane_a/a3_numbers.txt"

var _hero: Hero
var _numbers: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	F2Tunables.set_value(&"grapple_style", 1.0)  # Run 07 main: these cases test the Run 03 / Run 06 grapple (GRAPPLE STYLE 1); TERRARIA is r7_main_grapple_test
	F2Tunables.set_value(&"r12c_beam_line", false)  # Run 12 C1: these pin the Run 03 pieces and end burst; the one drawn line is r12c_beam_line_test
	F2Tunables.set_value(&"r12c_beam_commit", false)  # Run 12 C3: the length from the hand (the committed beam starts 7 px out: r12c_commit_test)
	HeroHud.enabled = false
	_numbers.clear()


func after_test() -> void:
	for a: StringName in [&"grapple", &"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.end_test()
	if not _numbers.is_empty():
		var f: FileAccess = FileAccess.open(NUMBERS, FileAccess.READ_WRITE if FileAccess.file_exists(NUMBERS) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			for n: String in _numbers:
				f.store_line(n)


func _arena(aim: Vector2, weapon: StringName = &"ferrum") -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.relics.set_from(["line"])
	F2Tunables.set_value(&"grapple_preset", 2)  # Run 06 C0: this suite pins the OLD (Run 03 A3, fast) grapple; the new presets have tests/r6_c0_grapple_test.gd
	_hero.combat.set_slot(&"a", weapon)
	_hero.grapple.aim_point = aim
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Presses the grapple key and counts the physics frames until the hook latches (-1 = never).
func _throw_and_latch(max_ticks: int = 40) -> int:
	Input.action_press(&"grapple")
	await _wait(1)
	Input.action_release(&"grapple")
	for i: int in max_ticks:
		if _hero.grapple.latches > 0:
			return i + 1
		await _wait(1)
	return -1


func _note(line: String) -> void:
	_numbers.append(line)


# ------------------------------------------------------------------ the new feel
func test_the_hook_flies_fast_and_the_pull_covers_120_px_in_well_under_the_old_time() -> void:
	_arena(Vector2(160.0, CHEST_Y - 4.0))
	MoveKit.box(_hero.get_parent(), Rect2(120, 300, 60, 200))  # a wall face 120 px to the right
	await _wait(2)
	var t_throw: int = await _throw_and_latch()
	assert_int(t_throw).override_failure_message("the hook never latched").is_greater(0)
	assert_int(t_throw).override_failure_message("the hook took %d ticks to fly 120 px" % t_throw).is_less_equal(6)
	var x_latch: float = _hero.global_position.x
	var t_pull: int = 0
	while _hero.grapple.phase == Grapple.PHASE_PULL and t_pull < 40:
		await _wait(1)
		t_pull += 1
	assert_str(String(_hero.grapple.phase)).is_equal("hold")
	var moved: float = _hero.global_position.x - x_latch
	_note("DIAG pull: anchor %s kind %s hero %s hand %s still %d stall %d" % [_hero.grapple.anchor, _hero.grapple.anchor_kind, _hero.global_position, _hero.grapple.pull_point(), _hero.grapple._still, _hero.grapple._stall])
	assert_float(moved).override_failure_message("the hand moved %.1f px" % moved).is_greater(90.0)  # from the latch tick to the wall (the body stops at the face)
	assert_int(t_pull).override_failure_message("the pull took %d ticks" % t_pull).is_less_equal(9)  # the old pull (11 px/tick) took 11
	_note("A3 throw: a hook 120 px away latches %d ticks after the key press (the old 12 px/tick hook: 11)" % t_throw)
	_note("A3 pull: %d ticks (%.2f s) after the latch tick to cover %.0f px of the 120 (the old flat 11 px/tick: about 11 ticks); commanded %.0f px, the last step %.0f px/tick" % [t_pull, float(t_pull) / 60.0, moved, _hero.grapple.pulled_px, _hero.grapple.pull_speed_now])


func test_with_the_new_feel_off_the_hook_and_pull_are_the_old_ones() -> void:
	_arena(Vector2(160.0, CHEST_Y - 4.0))
	F2Tunables.set_value(&"a3_grapple_v2", false)
	MoveKit.box(_hero.get_parent(), Rect2(120, 300, 60, 200))
	await _wait(2)
	var t_throw: int = await _throw_and_latch()
	assert_int(t_throw).is_greater_equal(9)  # 12 px per tick
	await _wait(1)
	assert_float(_hero.grapple.pull_speed_now).override_failure_message("the old pull is a flat 11 px/tick").is_between(10.0, 11.5)


func test_letting_go_keeps_all_the_speed_for_24_ticks_then_normal_air_control() -> void:
	_arena(Vector2(0.0, 0.0))
	_hero.global_position = Vector2(0.0, 100.0)
	_hero.velocity = Vector2(900.0, -300.0)
	_hero.set_state(&"air")
	_hero.grapple.keep_until = _hero.tick + 24
	var vx0: float = 900.0
	var worst: float = 0.0
	for i: int in 23:
		await _wait(1)
		worst = maxf(worst, absf(_hero.velocity.x - vx0))
	assert_float(worst).override_failure_message("the speed changed by %.1f px/s inside the 0.4 s window" % worst).is_less(1.0)
	await _wait(18)  # past the window: the air takes the speed down toward the air speed
	assert_float(_hero.velocity.x).override_failure_message("still %.0f px/s 18 ticks after the window" % _hero.velocity.x).is_less(vx0 - 20.0)
	_note("A3 release: speed kept inside the 24-tick window: worst change %.2f px/s of %.0f; %.0f px/s 18 ticks after it" % [worst, vx0, _hero.velocity.x])


func test_a_jump_off_the_pull_keeps_the_speed_and_adds_the_boost() -> void:
	_arena(Vector2(170.0, CHEST_Y - 100.0))
	MoveKit.box(_hero.get_parent(), Rect2(150, -400, 60, 900))  # a wall face 150 px to the right, the hook goes up and right: he leaves the floor at once
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	await _wait(3)
	var before: Vector2 = _hero.velocity
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_int(_hero.grapple.releases).is_equal(1)
	assert_str(String(_hero.grapple.last_release["how"])).is_equal("jump")
	assert_float(float(_hero.grapple.last_release["boost"])).override_failure_message("the boost is 3 px/tick = 180 px/s").is_equal_approx(180.0, 0.5)
	assert_bool(_hero.grapple.keeping()).is_true()
	var vx_rel: float = float(_hero.grapple.last_release["vx"])
	assert_float(absf(vx_rel)).override_failure_message("release vx %.0f, pull vx %.0f" % [vx_rel, before.x]).is_greater(absf(before.x) - 1.0)  # the boost only adds
	var trace: String = ""
	for i: int in 2:
		await _wait(1)
		trace += " [%s keep=%s vx=%.0f x=%.0f wall=%s]" % [_hero.state, _hero.grapple.keeping(), _hero.velocity.x, _hero.global_position.x, _hero.is_on_wall()]
	_note("TRACE" + trace)
	assert_float(_hero.velocity.x).override_failure_message("vx %.1f against %.1f at the release" % [_hero.velocity.x, vx_rel]).is_equal_approx(vx_rel, absf(vx_rel) * 0.02)
	_note("A3 jump release: pull vx %.0f px/s, released with vx %.0f (boost 180), kept %.0f px/s 2 ticks later" % [before.x, vx_rel, _hero.velocity.x])


func test_the_boost_row_sets_the_boost() -> void:
	_arena(Vector2(160.0, CHEST_Y - 4.0))
	F2Tunables.set_value(&"a3_jump_boost", 0.0)
	MoveKit.box(_hero.get_parent(), Rect2(150, 300, 60, 200))
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	await _wait(1)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_float(float(_hero.grapple.last_release["boost"])).is_equal(0.0)


# ------------------------------------------------------------------ attack while hooked
func test_an_attack_starts_while_hooked_and_the_hook_stays() -> void:
	_arena(Vector2(160.0, CHEST_Y - 4.0))
	MoveKit.box(_hero.get_parent(), Rect2(120, 300, 60, 200))
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	await _wait(1)
	assert_str(String(_hero.state)).is_equal("grapple")
	Input.action_press(&"attack_a")
	await _wait(3)
	assert_bool(_hero.combat.is_busy()).override_failure_message("the swing never started on the rope").is_true()
	assert_str(String(_hero.state)).override_failure_message("the swing took the hero out of the rope").is_equal("grapple")
	assert_int(_hero.grapple.releases).is_equal(0)
	var trace: String = ""
	for i: int in 25:
		await _wait(1)
		if i % 4 == 0 or _hero.grapple.releases > 0:
			trace += " [%s %s rel=%d busy=%s how=%s anchor=%s hand=%s]" % [_hero.state, _hero.grapple.phase, _hero.grapple.releases, _hero.combat.is_busy(), _hero.grapple.last_release.get("how", ""), _hero.grapple.anchor, _hero.grapple.pull_point()]
	Input.action_release(&"attack_a")
	for i: int in 50:
		await _wait(1)
		if i % 10 == 0 or _hero.grapple.releases > 0:
			trace += " [%s %s rel=%d busy=%s last=%s]" % [_hero.state, _hero.grapple.phase, _hero.grapple.releases, _hero.combat.is_busy(), _hero.grapple.last_release.get("how", "")]
	_note("TRACE2" + trace)
	assert_int(_hero.grapple.releases).override_failure_message("an attack let go of the hook").is_equal(0)
	assert_bool(_hero.grapple.attached()).is_true()
	assert_str(String(_hero.state)).is_equal("grapple")
	assert_bool(_hero.combat.is_busy()).is_false()


func test_a_cast_goes_off_while_pulling_and_the_pull_goes_on() -> void:
	_arena(Vector2(220.0, CHEST_Y - 4.0), &"arcanum")
	MoveKit.box(_hero.get_parent(), Rect2(200, 300, 60, 200))
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var x0: float = _hero.global_position.x
	Input.action_press(&"attack_a")
	await _wait(8)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.shots).override_failure_message("no bolt left the hand while hooked").is_greater_equal(1)
	assert_float(_hero.global_position.x).override_failure_message("the pull stopped while casting").is_greater(x0 + 40.0)
	assert_int(_hero.grapple.releases).is_equal(0)


func test_with_attack_while_hooked_off_an_attack_lets_go_as_before() -> void:
	_arena(Vector2(160.0, CHEST_Y - 4.0))
	F2Tunables.set_value(&"a3_attack_hooked", false)
	MoveKit.box(_hero.get_parent(), Rect2(120, 300, 60, 200))
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	await _wait(1)
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	assert_int(_hero.grapple.releases).is_equal(1)
	assert_str(String(_hero.state)).is_equal("attack")


func test_a_jump_during_a_swing_on_the_rope_lets_go_and_the_move_goes_on_in_the_air() -> void:
	_arena(Vector2(160.0, CHEST_Y - 4.0))
	MoveKit.box(_hero.get_parent(), Rect2(120, 300, 60, 200))
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	await _wait(1)
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	assert_bool(_hero.combat.is_busy()).is_true()
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_int(_hero.grapple.releases).is_equal(1)
	assert_str(String(_hero.state)).override_failure_message("the move did not go on as an air move").is_equal("attack")
	assert_float(_hero.velocity.y).is_less(0.0)


func test_the_pull_has_its_own_legs_drawing() -> void:
	_arena(Vector2(160.0, CHEST_Y - 100.0))
	MoveKit.box(_hero.get_parent(), Rect2(120, 100, 60, 400))
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var rv: HeroRigVisual = _hero.visual as HeroRigVisual
	assert_object(rv).is_not_null()
	await _wait(1)
	if _hero.grapple.phase == Grapple.PHASE_PULL:
		var pick: StringName = rv.call(&"_pick_rig")
		assert_bool(String(pick).begins_with("grapple_pull")).override_failure_message("the pull showed '%s'" % pick).is_true()


# ------------------------------------------------------------------ the beam
func _beam_hero() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"arcanum")
	F2Tunables.set_value(&"r7b_beam_walls", true)  # Run 07 B: this suite pins the Run 03 beam (a wall stops it, a short charge is a share); the new defaults have tests/r7_b2_gg_test.gd
	F2Tunables.set_value(&"r7b_beam_tap_full", false)
	return _hero


func _fire(aim: int, id: StringName = &"arcanum_beam") -> Vector2:
	_hero.combat.aim_index = aim
	var origin: Vector2 = _hero.global_position + Vector2(10.0, -30.0)
	return _hero.combat._fire_beam(_hero.combat.attacks[id] as AttackData, origin, 1)


func _elev(aim: int) -> float:
	return deg_to_rad(-90.0 + 12.0 * float(aim))


func _covered(beam: Dictionary) -> float:
	var out: float = 0.0
	for pc: Dictionary in (beam["pieces"] as Array[Dictionary]):
		var len_px: float = 40.0
		if pc["id"] == &"arcanum_ray_20":
			len_px = 20.0
		elif pc["id"] == &"arcanum_ray_10":
			len_px = 10.0
		out = maxf(out, float(pc["off"]) + len_px)
	return out


func test_the_beam_is_as_long_as_the_distance_to_the_first_wall_at_several_aims() -> void:
	_beam_hero()
	MoveKit.box(_hero.get_parent(), Rect2(300, -1400, 80, 2800))  # a tall wall 300 px to the right
	await _wait(2)
	var origin: Vector2 = _hero.global_position + Vector2(10.0, -30.0)
	var walls: int = 0
	var edges: int = 0
	for aim: int in [8, 9, 10, 11, 12, 14]:  # elevations +6, +18, +30, +42, +54, +78 degrees (0 = straight down, 15 = straight up)
		var end: Vector2 = _fire(aim)
		var beam: Dictionary = _hero.combat.last_beam
		var e: float = _elev(aim)
		var dir: Vector2 = Vector2(cos(e), -sin(e))
		var to_wall: float = (300.0 - origin.x) / cos(e)
		var to_edge: float = HeroCombat.rect_exit(origin, dir, _hero.combat._view_rect()) + HeroCombat.BEAM_EDGE_PAD
		var expect: float = minf(to_wall, to_edge)  # whichever is closer
		assert_bool(bool(beam["wall"])).override_failure_message("aim %d: wall flag %s, wall %.1f edge %.1f" % [aim, beam["wall"], to_wall, to_edge]).is_equal(to_wall < to_edge)
		walls += 1 if to_wall < to_edge else 0
		edges += 1 if to_wall >= to_edge else 0
		assert_float(float(beam["length"])).override_failure_message("aim %d: length %.1f, wall at %.1f, screen edge at %.1f" % [aim, float(beam["length"]), to_wall, to_edge]).is_equal_approx(expect, 1.5)
		assert_float(end.distance_to(origin)).is_equal_approx(float(beam["length"]), 0.5)
		assert_float(_covered(beam)).override_failure_message("aim %d: the pieces cover %.0f of %.0f px" % [aim, _covered(beam), expect]).is_equal_approx(expect, 5.0)
		_note("A3 beam aim %d (%+d deg): wall at %.1f px, screen edge at %.1f px, beam %.1f px (%s), pieces cover %.0f px, %d pieces" % [aim, roundi(rad_to_deg(e)), to_wall, to_edge, float(beam["length"]), "wall" if to_wall < to_edge else "edge", _covered(beam), (beam["pieces"] as Array).size()])
	assert_int(walls).override_failure_message("no aim ended on the wall").is_greater_equal(2)
	assert_int(edges).override_failure_message("no aim ended on the screen edge").is_greater_equal(1)
	# a downward aim ends on the floor, not on the far wall
	_fire(4)  # -42 degrees: the floor is 30 px under the hand
	var down: Dictionary = _hero.combat.last_beam
	assert_float(float(down["length"])).is_equal_approx(30.0 / sin(deg_to_rad(42.0)), 1.5)


func test_with_no_wall_the_beam_runs_to_the_screen_edge_not_200_px() -> void:
	_beam_hero()
	await _wait(2)
	var origin: Vector2 = _hero.global_position + Vector2(10.0, -30.0)
	for aim: int in [8, 11, 13]:
		_fire(aim)
		var beam: Dictionary = _hero.combat.last_beam
		var e: float = _elev(aim)
		var dir: Vector2 = Vector2(cos(e), -sin(e))
		var expect: float = HeroCombat.rect_exit(origin, dir, _hero.combat._view_rect()) + HeroCombat.BEAM_EDGE_PAD
		assert_bool(bool(beam["wall"])).is_false()
		assert_float(float(beam["length"])).override_failure_message("aim %d: %.1f px, the screen edge is %.1f px away" % [aim, float(beam["length"]), expect]).is_equal_approx(expect, 1.5)
	_fire(8)  # almost level: it covers the picture's width (the hand is 10 px right of the middle: 320 - 10)
	assert_float(float(_hero.combat.last_beam["length"])).is_greater(300.0)
	_note("A3 beam, no wall, aim 8 (+6 deg): %.1f px (the old beam: 200); the screen edge is 640 x 360 around the camera" % float(_hero.combat.last_beam["length"]))


func test_the_old_fixed_length_and_the_old_tail_are_one_switch_away() -> void:
	_beam_hero()
	await _wait(2)
	F2Tunables.set_value(&"a3_beam_full", false)
	_fire(8)
	assert_float(float(_hero.combat.last_beam["length"])).is_equal_approx(200.0, 0.5)
	F2Tunables.set_value(&"a3_beam_exact", false)
	_fire(8)
	for pc: Dictionary in (_hero.combat.last_beam["pieces"] as Array[Dictionary]):
		assert_str(String(pc["id"])).is_equal("arcanum_ray")  # only whole 40 px pieces
	F2Tunables.set_value(&"a3_beam_full", true)
	F2Tunables.set_value(&"a3_beam_small", 0.5)
	_fire(8, &"arcanum_beam_small")
	var small: float = float(_hero.combat.last_beam["length"])
	_fire(8)
	assert_float(small).override_failure_message("a short charge is the SMALL BEAM SHARE of the full beam").is_equal_approx(float(_hero.combat.last_beam["length"]) * 0.5, 2.0)


func test_the_end_burst_sits_on_the_wall_where_the_beam_stops_and_a_screen_edge_has_none() -> void:
	_beam_hero()
	MoveKit.box(_hero.get_parent(), Rect2(200, -1400, 80, 2800))
	await _wait(2)
	var end: Vector2 = _fire(9)
	var fx: Node = _hero.get_parent().get_node("Effects")
	var found: Array[Vector2] = []
	var starts: int = 0
	for c: Node in fx.get_children():
		if String(c.name).begins_with("arcanum_ray_end"):
			found.append((c as Node2D).global_position)
		if String(c.name).begins_with("arcanum_ray_source"):
			starts += 1
	assert_int(found.size()).override_failure_message("end bursts: %d" % found.size()).is_equal(1)
	assert_vector(found[0]).is_equal(end.round())
	assert_int(starts).is_equal(1)  # the start cap at the hand
	# no wall: the beam ends past the picture and adds no burst
	for c: Node in fx.get_children():
		c.queue_free()
	await _wait(2)
	MoveKit.drop(_hero)
	_beam_hero()
	await _wait(2)
	_fire(9)
	for c: Node in _hero.get_parent().get_node("Effects").get_children():
		assert_bool(String(c.name).begins_with("arcanum_ray_end")).override_failure_message("a burst at the screen edge").is_false()


func test_bodies_along_the_beam_are_hit_once() -> void:
	_beam_hero()
	await _wait(2)
	var dummies: Array[StrawDummy] = []
	for x: float in [90.0, 180.0, 260.0]:
		var d: StrawDummy = StrawDummy.new()
		d.position = Vector2(x, FLOOR_Y)
		_hero.get_parent().add_child(d)
		dummies.append(d)
	await _wait(2)
	_hero.combat.aim_index = 7  # -6 degrees: nearly level, 30 px up at the dummies' chest height is inside their body
	var hp0: Array[int] = []
	for d: StrawDummy in dummies:
		hp0.append(d.hit_count)
	_fire(7)
	await _wait(6)
	for i: int in dummies.size():
		assert_int(dummies[i].hit_count - hp0[i]).override_failure_message("dummy %d was hit %d times" % [i, dummies[i].hit_count - hp0[i]]).is_less_equal(1)
	var total: int = 0
	for i: int in dummies.size():
		total += dummies[i].hit_count - hp0[i]
	assert_int(total).override_failure_message("the beam hit nothing").is_greater_equal(1)
