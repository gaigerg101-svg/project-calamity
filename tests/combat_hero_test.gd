extends GdUnitTestSuite
## The hero's combat in the real combat lab (rooms/combat/combat_lab.tscn), driven by injected input:
## Ferrum slash 1-2-3 chain, air / up / pogo / dash slashes, parry (gold reflects, mistimed and red hurt,
## dash i-frames pass through red), interrupts on every frame, dummies and the turret.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _brooch: bool = false  ## _trial wears the Mirror-Tongue Brooch


func before_test() -> void:
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	# Run 36 P0: this suite pins the Run 34 numbers = the OFF side of HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)


func after_test() -> void:
	# R63K begin: the pin above goes back to the shipped default (this suite does not clear the F2 values)
	F2Tunables.set_value(&"r63_combat", F2Tunables.R63_COMBAT_DEFAULT)
	F2Tunables.set_value(&"r63_three_weapons", F2Tunables.R63_THREE_WEAPONS_DEFAULT)
	# R63K end
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
	F2Tunables.set_value(&"r10b_parry", true)
	Hero.visual_kind = &""
	_brooch = false
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()


## Builds the lab with the turret off and the hero at x, then lets him settle on the floor.
func _setup(hero_x: float = 230.0, facing: int = 1) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tap(action: StringName, frames: int = 1) -> void:
	Input.action_press(action)
	await _wait(frames)
	Input.action_release(action)


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _atk_id() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


# ------------------------------------------------------------------ Ferrum
## Day 01: the sword never moves the hero. A mashed 1-2-3 chain from standing still: the feet do not move one pixel.
func test_slash_chain_1_2_3_hits_the_dummy_and_never_moves_the_hero() -> void:
	await _setup(220.0)
	var seen: Array[String] = []
	var x0: float = _hero.global_position.x
	var max_dx: float = 0.0
	var min_dx: float = 0.0
	for f: int in 110:
		# mash: 4 frames down, 4 up, until slash 3 has started (a tap shorter than a hit-stop freeze is never sampled)
		if seen.size() < 3 and f % 8 < 4:
			Input.action_press(&"attack_a")
		else:
			Input.action_release(&"attack_a")
		await _wait(1)
		var id: String = _atk_id()
		if id != "" and (seen.is_empty() or seen.back() != id):
			seen.append(id)
		max_dx = maxf(max_dx, _hero.global_position.x - x0)
		min_dx = minf(min_dx, _hero.global_position.x - x0)
	Input.action_release(&"attack_a")
	assert_array(seen.slice(0, 3)).is_equal(["ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3"])
	assert_int(_straw("StrawA").hit_count).is_greater_equal(2)
	# Run 05 M6 (ground step): each ground swing steps him forward 4 to 8 px (3 swings: at most 3 x 8); never one px back, never a push beyond the step
	assert_float(min_dx).override_failure_message("the slash chain moved the hero BACK %.1f px" % min_dx).is_greater_equal(-0.001)
	assert_float(max_dx).override_failure_message("the slash chain moved the hero %.1f px (more than the M6 steps)" % max_dx).is_less_equal(3.0 * 8.0 + 2.0)
	assert_bool(_hero.combat.hitbox.active).is_false()
	assert_int(_hero.combat.hitbox.lingering_frames).is_equal(0)


