extends GdUnitTestSuite
## Run 31 lane B (GG decision 2, note 14): SCARCE MANA in BEGIN's story (Kit.active()): a 30 bar, no timed refill, +5 a hit, +10 a parry,
## a trickle only standing still, none while a move runs; the card brings the tuned bar back full; outside the story (THE HALL, TRIALS,
## the finale) and with the row OFF it is Run 30 exactly.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _c: HeroCombat


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroCombat.showcase_only = true
	Inventory.reset_to_defaults()
	if Loadout.has_method(&"reset_to_defaults"):
		Loadout.call(&"reset_to_defaults")
	ManaMomentum.force_scarce = -1
	Kit.force_active = -1
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	ManaMomentum.force_scarce = -1
	Kit.force_active = -1
	F2Tunables.end_test()
	if is_instance_valid(_lab):
		_lab.free()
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
	_hero.position = Vector2(1000.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)
	_c = _hero.combat


func _foe_hurtbox() -> Hurtbox:
	var n: Node2D = Node2D.new()
	n.add_to_group(&"enemies")
	_lab.add_child(n)
	var h: Hurtbox = Hurtbox.new()
	h.actor = n
	n.add_child(h)
	return h


func test_the_row_registers_on_and_outside_the_story_is_run_30() -> void:
	await _setup()
	assert_bool(F2Tunables.row(ManaMomentum.SCARCE_ROW).is_empty()).is_false()
	assert_bool(F2Tunables.get_b(ManaMomentum.SCARCE_ROW, false)).is_true()
	# THE HALL, TRIALS, the finale, the labs: no gated kit, so no scarce mana (the row is ON)
	assert_bool(Kit.active()).is_false()
	assert_bool(ManaMomentum.scarce()).is_false()
	await _wait(2)
	assert_float(_c.mana_max).is_equal_approx(100.0, 0.01)
	_c.mana = 50.0
	await _wait(60)  # the timed refill runs as tuned (15/s after the wait)
	assert_float(_c.mana).is_greater(55.0)


func test_story_bar_is_30_and_nothing_refills_while_moving_or_casting() -> void:
	await _setup()
	Kit.force_active = 1
	await _wait(2)
	assert_bool(ManaMomentum.scarce()).is_true()
	assert_float(_c.mana_max).is_equal_approx(30.0, 0.01)
	_c.mana = 10.0
	_hero.velocity.x = 120.0  # walking: no trickle
	for i: int in 60:
		_hero.velocity.x = 120.0
		_c._mana_tick()
	assert_float(_c.mana).is_equal_approx(10.0, 0.01)
	_c.runner.running = true  # a move (a cast) running: no trickle
	_hero.velocity.x = 0.0
	for i: int in 60:
		_c._mana_tick()
	assert_float(_c.mana).is_equal_approx(10.0, 0.01)
	_c.runner.running = false


func test_standing_still_trickles_about_2_a_second() -> void:
	await _setup()
	Kit.force_active = 1
	await _wait(2)
	_c.mana = 5.0
	_hero.velocity = Vector2.ZERO
	await _wait(170)  # nothing spent yet (the wait is over): ~2.8 s of trickle at 2/s
	assert_bool(_hero.is_on_floor()).is_true()
	assert_float(_c.mana).override_failure_message("mana %.2f floor %s vx %.1f busy %s" % [_c.mana, _hero.is_on_floor(), _hero.velocity.x, _c.is_busy()]).is_between(9.5, 11.0)
	assert_float(_c.momentum.scarce_trickled).is_greater(2.5)


func test_a_hit_gives_5_and_a_parry_10() -> void:
	await _setup()
	Kit.force_active = 1
	await _wait(2)
	_c.mana = 0.0
	_c.momentum.on_hit(_foe_hurtbox(), _c.hit_refund())
	assert_float(_c.mana).is_equal_approx(5.0, 0.01)
	var info: HitInfo = HitInfo.new()
	info.attacker = _foe_hurtbox().actor
	_c.momentum.on_parry(info, false)
	assert_float(_c.mana).is_equal_approx(15.0, 0.01)
	assert_int(_c.momentum.scarce_hits).is_equal(1)


func test_the_card_brings_the_tuned_bar_back_full() -> void:
	await _setup()
	Kit.force_active = 1
	await _wait(2)
	_c.mana = 3.0
	Kit.force_active = 0  # unlock_rest(): Kit.active() ends
	await _wait(2)
	assert_float(_c.mana_max).is_equal_approx(100.0, 0.01)
	assert_float(_c.mana).is_equal_approx(100.0, 0.01)


func test_row_off_is_run_30_inside_the_story() -> void:
	await _setup()
	F2Tunables.set_value(ManaMomentum.SCARCE_ROW, false)
	Kit.force_active = 1
	await _wait(2)
	assert_bool(ManaMomentum.scarce()).is_false()
	assert_float(_c.mana_max).is_equal_approx(100.0, 0.01)
	_c.mana = 0.0
	_c.momentum.on_hit(_foe_hurtbox(), 2.0)
	assert_float(_c.mana).is_equal_approx(2.0, 0.01)


## The HUD: with scarce mana active the bar's own length follows the pool (30 = 24 of 80 px), a level's +10 grows it; OFF = the whole bar.
func test_the_hud_bar_is_short_at_30_and_grows() -> void:
	HeroHud.enabled = false
	var h: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var hud: HeroHud = HeroHud.attach(h)
	Kit.force_active = 1
	await _wait(3)
	assert_float(h.combat.mana_max).is_equal_approx(30.0, 0.01)
	assert_int(hud.mana_bar_px()).is_equal(24)
	h.combat.mana = 30.0
	assert_int(hud.mana_fill()).is_equal(24)
	h.combat.mana = 15.0
	assert_int(hud.mana_fill()).is_equal(12)
	F2Tunables.set_value(&"r31_mana_story_max", 40.0)  # a level / the shrine raise the pool
	await _wait(2)
	assert_int(hud.mana_bar_px()).is_equal(32)
	F2Tunables.set_value(ManaMomentum.SCARCE_ROW, false)
	await _wait(2)
	assert_int(hud.mana_bar_px()).is_equal(80)
	MoveKit.drop(h)
	HeroHud.enabled = true


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_feel", &"r64_polish"]  # R64K: FEEL > R64 POLISH (P1: 10 a second standing) pinned OFF: this suite proves Run 31's 2 a second
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r64_polish": return F2Tunables.R64_POLISH_DEFAULT  # R64K
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
	return false
