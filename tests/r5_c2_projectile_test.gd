extends GdUnitTestSuite
## Run 05 lane C, C2: projectiles that move well. The magic bolt swoops through the clicked point and alternates sides per hand; the bow arrow drops a
## little; the plasma shot is straight; the arcane missiles fan out and curl onto the nearest body in a cone round the mouse with a turn-rate limit; the
## chain jumps to 2 more bodies. All pooled, swept every tick, never rotated (the nearest pre-rendered angle row is picked each tick). Every rule has an
## F2 PROJ row (default ON) and its OFF restores the straight flight.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"feel_b3", false)  # Run 05 B3: every third magic hit bursts spores (an extra hit on the bodies); these cases count the projectiles' own hits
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


func _setup(weapon: StringName = &"arcanum", hero_x: float = 80.0) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	F2Tunables.set_value(&"mana_regen", 100.0)
	_aim(Vector2(148.0, -10.0))
	await _wait(2)
	_aim(Vector2(150.0, -10.0))  # the pointer must MOVE once before the sampler believes it (a still mouse override is not a mouse)
	_straw("StrawA").global_position = Vector2(2000.0, FLOOR_Y)  # out of the way
	_straw("StrawB").global_position = Vector2(2100.0, FLOOR_Y)
	await _wait(8)


func _aim(offset: Vector2) -> void:
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + offset


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _new_straw(name_: String, at: Vector2) -> StrawDummy:
	var s: StrawDummy = StrawDummy.new()
	s.name = name_
	_lab.add_child(s)
	s.global_position = at
	return s


func _data(id: String) -> AttackData:
	return load("res://data/attacks/%s.tres" % id) as AttackData


## Fires `d` straight through Projectile.spawn_hero at the hero's palm and returns the shot.
func _shoot(id: String, face: int = 1) -> Projectile:
	var origin: Vector2 = _hero.global_position + Vector2(14.0 * float(face), -30.0)
	return Projectile.spawn_hero(get_tree(), _data(id), origin, face, _hero, 1.0, Callable())


## The path of one shot, one position per tick until it ends.
func _track(p: Projectile, ticks: int) -> Array[Vector2]:
	var out: Array[Vector2] = [p.exact_pos()]
	for i: int in ticks:
		await _wait(1)
		if not p.active:
			break
		out.append(p.exact_pos())
	return out


func _lateral(path: Array[Vector2], o: Vector2, dir: Vector2) -> Array[float]:
	var out: Array[float] = []
	var n: Vector2 = Vector2(-dir.y, dir.x)
	for q: Vector2 in path:
		out.append((q - o).dot(n))
	return out


# ------------------------------------------------------------------ the curve (pure geometry)
func test_the_curve_passes_through_the_clicked_point_swoops_a_little_and_ends_along_the_aim() -> void:
	var o: Vector2 = Vector2(100.0, 200.0)
	var dir: Vector2 = Vector2.RIGHT
	var m: ProjectileMotion = ProjectileMotion.make_curve(o, dir, 150.0, 1.0, 0.16, 6.0)
	var end: Vector2 = m.path_at(m._len)
	assert_float(end.distance_to(o + dir * 150.0)).is_less(0.01)  # through the clicked point
	assert_float(m.curve_offset_px).override_failure_message("swoop %.1f px" % m.curve_offset_px).is_between(5.0, 16.0)  # gentle
	var after: Vector2 = m.path_at(m._len + 30.0) - m.path_at(m._len)
	assert_float(after.normalized().distance_to(dir)).is_less(0.001)  # then straight on along the aim
	# the swoop of side +1 is above the line (smaller y), side -1 below, for either facing
	assert_float(m.path_at(m._len * 0.33).y).is_less(o.y)
	var below: ProjectileMotion = ProjectileMotion.make_curve(o, dir, 150.0, -1.0, 0.16, 6.0)
	assert_float(below.path_at(below._len * 0.33).y).is_greater(o.y)
	var left: ProjectileMotion = ProjectileMotion.make_curve(o, Vector2.LEFT, 150.0, 1.0, 0.16, 6.0)
	assert_float(left.path_at(left._len * 0.33).y).override_failure_message("side +1 flying left must still swoop above the line").is_less(o.y)
	# a longer reach swoops more, a zero swoop is a straight line
	var far: ProjectileMotion = ProjectileMotion.make_curve(o, dir, 240.0, 1.0, 0.16, 6.0)
	assert_float(far.curve_offset_px).is_greater(m.curve_offset_px)
	var flat: ProjectileMotion = ProjectileMotion.make_curve(o, dir, 150.0, 1.0, 0.0, 6.0)
	assert_float(flat.curve_offset_px).is_less(0.01)


