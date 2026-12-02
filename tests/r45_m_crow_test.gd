extends GdUnitTestSuite
## Run 45 lane M (GG 19 Nov "crow enemy just floats and its attack looks awful", 22 Nov "too small, harder, with effects"): the redone Rot Crow (F2 R45 REAL ATTACKS ON, data r45m.on).
##   * the bigger PixelLab raven: its hurtbox is the big one (data r45m.data) and the dive plays its own drawn clips, the shallow band or the steep band by the locked line;
##   * it swoops in PAIRS: after the first swoop a short gap (26 ticks) and its 38-tick tell again, after the second a long rest (110): the cooldown the attack leaves is 26 then 110, alternating;
##   * OFF (row off, or the kind's flag off) = the Run 35 crow exactly (small hurtbox, no pairs).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	HeroHud.enabled = false


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _place(dx: float) -> RotCrow:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	var e: RotCrow = (load("res://game/enemies/forest/rot_crow.tscn") as PackedScene).instantiate() as RotCrow
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func test_off_is_the_small_crow_and_on_is_the_big_raven() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45: the row is ON by default now; this test pins the OFF side
	var off: RotCrow = _place(60.0)
	await get_tree().physics_frame
	assert_bool(off.r45_on).is_false()
	var h0: Array = off.data.get("hurtbox", []) as Array
	assert_float(float(h0[3])).override_failure_message("OFF: the Run 35 hurtbox (22 px tall)").is_less_equal(30.0)
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var e: RotCrow = (load("res://game/enemies/forest/rot_crow.tscn") as PackedScene).instantiate() as RotCrow
	e.position = Vector2(60.0, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	await get_tree().physics_frame
	assert_bool(e.r45_on).is_true()
	var h1: Array = e.data.get("hurtbox", []) as Array
	assert_float(float(h1[3])).override_failure_message("ON: the big raven's hurtbox is about 64 px tall").is_greater_equal(56.0)
	var art: EnemyArt = e.art
	for c: StringName in [&"dive_tell", &"dive_strike", &"dive_steep", &"dive_recover", &"fly_r45", &"idle_r45"]:
		assert_bool(art.has_clip(c)).override_failure_message("the sheet has the clip %s" % c).is_true()
	assert_int(art.frame_count(&"dive_steep")).is_between(2, 3)


func test_a_swoop_that_landed_rests_long_and_the_next_one_starts_a_new_pair() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var e: RotCrow = _place(70.0)
	await get_tree().physics_frame
	e.atk = {"cooldown_f": 26}
	e.r45_pair = 1
	e.r45_dmg0 = e.damage_dealt
	e.damage_dealt += 1
	e._end_attack()
	assert_int(e.cooldown_f).override_failure_message("a swoop that hit leaves the long rest (110), got %d" % e.cooldown_f).is_equal(110)
	assert_int(e.r45_pair).is_equal(0)
	e.atk = {"cooldown_f": 26}
	e.r45_dmg0 = e.damage_dealt
	e._end_attack()
	assert_int(e.cooldown_f).override_failure_message("a swoop that missed leaves its own gap").is_equal(26)


func test_the_raven_never_climbs_off_the_screen() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var e: RotCrow = _place(70.0)
	var top: float = 0.0
	for i: int in 1800:
		await get_tree().physics_frame
		if _hero != null:
			_hero.global_position = Vector2(0.0, FLOOR_Y)
			_hero.velocity = Vector2.ZERO
		if e.r35_ph >= 1:
			top = maxf(top, FLOOR_Y - e.global_position.y)
	assert_float(top).override_failure_message("the raven's feet rose %.0f px over the hero's (ceiling 120 + the turn)" % top).is_less_equal(175.0)
	assert_float(top).override_failure_message("it did fly (rose %.0f)" % top).is_greater(40.0)


func test_it_swoops_in_pairs_a_short_gap_then_a_long_rest() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var e: RotCrow = _place(70.0)
	var seen: Array[int] = []
	var prev: StringName = &""
	var clips: Dictionary = {}
	for i: int in 2600:
		await get_tree().physics_frame
		if _hero != null:
			_hero.global_position = Vector2(0.0, FLOOR_Y)
			_hero.velocity = Vector2.ZERO
		if e.state == &"attack":
			clips[String(e.clip)] = true
		if prev == &"recover" and e.state != &"recover":
			seen.append(e.cooldown_f)  # the attack's end sets the gap
		prev = e.state
		if seen.size() >= 4:
			break
	assert_int(seen.size()).override_failure_message("the crow swooped at least 4 times in 2600 ticks (saw %d)" % seen.size()).is_greater_equal(4)
	assert_int(seen[0]).override_failure_message("the first swoop of a pair leaves a 26-tick gap (cooldown %d)" % seen[0]).is_between(22, 26)
	assert_int(seen[1]).override_failure_message("the second leaves the long rest (cooldown %d)" % seen[1]).is_between(105, 110)
	assert_int(seen[2]).is_between(22, 26)
	assert_bool(clips.has("dive_strike") or clips.has("dive_steep")).override_failure_message("the dive plays its drawn strike clips: %s" % str(clips.keys())).is_true()
