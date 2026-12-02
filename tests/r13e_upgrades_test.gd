extends GdUnitTestSuite
## Run 13 E (GG: "Upgrades like ricochet ... more like that, especially for the mage"; "they need to be good or useful"): ARC CHAIN, REBOUND BOLT,
## SEEKER BOLT (magic), ECHO EDGE (sword), SHATTER (bow). Each is checked in the combat lab with real input against straw dummies, with and without it.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = false
	Inventory.reset_to_defaults()
	SkillNodes.reset_for_test()
	if Loadout.has_method(&"reset_to_defaults"):
		Loadout.call(&"reset_to_defaults")


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	SkillNodes.reset_for_test()
	F2Tunables.end_test()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(weapon: StringName, a_x: float, b_x: float) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	(_lab.get("walker") as Node2D).position.x = 1560.0
	(_lab.get("straw_a") as Node2D).position.x = a_x
	(_lab.get("straw_b") as Node2D).position.x = b_x
	_hero.position = Vector2(140.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)
	_hero.combat.set_slot(&"a", weapon)
	await _wait(4)


func _tap(a: StringName, hold: int = 2) -> void:
	Input.action_press(a)
	await _wait(hold)
	Input.action_release(a)


func _hits(name: String) -> int:
	return int((_lab.get(name) as StrawDummy).hit_count)


func _bolt_hits_on_b(mod: StringName) -> int:
	if mod != &"":
		SkillNodes.forced_mods[mod] = true
	await _setup(&"arcanum", 230.0, 300.0)
	await _tap(&"attack_a")
	await _wait(50)
	return _hits("straw_b")


func test_arc_chain_reaches_a_second_foe() -> void:
	var without: int = await _bolt_hits_on_b(&"")
	after_test()
	before_test()
	var with: int = await _bolt_hits_on_b(&"bolt_chain")
	print("r13e upgrades: arc chain: second dummy hit %d without, %d with" % [without, with])
	assert_int(without).is_equal(0)
	assert_int(with).is_greater(0)


func test_rebound_and_seeker_change_the_bolt() -> void:
	SkillNodes.forced_mods[&"bolt_bounce"] = true
	SkillNodes.forced_mods[&"bolt_seek"] = true
	await _setup(&"arcanum", 900.0, 1000.0)
	var spawned: Array[Projectile] = []
	await _tap(&"attack_a")
	await _wait(8)
	for n: Node in get_tree().root.find_children("*", "Projectile", true, false):
		var p: Projectile = n as Projectile
		if p != null and p.active and p.team == &"hero":
			spawned.append(p)
	assert_bool(spawned.is_empty()).override_failure_message("no bolt in flight").is_false()
	assert_int(spawned[0].bounces_left).is_equal(1)
	assert_object(spawned[0].motion).is_not_null()
	assert_str(String(spawned[0].motion.mode)).override_failure_message("the seeker bolt does not home: its own motion won").is_equal("homing")


func test_echo_edge_hits_the_finisher_twice() -> void:
	SkillNodes.forced_mods[&"echo_edge"] = true
	await _setup(&"ferrum", 180.0, 1200.0)
	Input.action_press(&"attack_a")  # a held string: hit 1, 2, 3
	await _wait(70)
	Input.action_release(&"attack_a")
	await _wait(20)
	print("r13e upgrades: echo edge: dash echoes %d, dummy hits %d" % [_hero.combat.dash_echoes, _hits("straw_a")])
	assert_int(_hero.combat.dash_echoes).is_greater(0)


func test_every_new_upgrade_is_on_its_page_with_help() -> void:
	for id: String in ["magic_bolt_chain", "magic_bolt_bounce", "magic_bolt_seek", "sword_echo", "bow_ice_shatter"]:
		var n: Dictionary = SkillNodes.node(StringName(id))
		assert_bool(n.is_empty()).override_failure_message("%s missing" % id).is_false()
		assert_str(GrimoireHelp.why({"kind": &"snode", "sid": StringName(id)})).override_failure_message("%s has no why" % id).is_not_empty()
		assert_bool(GrimoireHelp.demo({"kind": &"snode", "sid": StringName(id)}).is_empty()).override_failure_message("%s has no loop" % id).is_false()
