extends GdUnitTestSuite
## Run 28 lane F: the empty-handed kit (game/combat/empty_hands.gd, data/attacks/unarmed_*.tres, assets/hero/unarmed/).
##   * before the awakening (Story.unarmed(), forced here) every attack press is bare-handed: punch, punch, kick on the ground (one chain),
##     an air kick in the air, and the sword layer is hidden;
##   * with no mana for the attack (a held repeat past the free swings the bar cannot pay, or a move's own mana cost) the weapon falls
##     back to the kit; with mana it is the weapon;
##   * every drawing of the kit is held 12 ticks or fewer, and OFF = Run 27 (the weapon always).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"move_right", &"attack_a", &"attack_b", &"jump"]
const CLIPS: Array[String] = ["unarmed_punch_1", "unarmed_punch_2", "unarmed_kick", "unarmed_air_kick"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	EmptyHands.register_f2()
	F2Tunables.set_value(EmptyHands.ROW, true)
	EmptyHands.force_story_unarmed = -1
	EmptyHands.log.clear()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	EmptyHands.force_story_unarmed = -1
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_rule_story_and_no_mana_fall_back_to_bare_hands() -> void:
	var d: AttackData = AttackData.new()
	EmptyHands.force_story_unarmed = 1
	assert_str(String(EmptyHands.type_for(&"ferrum", d, false, 0, 3, 100.0, 4.0, false))).is_equal("unarmed")
	EmptyHands.force_story_unarmed = 0
	assert_str(String(EmptyHands.type_for(&"ferrum", d, false, 0, 3, 100.0, 4.0, false))).is_equal("ferrum")
	# a held repeat past the free swings that the bar cannot pay
	assert_str(String(EmptyHands.type_for(&"umbra", d, true, 3, 3, 1.0, 4.0, false))).is_equal("unarmed")
	assert_str(String(EmptyHands.type_for(&"umbra", d, true, 3, 3, 10.0, 4.0, false))).is_equal("umbra")
	assert_str(String(EmptyHands.type_for(&"umbra", d, true, 1, 3, 0.0, 4.0, false))).is_equal("umbra")  # still a free swing
	# a move with its own mana cost and too little in the bar
	var cast: AttackData = AttackData.new()
	cast.mana_cost = 5
	assert_str(String(EmptyHands.type_for(&"arcanum", cast, false, 0, 3, 2.0, 4.0, false))).is_equal("unarmed")
	assert_str(String(EmptyHands.type_for(&"arcanum", cast, false, 0, 3, 2.0, 4.0, true))).is_equal("arcanum")  # infinite mana
	F2Tunables.set_value(EmptyHands.ROW, false)
	EmptyHands.force_story_unarmed = 1
	assert_str(String(EmptyHands.type_for(&"ferrum", d, false, 0, 3, 0.0, 4.0, false))).is_equal("ferrum")  # OFF = Run 27


func test_no_drawing_of_the_kit_is_held_over_12_ticks_and_the_data_matches() -> void:
	for c: String in CLIPS:
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % c)) as Dictionary
		var d: AttackData = load("res://data/attacks/%s.tres" % c) as AttackData
		assert_object(d).is_not_null()
		var holds: Array = info["holds"] as Array
		var total: int = 0
		for h: Variant in holds:
			assert_int(int(h)).override_failure_message("%s holds %s" % [c, str(holds)]).is_less_equal(12)
			total += int(h)
		assert_int(total).override_failure_message("%s ticks" % c).is_equal(d.total_f())
		assert_str(String(d.type)).is_equal("unarmed")
		assert_bool(ResourceLoader.exists(HeroPLVisual.strip_path(StringName(c)))).override_failure_message("%s strip" % c).is_true()
		assert_array(AttackValidator.validate(d)).override_failure_message("%s: %s" % [c, str(AttackValidator.validate(d))]).is_empty()


func test_before_the_awakening_the_hero_punches_punches_kicks_and_air_kicks() -> void:
	EmptyHands.force_story_unarmed = 1
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body (headless suites default to the rig)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	_hero.combat.set_slot(&"a", &"ferrum")
	await _wait(10)
	var seen: Array[String] = []
	for k: int in 3:
		Input.action_press(&"attack_a")
		await _wait(2)
		Input.action_release(&"attack_a")
		var g: int = 0
		while (_hero.combat.runner.data == null or not String(_hero.combat.runner.data.id).begins_with("unarmed") or seen.has(String(_hero.combat.runner.data.id))) and g < 40:
			await _wait(1)
			g += 1
		if _hero.combat.runner.data != null:
			seen.append(String(_hero.combat.runner.data.id))
		await _wait(6)
	print("R28F unarmed chain ", seen)
	assert_array(seen).is_equal(["unarmed_punch_1", "unarmed_punch_2", "unarmed_kick"])
	assert_bool(_hero.visual.has_anim(&"unarmed_kick")).is_true()
	if _hero.visual is HeroPLVisual:
		assert_bool((_hero.visual as HeroPLVisual).weapon_visible()).override_failure_message("the blade shows before the awakening").is_false()
	await _wait(40)
	Input.action_press(&"jump")
	await _wait(6)
	Input.action_release(&"jump")
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	var air: String = String(_hero.combat.runner.data.id) if _hero.combat.runner.data != null else ""
	print("R28F unarmed air ", air)
	assert_str(air).is_equal("unarmed_air_kick")


func test_with_mana_the_weapon_and_held_repeats_past_an_empty_bar_go_bare_handed() -> void:
	EmptyHands.force_story_unarmed = 0
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.invulnerable = true
	_hero.combat.set_slot(&"a", &"ferrum")
	await _wait(10)
	Input.action_press(&"attack_a")
	await _wait(3)
	var first: String = String(_hero.combat.runner.data.id) if _hero.combat.runner.data != null else ""
	assert_bool(first.begins_with("ferrum")).override_failure_message("with mana the sword: %s" % first).is_true()
	_hero.combat.mana = 0.0
	var ids: Array[String] = []
	for i: int in 160:  # held: the free swings, then the repeats the empty bar cannot pay
		await _wait(1)
		_hero.combat.mana = 0.0
		if _hero.combat.runner.data != null:
			var id: String = String(_hero.combat.runner.data.id)
			if ids.is_empty() or ids[-1] != id:
				ids.append(id)
	Input.action_release(&"attack_a")
	print("R28F held with an empty bar ", ids, " log ", EmptyHands.log)
	assert_bool(ids.any(func(s: String) -> bool: return s.begins_with("unarmed"))).override_failure_message("no bare-handed swing: %s" % str(ids)).is_true()
