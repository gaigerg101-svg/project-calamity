extends GdUnitTestSuite
## Run 10 C1 (GG: "if you fully charge it the shot needs to turn into a laser beam"). The shared Beam (contract 1) and the bow laser, in the real
## combat lab with injected input: a full bow charge fires the laser (a Beam, to the first wall, pierces, once per body, 12 damage, the biggest
## hit-stop, a shake, a light, beam_fired / beam_ended), a partial one the plasma arrow, the hero keeps his speed, F2 BOW LASER OFF gives the Run 09
## shots back, and the magic beam now runs through Beam with the same numbers (its Run 03 / Run 07 suites stay green).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _fired: Array[Node2D] = []
var _ended: Array[Node2D] = []
var _shakes: Array[int] = []
var _looks: Array[String] = []  ## look id + through walls of each beam at its first tick (a magic beam is gone 3 ticks later)


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of FAIR_ROW, HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	F2Tunables.set_value(&"r11a_auto_charge", false)  # Run 11 A4: these check hold-to-charge (Run 10); r11_abilities_test checks AUTO-FIRE AT FULL CHARGE
	F2Tunables.set_value(&"r11a_beam_sweep", false)  # Run 11 A4: the Run 10 one-hit beams; r11_abilities_test checks BEAMS SWEEP
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	_fired.clear()
	_ended.clear()
	_shakes.clear()
	_looks.clear()
	Events.beam_fired.connect(_on_fired)
	Events.beam_ended.connect(_on_ended)
	Events.camera_shake.connect(_on_shake)


func after_test() -> void:
	Events.beam_fired.disconnect(_on_fired)
	Events.beam_ended.disconnect(_on_ended)
	Events.camera_shake.disconnect(_on_shake)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _on_fired(b: Node2D) -> void:
	_fired.append(b)
	_looks.append("%s|%s" % [(b as Beam).look_id, (b as Beam).spec.through_walls])


func _on_ended(b: Node2D) -> void:
	_ended.append(b)


func _on_shake(px: int, _f: int) -> void:
	_shakes.append(px)


func _setup(weapon: StringName = &"sagitta") -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	Loadout._rmb[String(weapon)] = ""  # the base special (in memory; nothing is saved)
	F2Tunables.set_value(&"mana_regen", 0.0)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 0.0)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _charge(ticks: int) -> void:
	Input.action_press(&"attack_b")
	await _wait(ticks)
	Input.action_release(&"attack_b")


func test_a_full_charge_fires_the_laser_beam_that_pierces_every_body_once() -> void:
	await _setup()
	var a: StrawDummy = _straw("StrawA")
	var b: StrawDummy = _straw("StrawB")
	a.global_position = Vector2(_hero.global_position.x + 90.0, FLOOR_Y)
	b.global_position = Vector2(_hero.global_position.x + 170.0, FLOOR_Y)
	await _wait(4)
	await _charge(40)
	await _wait(3)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_laser")
	var beam: Dictionary = _hero.combat.last_beam
	assert_str(String(beam["id"])).is_equal("sagitta_laser")
	assert_float(float(beam["length"])).is_greater(250.0)  # to the screen edge
	assert_int(_fired.size()).is_equal(1)
	var node: Beam = _fired[0] as Beam
	assert_bool(node.is_in_group(&"beams")).is_true()
	assert_bool(node.is_in_group(&"light_sources")).is_true()
	assert_float(node.light_energy).is_greater(0.0)
	assert_int(node.light_radius_px).is_greater(0)
	assert_bool(not _shakes.is_empty() and int(_shakes.max()) >= 2).override_failure_message("shakes %s" % str(_shakes)).is_true()  # Run 12 C3: Juice scales the 2 px by the release's power
	await _wait(40)
	assert_int(a.total_damage_taken).is_equal(12)
	assert_int(b.total_damage_taken).is_equal(12)  # through the first one
	assert_int(a.hit_count).is_equal(1)
	assert_int(_ended.size()).is_equal(1)
	print("r10c laser: length %.1f px, %d pieces, dummies 12 + 12, shakes %s, beam lived %d ticks" % [float(beam["length"]), (beam["pieces"] as Array).size(), str(_shakes), node.ticks if is_instance_valid(node) else -1])


func test_the_laser_stops_at_the_first_wall_the_magic_beam_does_not() -> void:
	await _setup()
	MoveKit.box(_lab, Rect2(_hero.global_position.x + 140.0, FLOOR_Y - 400.0, 40.0, 400.0))
	await _wait(4)
	await _charge(40)
	await _wait(3)
	var beam: Dictionary = _hero.combat.last_beam
	assert_bool(bool(beam["wall"])).is_true()
	var origin_x: float = float(_hero.combat.shot_log[0]["x"])
	assert_float(float(beam["length"])).is_equal_approx(_hero.global_position.x + 140.0 - origin_x, 3.0)
	var laser_len: float = float(beam["length"])
	await _wait(30)
	_hero.combat.set_slot(&"a", &"arcanum")
	Loadout._rmb["arcanum"] = ""
	_hero.combat.gain_mana(100.0)
	await _wait(4)
	await _charge(40)
	await _wait(6)
	var magic: Dictionary = _hero.combat.last_beam
	assert_str(String(magic["id"])).starts_with("arcanum_beam")
	assert_bool(bool(magic["wall"])).is_false()  # Run 07: magic goes through walls to the screen edge
	assert_float(float(magic["length"])).is_greater(laser_len + 100.0)
	print("r10c wall: laser %.1f px (stopped), magic %.1f px (through)" % [laser_len, float(magic["length"])])