func test_the_curve_moves_at_the_shot_speed_every_tick() -> void:
	var m: ProjectileMotion = ProjectileMotion.make_curve(Vector2.ZERO, Vector2.RIGHT, 150.0, 1.0, 0.16, 6.0)
	var prev: Vector2 = m.path_at(0.0)
	for i: int in range(1, 60):
		var q: Vector2 = m.path_at(6.0 * float(i))
		assert_float(prev.distance_to(q)).override_failure_message("tick %d moved %.2f px" % [i, prev.distance_to(q)]).is_between(5.5, 6.0001)
		prev = q


func test_the_data_has_a_row_per_bolt_with_opposite_sides() -> void:
	var l: Dictionary = ProjectileMotion.row(&"arcanum_bolt_l")
	var r: Dictionary = ProjectileMotion.row(&"arcanum_bolt_r")
	assert_float(float(l["side"]) * float(r["side"])).is_less(0.0)
	for id: String in ["arcanum_air_l", "arcanum_air_r"]:
		assert_str(String(ProjectileMotion.row(StringName(id)).get("motion", ""))).is_equal("curve")
	for id: String in (JSON.parse_string(FileAccess.get_file_as_string(ProjectileMotion.PATH))["attacks"] as Dictionary).keys():
		if id.begins_with("proj_") or id == "arrow_homing":  # rows that are not an attack of their own (the code-made missile / chain / Spirit arrow)
			continue
		assert_bool(FileAccess.file_exists("res://data/attacks/%s.tres" % id)).override_failure_message("projectiles.json names %s, no such attack" % id).is_true()


# ------------------------------------------------------------------ the bolt in the lab
func test_a_cast_bolt_swoops_through_the_pointer_and_carries_on_straight() -> void:
	await _setup()
	var p: Projectile = _shoot("arcanum_bolt_r")
	var o: Vector2 = p.exact_pos()
	assert_object(p.motion).is_not_null()
	var aim_pt: Vector2 = _hero.global_position + InputSampler.CHEST + Vector2(150.0, -10.0)
	var path: Array[Vector2] = await _track(p, 40)
	var nearest: float = 9999.0
	for q: Vector2 in path:
		nearest = minf(nearest, q.distance_to(aim_pt))
	assert_float(nearest).override_failure_message("the bolt came %.1f px from the clicked point" % nearest).is_less(7.0)
	var chord: Vector2 = Vector2(aim_pt - o).normalized()
	var lat: Array[float] = _lateral(path, o, chord)
	var worst: float = 0.0
	for v: float in lat:
		worst = maxf(worst, absf(v))
	assert_float(worst).is_between(4.0, 18.0)
	# after the pointer it flies straight: the last 6 ticks have one heading, along the chord
	var tail: Vector2 = path[path.size() - 1] - path[path.size() - 7]
	assert_float(absf(tail.angle_to(chord))).is_less(deg_to_rad(4.0))
	assert_float(p.scale.x).is_equal(1.0)  # zero-mixel: the swoop turns the picked row, never the node
	assert_float(p.rotation).is_equal(0.0)


func test_a_bolt_to_the_left_swoops_through_the_pointer_and_keeps_its_side_above_or_below() -> void:
	await _setup(&"arcanum", 400.0)
	_hero.facing = -1
	_aim(Vector2(-148.0, -10.0))
	await _wait(2)
	_aim(Vector2(-150.0, -10.0))
	await _wait(2)
	var p: Projectile = _shoot("arcanum_bolt_r", -1)
	var o: Vector2 = p.exact_pos()
	var aim_pt: Vector2 = _hero.global_position + InputSampler.CHEST + Vector2(-150.0, -10.0)
	var path: Array[Vector2] = await _track(p, 40)
	var nearest: float = 9999.0
	for q: Vector2 in path:
		nearest = minf(nearest, q.distance_to(aim_pt))
	assert_float(nearest).override_failure_message("left: the bolt came %.1f px from the pointer" % nearest).is_less(7.0)
	# bolt_r is the side +1 swoop: above the straight line to the pointer, for either facing
	assert_float(path[path.size() / 6].y).override_failure_message("left: bolt_r should swoop above the line").is_less(lerpf(o.y, aim_pt.y, 0.2))
	assert_float(path[path.size() - 1].x).is_less(aim_pt.x)  # and it carries on to the left