## Every ground attack of every type, started standing still with no direction held: 0 px of x travel over the whole move.
## The Day 01 moves (up slash, air slash) on the baked hero: with Morcant's aimed drawings (Day 02) up and air presses run the
## aimed combo instead (tests/hero_rig_visual_test.gd), so these three tests pin the baked visual.
func test_no_attack_started_standing_still_moves_the_hero() -> void:
	Hero.visual_kind = &"bake"
	await _setup(900.0)
	var cases: Array = [
		[&"ferrum", &"", "ferrum_slash_1"], [&"ferrum", &"move_up", "ferrum_up_slash"],
		[&"sagitta", &"", "sagitta_draw"], [&"arcanum", &"", "arcanum_bolt_l"], [&"arcanum", &"move_up", "arcanum_burst"],
	]
	for c: Array in cases:
		_hero.combat.set_slot(&"a", c[0] as StringName)
		_hero.combat.mana = _hero.combat.mana_max
		await _wait(30)
		var x0: float = _hero.global_position.x
		if c[1] != &"":
			Input.action_press(c[1] as StringName)
		await _tap(&"attack_a")
		if c[1] != &"":
			Input.action_release(c[1] as StringName)
		var ids: Array[String] = []
		for f: int in 60:
			await _wait(1)
			if _atk_id() != "" and not ids.has(_atk_id()):
				ids.append(_atk_id())
		assert_array(ids).override_failure_message("%s: moves %s" % [c[2], str(ids)]).contains([c[2] as String])
		var dx: float = _hero.global_position.x - x0
		# Run 35 C (rule C1, R35 MELEE STILL ON by default): no ground step, so the sword moves him 0 px too (the Run 05 M6 step of 4 to 8 px is pinned
		# on the OFF side in tests/r5_b1_test.gd)
		assert_float(dx).override_failure_message("%s moved the hero %.1f px" % [c[2], dx]).is_equal(0.0)


## Hold = repeat: attack held from the first press chains 1 -> 2 -> 3 -> 1 with a 0-frame gap (no frame without an attack
## between the moves), each move runs its full length.
func test_held_attack_chains_1_2_3_1_with_a_0_frame_gap() -> void:
	await _setup(900.0)
	Input.action_press(&"attack_a")
	var seq: Array[String] = []
	var lens: Array[int] = []
	var gaps: int = 0
	for f: int in 90:
		await _wait(1)
		var id: String = _atk_id()
		if id == "":
			if not seq.is_empty():
				gaps += 1
			continue
		if seq.is_empty() or seq.back() != id or _hero.combat.runner.frame == 0 and lens.back() > 1:
			seq.append(id)
			lens.append(0)
		lens[lens.size() - 1] += 1
		if seq.size() >= 5:
			break
	Input.action_release(&"attack_a")
	assert_array(seq.slice(0, 4)).is_equal(["ferrum_slash_1", "ferrum_slash_2", "ferrum_slash_3", "ferrum_slash_1"])
	assert_int(gaps).override_failure_message("%d frames without an attack between held swings" % gaps).is_equal(0)
	for k: int in 3:
		var d: AttackData = load("res://data/attacks/%s.tres" % seq[k]) as AttackData
		assert_int(lens[k]).override_failure_message("%s showed %d frames, its data says %d" % [seq[k], lens[k], d.total_f()]).is_equal(d.total_f())
	assert_int(_hero.combat.repeats).is_greater_equal(3)


## Parry needs a fresh press: holding the parry button parries once, never again until it is pressed again.
func test_parry_needs_a_fresh_press() -> void:
	await _setup(900.0)
	Input.action_press(&"parry")
	var starts: int = 0
	var was: bool = false
	for f: int in 90:
		await _wait(1)
		var now: bool = _atk_id() == "ferrum_parry"
		if now and not was:
			starts += 1
		was = now
	assert_int(starts).override_failure_message("a held parry button started %d parries" % starts).is_equal(1)
	Input.action_release(&"parry")
	await _wait(2)
	await _tap(&"parry")
	await _wait(1)
	assert_str(_atk_id()).is_equal("ferrum_parry")


## A button held through an input lock (the menu, the ceremony card) never auto-fires; a release and a press attack again.
func test_a_button_held_through_a_lock_never_auto_fires() -> void:
	await _setup(900.0)
	_hero.input.set_lock(&"menu", true)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(4)
	_hero.input.set_lock(&"menu", false)
	var started: bool = false
	for f: int in 40:
		await _wait(1)
		if _atk_id() != "":
			started = true
	assert_bool(started).override_failure_message("a button held through the lock started an attack").is_false()
	Input.action_release(&"attack_a")
	await _wait(2)
	await _tap(&"attack_a")
	await _wait(1)
	assert_str(_atk_id()).is_equal("ferrum_slash_1")


