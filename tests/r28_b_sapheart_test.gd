extends GdUnitTestSuite
## Run 28 lane B: the Sapheart (the Ichor Forest's boss, phase 1). Every move's data keeps the fairness rules (tell >= 30, colour from tick 8,
## aim locked >= 8 before contact, punish >= 30, gold only on the pod from tick 22); played live, nothing hurts him before the move's tell and
## the danger moves do hurt a hero who stands in them; each listed safe answer works (step out of the root row, step off the slam, stay low
## under the high lance, be above the low one, step off the pod, stand in the rain's lane); a parried pod opens the heart (x2); no move three
## times running; no tell for 45 ticks after it was hit; at 1 HP it falls: a blow kills it, holding interact spares it, and every hazard goes.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const HERO_X: float = 300.0

var _hero: Hero
var _boss: Sapheart
var _hurt_ticks: Array[int] = []


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Sapheart.register_f2()
	F2Tunables.set_value(Sapheart.R31_ROW, false)  # Run 31 B: this suite pins Run 30's fight (R31 SAPHEART REBUILT OFF = Run 30)
	HeroHud.card_seen = true
	_hurt_ticks.clear()
	Events.hero_hurt.connect(_on_hurt)
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if Events.hero_hurt.is_connected(_on_hurt):
		Events.hero_hurt.disconnect(_on_hurt)
	Input.action_release(&"interact")
	if is_instance_valid(_hero):
		ForestHazards.clear(get_tree())
		MoveKit.drop(_hero)
	_hero = null
	_boss = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _on_hurt(_p: Vector2, _d: int) -> void:
	if _boss != null and is_instance_valid(_boss):
		_hurt_ticks.append(_boss.tick)


func _setup(hero_x: float = HERO_X) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y))
	_boss = Sapheart.new()
	_boss.name = "Sapheart"
	_boss.floor_y = FLOOR_Y
	_boss.bounds = Vector2(32.0, 608.0)
	_boss.rest = Vector2(462.0, FLOOR_Y - 172.0)
	_hero.get_parent().add_child(_boss)
	_boss._pos = _boss.rest
	_boss.intro_f = 1
	_boss.opening_left.clear()
	_boss.gap_f = 9999
	await _wait(4)
	_boss.gap_f = 9999


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Start move `id` now; step `ticks` physics frames calling `each.call(t)` with the move's tick; returns the move's start tick.
func _play(id: StringName, ticks: int, each: Callable = Callable()) -> int:
	_boss.forced_queue = [id]
	_boss.gap_f = 0
	_boss.last_hit_tick = -9999
	_boss.set_state(&"idle")
	await _wait(1)
	var start: int = int(_boss.move_log[_boss.move_log.size() - 1]["start"])
	for i: int in ticks:
		if each.is_valid():
			each.call(_boss.tick - start)
		await get_tree().physics_frame
		if _boss.state == &"idle":
			_boss.gap_f = 9999
	return start


# ------------------------------------------------------------------ the data
func test_every_move_keeps_the_fairness_numbers() -> void:
	var moves: Dictionary = Sapheart.data()["moves"]
	assert_int(moves.size()).is_greater_equal(6)
	for k: Variant in moves.keys():
		var j: Dictionary = moves[k]
		var id: String = String(k)
		assert_int(int(j["tell_f"])).override_failure_message("%s tell under 30" % id).is_greater_equal(30)
		assert_int(int(j["colour_f"])).override_failure_message("%s colour before tick 8" % id).is_greater_equal(8)
		assert_int(int(j["punish_f"])).override_failure_message("%s punish under 30" % id).is_greater_equal(30)
		assert_int(int(j["tell_f"]) - int(j["lock_f"])).override_failure_message("%s aim locks late" % id).is_greater_equal(8)
	var pod: Dictionary = moves["pod"]
	assert_int(int(pod["gold_from"])).is_greater_equal(8)
	assert_int(int(pod["gold_from"])).is_less(int(pod["tell_f"]))
	assert_int(int(Sapheart.data()["hurt_quiet_f"])).is_greater_equal(45)