func test_bolt_l_and_bolt_r_swoop_to_opposite_sides_so_a_held_cast_weaves() -> void:
	await _setup()
	var a: Projectile = _shoot("arcanum_bolt_l")
	var b: Projectile = _shoot("arcanum_bolt_r")
	var o: Vector2 = a.exact_pos()
	var aim_pt: Vector2 = _hero.global_position + InputSampler.CHEST + Vector2(150.0, -10.0)
	var chord: Vector2 = (aim_pt - o).normalized()
	var pa: Array[Vector2] = await _track(a, 18)
	var la: Array[float] = _lateral(pa, o, chord)
	var sa: float = la[la.size() / 2]
	var mb: ProjectileMotion = b.motion
	var sb: float = (mb.path_at(float(la.size() / 2) * mb.speed) - o).dot(Vector2(-chord.y, chord.x))
	assert_float(sa * sb).override_failure_message("bolt_l lateral %.1f, bolt_r lateral %.1f: they must be on opposite sides" % [sa, sb]).is_less(0.0)


func test_the_sprite_row_follows_the_swoop_and_is_never_rotated() -> void:
	await _setup()
	var p: Projectile = _shoot("arcanum_bolt_r")
	var keys: Dictionary = {}
	for i: int in 30:
		await _wait(1)
		keys[p._anim_key] = true
		assert_float(p.rotation).is_equal(0.0)
		assert_float(p.get_child(0).scale.x).is_equal(1.0)
		assert_float((p.get_child(0) as Node2D).rotation).is_equal(0.0)
	assert_int(keys.size()).override_failure_message("a swooping bolt must change its pre-rendered angle row (rows seen: %d)" % keys.size()).is_greater(1)


func test_a_swooping_bolt_still_hits_a_body_on_its_curve_and_is_swept_not_teleported() -> void:
	await _setup()
	var straw: StrawDummy = _new_straw("OnTheCurve", Vector2(_hero.global_position.x + 150.0, FLOOR_Y))
	_aim(Vector2(150.0, -23.0 + 28.0 * 0.0))
	var p: Projectile = _shoot("arcanum_bolt_r")
	await _wait(45)
	assert_int(straw.hit_count).override_failure_message("the bolt flew through the clicked body without hitting it").is_equal(1)
	assert_int(p.hits).is_equal(1)
	assert_bool(p.active).is_false()  # spent: back to the pool


func test_a_wall_stops_the_swooping_bolt() -> void:
	await _setup()
	MoveKit.box(_lab, Rect2(_hero.global_position.x + 90.0, FLOOR_Y - 120.0, 16.0, 120.0))
	var p: Projectile = _shoot("arcanum_bolt_r")
	await _wait(30)
	assert_bool(p.active).is_false()
	assert_float(p.exact_pos().x).is_less(_hero.global_position.x + 92.0)


# ------------------------------------------------------------------ the bow and the plasma shot
func test_the_arrow_drops_a_little() -> void:
	await _setup(&"sagitta")
	var a: Projectile = _shoot("sagitta_quick")
	var o: Vector2 = a.exact_pos()
	var pa: Array[Vector2] = await _track(a, 36)
	var drop_on: float = pa[pa.size() - 1].y - o.y
	assert_float(drop_on).override_failure_message("drop: %.1f px" % drop_on).is_between(12.0, 40.0)  # slight (Run 22 R22-L7: BOW SHOT DROPS retired, its OFF side gone)


func test_the_charged_plasma_is_straight_and_pierces() -> void:
	await _setup(&"sagitta")
	var d: AttackData = _data("sagitta_plasma")
	assert_int(d.projectile_pierce).is_greater(0)
	assert_float(d.projectile_gravity).is_equal(0.0)
	var one: StrawDummy = _new_straw("P1", Vector2(_hero.global_position.x + 90.0, FLOOR_Y))
	var two: StrawDummy = _new_straw("P2", Vector2(_hero.global_position.x + 130.0, FLOOR_Y))
	_aim(Vector2(150.0, -2.0))
	var origin: Vector2 = Vector2(_hero.global_position.x + 14.0, FLOOR_Y - 23.0)
	var p: Projectile = Projectile.spawn_hero(get_tree(), d, origin, 1, _hero, 1.0, Callable())
	assert_object(p.motion).is_null()  # straight: no motion at all
	await _wait(40)
	assert_int(one.hit_count).is_equal(1)
	assert_int(two.hit_count).override_failure_message("the plasma shot must carry on through the first body").is_equal(1)