## The facing is locked for one swing (holding the other way does not turn it) and read again as the next held swing starts.
func test_facing_is_locked_during_a_swing_and_read_again_on_the_next() -> void:
	await _setup(900.0, 1)
	Input.action_press(&"attack_a")
	await _wait(2)
	assert_str(_atk_id()).is_equal("ferrum_slash_1")
	Input.action_press(&"move_left")
	var flipped_mid: bool = false
	var faced_left_on_2: bool = false
	for f: int in 40:
		await _wait(1)
		if _atk_id() == "ferrum_slash_1" and (_hero.facing != 1 or _hero.combat.runner.facing != 1):
			flipped_mid = true
		if _atk_id() == "ferrum_slash_2":
			faced_left_on_2 = _hero.facing == -1 and _hero.combat.runner.facing == -1
			break
	Input.action_release(&"move_left")
	Input.action_release(&"attack_a")
	assert_bool(flipped_mid).override_failure_message("the hero turned in the middle of slash 1").is_false()
	assert_bool(faced_left_on_2).override_failure_message("slash 2 did not read the stick again (face %d)" % _hero.facing).is_true()


## GG's air stall: only the first 2 air attacks of a jump stall (the hero's own hit-stop, the bow's hang); landing gives them back.
func test_the_air_stall_happens_only_twice_per_jump() -> void:
	Hero.air_stall_on()
	F2Tunables.set_value(&"r9b_air_stall", true)  # Run 09 B: the air stall is the F2 AIR > AIR STALL ON rule now (default OFF, GG: clunky)
	await _setup(900.0)
	_hero.position = Vector2(900.0, FLOOR_Y - 220.0)
	_hero.velocity = Vector2.ZERO
	_hero.set_state(&"air")
	await _wait(2)  # is_on_floor() is stale until the body has moved once in the air
	Input.action_press(&"attack_a")
	var stalls: Array[bool] = []
	var was_start: bool = false
	for f: int in 90:
		_hero.velocity.y = minf(_hero.velocity.y, 0.0)  # keep him in the air long enough for three swings (the budget is the test)
		await _wait(1)
		var start: bool = _hero.combat.runner.running and _hero.combat.runner.frame == 0
		if start and not was_start:
			stalls.append(_hero.combat.stalling)
		was_start = start
		if stalls.size() >= 3:
			break
	Input.action_release(&"attack_a")
	assert_int(stalls.size()).override_failure_message("only %d air attacks before landing" % stalls.size()).is_greater_equal(3)
	assert_array(stalls.slice(0, 3)).is_equal([true, true, false])
	for f: int in 120:
		await _wait(1)
		if _hero.is_on_floor():
			break
	await _wait(2)
	assert_int(_hero.combat.air_stalls_used).override_failure_message("landing must give the stalls back").is_equal(0)


func test_slash_1_alone_returns_to_idle_after_its_frames() -> void:
	await _setup(220.0)
	await _tap(&"attack_a")
	var busy: int = 1
	for f: int in 60:
		await _wait(1)
		if _hero.state == &"attack":
			busy += 1
	var d: AttackData = load("res://data/attacks/ferrum_slash_1.tres") as AttackData
	assert_int(busy).override_failure_message("attack lasted %d ticks, AttackData says %d (+ hit-stop)" % [busy, d.total_f()]).is_between(d.total_f() - 1, d.total_f() + 12)
	assert_str(String(_hero.state)).is_not_equal("attack")


func test_air_slash() -> void:
	Hero.visual_kind = &"bake"
	await _setup(220.0)
	await _tap(&"jump")
	await _wait(14)
	assert_bool(_hero.is_on_floor()).is_false()
	await _tap(&"attack_a")
	await _wait(1)
	assert_str(_atk_id()).is_equal("ferrum_air_slash")
	for f: int in 40:
		await _wait(1)
	assert_int(_hero.combat.hitbox.lingering_frames).is_equal(0)


