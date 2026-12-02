extends GdUnitTestSuite
## Run 12 C3 + C4 (GG: big moves commit, the finger-gun pose, shake + impact frame on big releases, spam never shakes; the mage's slow-down cue).
##   * the laser keeps the direction it was fired in and turns toward a moved mouse at most LASER_TURN_DEG_F per tick (not at once);
##   * it starts BEAM_OUT_PX_LASER px out from the hand; he slows to COMMIT_SLOW_GROUND of his run speed while it fires; a dash ends it;
##   * the laser release shakes and shows an impact frame (Juice); a mashed sword string never shakes;
##   * HeroCombat.cast_slow_frac() rises as the pool drains, before the slow cast, and the CastCue stage steps with it.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	Juice.reset()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(weapon: StringName, x: float = 200.0) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body (the exact aim needs it, as in r11_abilities_test)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(x, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	Loadout._rmb[String(weapon)] = ""
	_hero.combat.set_option(&"infinite_mana", true)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(159.0, 0.0)
	await _wait(8)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(160.0, 0.0)
	await _wait(2)


func _tap_special() -> Beam:
	Input.action_press(&"attack_b")
	await _wait(2)
	Input.action_release(&"attack_b")
	for t: int in 60:
		await _wait(1)
		var b: Beam = _hero.combat.last_beam_node
		if b != null and is_instance_valid(b) and b.is_inside_tree():
			return b
	return null


func _elev(v: Vector2) -> float:
	return rad_to_deg(atan2(-v.y, v.x))


func test_the_laser_commits_turns_slowly_starts_out_from_the_hand_and_slows_him() -> void:
	await _setup(&"sagitta")
	var b: Beam = await _tap_special()
	assert_object(b).override_failure_message("no laser").is_not_null()
	var hand: Vector2 = _hero.combat.aim_socket(&"bow_string")
	var out: float = hand.distance_to(b.origin)
	assert_float(out).override_failure_message("the laser starts %.1f px from the hand" % out).is_greater_equal(HeroCombat.BEAM_OUT_PX_LASER - 1.5)
	for i: int in 30:  # the laser's own hit-stop (it lands on the lab's dummies) freezes him and the beam first
		if _hero.hitstop_f <= 0:
			break
		await _wait(1)
	var e0: float = _elev(b.dir)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(100.0, -100.0)  # the mouse jumps to ~45 degrees up
	Input.action_press(&"move_right")
	await _wait(6)
	var x0: float = _hero.global_position.x
	var vs: Array[String] = []
	for i: int in 6:
		await _wait(1)
		vs.append("%.0f/%s/%s" % [_hero.velocity.x, _hero.combat.beam_committing(), _hero.state])
	print("r12c commit v: " + ", ".join(vs))
	var vx: float = absf(_hero.global_position.x - x0) / 6.0 * 60.0  # px/s over the last 6 ticks (a hit-stop tick counts as 0)
	var e1: float = _elev(b.dir)
	var turned: float = absf(e1 - e0)
	Input.action_release(&"move_right")
	print("r12c commit debug: relays %d, turn %.2f, cb %s, run %s / %s, ticks %d / %d, hitstop %d, lingers %s" % [b.relays, b.spec.turn_deg_f, b.spec.aim_cb.is_valid(), _hero.combat.runner.data.id if _hero.combat.runner.data != null else &"-", _hero.combat._beam_move_id, b.ticks, b.spec.life_f, _hero.hitstop_f, _hero.combat.beam_committing()])
	print("r12c commit: laser %.1f px out from the hand; turned %.1f deg in 12 ticks toward a 45 deg mouse (max %.1f); speed while firing %.0f px/s (run %.0f)" % [out, turned, HeroCombat.LASER_TURN_DEG_F * 15.0, vx, _hero.tuning.run_speed_px_s])
	assert_float(turned).override_failure_message("snapped %.1f deg" % turned).is_less_equal(HeroCombat.LASER_TURN_DEG_F * 15.0 + 1.0)
	assert_float(turned).override_failure_message("never turned").is_greater(2.0)
	assert_float(vx).is_less_equal(_hero.tuning.run_speed_px_s * HeroCombat.COMMIT_SLOW_GROUND + 30.0)
	# Juice: the release shook; Run 18 (GG: no black-and-white impact frame anywhere): no impact frame by default
	assert_int(Juice.shakes).is_greater_equal(1)
	assert_int(Juice.impacts).is_equal(0)
	# a dash ends it
	Input.action_press(&"dash")
	await _wait(3)
	Input.action_release(&"dash")
	await _wait(2)
	print("r12c commit dash: state %s, runner %s frame %d, beam ticks %d" % [_hero.state, _hero.combat.runner.running, _hero.combat.runner.frame, b.ticks if is_instance_valid(b) else -1])
	assert_bool(is_instance_valid(b) and b.is_inside_tree() and not b.is_queued_for_deletion()).override_failure_message("the dash did not end the laser").is_false()


func test_a_mashed_sword_string_never_shakes() -> void:
	await _setup(&"ferrum", 230.0)
	var s: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	s.global_position = Vector2(_hero.global_position.x + 26.0, FLOOR_Y)
	await _wait(4)
	Juice.reset()
	for i: int in 12:
		Input.action_press(&"attack_a")
		await _wait(3)
		Input.action_release(&"attack_a")
		await _wait(5)
	print("r12c juice: mashed sword, %d hits on the dummy: %d shakes, %d skipped, %d impact frames" % [s.hit_count, Juice.shakes, Juice.skipped, Juice.impacts])
	assert_int(s.hit_count).is_greater(2)
	assert_int(Juice.shakes).is_equal(0)
	assert_int(Juice.impacts).is_equal(0)


func test_the_cast_slow_cue_rises_before_the_slow_cast() -> void:
	await _setup(&"arcanum")
	_hero.combat.set_option(&"infinite_mana", false)
	F2Tunables.set_value(&"mana_regen", 0.0)
	var cost: float = _hero.combat.repeat_cost()
	var seen: Array[String] = []
	for m: float in [100.0, cost * 4.0, cost * 2.0, cost * 1.0, 0.0]:
		_hero.combat.mana = m
		var f: float = _hero.combat.cast_slow_frac()
		seen.append("%.0f mana -> %.2f (%d)" % [m, f, CastCue.stage_of(f)])
	print("r12c cast cue: " + ", ".join(seen))
	_hero.combat.mana = 100.0
	assert_float(_hero.combat.cast_slow_frac()).is_equal(0.0)
	_hero.combat.mana = cost * 2.0
	var mid: float = _hero.combat.cast_slow_frac()
	assert_float(mid).is_greater(0.4)
	assert_float(mid).is_less(1.0)
	_hero.combat.mana = 0.0
	assert_float(_hero.combat.cast_slow_frac()).is_equal(1.0)
	assert_object(_hero.combat.cast_cue).is_not_null()