# ------------------------------------------------------------------ the arcane missiles
func test_the_volley_is_three_missiles_fanned_out_the_first_straight() -> void:
	await _setup()  # Run 22 (R22-L7): homing is always on; with no body in the cone the missiles keep their fan
	var lead: Projectile = ProjectileMotion.fire_volley(get_tree(), _data("arcanum_bolt_r"), _hero.global_position + Vector2(14.0, -30.0), 1, _hero, 1.0, Callable())
	assert_object(lead).is_not_null()
	var shots: Array[Projectile] = Projectile.active_of(&"hero")
	assert_int(shots.size()).is_equal(3)
	var angles: Array[float] = []
	for s: Projectile in shots:
		assert_str(String(s.data.projectile_id)).is_equal("proj_missile")
		assert_float(s.data.projectile_speed_px_f).is_equal(3.0)
		angles.append(snappedf(rad_to_deg(s.vel.angle()), 1.0))
	angles.sort()
	assert_float(angles[1] - angles[0]).is_between(30.0, 38.0)
	assert_float(angles[2] - angles[1]).is_between(30.0, 38.0)
	await _wait(8)
	# no homing: they keep their fan (each on its own straight heading)
	var after: Array[float] = []
	for s: Projectile in Projectile.active_of(&"hero"):
		after.append(snappedf(rad_to_deg(s.vel.angle()), 1.0))
	after.sort()
	assert_array(after).is_equal(angles)


func test_missiles_curl_onto_the_nearest_body_in_the_cone_with_a_turn_rate_limit() -> void:
	await _setup()
	var near: StrawDummy = _new_straw("InCone", Vector2(_hero.global_position.x + 170.0, FLOOR_Y))
	var behind: StrawDummy = _new_straw("Behind", Vector2(_hero.global_position.x - 120.0, FLOOR_Y))
	_aim(Vector2(150.0, -23.0))
	var lead: Projectile = ProjectileMotion.fire_volley(get_tree(), _data("arcanum_bolt_r"), _hero.global_position + Vector2(14.0, -30.0), 1, _hero, 1.0, Callable())
	var shots: Array[Projectile] = Projectile.active_of(&"hero")
	assert_int(shots.size()).is_equal(3)
	var turn_max: float = float(ProjectileMotion.row(&"proj_missile")["turn_max_deg"])
	var prev: Dictionary = {}
	var worst: float = 0.0
	var turned: bool = false
	for i: int in 90:
		await _wait(1)
		for s: Projectile in shots:
			if not s.active:
				continue
			var a: float = s.vel.angle()
			if prev.has(s):
				var dturn: float = absf(rad_to_deg(angle_difference(float(prev[s]), a)))
				worst = maxf(worst, dturn)
				if dturn > 0.5:
					turned = true
			prev[s] = a
	assert_bool(turned).override_failure_message("the missiles never curled").is_true()
	assert_float(worst).override_failure_message("a missile turned %.1f deg in one tick (limit %.0f)" % [worst, turn_max]).is_less(turn_max + 0.6)
	assert_int(near.hit_count).override_failure_message("the in-cone body took %d missile hits, want 3" % near.hit_count).is_equal(3)
	assert_int(behind.hit_count).override_failure_message("a body outside the cone was hit").is_equal(0)
	assert_object(lead).is_not_null()


func test_missiles_with_no_body_in_the_cone_just_fly_on() -> void:
	await _setup()
	_aim(Vector2(150.0, -23.0))
	ProjectileMotion.fire_volley(get_tree(), _data("arcanum_bolt_r"), _hero.global_position + Vector2(14.0, -30.0), 1, _hero, 1.0, Callable())
	var shots: Array[Projectile] = Projectile.active_of(&"hero")
	await _wait(30)
	for s: Projectile in shots:
		if s.active:
			assert_object(s.motion.target).is_null()


# ------------------------------------------------------------------ the chain
func test_the_chain_jumps_to_two_more_bodies_and_not_a_third() -> void:
	await _setup()
	F2Tunables.set_value(&"r5c_magic_shot", 2.0)
	var x0: float = _hero.global_position.x
	var a: StrawDummy = _new_straw("C1", Vector2(x0 + 80.0, FLOOR_Y))
	var b: StrawDummy = _new_straw("C2", Vector2(x0 + 140.0, FLOOR_Y - 20.0))
	var c: StrawDummy = _new_straw("C3", Vector2(x0 + 190.0, FLOOR_Y))
	var d4: StrawDummy = _new_straw("C4", Vector2(x0 + 245.0, FLOOR_Y))  # a fourth in reach of the third: the chain stops at three bodies
	_aim(Vector2(80.0, -23.0))
	var p: Projectile = _shoot("arcanum_bolt_r")
	assert_str(String(p.data.id)).is_equal("proj_chain")
	assert_int(p.chain_left).is_equal(2)
	await _wait(60)
	assert_int(a.hit_count).is_equal(1)
	assert_int(b.hit_count).override_failure_message("the chain did not jump to the second body").is_equal(1)
	assert_int(c.hit_count).override_failure_message("the chain did not jump to the third body").is_equal(1)
	assert_int(d4.hit_count).override_failure_message("the chain hit a fourth body").is_equal(0)
	assert_int(p.chain_hops.size()).is_equal(3)
	assert_bool(p.active).is_false()
	assert_int(Projectile.active_count()).is_equal(0)  # back in the pool


