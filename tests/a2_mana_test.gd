extends GdUnitTestSuite
## Night 02 A2: the keys (one weapon in hand: left click attack, right click special, 1-4 and the wheel pick the weapon) and the mana
## rules (taps are free, the first 3 swings of a hold are free, each repeat after that costs, an empty pool slows the swing to 60
## percent and flashes the bar, the refill waits 0.8 s, a hit gives 2 back, a special costs 25). Real combat lab, injected input.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _refused: Array[Vector2] = []
var _special_why: Array[StringName] = []
var _on_refused: Callable


func before_test() -> void:
	F2Tunables.clear_for_test()  # the defaults, and GG's saved file is never read or written
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 U: this old suite pins Run 33's key card / card text, the OFF side of F2 FEEL > R34 SHORT HINTS (the ON side: tests/r34_u_hints_test.gd)
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)
	HeroHud.enabled = false
	_refused.clear()
	_special_why.clear()


func after_test() -> void:
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if _on_refused.is_valid() and Events.mana_refused.is_connected(_on_refused):
		Events.mana_refused.disconnect(_on_refused)  # Events outlives the test: a stale lambda would count the next test's refusals
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroCombat.showcase_only = false  # Night 02 A4: the default, all four weapons
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(hero_x: float, weapon: StringName, facing: int = 1) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	_hero.combat.set_slot(&"a", weapon)
	_on_refused = func(p: Vector2) -> void: _refused.append(p)
	Events.mana_refused.connect(_on_refused)
	_hero.combat.special_refused.connect(func(why: StringName) -> void: _special_why.append(why))
	F2Tunables.set_value(&"mana_regen", 0.0)  # tests of the costs read the pool without the refill adding to it
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tap(action: StringName, frames: int = 1) -> void:
	Input.action_press(action)
	await _wait(frames)
	Input.action_release(action)


func _atk() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


# ------------------------------------------------------------------ keys
func test_the_default_keys_are_the_ones_on_the_key_card() -> void:
	var want: Dictionary = {
		&"attack_a": MOUSE_BUTTON_LEFT, &"attack_b": MOUSE_BUTTON_RIGHT, &"jump": KEY_SPACE, &"dash": KEY_SHIFT, &"parry": KEY_F,
		&"grapple": KEY_E, &"weapon_1": KEY_1, &"weapon_2": KEY_2, &"weapon_3": KEY_3, &"weapon_4": KEY_4, &"skills": KEY_TAB,
	}
	for a: StringName in want:
		var found: bool = false
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == int(want[a]):
				found = true
			elif e is InputEventKey and (e as InputEventKey).physical_keycode == int(want[a]):
				found = true
		assert_bool(found).override_failure_message("action %s is not on its default key" % a).is_true()
	HeroCombat.showcase_only = true  # Run 20: the default (a static another suite may leave false: the sharded gate runs suites in a new order)
	assert_int(HeroCombat.shown_types().size()).is_equal(3)  # Run 09 A1 (GG, 9 Nov): sword + magic + bow; only the daggers are hidden by default
	assert_str(" ".join(HeroHud.card_lines(25.0))).contains("1-3")  # the key card names keys 1-3
	var lines: Array[String] = HeroHud.card_lines(25.0)
	assert_str(lines[0]).starts_with("LMB ATTACK")
	assert_str(lines[1]).starts_with("RMB SPECIAL")
	assert_str(" ".join(lines)).contains("WHEEL")


