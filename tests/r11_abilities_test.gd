extends GdUnitTestSuite
## Run 11 A4 (GG 10 Nov: "the bow's right-click must be a real long laser, not one that ends early"; "the mage's first right-click feels too
## short"; "it is hard to right-click while jumping, moving and attacking"):
##   * the bow laser reaches the screen edge, passes one-way platforms, stops only at solid walls, stays LASER_SWEEP_F ticks and follows the mouse;
##   * the magic beam (the MAGIC page's first special) stays MAGIC_SWEEP_F ticks and follows the mouse, hitting again as it sweeps;
##   * AUTO-FIRE AT FULL CHARGE: one tap of right click charges the special by itself and fires it full (GG's trackpad).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r12c_beam_commit", false)  # Run 12 C3: these pin the Run 11 sweep that follows the mouse at once; the committed turn is r12c_commit_test
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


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


func _setup(weapon: StringName) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	Loadout._rmb[String(weapon)] = ""
	_hero.combat.set_option(&"infinite_mana", true)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(159.0, 0.0)
	await _wait(8)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(160.0, 0.0)  # the mouse MOVED: it is the aim now
	await _wait(2)


func _fire(id: StringName) -> Beam:
	var d: AttackData = _hero.combat.attacks.get(id) as AttackData
	var sock: StringName = d.projectile_socket
	var o: Vector2 = _hero.combat.aim_socket(sock)
	_hero.combat.call(&"_fire", d, o, _hero.facing)
	return _hero.combat.last_beam_node


## One tap of right click: AUTO-FIRE charges the special and fires it; returns the Beam (the move that holds it is running).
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


## The pose holds while the beam is out, and the beam ends with the pose.
func test_the_bow_pose_holds_for_the_whole_laser_and_a_dash_ends_both() -> void:
	await _setup(&"sagitta")
	var b: Beam = await _tap_special()
	assert_object(b).is_not_null()
	var idle_ticks: int = 0
	var live: int = 0
	while is_instance_valid(b) and b.is_inside_tree() and live < 120:
		await _wait(1)
		live += 1
		if not _hero.combat.runner.running:
			idle_ticks += 1
	print("r11 laser: lived %d ticks with the bow pose up, %d ticks without it" % [live, idle_ticks])
	assert_int(idle_ticks).override_failure_message("the beam outlived the bow pose").is_equal(0)
	assert_int(live).is_greater_equal(HeroCombat.LASER_SWEEP_F - 4)


func _elev(v: Vector2) -> float:
	return rad_to_deg(atan2(-v.y, v.x))


func test_the_laser_crosses_a_platform_to_the_screen_edge_and_stops_only_at_a_wall() -> void:
	await _setup(&"sagitta")
	MoveKit.box(_lab, Rect2(_hero.global_position.x + 60.0, FLOOR_Y - 60.0, 40.0, 60.0), Actor.L_ONEWAY)  # a one-way platform's body on the line
	await _wait(2)
	var b: Beam = _fire(&"sagitta_laser")
	print("r11 laser: %.0f px to the screen edge (edge %.0f), through the platform: wall %s" % [b.length, b.edge, str(b.wall)])
	assert_bool(b.wall).override_failure_message("a one-way platform stopped the laser").is_false()
	assert_float(b.length).is_equal_approx(b.edge, 1.0)
	assert_float(b.length).is_greater(250.0)
	await _wait(50)
	MoveKit.box(_lab, Rect2(_hero.global_position.x + 150.0, FLOOR_Y - 400.0, 30.0, 400.0))  # a solid wall
	await _wait(2)
	var w: Beam = _fire(&"sagitta_laser")
	print("r11 laser: stops at the wall after %.0f px" % w.length)
	assert_bool(w.wall).is_true()
	assert_float(w.length).is_less(160.0)


func test_the_laser_stays_and_follows_the_mouse() -> void:
	await _setup(&"sagitta")
	var b: Beam = await _tap_special()
	assert_object(b).override_failure_message("no laser").is_not_null()
	var e0: float = _elev(b.dir)
	await _wait(12)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, -100.0)  # sweep up to about 40 degrees
	await _wait(12)
	assert_bool(is_instance_valid(b) and b.is_inside_tree()).override_failure_message("the laser ended before 24 ticks").is_true()
	var o: Vector2 = _hero.combat.aim_socket(&"bow_string")
	var want: float = _elev(Aim.dir_from(_hero, o))
	var got: float = _elev(b.dir)
	print("r11 laser sweep: %.1f deg -> %.1f deg (mouse %.1f), %d relays, %d sweeps by tick 24, lives %d ticks" % [e0, got, want, b.relays, b.sweeps, b.spec.life_f])
	assert_float(absf(got - want)).is_less(2.0)
	assert_int(b.relays).is_greater(4)
	assert_int(b.spec.life_f).is_greater_equal(HeroCombat.LASER_SWEEP_F)
	await _wait(HeroCombat.LASER_SWEEP_F)
	assert_bool(is_instance_valid(b) and b.is_inside_tree()).override_failure_message("the laser never ended").is_false()


func test_the_magic_beam_stays_follows_and_hits_again() -> void:
	await _setup(&"arcanum")
	var straw: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	straw.global_position = Vector2(_hero.global_position.x + 100.0, FLOOR_Y)
	_hero.input.mouse_override = straw.global_position + Vector2(0.0, -24.0)
	await _wait(4)
	var b: Beam = await _tap_special()
	assert_object(b).override_failure_message("no magic beam").is_not_null()
	await _wait(HeroCombat.MAGIC_SWEEP_F + 4)
	print("r11 magic beam: lived %d ticks (Run 10: 3), %d sweeps, the dummy took %d damage in %d hits" % [HeroCombat.MAGIC_SWEEP_F, b.sweeps if is_instance_valid(b) else -1, straw.total_damage_taken, straw.hit_count])
	assert_int(straw.hit_count).is_greater_equal(3)


func test_one_tap_charges_and_fires_the_laser_by_itself() -> void:
	await _setup(&"sagitta")
	Input.action_press(&"attack_b")
	await _wait(2)
	Input.action_release(&"attack_b")
	await _wait(50)
	assert_bool(_hero.combat.shot_log.is_empty()).override_failure_message("nothing fired").is_false()
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_laser")


func test_with_auto_fire_off_a_tap_is_the_run_10_partial_shot() -> void:
	F2Tunables.set_value(&"r11a_auto_charge", false)
	await _setup(&"sagitta")
	Input.action_press(&"attack_b")
	await _wait(14)
	Input.action_release(&"attack_b")
	await _wait(10)
	assert_bool(_hero.combat.shot_log.is_empty()).is_false()
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_not_equal("sagitta_laser")


## A right click pressed mid sword swing (the 8-tick special buffer + the queued press) still comes out.
func test_a_right_click_during_a_swing_comes_out_after_it() -> void:
	await _setup(&"ferrum")
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	await _wait(2)
	Input.action_press(&"attack_b")
	await _wait(2)
	Input.action_release(&"attack_b")
	var started: bool = false
	for t: int in 40:
		await _wait(1)
		if _hero.combat.specials > 0:
			started = true
			break
	assert_bool(started).override_failure_message("the right click during the swing was lost").is_true()
