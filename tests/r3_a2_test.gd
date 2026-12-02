extends GdUnitTestSuite
## Run 03 A2 (GG, 8 Nov): "movement still feels choppy", "hits satisfying", "reach is hard to read", "the rogue blink needs its own look".
##   the camera keeps the hero's screen x steady at run speed (measured: the camera is not the cause of the choppiness)
##   an attack cancels into a dash and a jump after its active frames (the dash press is queued: found by this suite, fixed in HeroCombat)
##   hit-stop per weapon, the dummy flashes, slides, counts a combo; reach multipliers change the hit rect; SHOW REACH outlines it
##   the dash stops at a body in group dash_solid (the Rampart ram passes and calls on_rammed), restart_from_shrine

const LAB: String = "res://rooms/test/movement_lab.tscn"

var _lab: Node
var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)
	HeroHud.enabled = false


func after_test() -> void:
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"move_down", &"attack_a", &"attack_b"]:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null
	Bridge.stop()
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.end_test()


func _run_lab(tape: Dictionary) -> Array[Dictionary]:
	Bridge.play(tape)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	while Bridge.playing:
		await get_tree().physics_frame
	return Bridge.log_rows.duplicate()


## The hero's whole-pixel screen x on each tick a..b of a Bridge log: floor(hero - camera), what the snapped canvas draws.
func _screen_xs(rows: Array[Dictionary], a: int, b: int) -> Array[float]:
	var out: Array[float] = []
	for i: int in range(a, b):
		out.append(floorf(float((rows[i]["Hero"] as Dictionary)["x"]) - float((rows[i]["Camera"] as Dictionary)["x"])))
	return out


