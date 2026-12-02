extends GdUnitTestSuite
## Night 01 block D1: the hero's projectiles (feature n1.projectiles): pooled, swept every tick (never tunnels), impact effect at the
## collision point, never parented to the hero, pierce, block() / group names for the Rampart Sigil, the F2 lab menu in the combat lab.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	# Run 36 P0: this suite pins the Run 34 numbers = the OFF side of FAIR_ROW, HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	HitVariety.force_old_for_test = true  # Run 41 lead: this suite finds the arrow's impact by impact_id (the Run 09 pick); the Run 41 hit picks are tested in r41_e_hit_picks_test


func after_test() -> void:
	HitVariety.force_old_for_test = false
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()


func _setup(hero_x: float, slot: StringName = &"sagitta") -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.combat.set_slot(&"a", slot)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _data(id: String) -> AttackData:
	return load("res://data/attacks/%s.tres" % id) as AttackData


func test_a_shot_lives_in_the_effects_layer_never_under_the_hero_and_is_in_both_groups() -> void:
	await _setup(60.0)
	var p: Projectile = Projectile.spawn_hero(get_tree(), _data("sagitta_quick"), Vector2(100, 290), 1, _hero, 1.0, Callable())
	assert_bool(p.get_parent() == _hero).is_false()
	assert_bool(_hero.is_ancestor_of(p)).is_false()
	assert_object(p.get_parent()).is_equal(_lab.get_node("Effects"))
	assert_bool(p.is_in_group(&"projectiles")).is_true()
	assert_bool(p.is_in_group(&"projectile")).is_true()
	assert_float(p.scale.x).is_equal(1.0)
	assert_float(p.rotation).is_equal(0.0)
	assert_float(p.get_child(0).scale.x).is_equal(1.0)  # zero-mixel: the sprite is never scaled or rotated
	assert_float((p.get_child(0) as Node2D).rotation).is_equal(0.0)


func test_a_very_fast_shot_does_not_tunnel_through_a_dummy() -> void:
	await _setup(100.0)
	var d: AttackData = _data("sagitta_heavy").duplicate() as AttackData
	d.projectile_speed_px_f = 90.0  # 5 dummy-widths per frame
	d.projectile_pierce = 0
	var straw: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	Projectile.spawn_hero(get_tree(), d, Vector2(120, FLOOR_Y - 30), 1, _hero, 1.0, Callable())
	await _wait(10)
	assert_int(straw.hit_count).override_failure_message("a 90 px/f shot skipped an 18 px wide dummy").is_equal(1)


## Polls the Effects layer for a sprite whose name starts with `prefix` (a one-shot frees itself after 16 ticks) and returns its position.
func _fx_position(prefix: String, frames: int, skip: Array[Node] = []) -> Variant:
	for f: int in frames:
		await _wait(1)
		for n: Node in _lab.get_node("Effects").get_children():
			if String(n.name).begins_with(prefix) and not n.is_queued_for_deletion() and not skip.has(n):
				return (n as Node2D).global_position
	return null


func test_impact_effect_spawns_at_the_collision_point_on_a_body_and_on_a_wall() -> void:
	await _setup(100.0)
	var d: AttackData = _data("sagitta_quick")
	var straw: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	Projectile.spawn_hero(get_tree(), d, Vector2(120, FLOOR_Y - 30), 1, _hero, 1.0, Callable())
	var at: Variant = await _fx_position(String(d.impact_id()), 40)  # Run 09: the quick arrow's hit is fx pick 30 (hit_spark_sagitta_p30)
	assert_object(at).override_failure_message("no %s impact on the dummy" % d.impact_id()).is_not_null()
	assert_float((at as Vector2).x).is_between(straw.global_position.x - 12.0, straw.global_position.x + 12.0)
	# a wall: shot left from x = 100, the room's left wall face is at x = 0 (the turret stands at 1500, so the right wall is not clear)
	await _wait(20)
	var before: Array[Node] = _lab.get_node("Effects").get_children()  # Run 09: pick 30's spark outlives these 20 ticks: look for a new one
	Projectile.spawn_hero(get_tree(), d, Vector2(100, FLOOR_Y - 30), -1, _hero, 1.0, Callable())
	var wall: Variant = await _fx_position(String(d.impact_id()), 30, before)
	assert_object(wall).override_failure_message("no impact on the wall").is_not_null()
	assert_float((wall as Vector2).x).override_failure_message("the impact is at x %.1f, the wall face is at 0" % (wall as Vector2).x).is_between(-2.0, 3.0)
	assert_int(Projectile.active_count()).is_equal(0)


func test_the_pool_reuses_spent_shots() -> void:
	await _setup(60.0)
	var d: AttackData = _data("sagitta_quick")
	for i: int in 6:
		Projectile.spawn_hero(get_tree(), d, Vector2(100, FLOOR_Y - 120), 1, _hero, 1.0, Callable())
		await _wait(4)
		(Projectile.active_of(&"hero")[0] as Projectile).despawn()
	assert_int(Projectile._pool.size()).override_failure_message("six shots made %d pooled projectiles" % Projectile._pool.size()).is_equal(1)


func test_a_pierce_shot_passes_through_the_first_body_and_hits_the_second() -> void:
	await _setup(100.0)
	var a: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	var b: StrawDummy = _lab.get_node("StrawB") as StrawDummy
	b.position.x = a.position.x + 40.0
	var d: AttackData = _data("sagitta_heavy")
	assert_int(d.projectile_pierce).is_equal(1)
	Projectile.spawn_hero(get_tree(), d, Vector2(120, FLOOR_Y - 30), 1, _hero, 1.0, Callable())
	await _wait(30)
	assert_int(a.hit_count).is_equal(1)
	assert_int(b.hit_count).override_failure_message("the heavy arrow stopped in the first dummy").is_equal(1)
	assert_int(Projectile.active_count()).is_equal(0)