# ------------------------------------------------------------------ the tells, live
func test_nothing_hurts_before_the_tell_and_the_danger_moves_do_hurt() -> void:
	for id: StringName in [&"volley", &"root_row", &"slam", &"lance", &"pod"]:
		await _setup()
		_boss.force_lance = 1
		var start: int = await _play(id, 240 if id == &"volley" else 110)  # the spores fly ~240 px at 1.5 px a tick
		var tell: int = int(Sapheart.move(id)["tell_f"])
		assert_bool(_hurt_ticks.is_empty()).override_failure_message("%s never hurt a hero standing in it" % id).is_false()
		if not _hurt_ticks.is_empty():
			assert_int(_hurt_ticks[0] - start).override_failure_message("%s hurt at %d, its tell is %d" % [id, _hurt_ticks[0] - start, tell]).is_greater_equal(maxi(30, tell))
		after_test()
		before_test()


func test_the_spread_moves_wait_for_their_tells() -> void:
	for id: StringName in [&"ring", &"rain", &"seedlings"]:
		await _setup()
		var start: int = await _play(id, 50)
		var tell: int = int(Sapheart.move(id)["tell_f"])
		for h: int in _hurt_ticks:
			assert_int(h - start).override_failure_message("%s hurt before its tell" % id).is_greater_equal(tell)
		var spawned: int = get_tree().get_nodes_in_group(ForestHazards.GROUP).size()
		assert_int(spawned).override_failure_message("%s threw nothing" % id).is_greater(0)
		after_test()
		before_test()


# ------------------------------------------------------------------ the ways out
func test_stepping_out_of_the_first_crack_beats_the_root_row() -> void:
	await _setup()
	var dir: Array[float] = [0.0]
	await _play(&"root_row", 120, func(t: int) -> void:
		if t == int(Sapheart.move(&"root_row")["lock_f"]) + 2:
			# the row runs away from the heart: step 36 px toward the heart, out of the first crack
			_hero.global_position.x += 36.0 if _boss.global_position.x > _hero.global_position.x else -36.0)
	assert_array(_hurt_ticks).override_failure_message("the root row still hit after the step").is_empty()


func test_one_step_beats_the_slam() -> void:
	await _setup()
	await _play(&"slam", 90, func(t: int) -> void:
		if t == int(Sapheart.move(&"slam")["lock_f"]) + 1:
			_hero.global_position.x -= 40.0)
	assert_array(_hurt_ticks).is_empty()


func test_staying_low_beats_the_high_lance_and_being_above_beats_the_low_one() -> void:
	await _setup()
	_boss.force_lance = 2
	await _play(&"lance", 90)
	assert_array(_hurt_ticks).override_failure_message("the high lance hit a hero standing on the floor").is_empty()
	after_test()
	before_test()
	await _setup()
	_boss.force_lance = 1
	_hero.set_physics_process(false)
	_hero.global_position = Vector2(HERO_X, FLOOR_Y - 26.0)  # his feet above the low band (a jump's height)
	await _play(&"lance", 90)
	assert_array(_hurt_ticks).override_failure_message("the low lance hit a hero above it").is_empty()


func test_stepping_off_the_pod_beats_it_and_a_parry_opens_the_heart() -> void:
	await _setup()
	await _play(&"pod", 60, func(t: int) -> void:
		if t == 30:
			_hero.global_position.x -= 44.0)
	assert_array(_hurt_ticks).override_failure_message("the pod burst on a hero 44 px away").is_empty()
	# the parry: the pod goes back into the heart and the heart falls open for the window, at x2
	await _play(&"pod", 32)
	var pods: Array[Node] = get_tree().get_nodes_in_group(ForestHazards.GROUP)
	assert_int(pods.size()).is_greater(0)
	var pod: ForestHazards.Pod = pods[0] as ForestHazards.Pod
	assert_bool(pod.is_gold()).override_failure_message("the pod is not gold in its window").is_true()
	pod.on_parried(_hero)
	assert_str(String(_boss.state)).is_equal("open")
	var hp0: int = _boss.health.hp
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 5
	_boss.hurtbox.receive(info)
	assert_int(hp0 - _boss.health.hp).is_equal(10)


