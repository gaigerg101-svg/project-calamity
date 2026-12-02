extends GdUnitTestSuite
## Run 41 lane E (item 4): the Wasteland kinds' moves that only this ground makes (rows: F2 BOSSES > R41 SNOW EXAM holds them, OFF = Run 31 exactly).
## The Trooper's RISE STAB: a BLOWING column of heat within reach and the hero on a ledge 56-230 px over its feet inside the column's width + 44: it walks in, levels the lance up for a 40-tick tell (>= 30),
## hops and is carried up by the heat to his height; a dormant vent, a hero on the same floor or the row OFF: it never starts it.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _vent: FakeVent = null
var _t: WlTrooper = null


class FakeVent extends Node2D:
	var column: Rect2 = Rect2(-24.0, -300.0, 48.0, 300.0)
	var st: int = 2  ## 0 dormant, 1 tell, 2 blow

	func _ready() -> void:
		add_to_group(&"hot_vent")

	func state() -> int:
		return st


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0


func after_test() -> void:
	if is_instance_valid(_vent):
		_vent.free()
	_vent = null
	if is_instance_valid(_t):
		_t.free()
	_t = null
	if is_instance_valid(_g):
		_g.free()
	_g = null
	if is_instance_valid(_m):
		_m.free()
	_m = null
	WlMule.vent_script_path = "res://game/world/wasteland/hot_vent.gd"
	for v: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		if is_instance_valid(v) and v.name == "SlamVent":
			v.free()
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


## The yard: a trooper at x 0, a column of heat on it, the hero on a box `up` px over the floor beside the column (up 0 = the same floor).
func _yard(up: float, vent_state: int = 2) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(40.0, FLOOR_Y - up), "crisp", false)
	_hero.invulnerable = true
	var world: Node = _hero.get_parent()
	if up > 0.0:
		MoveKit.box(world as Node2D, Rect2(0.0, FLOOR_Y - up, 120.0, 16.0))
	_vent = FakeVent.new()
	_vent.st = vent_state
	_vent.position = Vector2(0.0, FLOOR_Y)
	world.add_child(_vent)
	_t = (load("res://game/enemies/wasteland/trooper.tscn") as PackedScene).instantiate() as WlTrooper
	_t.position = Vector2(-60.0, FLOOR_Y)
	world.add_child(_t)


func _run(frames: int) -> Dictionary:
	var tell_ticks: int = 0
	var top: float = FLOOR_Y
	for _i: int in frames:
		await get_tree().physics_frame
		if _t.state == &"tell" and _t.atk_id == &"rise_stab":
			tell_ticks += 1
		top = minf(top, _t.global_position.y)
	return {"tell": tell_ticks, "top": top, "rises": _t.rises}


func test_a_blowing_column_and_a_ledge_over_it_start_a_rise_stab_that_climbs() -> void:
	await _yard(120.0)
	var r: Dictionary = await _run(420)
	assert_int(int(r["rises"])).override_failure_message("the trooper must start a rise stab: %s" % str(r)).is_greater_equal(1)
	assert_int(int(r["tell"])).override_failure_message("a first-met tell is >= 30 ticks, got %d" % int(r["tell"])).is_greater_equal(30)
	assert_float(float(r["top"])).override_failure_message("the heat must carry it up (top y %.0f from floor %.0f)" % [float(r["top"]), FLOOR_Y]).is_less(FLOOR_Y - 70.0)


func test_a_dormant_vent_never_starts_it() -> void:
	await _yard(120.0, 0)
	var r: Dictionary = await _run(300)
	assert_int(int(r["rises"])).is_equal(0)


func test_a_hero_on_the_same_floor_never_starts_it() -> void:
	await _yard(0.0)
	var r: Dictionary = await _run(300)
	assert_int(int(r["rises"])).is_equal(0)


func test_row_off_is_run_31() -> void:
	F2Tunables.set_value(SnowEnemies.EXAM_ROW, false)
	await _yard(120.0)
	var r: Dictionary = await _run(300)
	assert_int(int(r["rises"])).is_equal(0)


## ---- the Grenadier's HEAT LOB: a blowing column between it and him turns its spit into a gout the column carries up; the ring is recomputed every tick; no column / a dormant one / row OFF: the plain spit.
var _g: WlGrenadier = null


func _lob_yard(vent_state: int, with_vent: bool = true) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(60.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var world: Node = _hero.get_parent()
	if with_vent:
		_vent = FakeVent.new()
		_vent.st = vent_state
		_vent.position = Vector2(-30.0, FLOOR_Y)
		world.add_child(_vent)
	_g = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).instantiate() as WlGrenadier
	_g.position = Vector2(-120.0, FLOOR_Y)
	world.add_child(_g)


func _watch_lobs(frames: int) -> Dictionary:
	var lobs: int = 0
	var lifted: int = 0
	var tell: int = 0
	var spits: int = 0
	var seen: Dictionary = {}
	for _i: int in frames:
		await get_tree().physics_frame
		if _g.state == &"tell" and _g.atk_id == &"heat_lob":
			tell += 1
		for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			if n is HeatLob and not seen.has(n.get_instance_id()):
				seen[n.get_instance_id()] = true
				lobs += 1
			if n is HeatLob:
				lifted = maxi(lifted, (n as HeatLob).lifted_ticks)
			if n is AcidGlob and not seen.has(n.get_instance_id()):
				seen[n.get_instance_id()] = true
				spits += 1
	return {"lobs": lobs, "lifted": lifted, "tell": tell, "spits": spits}


