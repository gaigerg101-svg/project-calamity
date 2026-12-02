extends GdUnitTestSuite
## Run 13 E (GG: "Chaining moves should pay for itself"): hits pay back dashes, a parry refunds, a kill refills the dash, the grapple can
## slingshot, a down-air can bounce, and none of it can be farmed on a dummy or by spam.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _c: HeroCombat


func before_test() -> void:
	F2Tunables.clear_for_test()
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of DASH_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Move.DASH_ROW, false)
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


func _setup(x: float = 1000.0) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(x, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)
	_c = _hero.combat
	F2Tunables.set_value(&"mana_regen", 0.0)  # the refill off: every change below is a reward or a price


func _tap(a: StringName) -> void:
	Input.action_press(a)
	await _wait(2)
	Input.action_release(a)


## A body that counts as a real foe and can die on demand.
func _foe() -> Node2D:
	var n: Node2D = Node2D.new()
	n.add_to_group(&"enemies")
	_lab.add_child(n)
	return n


func _hurtbox_of(actor: Node) -> Hurtbox:
	var h: Hurtbox = Hurtbox.new()
	h.actor = actor
	actor.add_child(h)
	return h


func _dummy_hurtbox() -> Hurtbox:
	return _hurtbox_of(_lab.get("straw_a") as Node)


func test_the_rows_register_on_and_the_dash_cost_stays() -> void:
	await _setup()
	assert_bool(ManaMomentum.on()).is_true()
	assert_float(F2Tunables.get_f(&"mana_dash_pct", 0.0)).is_equal(8.0)
	for id: StringName in ManaMomentum.F1_ROWS:
		assert_bool(F2Tunables.row(id).is_empty()).override_failure_message("no row %s" % id).is_false()


func test_a_hit_pays_back_a_recent_dash_and_never_more() -> void:
	await _setup()
	_c.mana = 50.0
	_c.momentum.on_dash_paid(8.0)
	_c.mana = 42.0
	var dummy: Hurtbox = _dummy_hurtbox()
	_c.momentum.on_hit(dummy, 2.0)
	assert_float(_c.mana).is_equal_approx(46.0, 0.01)
	_c.momentum.on_hit(dummy, 2.0)
	assert_float(_c.mana).is_equal_approx(50.0, 0.01)
	_c.momentum.on_hit(dummy, 2.0)
	assert_float(_c.mana).override_failure_message("a third hit paid more than the dash cost").is_equal_approx(50.0, 0.01)


func test_the_debt_runs_out() -> void:
	await _setup()
	_c.mana = 42.0
	_c.momentum.on_dash_paid(8.0)
	await _wait(roundi(2.5 * 60.0) + 4)
	assert_float(_c.momentum.debt).is_equal(0.0)
	_c.momentum.on_hit(_dummy_hurtbox(), 2.0)
	assert_float(_c.mana).is_equal_approx(42.0, 0.01)


func test_farming_a_dummy_with_no_dash_gives_nothing() -> void:
	await _setup()
	_c.mana = 30.0
	var dummy: Hurtbox = _dummy_hurtbox()
	for i: int in 200:
		_c.momentum.on_hit(dummy, 2.0)
	assert_float(_c.mana).is_equal_approx(30.0, 0.01)


## The worst loop on a dummy: dash, then hit it as often as you like, forever. It can break even, never gain.
func test_a_dash_and_hit_loop_on_a_dummy_never_gains() -> void:
	await _setup()
	_c.mana = 50.0
	var dummy: Hurtbox = _dummy_hurtbox()
	for i: int in 50:
		_c.mana -= 8.0
		_c.momentum.on_dash_paid(8.0)
		for j: int in 6:
			_c.momentum.on_hit(dummy, 2.0)
		assert_float(_c.mana).is_less_equal(50.001)


func test_dash_spam_with_no_hits_pays_nothing_back() -> void:
	await _setup()
	_c.mana = 100.0
	for i: int in 4:
		await _tap(&"dash")
		await _wait(40)
	assert_int(_c.dashes_paid).is_greater(1)
	assert_float(_c.mana).is_equal_approx(100.0 - 8.0 * float(_c.dashes_paid), 0.01)
	assert_float(_c.mana_refunded).is_equal(0.0)


func test_a_real_foe_still_pays_the_flat_refund() -> void:
	await _setup()
	_c.mana = 30.0
	_c.momentum.on_hit(_hurtbox_of(_foe()), 2.0)
	assert_float(_c.mana).is_equal_approx(32.0, 0.01)


func _parry(attacker: Node, perfect: bool) -> void:
	var info: HitInfo = HitInfo.new()
	info.attacker = attacker
	_c.momentum.on_parry(info, perfect)