func test_up_slash_hits_above() -> void:
	Hero.visual_kind = &"bake"
	await _setup(260.0)
	Input.action_press(&"move_up")
	await _tap(&"attack_a")
	Input.action_release(&"move_up")
	await _wait(1)
	assert_str(_atk_id()).is_equal("ferrum_up_slash")
	await _wait(30)
	assert_int(_straw("StrawA").hit_count).override_failure_message("the overhead arc missed a dummy standing under it").is_greater_equal(1)


func test_pogo_slash_bounces_off_a_dummy() -> void:
	await _setup(260.0)
	_hero.position = Vector2(260.0, FLOOR_Y - 72.0)  # feet 24 px above straw A's head, already falling
	_hero.velocity = Vector2(0.0, 300.0)
	_hero.set_state(&"air")
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var bounced: bool = false
	var vy_min: float = 0.0
	for f: int in 120:
		await _wait(1)
		vy_min = minf(vy_min, _hero.velocity.y)
		if _atk_id() == "" and _hero.velocity.y < -150.0:
			bounced = true
			break
	Input.action_release(&"move_down")
	assert_bool(bounced).override_failure_message("no pogo bounce (min vy %.0f, state %s)" % [vy_min, _hero.state]).is_true()
	assert_int(_straw("StrawA").hit_count).is_greater_equal(1)
	assert_int(_hero.combat.runner.hits).override_failure_message("the pogo slash never hit the dummy").is_greater(0)


func test_a_tap_inside_the_hit_stop_freeze_is_not_lost() -> void:
	await _setup(220.0)
	await _tap(&"attack_a")
	var seen: Array[String] = []
	var tapped: bool = false
	for f: int in 60:
		await _wait(1)
		var id: String = _atk_id()
		if id != "" and (seen.is_empty() or seen.back() != id):
			seen.append(id)
		if not tapped and _hero.combat.runner.frame >= 4 and _hero.state == &"attack":
			# Day 01: the hero no longer freezes on his own ground hits (no attack stops his momentum); freeze him the way an
			# air-stall hit or a pogo bounce does, then tap inside the freeze
			_hero.add_hitstop(12)
			await _wait(2)
			tapped = true
			Input.action_press(&"attack_a")
			await _wait(1)
			Input.action_release(&"attack_a")  # a 1-frame tap fully inside the freeze
	assert_bool(tapped).override_failure_message("slash 1 never froze the hero").is_true()
	assert_array(seen).override_failure_message("a tap during hit-stop was dropped: %s" % str(seen)).contains(["ferrum_slash_1", "ferrum_slash_2"])


func test_every_type_can_parry() -> void:
	await _setup(900.0)
	for t: StringName in [&"ferrum", &"sagitta", &"arcanum", &"umbra"]:
		_hero.combat.set_slot(&"a", t)
		await _tap(&"parry")
		await _wait(1)
		assert_str(_atk_id()).override_failure_message("no parry for %s" % t).is_equal(String(t) + "_parry")
		await _wait(50)  # Run 10 B: the guard is 22 ticks + recovery now (was 14); a press inside it is buffered, not a new parry


func test_pogo_slash_bounces_off_the_lantern() -> void:
	await _setup(480.0)
	_hero.position = Vector2(480.0, FLOOR_Y - 90.0 - 7.0 - 22.0)  # feet a hair above the lantern (its top is 7 px above its centre)
	_hero.velocity = Vector2(0.0, 300.0)
	_hero.set_state(&"air")
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var bounced: bool = false
	for f: int in 60:
		await _wait(1)
		if _atk_id() == "" and _hero.velocity.y < -150.0:
			bounced = true
			break
	Input.action_release(&"move_down")
	assert_bool(bounced).override_failure_message("no bounce off the lantern (state %s vy %.0f)" % [_hero.state, _hero.velocity.y]).is_true()


