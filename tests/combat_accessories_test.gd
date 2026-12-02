extends GdUnitTestSuite
## Day 01 C2: the two showcase accessories (docs/design/ACCESSORIES_V3.md A1, A2) as playtest toggles on hero.combat.accessories.
## A1 Mirror-Tongue Brooch: a gold parry sends the shot back at its shooter, the window is 7 f (without it the parry breaks the shot).
## A2 Open Vial: hold the vial button 20 f to pour a charge: 8 s Awakened, every hit a crit; a tap drinks a charge when hurt.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func after_test() -> void:
	F2Tunables.set_value(&"r10b_parry", true)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()


func _setup(hero_x: float) -> void:
	F2Tunables.set_value(&"r10b_parry", false)  # Run 10 B5: this suite pins the Run 09 windows (6 f, the Brooch 5 f); the new parry: tests/r10_b_test.gd
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_set_knows_the_built_and_the_planned_accessories() -> void:
	var s: AccessorySet = AccessorySet.new()
	assert_int(s.ids().size()).is_equal(11)
	assert_bool(s.set_accessory(&"glass_halo", true)).is_false()  # planned, greyed
	assert_bool(s.has_accessory(&"glass_halo")).is_false()
	assert_bool(s.set_accessory(&"brooch", true)).is_true()
	assert_bool(s.has_accessory(&"brooch")).is_true()
	assert_bool(s.is_built(&"open_vial")).is_true()
	assert_str(s.display_name(&"brooch")).is_equal("Mirror-Tongue Brooch")
	s.set_accessory(&"brooch", false)
	assert_bool(s.has_accessory(&"brooch")).is_false()


## A gold shot fired at the hero from a shooter 90 px away; parry pressed on frame `press_f` (-1 = never).
func _trial(brooch: bool, press_f: int) -> Dictionary:
	await _setup(900.0)
	_hero.combat.accessories.set_accessory(&"brooch", brooch)
	var shooter: Node2D = Node2D.new()
	_lab.add_child(shooter)
	shooter.global_position = Vector2(990.0, FLOOR_Y)
	var hp0: int = _hero.hp
	var p: Projectile = Projectile.spawn(get_tree(), &"gold", Vector2(980.0, FLOOR_Y - 26.0), Vector2(-2.0, 0.0), 1, shooter)
	var arrival: int = -1
	var window: int = -1
	for f: int in 90:
		if f == press_f:
			Input.action_press(&"parry")
		elif f == press_f + 1:
			Input.action_release(&"parry")
		await _wait(1)
		if window < 0 and _hero.combat.runner.running and _hero.combat.runner.data.is_parry():
			window = _hero.combat.runner.data.parry_perfect_f
		if arrival < 0 and _hero.hp < hp0:
			arrival = f
	return {"hurt": hp0 - _hero.hp, "parries": _hero.combat.parries, "perfect": _hero.combat.perfect_parries, "arrival": arrival, "shot": p, "window": window}


func test_the_brooch_sends_a_parried_gold_shot_back_at_its_shooter() -> void:
	var ref: Dictionary = await _trial(true, -1)
	var arrival: int = int(ref["arrival"])
	assert_int(arrival).is_greater(10)
	_lab.queue_free()
	await _wait(2)
	var r: Dictionary = await _trial(true, arrival - 3)
	var p: Projectile = r["shot"]
	assert_int(int(r["hurt"])).is_equal(0)
	assert_int(int(r["window"])).override_failure_message("the Brooch parry window").is_equal(6 - AccessorySet.BROOCH_PARRY_COST_F)
	assert_str(String(p.kind)).is_equal("reflected")
	assert_str(String(p.team)).is_equal("hero")
	assert_int(_hero.combat.reflects).is_equal(1)
	assert_float(p.vel.x).is_greater(0.0)


func test_without_the_brooch_a_perfect_parry_reflects_the_shot_straight_back_and_the_window_stays_6() -> void:
	var ref: Dictionary = await _trial(false, -1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	var r: Dictionary = await _trial(false, arrival - 3)
	var p: Projectile = r["shot"]
	assert_int(int(r["hurt"])).is_equal(0)
	assert_int(int(r["parries"])).is_equal(1)
	assert_int(int(r["window"])).is_equal(6)
	assert_bool(p.active).override_failure_message("Night 02 A3: the perfectly parried shot flies back").is_true()
	assert_str(String(p.team)).is_equal("hero")
	assert_int(_hero.combat.reflects).is_equal(1)


func test_the_brooch_window_is_one_frame_shorter() -> void:
	var ref: Dictionary = await _trial(true, -1)
	var arrival: int = int(ref["arrival"])
	_lab.queue_free()
	await _wait(2)
	# the perfect window is 6 f (arrival-5 .. arrival); with the Brooch 5 f: a press 5 frames before the arrival is only a late parry
	var r: Dictionary = await _trial(true, arrival - 5)
	assert_int(int(r["perfect"])).override_failure_message("arrival-5 must miss the 5 f Brooch perfect window").is_equal(0)
	_lab.queue_free()
	await _wait(2)
	var r2: Dictionary = await _trial(true, arrival - 4)
	assert_int(int(r2["perfect"])).override_failure_message("arrival-4 is inside the 5 f perfect window").is_equal(1)


func test_the_open_vial_pours_on_a_20_frame_hold_and_every_hit_crits() -> void:
	await _setup(236.0)
	_hero.combat.set_option(&"open_vial", true)
	assert_bool(_hero.combat.get_option(&"open_vial")).is_true()
	var charges: int = _hero.combat.vial_charges
	Input.action_press(&"vial")
	await _wait(19)
	assert_int(_hero.combat.pours).is_equal(0)
	await _wait(3)
	Input.action_release(&"vial")
	await _wait(2)
	assert_int(_hero.combat.pours).is_equal(1)
	assert_int(_hero.combat.vial_charges).is_equal(charges - 1)
	assert_int(_hero.combat.drinks).is_equal(0)
	assert_bool(_hero.awakened).is_true()
	assert_bool(_hero.combat.vial_awake()).is_true()
	Input.action_press(&"attack_a")
	await _wait(12)
	Input.action_release(&"attack_a")
	var h: HitInfo = _hero.combat.last_hit
	assert_object(h).is_not_null()
	assert_bool(h.crit).is_true()
	assert_int(h.damage).is_greater(3)  # slash 1 is 3 damage; a crit is x1.5 (at least +1)
	# the 8 s end: the awakened look goes with it
	_hero.combat.awake_until = _hero.tick + 2
	await _wait(6)
	assert_bool(_hero.combat.vial_awake()).is_false()
	assert_bool(_hero.awakened).is_false()


func test_without_the_open_vial_a_hold_never_pours_and_a_tap_drinks_when_hurt() -> void:
	await _setup(120.0)
	var charges: int = _hero.combat.vial_charges
	Input.action_press(&"vial")
	await _wait(30)
	Input.action_release(&"vial")
	await _wait(2)
	assert_int(_hero.combat.pours).is_equal(0)
	assert_int(_hero.combat.vial_charges).is_equal(charges)
	assert_bool(_hero.awakened).is_false()
	_hero.hp = _hero.max_hp - 3
	Input.action_press(&"vial")
	await _wait(3)
	Input.action_release(&"vial")
	await _wait(2)
	assert_int(_hero.combat.drinks).is_equal(1)
	assert_int(_hero.hp).is_equal(_hero.max_hp - 1)
	assert_int(_hero.combat.vial_charges).is_equal(charges - 1)
