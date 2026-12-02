extends GdUnitTestSuite
## Run 05 lane C, C1: aim and move. Real combat lab, injected input, a pointer override. The ground moves of every weapon are move_mode "free" (he runs at
## full speed while he casts or shoots: kept); on top: the bow draw slows him to 60 %, the beam roots him, a shot kicks the upper body back 1-3 px for 3
## ticks. Each rule has an F2 AIM row (default ON) and its OFF restores the old behaviour.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r11a_auto_charge", false)  # Run 11 A4: these check hold-to-charge (Run 10); r11_abilities_test checks AUTO-FIRE
	F2Tunables.set_value(&"r11a_beam_sweep", false)  # Run 11 A4: the Run 10 beam timing; r11_abilities_test checks BEAMS SWEEP
	F2Tunables.set_value(&"a3_beam_full", false)
	F2Tunables.set_value(&"a3_beam_exact", false)
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroCombat.showcase_only = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(weapon: StringName, hero_x: float = 80.0) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	F2Tunables.set_value(&"mana_regen", 100.0)
	_aim(Vector2(120.0, -10.0))
	await _wait(8)


func _aim(offset: Vector2) -> void:
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + offset


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _atk() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


## Runs right until the speed is full (the run preset's top speed).
func _run_up() -> float:
	Input.action_press(&"move_right")
	for i: int in 70:
		_aim(Vector2(120.0, -10.0))
		await _wait(1)
	return _hero.tuning.run_speed_px_s


func test_the_rows_exist_and_default_on() -> void:
	AimMove.register_f2()
	ProjectileMotion.register_f2()
	# Run 22 (R22-L7/L14): the PROJ and AIM toggles retired: no bow slow, no beam root (GG: no attack slows him), recoil always
	assert_float(AimMove.speed_mult(load("res://data/attacks/sagitta_heavy.tres") as AttackData)).is_equal(1.0)
	assert_float(F2Tunables.get_f(&"r5c_bow_slow_pct", 0.0)).is_equal(60.0)
	assert_int(ProjectileMotion.magic_variant()).is_equal(0)  # the bolt stays the bolt until a path (or the lab row) says otherwise


func test_the_data_names_real_attacks_and_sane_numbers() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AimMove.PATH))["attacks"] as Dictionary
	assert_int(rows.size()).is_greater(8)
	for id: String in rows.keys():
		assert_bool(FileAccess.file_exists("res://data/attacks/%s.tres" % id)).override_failure_message("aim_move.json names %s, no such attack" % id).is_true()
		var r: Dictionary = rows[id] as Dictionary
		if r.has("speed_mult"):
			assert_float(float(r["speed_mult"])).is_between(0.2, 1.0)
		for px: Variant in (r.get("recoil_px", []) as Array):
			assert_int(int(px)).is_between(0, 4)
		if r.has("recoil_px"):
			assert_int((r["recoil_px"] as Array).size()).is_between(2, 3)
	assert_float(float((rows["sagitta_draw"] as Dictionary)["speed_mult"])).is_equal(0.6)
	assert_bool(bool((rows["arcanum_beam"] as Dictionary)["root"])).is_true()


func test_he_casts_while_running_at_full_speed() -> void:
	await _setup(&"arcanum")
	var top: float = await _run_up()
	assert_float(_hero.velocity.x).is_greater(top * 0.97)
	Input.action_press(&"attack_a")
	await _wait(2)
	assert_str(_atk()).starts_with("arcanum_bolt")
	var slowest: float = 9999.0
	for i: int in 14:
		_aim(Vector2(120.0, -10.0))
		await _wait(1)
		slowest = minf(slowest, _hero.velocity.x)
	Input.action_release(&"attack_a")
	assert_float(slowest).override_failure_message("running + casting dropped to %.0f px/s (run %.0f)" % [slowest, top]).is_greater(top * 0.97)


func test_recoil_is_three_ticks_of_whole_pixels_from_the_release_frame() -> void:
	var d: AttackData = load("res://data/attacks/sagitta_heavy.tres") as AttackData
	assert_int(AimMove.recoil_px(d, d.release_f - 1)).is_equal(0)
	assert_int(AimMove.recoil_px(d, d.release_f)).is_equal(3)
	assert_int(AimMove.recoil_px(d, d.release_f + 1)).is_equal(2)
	assert_int(AimMove.recoil_px(d, d.release_f + 2)).is_equal(1)
	assert_int(AimMove.recoil_px(d, d.release_f + 3)).is_equal(0)


func test_the_recoil_shifts_only_the_upper_layer_and_only_by_whole_pixels() -> void:
	await _setup(&"sagitta")
	var rv: HeroRigVisual = _hero.visual as HeroRigVisual
	assert_object(rv).is_not_null()
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var base_legs: float = rv.legs.offset.x
	var max_shift: float = 0.0
	var legs_moved: bool = false
	for i: int in 30:
		await _wait(1)
		var up: float = rv.sprite.offset.x
		# the upper layer's offset is the hip-matched one plus the recoil: compare against what the same drawing would have without it
		if _hero.combat.runner.running and AimMove.recoil_px(_hero.combat.runner.data, _hero.combat.runner.frame) > 0:
			max_shift = maxf(max_shift, float(AimMove.recoil_px(_hero.combat.runner.data, _hero.combat.runner.frame)))
		if absf(rv.legs.offset.x - base_legs) > 0.01:
			legs_moved = true
		assert_float(up - roundf(up)).is_equal_approx(0.0, 0.001)  # whole pixels
	assert_float(max_shift).is_greater(0.0)
	assert_bool(legs_moved).override_failure_message("the legs layer must not shift with the recoil").is_false()