func test_dash_cancels_the_recovery_of_a_slash() -> void:
	await _setup(120.0)
	await _tap(&"attack_a")
	var d: AttackData = load("res://data/attacks/ferrum_slash_1.tres") as AttackData
	while _hero.combat.runner.frame < d.dash_cancel_from_f - 1 and _hero.state == &"attack":
		await _wait(1)
	Input.action_press(&"move_right")
	await _tap(&"dash", 2)
	await _wait(2)
	Input.action_release(&"move_right")
	assert_str(String(_hero.state)).override_failure_message("a dash during the recovery should cancel it").is_equal("dash")
	assert_bool(_hero.combat.hitbox.active).is_false()
	assert_bool(_hero.combat.is_busy()).is_false()


## Day 01: the dash slash adds no speed of its own. The dash it came out of runs out its own frames, then normal control:
## dash + slash travels no further than the same dash without the slash (direction held in both), and the slash never goes
## faster than the dash speed, nor faster than run speed after the dash's frames.
func test_dash_slash_adds_no_speed_of_its_own() -> void:
	var plain: float = await _dash_run(false)
	_lab.queue_free()
	await _wait(2)
	var slashed: float = await _dash_run(true)
	assert_float(slashed).override_failure_message("dash + slash moved %.0f px, the plain dash %.0f px" % [slashed, plain]).is_less_equal(plain + 1.0)
	assert_float(slashed).is_greater(plain * 0.5)
	await _wait(60)
	assert_int(_hero.combat.hitbox.lingering_frames).is_equal(0)


## x travel over 40 frames from a dash start (right held); with `slash`, attack is tapped 2 frames into the dash.
func _dash_run(slash: bool) -> float:
	await _setup(120.0)
	var run: float = _hero.tuning.run_speed_px_s
	var dash_v: float = float(_hero.tuning.dash_speed_px_f) * 60.0
	Input.action_press(&"move_right")
	var x0: float = _hero.global_position.x
	await _tap(&"dash")
	await _wait(1)
	var saw_slash: bool = false
	for f: int in 38:
		if slash and f == 0:
			Input.action_press(&"attack_a")
		elif slash and f == 1:
			Input.action_release(&"attack_a")
		await _wait(1)
		if _atk_id() == "ferrum_dash_slash":
			saw_slash = true
			assert_float(absf(_hero.velocity.x)).override_failure_message("dash slash at %.0f px/s, the dash is %.0f" % [_hero.velocity.x, dash_v]).is_less_equal(dash_v + 1.0)
			if _hero.combat._dash_f0 < 0:
				assert_float(absf(_hero.velocity.x)).override_failure_message("after the dash's frames the slash runs at %.0f px/s (run %.0f)" % [_hero.velocity.x, run]).is_less_equal(run + 1.0)
	Input.action_release(&"move_right")
	if slash:
		assert_bool(saw_slash).override_failure_message("no dash slash started").is_true()
	return _hero.global_position.x - x0


## SAMPLED, not every frame: nine ticks across the 1-2-3 chain (the real every-frame interrupt, on every attack, is
## move_runner_test test_interrupt_on_every_frame_of_every_attack_...). This one proves the hero's hurt path end to end.
func test_hurt_interrupts_the_slash_chain_at_nine_sampled_frames() -> void:
	await _setup(220.0)
	var lingering: int = 0
	var checked: int = 0
	for target: int in [4, 7, 8, 9, 12, 20, 40, 60, 80]:
		await _tap(&"attack_a")
		Input.action_press(&"attack_a")
		await _wait(1)
		Input.action_release(&"attack_a")
		var n: int = 0
		while n < target and _hero.state == &"attack":
			if n in [6, 24]:
				Input.action_press(&"attack_a")
			elif n in [7, 25]:
				Input.action_release(&"attack_a")
			await _wait(1)
			n += 1
		if _hero.state != &"attack":
			await _wait(40)
			continue
		var took: bool = _hero.take_hit(1, _hero.global_position + Vector2(30, 0))
		assert_bool(took).is_true()
		assert_bool(_hero.combat.hitbox.active).override_failure_message("hitbox still on right after take_hit (tick %d)" % n).is_false()
		assert_bool(_hero.combat.is_busy()).is_false()
		await _wait(3)
		lingering += _hero.combat.hitbox.lingering_frames
		checked += 1
		await _wait(40)
	assert_int(checked).is_greater(3)
	assert_int(lingering).is_equal(0)


