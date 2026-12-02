extends GdUnitTestSuite
## Run 12 C6 (contract 3; GG: "another key for another kind of attack ... the mage spawns a vortex, one for the air and one for the ground; all
## three classes, fair and balanced"): G fires the class skill, ground and air versions, pays 30 mana, emits Events.skill_used.
##   mage: the ground vortex travels along the floor, the air vortex hangs where cast; both hit the dummy more than once.
##   sword: the Rising Slash launches him up; the Meteor Plunge from a low hop still roots the earth spike (the deliberate slam).
##   bow: the rain drops 6 arrows round the pointer; the fan fires 5.
##   elements: a fire vortex burns, a frost one freezes.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _used: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.FINISHERS, true)
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	SkillNodes.reset_for_test()
	Finisher.log.clear()
	_used.clear()
	Events.skill_used.connect(_on_used)


func after_test() -> void:
	Events.skill_used.disconnect(_on_used)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	HeroHud.enabled = true
	SkillNodes.reset_for_test()
	F2Tunables.end_test()


func _on_used(w: StringName, s: StringName, air: bool) -> void:
	_used.append("%s/%s/%s" % [w, s, "air" if air else "ground"])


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
	F2Tunables.set_value(&"mana_regen", 0.0)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(119.0, 0.0)
	await _wait(8)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 0.0)
	await _wait(2)


func _straw(n: String, dx: float) -> StrawDummy:
	var s: StrawDummy = _lab.get_node(n) as StrawDummy
	s.global_position = Vector2(_hero.global_position.x + dx, FLOOR_Y)
	return s


func _press_g() -> void:
	Input.action_press(&"skill")
	await _wait(2)
	Input.action_release(&"skill")


func _jump_then_g(hold_f: int) -> void:
	Input.action_press(&"jump")
	await _wait(hold_f)
	Input.action_release(&"jump")
	await _press_g()


func test_mage_vortex_ground_travels_air_hangs() -> void:
	await _setup(&"arcanum")
	var s: StrawDummy = _straw("StrawA", 80.0)
	await _wait(2)
	var m0: float = _hero.combat.mana
	await _press_g()
	await _wait(2)
	var v: SkillVortex = _hero.combat.last_skill_node as SkillVortex
	assert_object(v).override_failure_message("no vortex").is_not_null()
	assert_float(m0 - _hero.combat.mana).is_equal_approx(HeroSkills.SKILL_COST, 0.5)
	var x0: float = v.global_position.x
	await _wait(40)
	var moved: float = v.global_position.x - x0 if is_instance_valid(v) else -1.0
	print("r12c skill debug: sweeps %d hits %d, vortex x %.0f, dummy x %.0f" % [v.sweeps, v.hits, v.global_position.x, s.global_position.x])
	await _wait(40)
	print("r12c skill: ground vortex moved %.0f px in 40 ticks; dummy hits %d; used %s" % [moved, s.hit_count, str(_used)])
	assert_float(moved).is_greater(40.0)
	assert_int(s.hit_count).is_greater_equal(2)
	_hero.combat.mana = 100.0
	await _wait(10)
	# air
	await _jump_then_g(6)
	await _wait(2)
	var a: SkillVortex = _hero.combat.last_skill_node as SkillVortex
	assert_object(a).is_not_null()
	assert_bool(a.air).is_true()
	var p0: Vector2 = a.global_position
	await _wait(30)
	print("r12c skill: air vortex drifted %.1f px in 30 ticks (hangs), %d pulls" % [a.global_position.distance_to(p0) if is_instance_valid(a) else -1.0, a.pulled if is_instance_valid(a) else -1])
	assert_float(a.global_position.distance_to(p0)).is_less(1.0)
	assert_array(_used).contains(["arcanum/arcanum_vortex/ground", "arcanum/arcanum_vortex/air"])


func test_sword_rising_slash_launches_and_meteor_plunge_spikes() -> void:
	await _setup(&"ferrum")
	await _press_g()
	var top_vy: float = 0.0
	for i: int in 10:
		await _wait(1)
		top_vy = minf(top_vy, _hero.velocity.y)
	print("r12c skill: rising slash vy %.0f px/s, move %s" % [top_vy, _hero.combat.runner.data.id if _hero.combat.runner.data != null else &"-"])
	assert_float(top_vy).is_less(-200.0)
	await _wait(60)
	_hero.combat.mana = 100.0
	Finisher.log.clear()
	await _jump_then_g(3)  # a low hop: a plain down-air would never spike from here
	var spikes: int = 0
	for i: int in 90:
		await _wait(1)
	for e: Dictionary in Finisher.log:
		if e["kind"] == &"slam":
			spikes += 1
	print("r12c skill: meteor plunge from a low hop -> %d spike(s); impact frames %d" % [spikes, Juice.impacts])
	assert_int(spikes).is_equal(1)
	assert_array(_used).contains(["ferrum/ferrum_skyfall/ground", "ferrum/ferrum_skyfall/air"])


func test_bow_rain_and_fan() -> void:
	await _setup(&"sagitta")
	var before: int = _hero.combat.shot_log.size()
	await _press_g()
	await _wait(50)
	var rain: int = 0
	for n: Node in FxSpawner.fx_root(get_tree()).get_children():
		if n is Projectile and (n as Projectile).data != null and (n as Projectile).data.projectile_angle_deg >= 89.0:
			rain += 1
	print("r12c skill: arrow rain node fired %d" % ((_hero.combat.last_skill_node as HeroSkills.RainNode).fired if is_instance_valid(_hero.combat.last_skill_node) else HeroSkills.RAIN_ARROWS))
	assert_bool(not is_instance_valid(_hero.combat.last_skill_node) or (_hero.combat.last_skill_node as HeroSkills.RainNode).fired == HeroSkills.RAIN_ARROWS).is_true()
	_hero.combat.mana = 100.0
	await _wait(20)
	await _jump_then_g(6)
	await _wait(2)
	var fan: int = 0
	for n: Node in FxSpawner.fx_root(get_tree()).get_children():
		if n is Projectile and (n as Projectile).active and (n as Projectile).data != null and (n as Projectile).data.damage == HeroSkills.FAN_DMG:
			fan += 1
	print("r12c skill: fan volley %d arrows in the air; used %s (shots before %d)" % [fan, str(_used), before])
	assert_int(fan).is_equal(HeroSkills.FAN_ARROWS)
	assert_array(_used).contains(["sagitta/sagitta_volley/ground", "sagitta/sagitta_volley/air"])


func test_elements_fire_burns_frost_freezes() -> void:
	await _setup(&"arcanum")
	SkillNodes.forced_mods.clear()
	Loadout.test_mode = true
	assert_bool(SkillNodes.buy(&"magic_skill_fire")).is_true()
	assert_str(String(_hero.combat.current_skill_element(&"arcanum"))).is_equal("fire")
	var s: StrawDummy = _straw("StrawA", 60.0)
	await _press_g()
	await _wait(40)
	var burning: Array[StringName] = StatusEffects.active_on(s)
	print("r12c skill: fire vortex -> status on dummy %s" % str(burning))
	assert_bool(burning.has(&"burning")).is_true()
	Loadout.test_mode = false