func test_the_rain_leaves_a_lane() -> void:
	await _setup()
	_hero.set_physics_process(false)
	await _play(&"rain", 220, func(t: int) -> void:
		if t >= int(Sapheart.move(&"rain")["lock_f"]) + 1:
			_hero.global_position = Vector2(_boss.rain_lane, FLOOR_Y))
	assert_float(_boss.rain_lane).is_greater(0.0)
	for cx: float in _boss.rain_cols:
		assert_float(absf(cx - _boss.rain_lane)).is_greater_equal(40.0)  # the lane is at least 80 px wide (48 px is the rule)
	assert_array(_hurt_ticks).override_failure_message("the rain hit a hero standing in its lane").is_empty()


# ------------------------------------------------------------------ the brain
func test_no_move_three_times_running_and_quiet_after_a_hit() -> void:
	await _setup()
	_boss.rng.seed = 7
	var run: int = 0
	var last: StringName = &""
	for i: int in 2000:
		var id: StringName = _boss.choose_attack()
		run = run + 1 if id == last else 1
		last = id
		assert_int(run).is_less_equal(2)
		_boss.repeat_n = run
		_boss.last_attack = id
	# a hit in the breath: no tell for 45 ticks
	_boss.forced_queue.clear()
	_boss.set_state(&"idle")
	_boss.gap_f = 0
	var n0: int = _boss.move_log.size()
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 1
	_boss.hurtbox.receive(info)
	await _wait(40)
	assert_int(_boss.move_log.size()).is_equal(n0)
	await _wait(12)
	assert_int(_boss.move_log.size()).is_greater(n0)


# ------------------------------------------------------------------ the end
func test_at_one_hp_a_blow_kills_it_and_everything_it_threw_goes() -> void:
	F2Tunables.set_value(BossDeath.ROW, false)  # Run 45 lead: this case pins the pre-BossDeath kill (the OFF side); BossDeath ON is r45_b_boss_kill_test
	await _setup()
	await _play(&"volley", 45)
	_boss.health.hp = 3
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 5
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("plea")
	await _wait(2)
	assert_int(get_tree().get_nodes_in_group(ForestHazards.GROUP).size()).is_equal(0)
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("kill")
	await _wait(45)  # Run 35 C: +15 ticks: the plea's 12-tick freeze (R35 BOSS MOMENTS) still holds the boss when this test lands the second blow at once
	assert_str(String(GameState.sapheart_result)).is_equal("killed")


func test_holding_interact_near_it_spares_it() -> void:
	await _setup()
	_boss.health.hp = 2
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 5
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("plea")
	await _wait(80)
	_hero.global_position = Vector2(_boss.global_position.x - 50.0, FLOOR_Y)
	Input.action_press(&"interact")
	await _wait(75)
	Input.action_release(&"interact")
	assert_str(String(_boss.state)).is_equal("spare")
	assert_str(String(GameState.sapheart_result)).is_equal("spared")


# ------------------------------------------------------------------ phase 2 (the tear and the loose heart)
func test_at_half_health_it_tears_free_and_flies() -> void:
	await _setup()
	_boss.health.hp = int(float(_boss.health.max_hp) * 0.5) + 2
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 5
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("tear")
	var hp_tear: int = _boss.health.hp
	_boss.hurtbox.receive(info)
	assert_int(_boss.health.hp).override_failure_message("the tear took damage").is_equal(hp_tear)
	await _wait(int(Sapheart.data()["tear_f"]) + 30)  # + the three 6-tick snaps (hit-stop)
	assert_int(_boss.snapped).is_equal(3)
	assert_int(_boss.phase).is_equal(2)
	assert_str(String(_boss.state)).is_equal("idle")
	for k: Variant in (Sapheart.data()["p2_moves"] as Array):
		assert_bool((Sapheart.data()["moves"] as Dictionary).has(String(k))).is_true()


func _phase2() -> void:
	_boss.phase = 2
	_boss._pos = _boss.home()


func test_the_dash_waits_its_tell_and_a_step_off_the_line_beats_it() -> void:
	await _setup()
	_phase2()
	var start: int = await _play(&"dash", 120)
	assert_bool(_hurt_ticks.is_empty()).override_failure_message("the dash never hit a hero standing on its line").is_false()
	if not _hurt_ticks.is_empty():
		assert_int(_hurt_ticks[0] - start).is_greater_equal(int(Sapheart.move(&"dash")["tell_f"]))
	after_test()
	before_test()
	await _setup()
	_phase2()
	await _play(&"dash", 120, func(t: int) -> void:
		if t == int(Sapheart.move(&"dash")["lock_f"]) + 2:
			# off the line toward where it comes from: it flies on past his old spot, over and beyond, never back
			_hero.global_position.x += 110.0 if _boss.global_position.x > _hero.global_position.x else -110.0)
	assert_array(_hurt_ticks).override_failure_message("a step of 110 px off the locked line was still hit").is_empty()


