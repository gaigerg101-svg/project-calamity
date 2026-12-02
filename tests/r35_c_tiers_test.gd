extends GdUnitTestSuite
## Run 35 lane C item 4 (rule C5; GG 19 Nov: "every weapon starts un-upgraded, the bow fires one arrow not three; the laser cut to the sword x1.2").
##   * a fresh BEGIN (Kit.active()) reads no tier and no skill node from the F2 file or the lab's saved nodes: the gate is at the point of use
##     (WeaponTiers.tier_of, SkillNodes.is_owned); what BEGIN's own run buys counts; outside BEGIN nothing changes;
##   * the bow's laser deals 13 a body a fire (Run 34: 32 measured, 37 on paper) = 7.8 damage a second at its 25-mana pace = the sword's 7.9 x 1.2 = 9.5 or less (F2 R35 FAIR FIGHTS).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACOLYTE: String = "res://game/enemies/hollow_acolyte/hollow_acolyte.tscn"
const SWORD_DPS: float = 9.0 / 68.0 * 60.0  ## the held string: three blows of 3 in 20 + 22 + 28 ticks (data/attacks/ferrum_slash_*.tres)

var _hero: Hero
var _e: IchorEnemy
var _f2_tier: Variant = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	Projectile.clear_pool()
	WeaponTiers.clear_forced()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_e):
		_e.free()
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	_e = null
	Kit.reset_for_test()
	SkillNodes.reset_for_test()
	WeaponTiers.clear_forced()
	Projectile.clear_pool()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## BEGIN is running and the weapon is earned; the F2 file and the saved nodes hold what the lab left in them (a tier 5 bow and the three-arrow node).
func _leaky_begin() -> void:
	Kit.force_active = 1
	Kit._owned[&"weapon"] = true
	Kit._owned[&"mana"] = true
	F2Tunables.set_value(&"tier_sagitta", 5.0)
	F2Tunables.set_value(&"tier_ferrum", 3.0)
	SkillNodes._owned[&"bow_triple"] = true


func test_a_fresh_begin_reads_neither_the_f2_tier_nor_a_saved_node() -> void:
	_leaky_begin()
	assert_int(WeaponTiers.tier_of(&"sagitta")).override_failure_message("BEGIN's bow is tier %d (want 1)" % WeaponTiers.tier_of(&"sagitta")).is_equal(1)
	assert_int(WeaponTiers.tier_of(&"ferrum")).is_equal(1)
	assert_bool(SkillNodes.has_mod(&"triple_shot")).override_failure_message("the lab's TRIPLE SHOT reached BEGIN").is_false()
	assert_bool(SkillNodes.is_owned(&"bow_triple")).is_false()
	# outside BEGIN (the Hall, the Trials, the lab itself) nothing changed
	Kit.force_active = 0
	assert_int(WeaponTiers.tier_of(&"sagitta")).is_equal(5)
	assert_bool(SkillNodes.has_mod(&"triple_shot")).is_true()
	print("R35C TIERS: BEGIN with a leaky lab file: bow tier 1, triple shot off; outside BEGIN: tier 5, triple shot on")


func test_what_begin_buys_counts_in_begin_and_a_new_run_forgets_it() -> void:
	Kit.force_active = 1
	Kit._owned[&"weapon"] = true
	SkillNodes.story_owned[&"bow_triple"] = true  # bought in this run
	SkillNodes._owned[&"bow_triple"] = true
	assert_bool(SkillNodes.has_mod(&"triple_shot")).is_true()
	Kit.reset_story()  # a new BEGIN
	Kit.force_active = 1
	assert_bool(SkillNodes.has_mod(&"triple_shot")).override_failure_message("a new BEGIN kept last run's node").is_false()
	var cp: Dictionary = {}
	SkillNodes.story_owned[&"bow_triple"] = true
	Kit._run = true
	cp = Kit.to_checkpoint()
	assert_array(cp.get("kit_nodes", []) as Array).contains(["bow_triple"])


## One tap of the bow: the most hero shots alive at once.
func _arrows() -> int:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.combat.set_slot(&"a", &"sagitta")
	_hero.combat.mana = _hero.combat.mana_max
	await _wait(20)
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var most: int = 0
	for i: int in 40:
		await _wait(1)
		var n: int = 0
		for p: Variant in Projectile._pool:
			if is_instance_valid(p) and (p as Projectile).active and (p as Projectile).team == &"hero":
				n += 1
		most = maxi(most, n)
	return most


func test_a_fresh_begin_bow_fires_one_arrow_not_three() -> void:
	_leaky_begin()
	var begin: int = await _arrows()
	assert_int(begin).override_failure_message("BEGIN's bow fired %d arrows (want 1)" % begin).is_equal(1)
	print("R35C TIERS: a tap of the bow in BEGIN with the lab's triple shot saved: %d arrow" % begin)


func test_outside_begin_the_triple_shot_node_still_fires_three() -> void:
	Kit.force_active = 0
	SkillNodes._owned[&"bow_triple"] = true
	var n: int = await _arrows()
	assert_int(n).override_failure_message("outside BEGIN the owned TRIPLE SHOT fired %d (want 3: unchanged)" % n).is_equal(3)


## The laser at an acolyte with 9999 hp: the damage one fire dealt (health.total_damage).
func _laser_fire() -> int:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_e = (load(ACOLYTE) as PackedScene).instantiate() as IchorEnemy
	_e.position = Vector2(150.0, FLOOR_Y)
	_hero.get_parent().add_child(_e)
	_e.health.hp = 9999
	_e.poise.max_value = 99.0
	_e.speed_px_s = 0.0
	_hero.facing = 1
	_hero.combat.set_slot(&"a", &"sagitta")
	_hero.combat.mana = _hero.combat.mana_max
	await _wait(10)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 0.0)
	_e.position = Vector2(150.0, FLOOR_Y)
	Input.action_press(&"attack_b")
	await _wait(45)
	Input.action_release(&"attack_b")
	for i: int in 150:
		await _wait(1)
		_e.set_state(&"idle")
		_e.position = Vector2(150.0, FLOOR_Y)
	return _e.health.total_damage


func test_the_laser_deals_15_a_body_a_fire_and_is_at_most_the_sword_times_1_2() -> void:
	var on: int = await _laser_fire()
	var fire_ticks: float = 25.0 / 15.0 * 60.0  # 25 mana at the regen of 15 a second
	var dps: float = float(on) / fire_ticks * 60.0
	print("R35C LASER: ON %d damage a body a fire = %.1f a second sustained (sword %.1f x1.2 = %.1f)" % [on, dps, SWORD_DPS, SWORD_DPS * 1.2])
	assert_int(on).override_failure_message("the laser dealt %d (want 10 to 16)" % on).is_between(10, 16)
	assert_float(dps).override_failure_message("the laser sustained %.1f a second, the sword x1.2 is %.1f" % [dps, SWORD_DPS * 1.2]).is_less_equal(SWORD_DPS * 1.2)


func test_off_side_the_laser_is_run_34s_37() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	var off: int = await _laser_fire()
	print("R35C LASER: OFF %d damage a body a fire" % off)
	assert_int(off).override_failure_message("OFF = Run 34: the laser dealt %d (want 28 to 40)" % off).is_between(28, 40)