func test_a_blowing_column_between_turns_the_spit_into_a_lift_lob() -> void:
	await _lob_yard(2)
	var r: Dictionary = await _watch_lobs(420)
	assert_int(int(r["lobs"])).override_failure_message("a column between them: it must lob a heat gout: %s" % str(r)).is_greater_equal(1)
	assert_int(int(r["tell"])).override_failure_message("tell >= 30 ticks, got %d" % int(r["tell"])).is_greater_equal(30)
	assert_int(int(r["lifted"])).override_failure_message("the gout must cross the column and be carried: %s" % str(r)).is_greater(0)



func test_no_column_or_a_dormant_one_is_the_plain_spit() -> void:
	await _lob_yard(0)
	var r: Dictionary = await _watch_lobs(420)
	assert_int(int(r["lobs"])).is_equal(0)
	assert_int(int(r["spits"])).override_failure_message("it still spits its acid: %s" % str(r)).is_greater_equal(1)


func test_the_ring_shows_where_the_heat_will_really_put_it() -> void:
	HeatLob.last_landed_at = Vector2.INF
	await _lob_yard(2)
	var first: Vector2 = Vector2.INF
	var landed: Vector2 = Vector2.INF
	for _i: int in 480:
		await get_tree().physics_frame
		for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			var h: HeatLob = n as HeatLob
			if h == null:
				continue
			if first == Vector2.INF and h.landing != Vector2.INF:
				first = h.landing
		landed = HeatLob.last_landed_at
		if landed != Vector2.INF:
			break
	assert_bool(first != Vector2.INF).override_failure_message("the ring must be there from the throw").is_true()
	assert_bool(landed != Vector2.INF).override_failure_message("the gout must land").is_true()
	assert_float(first.distance_to(landed)).override_failure_message("the ring from the throw (%s) must be where it lands (%s)" % [str(first), str(landed)]).is_less(14.0)
	assert_float(first.x - 60.0).override_failure_message("the heat carries it past where he stood (x 60): landing x %.0f" % first.x).is_greater(40.0)


func test_heat_lob_row_off_is_run_31() -> void:
	F2Tunables.set_value(SnowEnemies.EXAM_ROW, false)
	await _lob_yard(2)
	var r: Dictionary = await _watch_lobs(300)
	assert_int(int(r["lobs"])).is_equal(0)


## ---- the Mule's SLAM VENT: the slam opens a short vent where it lands (B's HotVent built at runtime; here a stub), cracks run along the floor in its tell, the vent is gone after 90 ticks; row OFF / no vent script: Run 31.
var _m: WlMule = null


func _mule_yard() -> void:
	WlMule.vent_script_path = "res://tests/r41_e_fake_vent.gd"
	_hero = MoveKit.arena(get_tree(), Vector2(70.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var world: Node = _hero.get_parent()
	_m = (load("res://game/enemies/wasteland/mule.tscn") as PackedScene).instantiate() as WlMule
	_m.position = Vector2(0.0, FLOOR_Y)
	_m.facing = 1
	world.add_child(_m)


func _count_vents() -> int:
	var n: int = 0
	for v: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		if v.name == "SlamVent":
			n += 1
	return n


func test_the_slam_opens_a_vent_where_it_lands_and_it_closes() -> void:
	await _mule_yard()
	var opened: int = 0
	var vent_x: float = INF
	var tell_cracks: bool = false
	for _i: int in 500:
		await get_tree().physics_frame
		if _m.state == &"tell" and _m.atk_id == &"slam" and _m.has_node("MuleCracks"):
			tell_cracks = true
		if _count_vents() > 0 and opened == 0:
			opened = 1
			for v: Node in get_tree().get_nodes_in_group(&"hot_vent"):
				if v.name == "SlamVent":
					vent_x = (v as Node2D).global_position.x
		if opened == 1 and _count_vents() == 0:
			opened = 2
			break
	assert_bool(tell_cracks).override_failure_message("the cracks must run in the tell").is_true()
	assert_int(opened).override_failure_message("a vent must open at the slam and close after 90 ticks (opened=%d)" % opened).is_equal(2)
	assert_float(absf(vent_x - 60.0)).override_failure_message("the vent opens 60 px in front of it (x %.0f)" % vent_x).is_less(12.0)


func test_mule_row_off_opens_nothing() -> void:
	F2Tunables.set_value(SnowEnemies.EXAM_ROW, false)
	await _mule_yard()
	var opened: bool = false
	for _i: int in 300:
		await get_tree().physics_frame
		if _count_vents() > 0:
			opened = true
	assert_bool(opened).is_false()


## The room's LightRig reads light_color / light_energy / light_radius_px from every node in group light_sources: a gout without them was a SCRIPT ERROR every frame while it flew (found in the Wasteland probe).
func test_a_heat_lob_is_a_valid_light_source() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0.0, FLOOR_Y), "crisp", false)
	var h: HeatLob = HeatLob.spawn(get_tree(), null, Vector2(0.0, FLOOR_Y - 40.0), Vector2(1.0, -1.0), 0.16)
	await get_tree().physics_frame
	assert_bool(h.is_in_group(&"light_sources")).is_true()
	assert_bool(h.get(&"light_energy") is float).override_failure_message("light_energy must be a float").is_true()
	assert_bool(h.get(&"light_radius_px") is int).override_failure_message("light_radius_px must be an int").is_true()
	assert_bool(h.get(&"light_color") is Color).override_failure_message("light_color must be a Color").is_true()
	h.free()