func test_the_triple_dash_links_are_follow_ups_with_a_lock() -> void:
	await _setup()
	_phase2()
	_hero.set_physics_process(false)
	_hero.global_position.y = FLOOR_Y - 400.0  # out of its reach: we only read the plan
	await _play(&"triple_dash", 260)
	assert_int(_boss.dash_log.size()).is_equal(3)
	assert_int(int(_boss.dash_log[0]["wind"])).is_greater_equal(30)
	for d: Dictionary in _boss.dash_log:
		assert_int(int(d["wind"]) - int(d["lock"])).is_greater_equal(8)
		assert_int(int(d["wind"])).is_greater_equal(20)


func test_the_cage_leaves_its_gap_and_the_spiral_waits() -> void:
	await _setup()
	_phase2()
	var start: int = await _play(&"cage", 60)
	var half: float = float(Sapheart.move(&"cage")["gap_px"]) * 0.5
	var n: int = 0
	for s: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
		if s is ForestHazards.Spike:
			n += 1
			assert_float(absf((s as Node2D).global_position.x - _boss.cage_x)).is_greater_equal(half)
	assert_int(n).is_greater(2)
	for h: int in _hurt_ticks:
		assert_int(h - start).is_greater_equal(int(Sapheart.move(&"cage")["tell_f"]))
	after_test()
	before_test()
	await _setup()
	_phase2()
	var s2: int = await _play(&"spiral", 60)
	for h: int in _hurt_ticks:
		assert_int(h - s2).is_greater_equal(int(Sapheart.move(&"spiral")["tell_f"]))


# ------------------------------------------------------------------ the look rules (take 8: no orbs, gold only on the pod's seed)
func test_every_shot_is_a_dart_long_along_its_flight_and_the_pod_has_no_glow_sprite() -> void:
	for k: int in 16:
		var v: Vector2 = Vector2.RIGHT.rotated(TAU * float(k) / 16.0)
		var px: Dictionary[Vector2i, Color] = ForestHazards.dart_pixels(v)
		var along: float = 0.0
		var across: float = 0.0
		var hdr: int = 0
		for q: Vector2i in px.keys():
			along = maxf(along, absf(Vector2(q).dot(v)))
			across = maxf(across, absf(Vector2(q).dot(v.orthogonal())))
			var c: Color = px[q]
			if c.r > 1.0 or c.g > 1.0 or c.b > 1.0:
				hdr += 1
		assert_float(along).override_failure_message("dart %d is not long along its flight" % k).is_greater_equal(across * 3.0)
		assert_int(hdr).override_failure_message("dart %d glows beyond its tip pixel" % k).is_less_equal(1)
	await _setup()
	await _play(&"pod", 30)
	for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
		var pod: ForestHazards.Pod = n as ForestHazards.Pod
		if pod == null:
			continue
		for c: Node in pod.get_children():
			assert_bool(c is Sprite2D).override_failure_message("the pod has a sprite again (the old round blob)").is_false()
		assert_bool(pod.is_gold()).is_true()


func test_it_falls_beside_him_never_on_him() -> void:
	await _setup(320.0)  # he stands where the middle gap is
	_hero.set_physics_process(false)
	_boss.health.hp = 2
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 5
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("plea")
	await _wait(90)
	assert_float(absf(_boss.global_position.x - _hero.global_position.x)).override_failure_message("the plea landed on him").is_greater_equal(92.0)
	assert_int(DrawnOverlap.shared(_boss, _hero)).is_equal(0)
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("kill")
	await _wait(120)
	assert_float(absf(_boss.global_position.x - _hero.global_position.x)).override_failure_message("the kill fell on him").is_greater_equal(92.0)
	assert_int(DrawnOverlap.shared(_boss, _hero)).is_equal(0)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