func test_a_partial_charge_fires_the_plasma_arrow_not_the_laser() -> void:
	await _setup()
	await _charge(14)
	await _wait(6)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_plasma")
	assert_int(_fired.size()).is_equal(0)


func test_the_laser_is_the_strongest_bow_hit() -> void:
	var laser: AttackData = load("res://data/attacks/sagitta_laser.tres") as AttackData
	for id: String in ["sagitta_quick", "sagitta_heavy", "sagitta_plasma", "sagitta_plasma_small"]:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_int(laser.damage).override_failure_message(id).is_greater(d.damage)
		assert_int(laser.hitstop_tier).is_greater_equal(d.hitstop_tier)
	assert_int(laser.hitstop_tier).is_equal(4)
	assert_str(String((laser.events[0] as Dictionary)["sound"])).is_equal("cast_sagitta_laser")  # the charged-release files (fx_cast_bow_heavy_*, the locked set) under the laser's own id


func test_running_he_keeps_his_speed_through_the_release() -> void:
	await _setup()
	Input.action_press(&"move_right")
	await _wait(12)
	var v0: float = _hero.velocity.x
	Input.action_press(&"attack_b")
	var low: float = INF
	for t: int in 36:
		await _wait(1)
		low = minf(low, _hero.velocity.x)
	Input.action_release(&"attack_b")
	for t: int in 10:
		await _wait(1)
		low = minf(low, _hero.velocity.x)
	Input.action_release(&"move_right")
	print("r10c momentum: run %.1f px/s, lowest during the charge and the laser %.1f px/s" % [v0, low])
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_laser")
	assert_float(low).is_greater_equal(v0 - 0.5)


## Run 10 (lead, URGENT: lane A's probe saw the magic right click take him from 240 to 0 px/s): running into the beam charge, holding it,
## releasing and the beam's recovery: his speed is the run speed on EVERY tick (GG's locked rule: no attack stops or slows him).
func test_running_he_keeps_full_speed_through_the_magic_beam_charge_and_release() -> void:
	await _setup(&"arcanum")
	Input.action_press(&"move_right")
	await _wait(14)
	var v0: float = _hero.velocity.x
	var low: float = INF
	var low_tick: int = -1
	Input.action_press(&"attack_b")
	for t: int in 70:
		await _wait(1)
		if t == 40:
			Input.action_release(&"attack_b")
		if _hero.velocity.x < low:
			low = _hero.velocity.x
			low_tick = t
	Input.action_release(&"move_right")
	print("r10c magic beam momentum: run %.1f px/s, lowest %.1f px/s (tick %d), shots %d" % [v0, low, low_tick, _hero.combat.shots])
	assert_float(v0).is_equal_approx(_hero.tuning.run_speed_px_s, 0.5)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).starts_with("arcanum_beam")
	assert_float(low).override_failure_message("he slowed to %.1f px/s on tick %d" % [low, low_tick]).is_greater_equal(v0 - 0.5)


func test_bow_laser_off_gives_the_run_09_shots_back() -> void:
	F2Tunables.set_value(&"r10_bow_laser", false)
	await _setup()
	await _charge(40)
	await _wait(6)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_plasma")
	assert_int(_fired.size()).is_equal(0)


func test_the_magic_beam_is_a_beam_too() -> void:
	await _setup(&"arcanum")
	await _charge(40)
	await _wait(6)
	assert_int(_fired.size()).is_equal(1)
	assert_str(_looks[0]).is_equal("arcanum_ray|true")


func test_beam_pieces_tile_the_length_and_rows_snap() -> void:
	var p: Array[Dictionary] = Beam.pieces_for(&"bow_laser_a", &"bow_laser_a_20", &"bow_laser_a_10", 130.0, true)
	var end: float = 0.0
	for pc: Dictionary in p:
		var l: float = 40.0 if pc["id"] == &"bow_laser_a" else (20.0 if pc["id"] == &"bow_laser_a_20" else 10.0)
		end = maxf(end, float(pc["off"]) + l)
		assert_float(fmod(float(pc["off"]), 10.0)).is_equal(0.0)
	assert_float(end).is_equal_approx(130.0, 5.0)
	assert_float(Beam.nearest_row(&"bow_laser_a", 2.0)).is_equal(0.0)
	assert_float(Beam.nearest_row(&"bow_laser_a", 44.0)).is_equal(45.0)


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, true)
	F2Tunables.set_value(R35Combat.HIT_ROW, true)
