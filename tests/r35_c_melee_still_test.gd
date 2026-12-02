extends GdUnitTestSuite
## Run 35 lane C item 1 (rule C1; GG, 19 Nov: "melee needs to stop moving you forward when you hold it or shift you back and forth").
## F2 FEEL > R35 MELEE STILL: holding attack with no stick never moves him (no ground step, no string step, no plant or ease on a normal attack);
## he moves only by his own left/right, at `r35c.attack_move_scale` x his own speed. OFF = v3-r34-final exactly (a standing swing steps him forward).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const HOLD_TICKS: int = 180  ## 3 s
const BOSS_SCENE: String = "res://rooms/boss/forest_boss.tscn"

var _lab: Node
var _hero: Hero
var _f2_still: Variant = null
var _f2_scale: Variant = null


func before_test() -> void:
	_f2_still = F2Tunables.value(R35Combat.STILL_ROW)
	_f2_scale = F2Tunables.value(R35Combat.SCALE_ROW)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.free()  # free(), not queue_free(): the next test's lab must not share the tree with this one
	_lab = null
	_hero = null
	Projectile.clear_pool()
	# restore what this suite changed (Run 34's gate had 19 cases fail from a leaked static)
	_restore(R35Combat.STILL_ROW, _f2_still)
	_restore(R35Combat.SCALE_ROW, _f2_scale)


## A value that was never set goes back to "never set" (the static dictionary keeps no trace of this suite).
func _restore(id: StringName, old: Variant) -> void:
	if old == null:
		F2Tunables._values.erase(id)
	else:
		F2Tunables.set_value(id, old)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The lab with the turret off, the hero standing at x facing right with `type` in slot A, a straw dummy `dummy_dx` px ahead.
func _setup(type: StringName, dummy_dx: float = 36.0) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", type)
	(_lab.get("straw_a") as StrawDummy).position.x = 200.0 + dummy_dx
	await _wait(10)


## Holds attack for `ticks` ticks with no direction; returns the largest |x - x0| and how many ticks he was swinging.
func _hold(ticks: int) -> Dictionary:
	var x0: float = _hero.global_position.x
	var worst: float = 0.0
	var swinging: int = 0
	Input.action_press(&"attack_a")
	for i: int in ticks:
		await _wait(1)
		worst = maxf(worst, absf(_hero.global_position.x - x0))
		if _hero.state == &"attack":
			swinging += 1
	Input.action_release(&"attack_a")
	return {"dx": worst, "swinging": swinging, "x0": x0}


func test_holding_the_sword_for_three_seconds_moves_him_zero_px() -> void:
	F2Tunables.set_value(R35Combat.STILL_ROW, true)
	await _setup(&"ferrum")
	var r: Dictionary = await _hold(HOLD_TICKS)
	assert_int(int(r["swinging"])).override_failure_message("he never swung (swinging %d ticks)" % int(r["swinging"])).is_greater(60)
	assert_float(float(r["dx"])).override_failure_message("held attack moved him %.2f px (want 0)" % float(r["dx"])).is_equal(0.0)


func test_holding_the_bow_and_the_bolt_moves_him_zero_px() -> void:
	F2Tunables.set_value(R35Combat.STILL_ROW, true)
	for type: StringName in [&"sagitta", &"arcanum"]:
		await _setup(type, 120.0)
		var r: Dictionary = await _hold(HOLD_TICKS)
		assert_int(int(r["swinging"])).override_failure_message("%s: he never fired" % String(type)).is_greater(40)
		assert_float(float(r["dx"])).override_failure_message("%s held 3 s moved him %.2f px (want 0)" % [String(type), float(r["dx"])]).is_equal(0.0)
		_lab.free()
		_lab = null
		await _wait(2)


## The Sapheart's room (the fight running, the boss held quiet so nothing hits him): the same 3 s hold, 0 px.
func test_holding_attack_in_the_sapheart_room_moves_him_zero_px() -> void:
	F2Tunables.set_value(R35Combat.STILL_ROW, true)
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	_lab = (load(BOSS_SCENE) as PackedScene).instantiate() as Node2D
	_lab.name = "SapR35CTest"
	get_tree().root.add_child(_lab)
	var boss: Sapheart = _lab.get(&"boss") as Sapheart
	_hero = _lab.get(&"hero") as Hero
	_lab.set(&"approach_f", -1)
	boss.intro_f = 1
	boss.opening_left.clear()
	await _wait(6)
	_hero.input.enabled = true
	boss.gap_f = 9999
	_hero.combat.set_slot(&"a", &"ferrum")
	await _wait(30)  # he lands and settles
	var r: Dictionary = await _hold(HOLD_TICKS)
	HeroHud.enabled = true
	GameState.reset()
	ForestHazards.clear(get_tree())
	assert_int(int(r["swinging"])).override_failure_message("he never swung in the boss room (%d ticks)" % int(r["swinging"])).is_greater(60)
	assert_float(float(r["dx"])).override_failure_message("held attack moved him %.2f px in the Sapheart's room (want 0)" % float(r["dx"])).is_equal(0.0)


func test_off_side_is_today_a_standing_swing_steps_forward() -> void:
	F2Tunables.set_value(R35Combat.STILL_ROW, false)
	await _setup(&"ferrum")
	var r: Dictionary = await _hold(HOLD_TICKS)
	assert_float(float(r["dx"])).override_failure_message("OFF must be v3-r34-final: a held swing steps him (got %.2f px)" % float(r["dx"])).is_greater(3.0)


func test_a_held_direction_moves_him_at_his_own_speed_while_swinging() -> void:
	F2Tunables.set_value(R35Combat.STILL_ROW, true)
	F2Tunables.set_value(R35Combat.SCALE_ROW, 100.0)
	await _setup(&"ferrum", 2000.0)
	Input.action_press(&"move_right")
	Input.action_press(&"attack_a")
	var top: float = 0.0
	for i: int in 90:
		await _wait(1)
		top = maxf(top, _hero.velocity.x)
	var run: float = _hero.run_speed()  # his own top speed (the sprint included)
	assert_float(top).override_failure_message("swinging and running: top speed %.0f, his own is %.0f" % [top, run]).is_greater_equal(run - 2.0)
	assert_float(top).is_less_equal(run + 2.0)


func test_the_move_scale_number_caps_the_speed_he_moves_at_while_swinging() -> void:
	F2Tunables.set_value(R35Combat.STILL_ROW, true)
	F2Tunables.set_value(R35Combat.SCALE_ROW, 50.0)
	await _setup(&"ferrum", 2000.0)
	Input.action_press(&"move_right")
	Input.action_press(&"attack_a")
	var top: float = 0.0
	for i: int in 90:
		await _wait(1)
		if _hero.state == &"attack":
			top = maxf(top, _hero.velocity.x)
	var run: float = _hero.run_speed()
	assert_float(top).override_failure_message("scale 0.5: top speed %.0f while swinging (run %.0f)" % [top, run]).is_less_equal(run * 0.5 + 1.0)
	assert_float(top).is_greater(run * 0.3)