func test_a_parry_refunds_and_a_dummy_turret_cannot_be_farmed() -> void:
	await _setup()
	var foe: Node2D = _foe()
	_c.mana = 10.0
	_parry(foe, true)
	assert_float(_c.mana).is_equal_approx(30.0, 0.01)
	await _wait(30)
	_parry(foe, false)
	assert_float(_c.mana).is_equal_approx(36.0, 0.01)
	await _wait(30)
	var turret: Node = _lab.get("turret") as Node
	_c.mana = 10.0
	var paid: int = _c.momentum.parries_paid
	for i: int in 8:  # a gold shot every 30 ticks for 4 s: one reward at most
		_parry(turret, true)
		await _wait(30)
	assert_int(_c.momentum.parries_paid - paid).is_equal(1)
	assert_float(_c.mana).is_equal_approx(30.0, 0.01)


func test_a_kill_refills_the_dash_once() -> void:
	await _setup()
	F2Tunables.set_value(R34Feel.DASH_ROW, false)  # Run 34 P: this pins Run 13's rule (a kill refills the AIR dash); R34 DASH CHARGES ON is r34_p_dash_charges_test
	var foe: Node2D = _foe()
	_c.mana = 42.0
	_c.momentum.on_dash_paid(8.0)
	_hero.air_dashes_left = 0
	_c.momentum.on_hit(_hurtbox_of(foe), 0.0)
	assert_float(_c.mana).is_equal_approx(46.0, 0.01)
	Events.enemy_died.emit(foe, foe.global_position, 1)
	assert_float(_c.mana).override_failure_message("the kill pays the rest of the dash").is_equal_approx(50.0, 0.01)
	assert_bool(_c.momentum.free_dash).is_true()
	assert_int(_hero.air_dashes_left).is_greater(0)
	var paid: int = _c.dashes_paid
	assert_bool(_c.pay_dash()).is_true()
	assert_int(_c.dashes_paid).is_equal(paid)
	assert_float(_c.mana).is_equal_approx(50.0, 0.01)
	assert_bool(_c.pay_dash()).is_true()
	assert_int(_c.dashes_paid).override_failure_message("the free dash stacked").is_equal(paid + 1)


## The victim dies inside receive(), so the death is reported BEFORE the hit (found by the chain_kill tape).
func test_a_one_hit_kill_counts() -> void:
	await _setup()
	var foe: Node2D = _foe()
	Events.enemy_died.emit(foe, foe.global_position, 1)
	assert_int(_c.momentum.kills_paid).is_equal(0)
	_c.momentum.on_hit(_hurtbox_of(foe), 0.0)
	assert_int(_c.momentum.kills_paid).is_equal(1)
	assert_bool(_c.momentum.free_dash).is_true()


func test_a_death_he_did_not_cause_pays_nothing() -> void:
	await _setup()
	var foe: Node2D = _foe()
	Events.enemy_died.emit(foe, foe.global_position, 1)
	assert_int(_c.momentum.kills_paid).is_equal(0)
	assert_bool(_c.momentum.free_dash).is_false()


func _pulled(px: float, dist: float, from: StringName) -> Grapple:
	var g: Grapple = _hero.grapple
	g.pulled_px = px
	g.pull_dir = Vector2(1.0, 0.0)
	g.anchor = g.pull_point() + Vector2(dist, 0.0)
	g.phase = from
	g.swinging = false
	g.hang_kind = &""
	return g


func test_a_jump_near_the_hook_slingshots_past_it() -> void:
	await _setup()
	var g: Grapple = _pulled(120.0, 30.0, Grapple.PHASE_PULL)
	g.release(&"jump")
	assert_int(g.slings_launched).is_equal(1)
	assert_float(_hero.velocity.x).is_greater(g.num(&"max") * 60.0 * 1.2)
	assert_float(_hero.velocity.y).is_less(0.0)


func test_a_short_pull_or_an_early_jump_is_a_plain_jump() -> void:
	await _setup()
	var g: Grapple = _pulled(20.0, 30.0, Grapple.PHASE_PULL)
	g.release(&"jump")
	assert_int(g.slings_launched).override_failure_message("a tiny hop slingshot").is_equal(0)
	g = _pulled(120.0, 200.0, Grapple.PHASE_PULL)
	g.release(&"jump")
	assert_int(g.slings_launched).override_failure_message("a jump far from the hook slingshot").is_equal(0)


func test_a_down_air_bounces_off_a_foe_and_pays_back() -> void:
	await _setup()
	_hero.position.y = FLOOR_Y - 60.0
	await _wait(1)
	var pogo: AttackData = null
	for k: Variant in _c.attacks.keys():
		var d: AttackData = _c.attacks[k] as AttackData
		if d != null and d.pogo:
			pogo = d
			break
	assert_object(pogo).is_not_null()
	var info: HitInfo = HitInfo.new()
	info.data = pogo
	_c.runner.bounced = false
	_c.mana = 42.0
	_c.momentum.on_dash_paid(8.0)
	_c._bounce_off_foe(info, _hurtbox_of(_foe()))
	assert_bool(_c.runner.bounced).is_true()
	assert_float(_hero.velocity.y).is_less(0.0)
	assert_float(_c.mana).is_equal_approx(50.0, 0.01)
	var again: float = _hero.velocity.y
	_c._bounce_off_foe(info, _hurtbox_of(_foe()))
	assert_float(_hero.velocity.y).override_failure_message("one move bounced twice").is_equal(again)


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Move.DASH_ROW, true)