func _arena(weapon: StringName) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", weapon)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _add_dummy(x: float) -> StrawDummy:
	_dummy = StrawDummy.new()
	_dummy.position = Vector2(x, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(_dummy)
	return _dummy


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _drop() -> void:
	for a: StringName in [&"attack_a", &"dash", &"jump", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null


# ------------------------------------------------------------------ the camera (measured: it is not the cause of the choppiness)
func test_camera_holds_the_heros_screen_x_steady_at_run_speed() -> void:
	var rows: Array[Dictionary] = await _run_lab({"name": "r3_a2_run", "preset": "crisp", "length": 170, "spawn": [1000, 448], "holds": {"move_right": [[5, 170]]}})
	var xs: Array[float] = _screen_xs(rows, 100, 168)
	var spread: float = xs.max() - xs.min()
	print("A2 CAMERA hero screen x at constant run: min %.0f max %.0f spread %.0f over %d ticks" % [xs.min(), xs.max(), spread, xs.size()])
	assert_float(spread).override_failure_message("hero screen x spread %.0f px at constant run" % spread).is_less_equal(1.0)


# ------------------------------------------------------------------ input gaps: an attack cancels into a dash and a jump
## Press attack on tick 0, `action` on tick `at` (held 2 ticks). Returns the ticks from the press until `done` says it happened (-1 never).
func _latency(weapon: StringName, action: StringName, at: int, done: Callable) -> int:
	var hero: Hero = _arena(weapon)
	await _wait(20)
	Input.action_press(&"attack_a")
	var hit: int = -1
	for t: int in 60:
		if t == 3:
			Input.action_release(&"attack_a")
		if t == at:
			Input.action_press(action)
		if t == at + 2:
			Input.action_release(action)
		await get_tree().physics_frame
		if hit < 0 and bool(done.call(hero)):
			hit = t - at
	Input.action_release(action)
	_drop()
	return hit


func test_a_dash_tapped_early_in_a_swing_goes_off_when_the_cancel_opens() -> void:
	var line: String = "A2 CANCEL dash (ticks from the press to the dash):"
	for w: StringName in [&"ferrum", &"arcanum", &"umbra"]:
		for at: int in [2, 6, 9]:
			var l: int = await _latency(w, &"dash", at, func(h: Hero) -> bool: return h.state == &"dash")
			line += " %s@%d=%d" % [w, at, l]
			assert_int(l).override_failure_message("%s: a dash pressed on tick %d never went off" % [w, at]).is_greater_equal(0)
	print(line)


func test_a_jump_pressed_in_a_swing_leaves_the_floor_at_once() -> void:
	var line: String = "A2 CANCEL jump (ticks from the press to leaving the floor):"
	for w: StringName in [&"ferrum", &"arcanum", &"umbra"]:
		for at: int in [2, 6, 12]:
			var l: int = await _latency(w, &"jump", at, func(h: Hero) -> bool: return not h.is_on_floor())
			line += " %s@%d=%d" % [w, at, l]
			assert_int(l).override_failure_message("%s: a jump pressed on tick %d took %d ticks" % [w, at, l]).is_between(0, 3)
	print(line)


# ------------------------------------------------------------------ hits
func test_hit_stop_is_scaled_by_weapon_and_by_the_player_setting() -> void:
	F2Tunables.set_value(&"hs_ferrum", 1.6)
	F2Tunables.set_value(&"hs_umbra", 1.0)
	assert_int(HitFeel.hitstop(5, &"ferrum")).is_equal(8)
	assert_int(HitFeel.hitstop(5, &"umbra")).is_equal(5)
	assert_int(HitFeel.hitstop(5, &"arcanum")).is_equal(6)
	assert_int(HitFeel.hitstop(0, &"ferrum")).is_equal(0)
	assert_int(HitFeel.hitstop(30, &"ferrum")).is_equal(HitFeel.HITSTOP_CAP)
	F2Tunables.set_value(&"hs_ferrum", 0.0)
	assert_int(HitFeel.hitstop(9, &"ferrum")).is_equal(0)


func test_a_sword_hit_freezes_the_dummy_longer_than_a_dagger_hit() -> void:
	var freezes: Dictionary = {}
	for w: StringName in [&"ferrum", &"umbra"]:
		var hero: Hero = _arena(w)
		var dummy: StrawDummy = _add_dummy(30.0)
		await _wait(10)
		Input.action_press(&"attack_a")
		for i: int in 30:
			await get_tree().physics_frame
			if dummy.hit_count > 0:
				break
		Input.action_release(&"attack_a")
		freezes[w] = dummy.last_freeze
		assert_int(dummy.hit_count).override_failure_message("%s never hit the dummy" % w).is_greater(0)
		assert_object(hero).is_not_null()
		_drop()
	print("A2 HITSTOP dummy freeze frames: ferrum %d, umbra %d" % [freezes[&"ferrum"], freezes[&"umbra"]])
	assert_int(int(freezes[&"ferrum"])).is_greater(int(freezes[&"umbra"]))


func test_the_dummy_flashes_slides_away_counts_a_combo_and_resets() -> void:
	var hero: Hero = _arena(&"ferrum")
	var dummy: StrawDummy = _add_dummy(30.0)
	await _wait(10)
	var home: float = dummy.position.x
	Input.action_press(&"attack_a")
	var peak_slide: float = 0.0
	var flashed: bool = false
	for i: int in 90:
		await get_tree().physics_frame
		peak_slide = maxf(peak_slide, dummy.position.x - home)
		flashed = flashed or dummy.sprite.texture == StrawDummy._flash
		if dummy.combo >= 3:
			break
	Input.action_release(&"attack_a")
	assert_int(dummy.combo).override_failure_message("combo %d" % dummy.combo).is_greater_equal(3)
	assert_bool(flashed).is_true()
	assert_float(peak_slide).override_failure_message("the dummy never slid away").is_greater(0.5)
	assert_float(peak_slide).is_less_equal(float(StrawDummy.KNOCK_MAX_PX) + 1.0)
	assert_bool(dummy._combo_label != null and dummy._combo_label.visible).is_true()
	assert_str(dummy._combo_label.text).contains("HITS")
	await _wait(40 + StrawDummy.COMBO_GAP_F + 4)  # the swing that was already running ends, then the gap passes
	assert_int(dummy.combo).is_equal(0)
	assert_bool(dummy._combo_label.visible).is_false()
	assert_float(dummy.position.x).override_failure_message("the dummy did not walk back").is_equal_approx(home, 1.0)
	assert_object(hero).is_not_null()
	_drop()


func test_the_f2_switches_turn_the_dummy_reactions_off() -> void:
	F2Tunables.set_value(&"hit_knock", 0.0)  # Run 22 (R22-L9): HIT FLASH retired (always on): this checks DUMMY SLIDE and COMBO only
	F2Tunables.set_value(&"hit_combo", false)
	var hero: Hero = _arena(&"ferrum")
	var dummy: StrawDummy = _add_dummy(30.0)
	await _wait(10)
	var home: float = dummy.position.x
	Input.action_press(&"attack_a")
	var moved: float = 0.0
	var flashed: bool = false
	for i: int in 60:
		await get_tree().physics_frame
		moved = maxf(moved, absf(dummy.position.x - home))
		flashed = flashed or dummy.sprite.texture == StrawDummy._flash
	Input.action_release(&"attack_a")
	assert_int(dummy.hit_count).is_greater(1)
	assert_float(moved).override_failure_message("the dummy slid %.0f px with DUMMY SLIDE at 0" % moved).is_equal(0.0)
	assert_bool(flashed).is_true()  # the flash always shows now
	assert_bool(dummy._combo_label == null or not dummy._combo_label.visible).is_true()
	assert_object(hero).is_not_null()
	_drop()


func test_shake_grows_with_the_hit_and_obeys_the_settings() -> void:
	F2Tunables.set_value(&"hit_shake", 1.0)
	assert_int(HitFeel.shake_px(1, 2)).is_equal(1)
	assert_int(HitFeel.shake_px(3, 2)).is_equal(2)
	assert_int(HitFeel.shake_px(2, 2, true)).is_equal(3)
	F2Tunables.set_value(&"hit_shake", 0.0)
	assert_int(HitFeel.shake_px(5, 3, true)).is_equal(0)


# ------------------------------------------------------------------ reach
func test_reach_factors_grow_the_hit_rect_forward_and_in_height() -> void:
	var r: Rect2 = Rect2(16, -68, 27, 62)
	var g: Rect2 = HitFeel.reach_rect(r, Vector2(1.25, 1.2))
	assert_float(g.end.x).is_equal_approx(43.0 * 1.25, 1.0)
	assert_float(g.size.y).is_equal_approx(62.0 * 1.2, 1.0)
	assert_float(g.position.y + g.size.y * 0.5).is_equal_approx(-37.0, 1.0)  # about the middle
	var behind: Rect2 = HitFeel.reach_rect(Rect2(-29, -68, 58, 30), Vector2(1.25, 1.2))
	assert_float(behind.position.x).is_equal(-29.0)  # the back edge stays
	assert_float(behind.end.x).is_equal_approx(29.0 * 1.25, 1.0)
	assert_bool(HitFeel.reach_of(&"arcanum").is_equal_approx(Vector2.ONE)).is_true()




func test_show_reach_draws_the_live_hit_rect() -> void:
	F2Tunables.set_value(&"show_reach", true)
	var hero: Hero = _arena(&"ferrum")
	_add_dummy(300.0)
	await _wait(10)
	Input.action_press(&"attack_a")
	var seen: bool = false
	for i: int in 30:
		await get_tree().physics_frame
		var ov: ReachOverlay = hero.get_parent().get_node_or_null("ReachOverlay") as ReachOverlay
		if ov != null and ov.live:
			seen = true
			assert_bool(ov.last_rect.is_equal_approx(hero.combat.hitbox.global_rect())).is_true()
			break
	Input.action_release(&"attack_a")
	assert_bool(seen).override_failure_message("no live reach outline").is_true()
	F2Tunables.set_value(&"show_reach", false)
	await _wait(3)
	assert_object(hero.get_parent().get_node_or_null("ReachOverlay")).is_null()
	_drop()


# ------------------------------------------------------------------ dash vs a boss body, restart
func _solid_block(x: float) -> StaticBody2D:
	var body: StaticBody2D = MoveKit.box(_hero.get_parent(), Rect2(x, MoveKit.FLOOR_Y - 64.0, 24.0, 64.0), Actor.L_ENEMY)
	body.add_to_group(&"dash_solid")
	return body


func test_the_dash_stops_at_a_dash_solid_body() -> void:
	var hero: Hero = _arena(&"ferrum")
	_solid_block(60.0)
	await _wait(10)
	Input.action_press(&"dash")
	Input.action_press(&"move_right")
	await _wait(3)
	Input.action_release(&"dash")
	await _wait(30)
	Input.action_release(&"move_right")
	assert_float(hero.global_position.x).override_failure_message("the hero got to x=%.0f through the block" % hero.global_position.x).is_less(60.0 - Hero.HALF_W + 2.0)
	assert_float(hero.global_position.x).is_greater(20.0)
	_drop()


func test_without_the_group_the_dash_goes_through_an_enemy_body() -> void:
	var hero: Hero = _arena(&"ferrum")
	var block: StaticBody2D = _solid_block(60.0)
	block.remove_from_group(&"dash_solid")
	await _wait(10)
	Input.action_press(&"dash")
	Input.action_press(&"move_right")
	await _wait(3)
	Input.action_release(&"dash")
	await _wait(14)
	Input.action_release(&"move_right")
	assert_float(hero.global_position.x).override_failure_message("stopped at x=%.0f" % hero.global_position.x).is_greater(60.0)
	_drop()


func test_restart_from_shrine_puts_the_hero_back_with_full_hp() -> void:
	var hero: Hero = _arena(&"ferrum")
	await _wait(5)
	hero.hp = 1
	hero.global_position = Vector2(300.0, MoveKit.FLOOR_Y - 120.0)
	hero.velocity = Vector2(200.0, -100.0)
	hero.restart_from_shrine()
	assert_int(hero.hp).is_equal(hero.max_hp)
	assert_float(hero.global_position.x).is_equal_approx(0.0, 1.0)
	assert_float(hero.velocity.x).is_equal(0.0)
	assert_str(String(hero.state)).is_equal("idle")
	_drop()


class RamBody:
	extends StaticBody2D
	var rammed: Array[int] = []

	func on_rammed(dir: int) -> void:
		rammed.append(dir)


func test_the_rampart_ram_passes_a_dash_solid_body_and_calls_on_rammed() -> void:
	var hero: Hero = _arena(&"ferrum")
	hero.relics.set_from(["rampart"])
	var body: RamBody = RamBody.new()
	body.collision_layer = Actor.L_ENEMY
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(24.0, 64.0)
	cs.shape = rs
	body.add_child(cs)
	body.position = Vector2(72.0, MoveKit.FLOOR_Y - 32.0)
	body.add_to_group(&"dash_solid")
	hero.get_parent().add_child(body)
	await _wait(10)
	Input.action_press(&"dash")
	Input.action_press(&"move_right")
	await _wait(3)
	Input.action_release(&"dash")
	await _wait(14)
	Input.action_release(&"move_right")
	assert_array(body.rammed).override_failure_message("on_rammed calls: %s" % str(body.rammed)).is_equal([1])
	assert_float(hero.global_position.x).override_failure_message("the ram stopped at x=%.0f" % hero.global_position.x).is_greater(84.0)
	_drop()


# ------------------------------------------------------------------ the rogue blink
func test_the_blink_cuts_every_body_it_passes_leaves_ghosts_and_does_not_double_hit() -> void:
	var hero: Hero = _arena(&"umbra")
	var a: StrawDummy = _add_dummy(40.0)  # on the way
	var b: StrawDummy = _add_dummy(110.0)  # in the arrival box: the move's own hit takes it
	a.knockable = false
	b.knockable = false
	await _wait(10)
	Input.action_press(&"attack_b")
	await _wait(3)
	Input.action_release(&"attack_b")
	var ghosts: int = 0
	for i: int in 30:
		await get_tree().physics_frame
		ghosts = maxi(ghosts, hero.trail.images.size())
	print("A2 BLINK cuts %d at %s, dummy A hits %d, dummy B hits %d, ghosts %d, blinks %d" % [hero.combat.blink_cuts, str(hero.combat.cut_log), a.hit_count, b.hit_count, ghosts, hero.combat.blinks])
	assert_int(hero.combat.blinks).is_equal(1)
	assert_int(hero.combat.blink_cuts).override_failure_message("cuts %d" % hero.combat.blink_cuts).is_equal(1)
	assert_int(a.hit_count).is_equal(1)
	assert_int(b.hit_count).override_failure_message("the arrival hit never landed or landed twice: %d" % b.hit_count).is_equal(1)
	assert_int(ghosts).is_greater_equal(3)
	assert_int(a.last_freeze).is_greater(0)