# ------------------------------------------------------------------ parry
## One trial: a projectile is fired at the hero's chest from 90 px away; `act` is pressed on physics frame
## `press_f` after the spawn (-1 = never). Returns {hurt, parries, shot, arrival}.
func _trial(kind: StringName, act: StringName, press_f: int) -> Dictionary:
	await _setup(900.0)
	_hero.combat.accessories.set_accessory(&"brooch", _brooch)
	var hp0: int = _hero.hp
	var p: Projectile = Projectile.spawn(get_tree(), kind, Vector2(990.0, FLOOR_Y - 26.0), Vector2(-2.0, 0.0), 1, null)
	var arrival: int = -1
	for f: int in 90:
		if f == press_f:
			Input.action_press(act)
		elif f == press_f + 1:
			Input.action_release(act)
		await _wait(1)
		if arrival < 0 and _hero.hp < hp0:
			arrival = f
	Input.action_release(act)
	return {"hurt": hp0 - _hero.hp, "parries": _hero.combat.parries, "arrival": arrival, "shot": p}


## Night 02 A3: the guard is 6 perfect + 8 late frames (was one 8 f window). A gold 1-point shot: perfect = nothing lost and a
## perfect parry, late = half a point kept (no hp lost yet) and a late parry, outside = the shot hurts.
func test_parry_gold_window_is_6_perfect_plus_8_late_frames() -> void:
	F2Tunables.set_value(&"r10b_parry", false)  # Run 10 B5: this pins the Run 09 windows (PARRY V10 OFF); the new parry: tests/r10_b_test.gd
	var ref: Dictionary = await _trial(&"gold", &"parry", -1)
	assert_int(int(ref["hurt"])).override_failure_message("an unparried gold shot must hurt").is_equal(1)
	var arrival: int = int(ref["arrival"])
	assert_int(arrival).is_greater(20)
	_lab.queue_free()
	await _wait(2)
	# pressed d frames relative to the arrival: d in [-5, 0] is the perfect window (guard frame -d = 0..5), [-13, -6] the late one
	for d: int in [-5, -3, 0]:
		var r: Dictionary = await _trial(&"gold", &"parry", arrival + d)
		assert_int(int(r["hurt"])).override_failure_message("parry pressed at arrival%+d should take 0 damage" % d).is_equal(0)
		assert_int(_hero.combat.perfect_parries).override_failure_message("arrival%+d should be a perfect parry" % d).is_equal(1)
		_lab.queue_free()
		await _wait(2)
	for d: int in [-13, -9, -6]:
		var rl: Dictionary = await _trial(&"gold", &"parry", arrival + d)
		assert_int(int(rl["hurt"])).override_failure_message("a late parry of a 1-point shot keeps half a point, no hp lost yet (arrival%+d)" % d).is_equal(0)
		assert_int(_hero.combat.late_parries).override_failure_message("arrival%+d should be a late parry" % d).is_equal(1)
		assert_int(_hero.combat.perfect_parries).is_equal(0)
		_lab.queue_free()
		await _wait(2)
	for d: int in [-15, -14, 1, 2]:
		var r2: Dictionary = await _trial(&"gold", &"parry", arrival + d)
		assert_int(int(r2["hurt"])).override_failure_message("mistimed parry at arrival%+d must take damage" % d).is_equal(1)
		assert_int(int(r2["parries"])).is_equal(0)
		_lab.queue_free()
		await _wait(2)


