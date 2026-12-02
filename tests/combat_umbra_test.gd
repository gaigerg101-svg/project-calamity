extends GdUnitTestSuite
## Day 01 C2: Umbra (twin daggers) in the real combat lab, driven by injected input. A held button repeats the flurry with the hands
## alternating (the fastest cadence of the four types), point blank only, an up attack, the dive stab bounces (its pogo), the
## dash-through strike passes through a dummy and cuts it once, the daggers never move the hero.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const UMBRA: Array[String] = [
	"umbra_flurry_l", "umbra_flurry_r", "umbra_air_l", "umbra_air_r", "umbra_up", "umbra_dive", "umbra_dash", "umbra_parry",
]

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)


func after_test() -> void:
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	F2Tunables.end_test()


func _setup(hero_x: float, facing: int = 1) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	_hero.combat.set_slot(&"a", &"umbra")
	F2Tunables.set_value(&"feel_m6", false)  # Run 05 M6 (the ground step) is pinned in r5_b1; these tests are about the hands and the reach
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


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func test_every_umbra_move_passes_the_validator() -> void:
	for id: String in UMBRA:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_object(d).override_failure_message("missing %s" % id).is_not_null()
		assert_array(AttackValidator.validate(d)).override_failure_message("%s: %s" % [id, str(AttackValidator.validate(d))]).is_empty()


func test_the_flurry_is_the_fastest_cadence_of_the_four_types_and_never_moves_the_hero() -> void:
	var l: AttackData = load("res://data/attacks/umbra_flurry_l.tres") as AttackData
	var r: AttackData = load("res://data/attacks/umbra_flurry_r.tres") as AttackData
	assert_bool(l.repeat and r.repeat).is_true()
	assert_str(String(l.move_mode)).is_equal("free")
	assert_str(String(l.next_id)).is_equal("umbra_flurry_r")
	assert_str(String(r.next_id)).is_equal("umbra_flurry_3")  # Night 02 A4: left stab, right stab, the cross cut, then round again
	assert_str(String((load("res://data/attacks/umbra_flurry_3.tres") as AttackData).next_id)).is_equal("umbra_flurry_l")
	for other: String in ["ferrum_slash_1", "sagitta_quick", "arcanum_bolt_l"]:
		var o: AttackData = load("res://data/attacks/%s.tres" % other) as AttackData
		assert_int(l.repeat_frame() + 1).override_failure_message("umbra %d f vs %s %d f" % [l.repeat_frame() + 1, other, o.repeat_frame() + 1]) \
			.is_less(o.repeat_frame() + 1)


func test_a_held_button_repeats_the_flurry_with_alternating_hands() -> void:
	await _setup(236.0)  # straw A stands at 260: point blank
	var x0: float = _hero.global_position.x
	var starts: Array[String] = []
	var last: String = ""
	var last_f: int = -1
	Input.action_press(&"attack_a")
	for f: int in 110:
		await _wait(1)
		var a: String = _atk()
		var cf: int = _hero.combat.runner.frame if a != "" else -1
		if a != "" and (a != last or cf < last_f):
			starts.append(a)
		last = a
		last_f = cf
	Input.action_release(&"attack_a")
	assert_int(starts.size()).override_failure_message("stabs: %s" % str(starts)).is_greater_equal(4)
	for i: int in starts.size():
		assert_str(starts[i]).override_failure_message("stabs: %s" % str(starts)).is_equal(["umbra_flurry_l", "umbra_flurry_r", "umbra_flurry_3"][i % 3])
	assert_int(_straw("StrawA").hit_count).is_greater_equal(4)
	assert_float(absf(_hero.global_position.x - x0)).is_less_equal(0.5)


func test_the_daggers_only_reach_point_blank() -> void:
	await _setup(260.0 - 72.0)  # 72 px from straw A: a sword reaches it, the daggers must not (Run 03 A2: dagger reach +30%, so 48 px is now inside it)
	Input.action_press(&"attack_a")
	await _wait(60)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.repeats).is_greater_equal(3)
	assert_int(_straw("StrawA").hit_count).override_failure_message("a dagger hit straw A from 72 px").is_equal(0)


func test_up_and_attack_stabs_straight_up_with_the_aimed_daggers() -> void:
	# Night 02 A4: the daggers aim at the pointer in 16 angles, so up + attack is the same stab aimed up (the old umbra_up move is unused)
	await _setup(120.0)
	Input.action_press(&"move_up")
	await _tap(&"attack_a")
	await _wait(1)
	assert_str(_atk()).is_equal("umbra_flurry_l")
	assert_str(String((_hero.visual as HeroRigVisual).debug_state()["upper"])).is_equal("dag_stab_l@15")


func test_the_dive_stab_bounces_off_a_dummy() -> void:
	await _setup(260.0)
	_hero.position = Vector2(260.0, FLOOR_Y - 72.0)
	_hero.velocity = Vector2(0.0, 300.0)
	_hero.set_state(&"air")
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var saw_dive: bool = false
	var bounced: bool = false
	for f: int in 120:
		await _wait(1)
		saw_dive = saw_dive or _atk() == "umbra_dive"
		if _atk() == "" and _hero.velocity.y < -150.0:
			bounced = true
			break
	Input.action_release(&"move_down")
	assert_bool(saw_dive).is_true()
	assert_bool(bounced).override_failure_message("no pogo bounce (state %s)" % _hero.state).is_true()
	assert_int(_straw("StrawA").hit_count).is_greater_equal(1)


func test_the_dash_through_strike_passes_through_and_cuts_once() -> void:
	await _setup(180.0)  # straw A at 260, 80 px ahead
	Input.action_press(&"move_right")
	await _tap(&"dash")
	await _wait(1)
	await _tap(&"attack_a")
	var saw: bool = false
	for f: int in 40:
		await _wait(1)
		saw = saw or _atk() == "umbra_dash"
	Input.action_release(&"move_right")
	await _wait(20)
	assert_bool(saw).override_failure_message("no dash-through strike").is_true()
	assert_float(_hero.global_position.x).override_failure_message("hero at %.0f, never passed straw A at 260" % _hero.global_position.x) \
		.is_greater(275.0)
	assert_int(_straw("StrawA").hit_count).override_failure_message("straw A hit %d times" % _straw("StrawA").hit_count).is_equal(1)
	assert_int(_hero.combat.hitbox.lingering_frames).is_equal(0)