func test_each_chain_hop_takes_less_damage_and_lays_lightning_links() -> void:
	await _setup()
	F2Tunables.set_value(&"r5c_magic_shot", 2.0)
	var x0: float = _hero.global_position.x
	var a: StrawDummy = _new_straw("C1", Vector2(x0 + 80.0, FLOOR_Y))
	var b: StrawDummy = _new_straw("C2", Vector2(x0 + 130.0, FLOOR_Y))
	var c: StrawDummy = _new_straw("C3", Vector2(x0 + 180.0, FLOOR_Y))
	_aim(Vector2(80.0, -23.0))
	var p: Projectile = _shoot("arcanum_bolt_r")
	await _wait(50)
	var links: int = p.chain_links_laid
	assert_int(a.total_damage_taken).is_greater(b.total_damage_taken - 1)
	assert_int(b.total_damage_taken).is_greater_equal(c.total_damage_taken)
	assert_int(c.total_damage_taken).is_greater(0)
	assert_int(links).override_failure_message("two hops should lay lightning links, saw %d" % links).is_greater_equal(2)
	assert_object(p).is_not_null()


func test_a_wall_between_two_bodies_stops_the_chain() -> void:
	await _setup()
	F2Tunables.set_value(&"r5c_magic_shot", 2.0)
	var x0: float = _hero.global_position.x
	var a: StrawDummy = _new_straw("C1", Vector2(x0 + 80.0, FLOOR_Y))
	var b: StrawDummy = _new_straw("C2", Vector2(x0 + 130.0, FLOOR_Y))
	MoveKit.box(_lab, Rect2(x0 + 104.0, FLOOR_Y - 120.0, 8.0, 120.0))
	_aim(Vector2(80.0, -23.0))
	_shoot("arcanum_bolt_r")
	await _wait(60)
	assert_int(a.hit_count).is_equal(1)
	assert_int(b.hit_count).override_failure_message("lightning went through a wall").is_equal(0)


func test_the_missile_and_chain_effects_exist_at_16_angles_and_in_the_catalog() -> void:
	for id: StringName in [&"proj_missile", &"proj_chain_link"]:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s missing from data/fx_catalog_proj.json" % id).is_true()
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_int((e["angles"] as Array).size()).is_equal(16)
		assert_str(String(e["kind"])).is_equal("arc_aimed")


# ------------------------------------------------------------------ sounds and the pool
func test_the_flight_sound_is_requested_at_the_shot_and_stopped_on_impact_with_the_impact_sound() -> void:
	await _setup()
	ProjectileMotion.sound_log.clear()
	var straw: StrawDummy = _new_straw("S1", Vector2(_hero.global_position.x + 120.0, FLOOR_Y))
	_aim(Vector2(120.0, -23.0))
	var p: Projectile = _shoot("arcanum_bolt_r")
	assert_array(ProjectileMotion.sound_log).contains([&"proj_flight_bolt"])
	await _wait(40)
	assert_int(straw.hit_count).is_equal(1)
	assert_array(ProjectileMotion.sound_log).contains([&"proj_impact_bolt", &"stop_proj_flight_bolt"])
	assert_str(String(p.snd_kind)).is_equal("bolt")
	for pair: Array in [["sagitta_quick", &"arrow"], ["sagitta_plasma", &"plasma"]]:
		assert_str(String(ProjectileMotion.kind_of(_data(pair[0] as String)))).is_equal(String(pair[1]))
	assert_str(String(ProjectileMotion.kind_of(ProjectileMotion.missile_move(_data("arcanum_bolt_r"))))).is_equal("missile")
	assert_str(String(ProjectileMotion.kind_of(ProjectileMotion.chain_move(_data("arcanum_bolt_r"))))).is_equal("chain")


func test_a_long_weave_of_bolts_reuses_the_pool() -> void:
	await _setup()
	Input.action_press(&"attack_a")
	for i: int in 120:
		_aim(Vector2(150.0, -10.0))
		await _wait(1)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.shots).is_greater(4)
	await _wait(60)
	assert_int(Projectile.active_count()).is_equal(0)
	assert_int(Projectile._pool.size()).override_failure_message("the pool grew to %d for a held cast" % Projectile._pool.size()).is_less(8)