## Day 01 C2: the send-back is the Mirror-Tongue Brooch's rule (ACCESSORIES_V3.md A1); without it a parry breaks the shot
## (tests/combat_accessories_test.gd covers both).
func test_parry_with_the_brooch_reflects_the_gold_shot() -> void:
	_brooch = true
	var ref: Dictionary = await _trial(&"gold", &"parry", -1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	var r: Dictionary = await _trial(&"gold", &"parry", arrival - 3)
	var p: Projectile = r["shot"]
	assert_int(int(r["hurt"])).is_equal(0)
	assert_str(String(p.kind)).is_equal("reflected")
	assert_str(String(p.team)).is_equal("hero")
	assert_float(p.vel.x).is_greater(0.0)
	assert_bool(_hero.combat.riposte_open() or _hero.combat.riposte_until >= 0).is_true()


func test_red_shot_cannot_be_parried() -> void:
	var ref: Dictionary = await _trial(&"red", &"parry", -1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	var r: Dictionary = await _trial(&"red", &"parry", arrival - 3)
	assert_int(int(r["hurt"])).override_failure_message("a parry must not stop a red shot").is_equal(1)
	assert_int(int(r["parries"])).is_equal(0)


func test_dash_i_frames_pass_through_red() -> void:
	var ref: Dictionary = await _trial(&"red", &"dash", -1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	var inside: Dictionary = await _trial(&"red", &"dash", arrival - 2)
	assert_int(int(inside["hurt"])).override_failure_message("dash i-frames should pass through the red shot").is_equal(0)
	_lab.queue_free()
	await _wait(2)
	assert_int(int(ref["hurt"])).override_failure_message("without a dash the red shot hurts").is_equal(1)


func test_riposte_deals_extra_damage() -> void:
	await _setup(900.0)
	var d: StrawDummy = StrawDummy.new()
	d.position = Vector2(930.0, FLOOR_Y)
	_lab.add_child(d)
	await _wait(2)
	await _tap(&"attack_a")
	await _wait(40)
	var normal: int = d.total_damage_taken
	assert_int(normal).is_greater(0)
	d.total_damage_taken = 0
	_hero.combat.riposte_until = _hero.tick + 60
	_hero.combat.riposte_mult = 2.0
	await _tap(&"attack_a")
	await _wait(40)
	assert_int(d.total_damage_taken).override_failure_message("riposte hit did %d, normal hit did %d" % [d.total_damage_taken, normal]).is_equal(normal * 2)
	assert_int(_hero.combat.riposte_hits).is_equal(1)


# ------------------------------------------------------------------ dummies and turret
func test_straw_dummy_rocks_flashes_and_never_dies() -> void:
	await _setup(220.0)
	var s: StrawDummy = _straw("StrawA")
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.source_pos = s.global_position + Vector2(-30, 0)
	assert_bool(s.hurtbox.receive(info)).is_true()
	assert_int(s.hit_count).is_equal(1)
	assert_object(s.sprite.texture).is_not_null()
	for i: int in 200:
		s.hurtbox.receive(info)
	assert_int(s.health.hp).is_greater(0)
	await _wait(120)
	assert_int(s.health.hp).is_equal(s.health.max_hp)


func test_turret_fires_gold_and_red_on_its_rhythm() -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	var t: TurretDummy = _lab.get("turret") as TurretDummy
	var tells: Array[String] = []
	var kinds: Array[String] = []
	for f: int in 330:
		await _wait(1)
		if t.tell != &"" and (tells.is_empty() or tells.back() != String(t.tell)):
			tells.append(String(t.tell))
		if t.last_shot != null and t.shots > kinds.size():
			kinds.append(String(t.last_shot.kind))
	assert_array(kinds).is_equal(["gold", "red"])
	assert_array(tells).is_equal(["gold", "red"])
	assert_int(Projectile.active_count()).is_greater(0)


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.HIT_ROW, true)
