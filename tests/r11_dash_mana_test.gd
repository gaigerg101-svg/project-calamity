extends GdUnitTestSuite
## Run 11 A2 (contract 4, GG 10 Nov: "dashing should also use mana"): a dash costs 8% of the bar (F2 MANA > DASH COST), the warp and the
## double dash go through the same Hero.try_dash, a refused dash does not start, emits Events.mana_refused and plays the soft mana_empty sound.
## The refill keeps running while he dashes: 30 s of running, jumping and dashing never empties the bar.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = true
	Inventory.reset_to_defaults()
	if Loadout.has_method(&"reset_to_defaults"):
		Loadout.call(&"reset_to_defaults")


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	F2Tunables.end_test()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)


func _dash() -> void:
	Input.action_press(&"dash")
	await _wait(2)
	Input.action_release(&"dash")


func test_the_dash_cost_row_exists_at_8_percent() -> void:
	HeroCombat.register_f2()
	assert_float(F2Tunables.get_f(&"mana_dash_pct", 0.0)).is_equal(8.0)


func test_a_dash_costs_8_percent_of_the_bar() -> void:
	await _setup()
	var c: HeroCombat = _hero.combat
	c.mana = c.mana_max
	var before: float = c.mana
	await _dash()
	assert_bool(_hero.state == &"dash" or c.dashes_paid == 1).override_failure_message("no dash: state %s" % _hero.state).is_true()
	assert_int(c.dashes_paid).is_equal(1)
	var spent: float = before - c.mana
	print("r11_dash: one dash spent %.1f of %.0f mana (refill may add a little)" % [spent, c.mana_max])
	assert_float(spent).is_between(c.mana_max * 0.08 - 1.0, c.mana_max * 0.08 + 0.01)


func test_too_little_mana_refuses_the_dash_flashes_and_plays_the_soft_sound() -> void:
	await _setup()
	var c: HeroCombat = _hero.combat
	var flashes: Array = []
	var cb: Callable = func(p: Vector2) -> void: flashes.append(p)
	Events.mana_refused.connect(cb)
	c.mana = 3.0
	SoundCues.log.clear()
	var x0: float = _hero.global_position.x
	await _dash()
	await _wait(4)
	Events.mana_refused.disconnect(cb)
	assert_int(c.dashes_refused).is_equal(1)
	assert_int(c.dashes_paid).is_equal(0)
	assert_bool(_hero.state != &"dash").override_failure_message("dashed with 3 mana").is_true()
	assert_bool(flashes.is_empty()).override_failure_message("no Events.mana_refused").is_false()
	assert_bool(SoundCues.log.has(&"mana_empty")).override_failure_message("no mana_empty sound: %s" % str(SoundCues.log)).is_true()
	assert_float(absf(_hero.global_position.x - x0)).is_less(4.0)


## 30 s of normal play: running back and forth, a jump now and then, a dash about every 1.2 s (a lot of dashing). The bar never hits 0.
func test_30_seconds_of_running_and_dashing_never_empties_the_bar() -> void:
	await _setup()
	var c: HeroCombat = _hero.combat
	c.mana = c.mana_max
	var low: float = c.mana
	var dir: StringName = &"move_right"
	Input.action_press(dir)
	for t: int in 1800:
		if t % 150 == 0 and t > 0:  # turn round every 2.5 s
			Input.action_release(dir)
			dir = &"move_left" if dir == &"move_right" else &"move_right"
			Input.action_press(dir)
		if t % 72 == 10:
			Input.action_press(&"dash")
		if t % 72 == 12:
			Input.action_release(&"dash")
		if t % 200 == 50:
			Input.action_press(&"jump")
		if t % 200 == 62:
			Input.action_release(&"jump")
		await _wait(1)
		low = minf(low, c.mana)
	Input.action_release(dir)
	print("r11_dash: 30 s run + jump + %d dashes (%d refused): lowest mana %.1f of %.0f" % [c.dashes_paid, c.dashes_refused, low, c.mana_max])
	assert_int(c.dashes_paid).is_greater(15)
	assert_int(c.dashes_refused).is_equal(0)
	assert_float(low).is_greater(0.0)