func test_block_stops_a_shot_and_a_hero_shot_does_not_hit_the_hero() -> void:
	await _setup(100.0)
	var p: Projectile = Projectile.spawn_hero(get_tree(), _data("sagitta_quick"), Vector2(104, FLOOR_Y - 30), 1, _hero, 1.0, Callable())
	await _wait(3)
	assert_int(_hero.combat.damage_taken_log.size()).override_failure_message("a hero arrow hurt the hero").is_equal(0)
	assert_bool(p.active).is_true()
	p.block(_hero)
	assert_bool(p.active).is_false()
	assert_bool(p.visible).is_false()


func test_a_hit_is_reported_to_the_hero_combat_and_the_shot_is_logged() -> void:
	await _setup(60.0)
	_hero.combat._fire(_data("sagitta_quick"), Vector2(80, FLOOR_Y - 30), 1)
	await _wait(60)
	assert_object(_hero.combat.last_hit).is_not_null()
	assert_int((_hero.combat.last_hit as HitInfo).damage).is_equal(_data("sagitta_quick").damage)
	assert_int(_hero.combat.shot_log.size()).is_equal(1)


func test_the_f2_lab_menu_is_in_the_combat_lab() -> void:
	await _setup(60.0)
	var found: bool = false
	for n: Node in _lab.get_node("UI").get_children():
		var sc: Script = n.get_script() as Script
		if sc != null and (sc.resource_path.ends_with("playtest_menu.gd") or sc.resource_path.ends_with("lab_menu.gd")):
			found = true  # Day 01 C2: builder 2's playtest menu (the lab menu is its thin subclass)
	assert_bool(found).override_failure_message("the playtest menu is not in the combat lab's UI layer").is_true()


func test_a_shot_loosed_inside_the_riposte_window_deals_double_and_spends_it() -> void:
	await _setup(60.0)
	_hero.combat.riposte_until = _hero.tick + 40
	_hero.combat.riposte_mult = 2.0
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(70)
	var straw: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	var quick: int = _data("sagitta_quick").damage
	assert_int(straw.total_damage_taken).override_failure_message("a riposte quick shot deals %d x 2, dealt %d" % [quick, straw.total_damage_taken]).is_equal(quick * 2)
	assert_bool((_hero.combat.last_hit as HitInfo).riposte).is_true()
	assert_bool(_hero.combat.riposte_open()).override_failure_message("the arrow should have spent the riposte").is_false()


## The archer pressed against the right wall (face at x = 1600): the muzzle sits inside the wall, a straw dummy stands behind it.
func _fire_against_the_wall(slot: StringName, impact_prefix: String) -> void:
	await _setup(1592.0, slot)
	_hero.facing = 1
	var straw: StrawDummy = _lab.get_node("StrawA") as StrawDummy
	straw.global_position = Vector2(1618.0, FLOOR_Y)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var at: Variant = await _fx_position(impact_prefix, 45)
	assert_int(_hero.combat.shots).override_failure_message("the move never fired").is_equal(1)
	var muzzle_x: float = float((_hero.combat.shot_log[0] as Dictionary)["x"])
	assert_float(muzzle_x).override_failure_message("precondition: the muzzle (x %.1f) must be inside the wall (x >= 1600)" % muzzle_x).is_greater_equal(1600.0)
	assert_int(straw.hit_count).override_failure_message("a shot from inside the wall reached the dummy behind it").is_equal(0)
	assert_int(straw.total_damage_taken).is_equal(0)
	assert_object(at).override_failure_message("no impact effect at the wall").is_not_null()
	assert_float((at as Vector2).x).override_failure_message("the impact is at x %.1f, the wall face is at 1600" % (at as Vector2).x).is_between(1597.0, 1603.0)
	assert_int(Projectile.active_count()).is_equal(0)


func test_a_sagitta_shot_fired_inside_a_wall_stops_at_the_face_and_never_hits_a_body_behind_it() -> void:
	await _fire_against_the_wall(&"sagitta", String(_data("sagitta_quick").impact_id()))  # Run 09: pick 30's sheet


func test_an_arcanum_bolt_fired_inside_a_wall_stops_at_the_face_and_never_hits_a_body_behind_it() -> void:
	await _fire_against_the_wall(&"arcanum", "hit_impact_arcanum")


func test_a_straight_shot_must_move_whole_pixels_on_both_axes() -> void:
	var down: AttackData = _data("sagitta_down")
	var step: Vector2 = down.projectile_dir() * down.projectile_speed_px_f
	assert_float(absf(step.x - 8.0)).override_failure_message("the 45 deg arrow steps %s, not (8, 8)" % str(step)).is_less(0.01)
	assert_float(absf(step.y - 8.0)).is_less(0.01)
	assert_array(AttackValidator.validate(down)).is_empty()
	var bad: AttackData = down.duplicate() as AttackData
	bad.projectile_speed_px_f = 11.0  # 7.78 px per axis: the old value, steps 8, 8, 7, 8 on screen
	var problems: Array[String] = AttackValidator.validate(bad)
	assert_bool(problems.any(func(m: String) -> bool: return m.contains("whole pixels"))).override_failure_message(str(problems)).is_true()
	var arc: AttackData = _data("sagitta_quick")  # an arc (gravity 0.02) is exempt
	assert_array(AttackValidator.validate(arc)).is_empty()
	for id: String in ["sagitta_heavy", "arcanum_bolt_l", "arcanum_down", "arcanum_fizzle", "sagitta_backstep"]:
		assert_array(AttackValidator.validate(_data(id))).override_failure_message(id).is_empty()


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, true)
	F2Tunables.set_value(R35Combat.HIT_ROW, true)