func test_keys_1_to_3_pick_sword_magic_and_bow_and_4_is_skipped_while_the_daggers_are_hidden() -> void:
	HeroCombat.showcase_only = true  # the showcase switch still hides the daggers (Run 09 A1: the bow is back on key 3)
	await _setup(1000.0, &"ferrum")
	await _tap(&"weapon_2", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("arcanum")
	await _tap(&"weapon_3", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")  # Run 09 A1: key 3 = the bow
	await _tap(&"weapon_4", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")  # the daggers are hidden: nothing changes
	await _tap(&"weapon_1", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("ferrum")
	HeroCombat.showcase_only = false  # A4: the bow and the daggers come back
	await _tap(&"weapon_3", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")
	await _tap(&"weapon_4", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("umbra")


func test_the_wheel_steps_through_the_shown_weapons_and_wraps() -> void:
	F2Tunables.set_value(&"r10_wheel_specials", false)  # Run 10 C3: the wheel cycles the specials now; OFF = this Run 09 weapon wheel
	HeroCombat.showcase_only = true
	await _setup(1000.0, &"ferrum")
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	down.pressed = true
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_WHEEL_UP
	up.pressed = true
	_hero.combat._unhandled_input(down)
	await _wait(2)
	assert_str(String(_hero.combat.weapon)).is_equal("arcanum")
	_hero.combat._unhandled_input(down)
	await _wait(2)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")  # Run 09 A1: the bow is shown
	_hero.combat._unhandled_input(down)
	await _wait(2)
	assert_str(String(_hero.combat.weapon)).is_equal("ferrum")  # wraps, the hidden daggers are skipped
	_hero.combat._unhandled_input(up)
	await _wait(2)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")  # back over the wrap
	HeroCombat.showcase_only = false
	_hero.combat._unhandled_input(down)
	await _wait(2)
	assert_str(String(_hero.combat.weapon)).is_equal("umbra")  # key order: sword, magic, bow, daggers


func test_left_click_is_the_attack_of_the_weapon_in_hand_and_right_click_its_special() -> void:
	await _setup(1000.0, &"ferrum")
	await _tap(&"attack_a")
	assert_str(_atk()).is_equal("ferrum_slash_1")
	await _wait(40)
	await _tap(&"attack_b")
	assert_str(_atk()).is_equal("ferrum_dash_slash")
	assert_str(String(_hero.state)).is_equal("attack")
	await _wait(60)
	_hero.combat.set_slot(&"a", &"arcanum")
	await _wait(2)
	await _tap(&"attack_a")
	assert_bool(_atk().begins_with("arcanum_bolt")).is_true()
	await _wait(40)
	await _tap(&"attack_b")
	assert_str(_atk()).is_equal("arcanum_beam_charge")  # Night 02 A4: the magic's special is the charged beam (the sigil burst is up + attack)


func test_a_locked_special_does_not_start_and_costs_nothing() -> void:
	await _setup(1000.0, &"ferrum")
	F2Tunables.set_value(&"skill_unlock_all", false)
	await _tap(&"attack_b")
	assert_int(_hero.combat.specials).is_equal(0)
	assert_bool(_hero.combat.runner.running).is_false()
	assert_array(_special_why).contains_exactly([&"locked"])
	assert_float(_hero.combat.mana).is_equal(100.0)
	F2Tunables.set_value(&"skill_ferrum_special", true)  # unlocked on its own: the special works again
	await _wait(6)
	await _tap(&"attack_b")
	assert_int(_hero.combat.specials).is_equal(1)


# ------------------------------------------------------------------ mana
func test_taps_never_cost_mana() -> void:
	await _setup(1000.0, &"ferrum")
	for i: int in 6:
		await _tap(&"attack_a")
		await _wait(28)  # a separate press every time: never a hold
	assert_float(_hero.combat.mana_spent).is_equal(0.0)
	assert_float(_hero.combat.mana).is_equal(100.0)
	assert_int(_hero.combat.repeats).is_equal(0)
	assert_int(_hero.combat.refused).is_equal(0)


func test_a_hold_gives_three_free_swings_and_the_fourth_swing_costs_four() -> void:
	await _setup(1000.0, &"ferrum")
	var rows: Array[Array] = []  # [swing number, mana spent so far] as each swing of the hold starts
	var last: int = 0
	Input.action_press(&"attack_a")
	for i: int in 150:
		await _wait(1)
		if _hero.combat.hold_swings != last:
			last = _hero.combat.hold_swings
			rows.append([last, _hero.combat.mana_spent])
	Input.action_release(&"attack_a")
	assert_int(rows.size()).is_greater_equal(6)
	for e: Array in rows:
		var want: float = float(maxi(0, int(e[0]) - 3)) * 4.0
		assert_float(float(e[1])).override_failure_message("swing %d of the hold: %.1f mana spent, wanted %.1f" % [e[0], e[1], want]).is_equal(want)
	assert_float(_hero.combat.mana).is_equal(100.0 - _hero.combat.mana_spent)
	assert_int(_hero.combat.repeats).is_equal(int(rows[rows.size() - 1][0]) - 1)  # every swing but the press is a held repeat
	assert_int(_hero.combat.refused).is_equal(0)
	await _wait(30)
	Input.action_press(&"attack_a")  # a new press is a new hold: three free swings again
	await _wait(3)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.hold_swings).is_less_equal(1)


func test_an_empty_pool_slows_the_held_swing_to_sixty_percent_and_never_locks_you_out() -> void:
	await _setup(1000.0, &"ferrum")
	_hero.combat.mana = 0.0
	_hero.combat._since_spend = 0
	var starts: Array[Array] = []  # [swing number, physics frame, move id, pace]
	var last: int = 0
	var f0: int = Engine.get_physics_frames()
	Input.action_press(&"attack_a")
	for i: int in 220:
		await _wait(1)
		if _hero.combat.hold_swings != last:
			last = _hero.combat.hold_swings
			starts.append([last, Engine.get_physics_frames() - f0, _atk(), _hero.combat.runner.pace])
	Input.action_release(&"attack_a")
	assert_int(starts.size()).is_greater_equal(6)
	assert_float(_hero.combat.mana_spent).is_equal(0.0)  # nothing could be paid
	assert_int(_hero.combat.refused).is_greater_equal(1)
	assert_int(_hero.combat.empty_swings).is_greater_equal(1)
	assert_int(_refused.size()).is_equal(_hero.combat.refused)  # Events.mana_refused fired for each
	for e: Array in starts:  # swings 1-3 are free and full speed, 4 and up are slow
		var n: int = int(e[0])
		assert_float(float(e[3])).override_failure_message("swing %d pace" % n).is_equal(1.0 if n <= 3 else 0.6)
	# the same move (slash 1) at swing 1 and at swing 4: the slow one lasts 1 / 0.6 times as long
	var normal: int = int(starts[1][1]) - int(starts[0][1])
	var slow: int = int(starts[4][1]) - int(starts[3][1])
	assert_str(String(starts[0][2])).is_equal(String(starts[3][2]))
	var ratio: float = float(slow) / float(normal)
	assert_float(ratio).override_failure_message("slow swing %d f, normal %d f, ratio %.2f (want about 1.67)" % [slow, normal, ratio]).is_between(1.5, 1.85)


func test_the_empty_speed_is_an_f2_number() -> void:
	await _setup(1000.0, &"ferrum")
	F2Tunables.set_value(&"mana_empty_speed", 40.0)
	assert_float(_hero.combat.empty_pace()).is_equal_approx(0.4, 0.001)
	assert_bool(F2Tunables.has(&"mana_free_swings")).is_true()
	assert_bool(F2Tunables.tab_names().has("MANA")).is_true()
	assert_bool(F2Tunables.tab_names().has("KEYS")).is_true()
	assert_bool(F2Tunables.tab_names().has("SKILLS")).is_true()


func test_the_pool_refills_only_after_the_wait_and_then_at_the_set_rate() -> void:
	await _setup(1000.0, &"ferrum")
	F2Tunables.set_value(&"mana_regen", 15.0)
	_hero.combat.mana = 50.0
	_hero.combat._since_spend = 0
	await _wait(40)
	assert_float(_hero.combat.mana).override_failure_message("it refilled inside the 0.8 s wait").is_equal(50.0)
	await _wait(40)  # 80 frames since the spend: 32 frames of refill at 0.25 per frame
	assert_float(_hero.combat.mana).is_between(57.0, 59.5)


func test_a_special_costs_twenty_five_and_is_refused_with_a_flash_when_you_cannot_pay() -> void:
	await _setup(1000.0, &"ferrum")
	await _tap(&"attack_b")
	assert_int(_hero.combat.specials).is_equal(1)
	assert_float(_hero.combat.mana).is_equal(75.0)
	await _wait(60)
	_hero.combat.mana = 10.0
	await _tap(&"attack_b")
	assert_int(_hero.combat.specials).is_equal(1)  # refused: no second special
	assert_float(_hero.combat.mana).is_equal(10.0)
	assert_int(_hero.combat.refused).is_equal(1)
	assert_int(_refused.size()).is_equal(1)
	assert_array(_special_why).contains_exactly([&"mana"])


func test_tapping_with_an_empty_pool_still_swings_at_full_speed() -> void:
	await _setup(1000.0, &"ferrum")
	_hero.combat.mana = 0.0
	await _tap(&"attack_a")
	assert_str(_atk()).is_equal("ferrum_slash_1")
	assert_float(_hero.combat.runner.pace).is_equal(1.0)
	assert_int(_hero.combat.refused).is_equal(0)


func test_the_mana_numbers_follow_the_f2_rows_and_the_upgrade_nodes() -> void:
	await _setup(1000.0, &"arcanum")
	F2Tunables.set_value(&"mana_max", 150.0)
	await _wait(2)
	assert_float(_hero.combat.mana_max).is_equal(150.0)  # UNLOCK ALL is on but the upgrade rows are not: base numbers
	assert_float(SkillTree.mod(&"arcanum", &"mana_max_add")).is_equal(0.0)
	SkillTree.unlock(&"arcanum_upgrade")  # the Deep Well row switched on: +25 while magic is in hand
	await _wait(2)
	assert_float(_hero.combat.mana_max).is_equal(175.0)
	_hero.combat.set_slot(&"a", &"ferrum")
	await _wait(2)
	assert_float(_hero.combat.mana_max).is_equal(150.0)
	assert_float(_hero.combat.hit_refund()).is_equal(2.0)
	SkillTree.unlock(&"ferrum_upgrade")  # Keen Edge: +2 per hit with the sword
	assert_float(_hero.combat.hit_refund()).is_equal(4.0)
