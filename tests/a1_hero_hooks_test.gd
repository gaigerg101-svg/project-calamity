extends GdUnitTestSuite
## Night 02 A1, contract hooks the other lane depends on:
##   the hero is in group lit_actor and Hero.set_light_material(mat) puts a light material on the body layers (legs + upper body)
##   while the hair glow keeps its own; null restores the default
##   a successful parry emits Events.parried(hero, hit, perfect) on the bus (the Golem listens)

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _seen: Array[Dictionary] = []


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	_seen.clear()
	Projectile.clear_pool()
	Bridge.stop()


func _setup() -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(230.0, FLOOR_Y)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _on_parried(victim: Node, hit: HitInfo, perfect: bool) -> void:
	_seen.append({"victim": victim, "hit": hit, "perfect": perfect})


func test_the_hero_is_a_lit_actor_and_the_light_material_reaches_the_body_layers_only() -> void:
	await _setup()
	assert_bool(_hero.is_in_group(&"lit_actor")).is_true()
	assert_bool(_hero.is_in_group(&"hero")).is_true()
	assert_object(_hero.visual).is_instanceof(HeroRigVisual)
	var rig: HeroRigVisual = _hero.visual as HeroRigVisual
	var mat: ShaderMaterial = ShaderMaterial.new()
	_hero.set_light_material(mat)
	assert_object(_hero.material).is_same(mat)
	assert_bool(rig.sprite.use_parent_material).is_true()
	assert_bool(rig.legs.use_parent_material).is_true()
	# the hair glow keeps its own (no) material: never lit, so it stays above 1.0
	assert_bool(rig.cast_glow.use_parent_material).is_false()
	assert_object(rig.cast_glow.material).is_null()
	# the drawing still follows movement under a light material
	await _wait(3)
	assert_bool(rig.legs.visible).is_true()
	# null restores the default
	_hero.set_light_material(null)
	assert_object(_hero.material).is_null()
	assert_bool(rig.sprite.use_parent_material).is_false()
	assert_bool(rig.legs.use_parent_material).is_false()


func test_a_room_that_sets_the_material_on_the_group_member_gets_the_same_result() -> void:
	await _setup()
	var mat: ShaderMaterial = ShaderMaterial.new()
	for n: Node in get_tree().get_nodes_in_group(&"lit_actor"):
		if n.has_method(&"set_light_material"):
			n.call(&"set_light_material", mat)
	assert_object(_hero.material).is_same(mat)
	assert_bool((_hero.visual as HeroRigVisual).legs.use_parent_material).is_true()


func test_a_parry_emits_events_parried_with_the_hero_and_the_blow() -> void:
	await _setup()
	Events.parried.connect(_on_parried)
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	var guard: int = 0
	while not (_hero.combat.runner.running and _hero.combat.runner.in_active()) and guard < 30:
		await _wait(1)
		guard += 1
	assert_bool(_hero.combat.runner.in_active()).override_failure_message("the parry never reached its active window").is_true()
	var info: HitInfo = HitInfo.new()
	info.parryable = true
	info.damage = 1
	info.source_pos = _hero.global_position + Vector2(30.0, 0.0)
	var eaten: bool = _hero.combat._on_hero_hit(info)
	Events.parried.disconnect(_on_parried)
	assert_bool(eaten).is_true()
	assert_int(_seen.size()).is_equal(1)
	assert_object(_seen[0]["victim"]).is_same(_hero)
	assert_object(_seen[0]["hit"]).is_same(info)
	assert_bool(bool(_seen[0]["perfect"])).is_true()
	assert_int(_hero.combat.parries).is_equal(1)


func test_a_mistimed_parry_or_a_red_blow_emits_nothing() -> void:
	await _setup()
	Events.parried.connect(_on_parried)
	var red: HitInfo = HitInfo.new()
	red.parryable = false
	red.kind = &"red"
	red.damage = 1
	red.source_pos = _hero.global_position + Vector2(30.0, 0.0)
	_hero.combat._on_hero_hit(red)  # no parry running: the hero is hurt, nothing is parried
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	await _wait(1)
	_hero.combat._on_hero_hit(red)  # the parry is up but a red blow cannot be parried
	Events.parried.disconnect(_on_parried)
	assert_int(_seen.size()).is_equal(0)
