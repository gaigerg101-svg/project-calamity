extends GdUnitTestSuite
## Run 35 M item 1 (F2 FEEL > R35 DASH; rules M1, M2; GG 19 Nov: "unlock the second dash but cooldown the same as Terraria, and pressing A or D twice
## should do it"): one dash in hand, one breath (1.0 s) before it is back, the second charge earned (Kit "dash2"), the double-tap of A / D dashes
## (fresh press after a release, 16 ticks press-to-press, the turning press counts: GG 19 Nov "respond much faster"; was 12 and no turn). OFF = Run 34 exactly. The accident grid re-measures Run 32's 33 %.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CYCLE: int = 26  ## a dash is 8 ticks + a 16-tick cooldown: the earliest the next tap can land

var _hero: Hero
var _rolls: int = 0


func _on_roll(_p: Vector2, _f: int) -> void:
	_rolls += 1


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()
	F2Tunables.set_value(&"r64_polish", false)  # R64K: FEEL > R64 POLISH (P6: the tight double-tap) pinned OFF: this suite proves the Run 35 / Run 62 rules
	Kit.register_f2()
	R34Feel.register_f2()  # registers FEEL > R35 DASH too
	_rolls = 0
	Events.hero_rolled.connect(_on_roll)
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if Events.hero_rolled.is_connected(_on_roll):
		Events.hero_rolled.disconnect(_on_roll)
	for a: StringName in [&"dash", &"move_left", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tap() -> void:
	Input.action_press(&"dash")
	await _wait(1)
	Input.action_release(&"dash")


## BEGIN's story hero who has earned the dash (and the second charge when `second`), standing on the floor.
func _story(second: bool) -> void:
	Kit.force_active = 1
	Kit.unlock(&"dash")
	if second:
		Kit.unlock(&"dash2")
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(8)


## Two presses of `action`: down `hold` ticks, up `gap` ticks, down again; returns the ticks spent in the dash state in the next 10.
func _retap(action: StringName, hold: int, gap: int) -> int:
	Input.action_press(action)
	await _wait(hold)
	Input.action_release(action)
	await _wait(gap)
	Input.action_press(action)
	var dashing: int = 0
	for i: int in 10:
		await _wait(1)
		dashing += 1 if _hero.state == &"dash" else 0
	Input.action_release(action)
	return dashing


func test_he_starts_with_one_dash_and_it_is_back_after_a_breath() -> void:
	await _story(false)
	assert_int(_hero.dash_charges).is_equal(1)
	await _tap()
	await _wait(1)
	assert_int(_rolls).is_equal(1)
	assert_int(_hero.dash_charges).is_equal(0)
	var spent_at: int = _hero.tick
	await _wait(CYCLE)
	await _tap()
	assert_int(_rolls).override_failure_message("a second dash before the breath was over").is_equal(1)
	var waited: int = 0
	while _hero.dash_charges < 1 and waited < 200:
		await _wait(1)
		waited += 1
	var took: int = _hero.tick - spent_at
	assert_int(took).override_failure_message("the dash came back after %d ticks (want 60 +-4)" % took).is_between(56, 64)
	await _tap()
	assert_int(_rolls).is_equal(2)


func test_the_second_charge_is_earned_and_arrives_full() -> void:
	await _story(false)
	assert_int(R34Feel.dash_charges_max()).is_equal(1)
	await _tap()
	await _wait(2)
	assert_int(_hero.dash_charges).is_equal(0)
	Kit.unlock(&"dash2")
	await _wait(2)
	assert_int(R34Feel.dash_charges_max()).is_equal(2)
	assert_int(_hero.dash_charges).override_failure_message("the earned charge should arrive at once").is_equal(1)
	await _wait(CYCLE)
	await _tap()
	assert_int(_rolls).override_failure_message("with the second charge two dashes in a row").is_equal(2)


func test_the_second_charge_is_his_outside_the_story() -> void:
	Kit.force_active = 0
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(6)
	assert_int(R34Feel.dash_charges_max()).is_equal(2)
	assert_int(_hero.dash_charges).is_equal(2)


func test_two_presses_of_d_dash() -> void:
	await _story(true)
	var dashing: int = await _retap(&"move_right", 4, 5)
	assert_int(dashing).override_failure_message("a quick D-D never dashed").is_greater(0)
	assert_int(_rolls).is_equal(1)


func test_two_presses_of_a_dash_left() -> void:
	await _story(true)
	await _retap(&"move_right", 4, 5)  # settles facing right and uses a charge
	await _wait(80)
	_rolls = 0
	# GG 19 Nov ("respond much faster"): he faces right, and A-A dashes left at once (the turning press starts the pair)
	var dashing: int = await _retap(&"move_left", 4, 5)
	assert_int(dashing).override_failure_message("A-A while facing right never dashed left").is_greater(0)
	assert_int(_rolls).is_equal(1)
	assert_int(_hero.dash_dir).is_equal(-1)


func test_a_held_key_is_not_a_tap() -> void:
	await _story(true)
	Input.action_press(&"move_right")
	var dashing: int = 0
	for i: int in 40:
		await _wait(1)
		dashing += 1 if _hero.state == &"dash" else 0
	Input.action_release(&"move_right")
	assert_int(dashing).override_failure_message("running right dashed").is_equal(0)
	assert_int(_rolls).is_equal(0)


func test_the_window_is_sixteen_ticks_press_to_press() -> void:
	await _story(true)
	var inside: int = await _retap(&"move_right", 6, 10)  # press-to-press 16 ticks: counts (GG 19 Nov: was 12)
	assert_int(inside).override_failure_message("16 ticks press-to-press should dash").is_greater(0)
	await _wait(90)
	MoveKit.drop(_hero)
	_hero = null
	await _story(true)
	_rolls = 0
	var outside: int = await _retap(&"move_right", 6, 14)  # 20 ticks: too slow
	assert_int(outside).override_failure_message("20 ticks press-to-press must not dash").is_equal(0)
	assert_int(_rolls).is_equal(0)


func test_the_button_still_dashes_toward_the_held_key() -> void:
	await _story(true)
	Input.action_press(&"move_left")
	await _wait(2)
	await _tap()
	Input.action_release(&"move_left")
	assert_int(_rolls).is_equal(1)
	assert_int(_hero.dash_dir).is_equal(-1)


func test_a_refused_double_tap_is_eaten() -> void:
	await _story(false)
	await _tap()  # the one charge is spent
	await _wait(CYCLE)
	var dashing: int = await _retap(&"move_right", 4, 5)
	assert_int(dashing).override_failure_message("a double-tap dashed with no charge in hand").is_equal(0)
	assert_int(_rolls).is_equal(1)
	assert_int(_hero.r35.pairs).is_greater(0)


## Run 32's grid (docs/goal32/ITER_P.md): hold 50/70/90/110/130 ms x gap 80..250 ms (10 ms) x 5 sub-tick phases = 450 quick re-taps of the key he
## already faces (the worst case), through the real detector. Run 32 measured 33 % with the window at 13.
func _accident_rate(window: int, facing_before: int) -> float:
	var t_ms: float = 1000.0 / 60.0
	var dashes: int = 0
	var total: int = 0
	for hold: int in [50, 70, 90, 110, 130]:
		for gap: int in range(80, 251, 10):
			for ph: int in 5:
				var p1: float = float(ph) * 0.2 * t_ms
				var p2: float = p1 + float(hold + gap)
				var d: R35Move = R35Move.new()
				var t1: int = ceili(p1 / t_ms - 0.0001)
				var t2: int = ceili(p2 / t_ms - 0.0001)
				d.feed(t1, 1, facing_before, window)
				if d.feed(t2, 1, 1, window) != 0:
					dashes += 1
				total += 1
	return float(dashes) / float(total)


func test_the_accident_rate_is_measured_and_a_turn_counts() -> void:
	var lines: PackedStringArray = []
	for w: int in [8, 10, 12, 13, 15]:
		lines.append("window %2d ticks: %4.1f %% of the 450 quick re-taps dash" % [w, _accident_rate(w, 1) * 100.0])
	print("R35 DASH accident table (Run 32 grid; the key he already faces):\n  " + "\n  ".join(lines))
	var old: float = _accident_rate(13, 1)
	var now: float = _accident_rate(R35Move.double_tap_ticks(), 1)
	assert_float(old).override_failure_message("the Run 32 model should give about 33 %%, got %.1f" % (old * 100.0)).is_between(0.30, 0.36)
	# GG 19 Nov ("much faster in terms of how it responds"): responsiveness over Run 32's accident guard; the rate is printed, the window bounded
	print("R35 DASH: window %d ticks: %.1f %% of quick re-taps dash" % [R35Move.double_tap_ticks(), now * 100.0])
	assert_int(R35Move.double_tap_ticks()).is_between(12, 18)
	assert_bool(R35Move.turn_counts()).is_true()
	assert_float(_accident_rate(R35Move.double_tap_ticks(), -1)).override_failure_message("a turning press now starts a pair").is_greater(0.0)


func test_off_is_run_34() -> void:
	F2Tunables.set_value(R35Move.DASH_ROW, false)
	Kit.force_active = 1
	Kit.unlock(&"dash")
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(8)
	assert_int(_hero.dash_charges).override_failure_message("OFF: Run 34's two charges").is_equal(2)
	assert_int(R34Feel.dash_charges_max()).is_equal(2)
	var dashing: int = await _retap(&"move_right", 4, 5)
	assert_int(dashing).override_failure_message("OFF: a double-tap never dashes (R32 NO DOUBLE-TAP DASH)").is_equal(0)


func test_the_numbers_come_from_config() -> void:
	assert_int(R35Move.charges_start()).is_equal(1)
	assert_int(R35Move.charges_unlocked()).is_equal(2)
	assert_float(R35Move.cooldown_s()).is_equal(1.0)
	assert_int(R35Move.double_tap_ticks()).is_equal(16)

func test_the_burl_in_the_deep_gives_the_second_charge() -> void:
	await _story(false)
	assert_bool(Kit.has(&"dash2")).is_false()
	var b: DashBurl = DashBurl.new()
	b.find_id = "test_burl"
	b.position = _hero.global_position + Vector2(8.0, 0.0)
	_hero.get_parent().add_child(b)
	await _wait(4)
	assert_bool(Kit.has(&"dash2")).override_failure_message("walking into the burl should earn the second charge").is_true()
	assert_int(R34Feel.dash_charges_max()).is_equal(2)
	assert_int(_hero.dash_charges).is_equal(2)
	assert_bool(is_instance_valid(b) and b.is_inside_tree()).override_failure_message("the burl stays after it is taken").is_false()
	var again: DashBurl = DashBurl.new()
	_hero.get_parent().add_child(again)
	await _wait(2)
	assert_bool(is_instance_valid(again) and again.is_inside_tree() and not again.is_queued_for_deletion()).override_failure_message("a burl is not made for a charge he owns").is_false()


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_dash_key"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false
