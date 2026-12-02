extends GdUnitTestSuite
## Night 02 A3: parry v2. One guard of 6 perfect + 8 late frames, then a 14 f whiff recovery (F2 tab PARRY). Perfect = full freeze on both
## sides, Events.parried(perfect = true), the catch move (contact drawing, riposte-ready) and a 0.4 s counter window where the next hit
## deals double; late = half the damage, no counter, perfect = false; a red blow is never stopped; a perfect parry reflects a gold shot.
## Each weapon's parry has its own drawings (guard-up, hold, catch, riposte-ready, lowering) on the standing, running and falling legs.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _events: Array[Dictionary] = []
var _on_parried: Callable


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r10b_parry", false)  # Run 10 B5: this suite pins the Run 09 parry (6 + 8, freeze 4, no box); the new one: tests/r10_b_test.gd
	HeroHud.enabled = false
	_events.clear()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if _on_parried.is_valid() and Events.parried.is_connected(_on_parried):
		Events.parried.disconnect(_on_parried)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroCombat.showcase_only = true
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(weapon: StringName = &"ferrum", hero_y: float = FLOOR_Y) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(900.0, hero_y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	_on_parried = func(victim: Node, hit: HitInfo, perfect: bool) -> void: _events.append({"victim": victim, "hit": hit, "perfect": perfect})
	if not Events.parried.is_connected(_on_parried):
		Events.parried.connect(_on_parried)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _blow(kind: StringName = &"gold", dmg: int = 2, parryable: bool = true, attacker: Node = null) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.kind = kind
	info.parryable = parryable
	info.attacker = attacker
	info.source_pos = _hero.global_position + Vector2(30.0, 0.0)
	info.contact = _hero.global_position + Vector2(10.0, -26.0)
	info.knockback = Vector2(-160.0, -120.0)
	return info


## Presses parry and waits until the guard is on frame `f`.
func _guard_to(f: int) -> void:
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	var n: int = 0
	while _hero.combat.runner.frame < f and n < 60:
		await _wait(1)
		n += 1


func _deliver(info: HitInfo) -> bool:
	return _hero.combat.hurtbox.receive(info)


func _rest() -> void:
	await _wait(70)  # the guard, the whiff or the catch and the stagger all over


func _atk() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


# ------------------------------------------------------------------ the windows
func test_the_parry_move_is_6_perfect_plus_8_late_frames_then_a_14_frame_recovery() -> void:
	await _setup()
	await _guard_to(0)
	var d: AttackData = _hero.combat.runner.data
	assert_str(String(d.id)).is_equal("ferrum_parry")
	assert_int(d.parry_perfect_f).is_equal(6)
	assert_int(d.active_f).is_equal(14)
	assert_int(d.recovery_f).is_equal(14)
	assert_int(d.startup_f).is_equal(0)


func test_perfect_window_frames_0_to_5_take_no_damage_and_count_as_perfect() -> void:
	await _setup()
	for f: int in [0, 3, 5]:
		var hp0: int = _hero.hp
		var perfect0: int = _hero.combat.perfect_parries
		await _guard_to(f)
		assert_str(String(_hero.combat.guard_window())).override_failure_message("frame %d should be perfect" % f).is_equal("perfect")
		assert_bool(_deliver(_blow())).is_true()
		assert_int(_hero.hp).override_failure_message("a perfect parry at frame %d took damage" % f).is_equal(hp0)
		assert_int(_hero.combat.perfect_parries).is_equal(perfect0 + 1)
		await _rest()


func test_late_window_frames_6_to_13_block_half_the_damage_and_give_no_counter() -> void:
	await _setup()
	for f: int in [6, 10, 13]:
		var hp0: int = _hero.hp
		var late0: int = _hero.combat.late_parries
		await _guard_to(f)
		assert_str(String(_hero.combat.guard_window())).override_failure_message("frame %d should be late" % f).is_equal("late")
		assert_bool(_deliver(_blow(&"gold", 2))).is_true()
		assert_int(hp0 - _hero.hp).override_failure_message("a late parry at frame %d should let half of 2 through" % f).is_equal(1)
		assert_int(_hero.combat.late_parries).is_equal(late0 + 1)
		assert_bool(_hero.combat.riposte_open()).override_failure_message("a late parry opens no counter").is_false()
		await _rest()


func test_a_late_parry_of_one_point_blows_costs_one_point_per_two_blocks() -> void:
	await _setup()
	var hp0: int = _hero.hp
	await _guard_to(8)
	_deliver(_blow(&"gold", 1))
	assert_int(_hero.hp).is_equal(hp0)  # half a point is kept, not paid yet
	assert_float(_hero.chip_hp).is_equal_approx(0.5, 0.001)
	await _rest()
	await _guard_to(8)
	_deliver(_blow(&"gold", 1))
	assert_int(_hero.hp).is_equal(hp0 - 1)
	assert_float(_hero.chip_hp).is_less(0.01)


func test_after_the_guard_the_blow_lands_in_full() -> void:
	await _setup()
	var hp0: int = _hero.hp
	await _guard_to(14)
	assert_str(String(_hero.combat.guard_window())).is_equal("")
	assert_bool(_deliver(_blow(&"gold", 2))).is_true()
	assert_int(hp0 - _hero.hp).is_equal(2)
	assert_int(_hero.combat.parries).is_equal(0)


func test_the_windows_follow_the_f2_rows() -> void:
	await _setup()
	F2Tunables.set_value(&"parry_perfect_f", 3.0)
	F2Tunables.set_value(&"parry_late_f", 4.0)
	F2Tunables.set_value(&"parry_whiff_f", 30.0)
	await _guard_to(0)
	var d: AttackData = _hero.combat.runner.data
	assert_int(d.parry_perfect_f).is_equal(3)
	assert_int(d.active_f).is_equal(7)
	assert_int(d.recovery_f).is_equal(30)
	await _wait(3)  # frame 3: late now
	assert_str(String(_hero.combat.guard_window())).is_equal("late")
	await _wait(5)  # frame 8 = past 3 + 4
	assert_str(String(_hero.combat.guard_window())).is_equal("")


func test_the_brooch_makes_the_perfect_window_one_frame_shorter() -> void:
	await _setup()
	_hero.combat.accessories.set_accessory(&"brooch", true)
	await _guard_to(0)
	assert_int(_hero.combat.runner.data.parry_perfect_f).is_equal(5)
	assert_int(_hero.combat.runner.data.active_f).is_equal(13)


# ------------------------------------------------------------------ whiff
func test_a_whiff_is_a_14_frame_recovery_after_the_guard_and_cannot_be_spammed() -> void:
	await _setup()
	await _guard_to(0)
	var n: int = 1
	while _hero.combat.runner.running and n < 80:
		# pressing parry again during the guard or the recovery starts nothing new (the move is running)
		if n == 20:
			Input.action_press(&"parry")
		elif n == 21:
			Input.action_release(&"parry")
		await _wait(1)
		n += 1
	assert_int(n).override_failure_message("guard + recovery lasted %d frames" % n).is_between(27, 31)
	assert_int(_hero.combat.whiffs).is_equal(1)
	assert_int(_hero.combat.perfect_parries + _hero.combat.late_parries).is_equal(0)


# ------------------------------------------------------------------ events and freeze
func test_events_parried_carries_the_real_perfect_flag() -> void:
	await _setup()
	await _guard_to(2)
	_deliver(_blow())
	assert_int(_events.size()).is_equal(1)
	assert_bool(bool(_events[0]["perfect"])).is_true()
	assert_object(_events[0]["victim"]).is_same(_hero)
	await _rest()
	await _guard_to(9)
	_deliver(_blow())
	assert_int(_events.size()).is_equal(2)
	assert_bool(bool(_events[1]["perfect"])).override_failure_message("a late parry must say perfect = false").is_false()
	await _rest()
	await _guard_to(0)
	await _rest()  # a whiff: no event
	assert_int(_events.size()).is_equal(2)


func test_a_perfect_parry_freezes_both_sides_4_frames_and_flashes_gold() -> void:
	await _setup()
	var foe: Actor = Actor.new()
	_lab.add_child(foe)
	foe.global_position = _hero.global_position + Vector2(30.0, 0.0)
	await _guard_to(2)
	_deliver(_blow(&"gold", 2, true, foe))
	assert_int(_hero.hitstop_f).override_failure_message("the hero freezes on a perfect parry").is_equal(4)
	assert_int(foe.hitstop_f).override_failure_message("the attacker freezes too").is_equal(4)
	var flash: bool = false
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		if String(c.name).begins_with("parry_flash"):
			flash = true
	assert_bool(flash).override_failure_message("no gold parry flash").is_true()
	F2Tunables.set_value(&"parry_freeze_f", 7.0)
	await _rest()
	await _guard_to(2)
	_deliver(_blow(&"gold", 2, true, foe))
	assert_int(_hero.hitstop_f).override_failure_message("PERFECT FREEZE is an F2 row").is_equal(7)


func test_the_gold_stem_is_a_hook_until_the_file_exists() -> void:
	await _setup()
	await _guard_to(0)
	var want: StringName = &"sfx_block_chip_01"
	for id: StringName in HeroCombat.PARRY_SFX:
		if MoveRunner.sfx_path(id) != "":
			want = id
			break
	assert_str(String(_hero.combat.runner.data.parry_sfx)).is_equal(String(want))


# ------------------------------------------------------------------ red is never stopped
func test_a_red_blow_is_never_parried_in_any_window() -> void:
	await _setup()
	for f: int in [0, 4, 8, 12]:
		_hero.hp = _hero.max_hp
		var hp0: int = _hero.hp
		await _guard_to(f)
		assert_bool(_deliver(_blow(&"red", 1, false))).is_true()
		assert_int(hp0 - _hero.hp).override_failure_message("a red blow at guard frame %d must hurt in full" % f).is_equal(1)
		await _rest()
	# even a red blow wrongly flagged parryable is not stopped
	_hero.hp = _hero.max_hp
	var hp1: int = _hero.hp
	await _guard_to(1)
	_deliver(_blow(&"red", 1, true))
	assert_int(hp1 - _hero.hp).is_equal(1)
	assert_int(_hero.combat.parries).is_equal(0)
	assert_int(_events.size()).is_equal(0)


# ------------------------------------------------------------------ gold shots
## A gold shot is fired at the hero from 90 px; `press_f` = the physics frame (after the spawn) parry is pressed on, -1 never.
func _shot_trial(press_f: int) -> Dictionary:
	await _setup()
	var hp0: int = _hero.hp
	var p: Projectile = Projectile.spawn(get_tree(), &"gold", Vector2(990.0, FLOOR_Y - 26.0), Vector2(-2.0, 0.0), 1, null)
	var arrival: int = -1
	for f: int in 90:
		if f == press_f:
			Input.action_press(&"parry")
		elif f == press_f + 1:
			Input.action_release(&"parry")
		await _wait(1)
		if arrival < 0 and (_hero.hp < hp0 or _hero.combat.parries > 0 or not p.active):
			arrival = f
	Input.action_release(&"parry")
	return {"hurt": hp0 - _hero.hp, "arrival": arrival, "shot": p}


func test_a_perfect_parry_reflects_a_gold_projectile() -> void:
	var ref: Dictionary = await _shot_trial(-1)
	assert_int(int(ref["hurt"])).is_equal(1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	var r: Dictionary = await _shot_trial(arrival - 3)
	var p: Projectile = r["shot"] as Projectile
	assert_int(int(r["hurt"])).is_equal(0)
	assert_int(_hero.combat.perfect_parries).is_equal(1)
	assert_int(_hero.combat.reflects).override_failure_message("the gold shot was not reflected").is_equal(1)
	assert_str(String(p.kind)).is_equal("reflected")
	assert_str(String(p.team)).is_equal("hero")


func test_a_late_parry_destroys_a_gold_projectile_and_blocks_half() -> void:
	var ref: Dictionary = await _shot_trial(-1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	var r: Dictionary = await _shot_trial(arrival - 9)
	var p: Projectile = r["shot"] as Projectile
	assert_int(_hero.combat.late_parries).override_failure_message("the shot should meet the LATE window").is_equal(1)
	assert_bool(p.active).override_failure_message("a late parry destroys the shot").is_false()
	assert_int(int(r["hurt"])).is_equal(0)  # a 1-point shot: half a point is kept (chip), not paid yet
	assert_float(_hero.chip_hp).is_equal_approx(0.5, 0.001)


# ------------------------------------------------------------------ the counter
func test_a_perfect_parry_opens_a_0_4_second_counter_window_and_the_next_hit_deals_double() -> void:
	await _setup()
	var d: StrawDummy = StrawDummy.new()
	d.position = Vector2(930.0, FLOOR_Y)
	_lab.add_child(d)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(50)
	var normal: int = d.total_damage_taken
	assert_int(normal).is_greater(0)
	d.total_damage_taken = 0
	await _guard_to(2)
	_deliver(_blow())
	assert_bool(_hero.combat.riposte_open()).is_true()
	assert_int(_hero.combat.riposte_until - _hero.tick).override_failure_message("0.4 s = 24 ticks").is_between(23, 25)
	assert_float(_hero.combat.riposte_mult).is_equal(2.0)
	assert_str(_atk()).is_equal("ferrum_parry_catch")
	await _wait(8)  # through the freeze, into the follow-through
	assert_bool(_hero.combat.riposte_open()).is_true()
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(45)
	assert_int(d.total_damage_taken).override_failure_message("the counter did %d, a normal hit %d" % [d.total_damage_taken, normal]).is_equal(normal * 2)
	assert_int(_hero.combat.riposte_hits).is_equal(1)
	assert_int(_hero.combat.riposte_accents).override_failure_message("the counter hit has a gold accent").is_equal(1)
	assert_bool(_hero.combat.riposte_open()).override_failure_message("the counter is spent by the hit").is_false()


func test_the_counter_window_runs_out_and_the_riposte_multiplier_is_an_f2_row() -> void:
	await _setup()
	F2Tunables.set_value(&"parry_counter_s", 0.2)
	F2Tunables.set_value(&"parry_riposte_mult", 3.0)
	await _guard_to(0)
	_deliver(_blow())
	assert_float(_hero.combat.riposte_mult).is_equal(3.0)
	assert_int(_hero.combat.riposte_until - _hero.tick).is_between(11, 13)
	await _wait(4 + 14)  # the freeze does not count: 12 ticks of window
	assert_bool(_hero.combat.riposte_open()).is_false()


# ------------------------------------------------------------------ one pose per weapon
func _drawn() -> Dictionary:
	return _hero.visual.debug_state()


func test_each_weapon_has_its_own_parry_drawings_and_plays_them_in_order() -> void:
	for weapon: StringName in [&"ferrum", &"arcanum"]:
		await _setup(weapon)
		var anim: String = "parry_%s" % weapon
		assert_bool(_hero.visual.has_anim(StringName(anim))).override_failure_message("no drawings for " + anim).is_true()
		var seen: Array[int] = []
		Input.action_press(&"parry")
		await _wait(1)
		Input.action_release(&"parry")
		for f: int in 14:
			if _hero.combat.runner.running:
				assert_str(String(_drawn()["upper"])).override_failure_message("%s frame %d shows %s" % [weapon, f, _drawn()["upper"]]).is_equal(anim)
				seen.append(int(_drawn()["upper_frame"]))
			await _wait(1)
		# guard-up (3 ticks: 0, 0, 1) then the hold drawing 2
		assert_array(seen.slice(0, 4)).contains_exactly([0, 0, 1, 2])
		assert_int(seen[10]).is_equal(2)
		# the recovery lowers
		await _wait(6)
		assert_bool([5, 6].has(int(_drawn()["upper_frame"]))).override_failure_message("the recovery lowers: drawing %d" % int(_drawn()["upper_frame"])).is_true()
		await _rest()
		# a perfect parry: the catch drawing, then riposte-ready, then lowering
		await _guard_to(1)
		_deliver(_blow())
		assert_str(_atk()).is_equal("%s_parry_catch" % weapon)
		assert_int(int(_drawn()["upper_frame"])).override_failure_message("the catch drawing is up on the contact tick").is_equal(3)
		await _wait(4 + 4)
		assert_int(int(_drawn()["upper_frame"])).is_equal(4)
		await _wait(10)  # 18 frames in, 4 of them the freeze: the lowering drawing
		assert_int(int(_drawn()["upper_frame"])).is_equal(5)
		_lab.queue_free()
		await _wait(2)


func test_the_arcanum_ward_is_a_rune_in_front_of_the_palm() -> void:
	await _setup(&"arcanum")
	await _guard_to(3)
	var found: bool = false
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		if String(c.name).begins_with("arcanum_ward"):  # Night 02 A4: the same rune with a gold edge (gold = parry)
			found = true
	assert_bool(found).override_failure_message("no rune ward spawned").is_true()
	var ward: Vector2 = _hero.visual.socket(&"ward")
	var palm: Vector2 = _hero.visual.socket(&"cast_r")
	assert_float(ward.x - palm.x).override_failure_message("the ward sits ahead of the palm").is_greater(3.0)


func test_the_parry_works_running_and_in_the_air_with_the_legs_moving() -> void:
	await _setup()
	# running: legs keep running under the guard
	Input.action_press(&"move_right")
	await _wait(30)
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	await _wait(3)
	var st: Dictionary = _drawn()
	assert_str(String(st["upper"])).is_equal("parry_ferrum")
	assert_bool(String(st["anim"]).begins_with("run")).override_failure_message("legs under a running parry: %s" % st["anim"]).is_true()
	Input.action_release(&"move_right")
	await _rest()
	_lab.queue_free()
	await _wait(2)
	# in the air
	await _setup(&"ferrum", FLOOR_Y - 140.0)
	await _wait(3)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	await _wait(2)
	var air: Dictionary = _drawn()
	assert_str(String(air["upper"])).is_equal("parry_ferrum")
	assert_bool(["rise", "apex", "fall", "air_swing"].has(String(air["anim"])) or String(air["anim"]).begins_with("a_")).override_failure_message("legs in the air: %s" % air["anim"]).is_true()
	_deliver(_blow())
	assert_int(_hero.combat.perfect_parries).is_equal(1)


func test_every_weapon_has_a_catch_move_for_its_parry() -> void:
	await _setup()
	for t: StringName in [&"ferrum", &"sagitta", &"arcanum", &"umbra"]:
		var p: AttackData = _hero.combat.attacks[StringName("%s_parry" % t)]
		assert_bool(_hero.combat.attacks.has(p.parry_catch_id)).override_failure_message("%s has no catch move" % t).is_true()
		var c: AttackData = _hero.combat.attacks[p.parry_catch_id]
		assert_bool(c.is_parry_catch()).is_true()
		assert_bool(c.is_parry()).is_false()
		assert_int(c.total_f()).is_equal(20)
		assert_int(c.repeat_frame()).is_equal(4)
