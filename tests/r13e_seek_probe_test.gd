extends GdUnitTestSuite
## Run 13 E: SEEKER BOLT, followed tick by tick: a bolt aimed over a dummy's head must bend down into it with the upgrade, and fly on over it without.

const LAB: String = "res://rooms/combat/combat_lab.tscn"

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = false
	SkillNodes.reset_for_test()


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


func _shoot(seek: bool) -> int:
	SkillNodes.forced_mods[&"bolt_seek"] = seek
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	(_lab.get("straw_a") as Node2D).position.x = 700.0
	(_lab.get("straw_b") as Node2D).position.x = 1300.0
	_hero.position = Vector2(640.0, 320.0)
	_hero.facing = 1
	await _wait(8)
	_hero.combat.set_slot(&"a", &"arcanum")
	await _wait(4)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(80.0, -38.0)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	for t: int in 30:
		await _wait(1)
		for n: Node in get_tree().root.find_children("*", "Projectile", true, false):
			var p: Projectile = n as Projectile
			if p != null and p.active and p.team == &"hero":
				print("r13e seek %s t%d pos %s vel %s motion %s target %s" % [seek, t, p.exact_pos().round(), p.vel.round(), p.motion.mode if p.motion != null else &"-",
					p.motion.target != null if p.motion != null else false])
	return int((_lab.get("straw_a") as StrawDummy).hit_count)


func test_seeker_bends_into_a_foe_the_plain_bolt_misses() -> void:
	var plain: int = await _shoot(false)
	after_test()
	before_test()
	var seek: int = await _shoot(true)
	print("r13e seek: dummy hits without %d, with %d" % [plain, seek])
	assert_int(plain).is_equal(0)
	assert_int(seek).is_greater(0)
