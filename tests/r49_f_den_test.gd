extends GdUnitTestSuite
## Run 49 lane F, the den's fight (lane A's Arena49 is stubbed here: the same duck-typed API): the pillar perch (never an edge, never a footing, two faces to cling to), the wall
## reach of the den (a launch crosses toward the hero by at most 1000 px), the camera rule (a view, a far test, an edge mark), the lateral break (roar, the collapse it asks for, wait,
## leap, wait for the hero), the flame (a burning strip, once) and the ball (crimson hops, gold only in the last hop's last 12 ticks, a parry sends it back and opens the ride).

var boss: RimefangR46 = null
var arena: DenArena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)
	RimefangR46.seen.clear()


func after_test() -> void:
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	if arena != null and is_instance_valid(arena):
		arena.free()
	arena = null
	RimefangR46._den_active = false
	RimefangR46.seen.clear()
	F2Tunables.end_test()


func _den(phase_n: int = 1) -> RimefangR46:
	if boss != null and is_instance_valid(boss):
		boss.free()
	if arena != null and is_instance_valid(arena):
		arena.free()
	arena = DenArena.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	if phase_n != 1:
		boss.phase = phase_n
		boss.geo.load_phase(phase_n)
		boss._apply_geo()
	return boss


func test_a_pillar_is_never_an_edge_never_a_footing_and_has_two_faces() -> void:
	var b: RimefangR46 = _den()
	assert_int(b.geo.pillars.size()).is_equal(1)
	for f: Dictionary in b.geo.footings:
		assert_bool(f["kind"] != &"pillar").is_true()
	assert_float(b.geo.x_min()).override_failure_message("the edge is the wall, not the pillar").is_equal(32.0)
	assert_float(b.geo.x_max()).is_equal(1248.0)
	var faces: Array[Dictionary] = b.geo.faces()
	assert_int(faces.size()).override_failure_message("2 walls + 2 pillar faces").is_equal(4)
	var xs: Array[float] = []
	for f: Dictionary in faces:
		xs.append((f["pos"] as Vector2).x)
	assert_bool(xs.has(144.0) and xs.has(208.0)).is_true()
	# the faces are walls to cling to: the pillar's left face has the wall on his RIGHT
	for f: Dictionary in faces:
		if (f["pos"] as Vector2).x == 144.0:
			assert_bool(f["kind"] == &"wall_r").is_true()
		if (f["pos"] as Vector2).x == 208.0:
			assert_bool(f["kind"] == &"wall_l").is_true()


func test_the_den_wall_reach_a_launch_crosses_toward_the_hero_by_at_most_1000_px() -> void:
	var b: RimefangR46 = _den(2)
	var g: R46Geo = b.geo
	var lt: Dictionary = g.launch_target(1776.0, 1500.0)  # from the east pillar's east face toward the hero
	assert_bool(lt.is_empty() or absf((lt["pos"] as Vector2).x - 1776.0) <= 1000.0).is_true()
	assert_bool(lt.is_empty() or absf((lt["pos"] as Vector2).x - 1776.0) >= R46Geo.LAUNCH_MIN_PX).is_true()
	# a wall launch is not offered when nothing is in range: the selector's ctx says so
	g.aim_x = 100.0
	var far: Dictionary = g.wall_far(32.0)
	assert_bool(far.is_empty() or absf((far["pos"] as Vector2).x - 32.0) <= 1000.0).override_failure_message("the den's wall_far never crosses the whole room").is_true()
	# the shaft's rule is untouched: wall_far is the farthest wall
	var shaft: R46Geo = R46Geo.new()
	shaft.walls = [{"pos": Vector2(32, 500), "kind": &"wall_l"}, {"pos": Vector2(736, 500), "kind": &"wall_r"}]
	assert_float((shaft.wall_far(100.0)["pos"] as Vector2).x).is_equal(736.0)


func test_the_camera_rule_a_view_a_far_test_and_an_edge_mark() -> void:
	var b: RimefangR46 = _den()
	var v: Rect2 = b.cam_view()
	assert_vector(v.size).is_equal(Vector2(640, 360))
	assert_vector(v.get_center()).is_equal(Vector2(300, 900))
	b._pos = Vector2(1100, 1000)
	b.hero = null
	assert_bool(b._den_far()).override_failure_message("no hero, nothing is far").is_false()
	var cr: Dictionary = b.den_cfg().get("camera", {}) as Dictionary
	assert_float(float(cr.get("near_px", 0))).is_equal(300.0)
	# an edge mark while he tells off the view: crimson rects at the view's edge toward him
	b._rects.clear()
	b.r49_edge_mark()
	assert_bool(b._rects.size() >= 2).override_failure_message("a tell 800 px from the view's centre marks the edge").is_true()
	for r: Dictionary in b._rects:
		assert_bool(v.grow(8.0).encloses(r["r"] as Rect2)).override_failure_message("the mark sits inside the view: %s" % str(r["r"])).is_true()
	b._pos = Vector2(300, 1000)  # in view: no mark
	b._rects.clear()
	b.r49_edge_mark()
	assert_int(b._rects.size()).is_equal(0)


func test_the_lateral_break_roars_calls_the_collapse_waits_then_leaps_to_the_new_wing() -> void:
	var b: RimefangR46 = _den(1)
	b._pos = Vector2(600, 1000)
	b.foot = b.geo.footing_at(600.0, 1000.0)
	b.begin_break()  # phase 1 -> 2: set_phase(2) on the arena, the footings are read again
	assert_int(b.phase).is_equal(2)
	assert_str(b._den_cid).is_equal("gate")
	assert_bool(arena.calls.has("set_phase:2")).is_true()
	var done: bool = false
	var t: int = 0
	while t < 900 and not done:
		t += 1
		done = b.break_tick(t)
		if t == 11:
			assert_bool(arena.calls.has("collapse:gate")).override_failure_message("not yet: the roar's 12th tick calls it").is_false()
		if t == 12:
			assert_bool(arena.calls.has("collapse:gate")).override_failure_message("the 12th tick of the roar calls the gate's collapse").is_true()
		if t == 200:
			assert_bool(absf(b._pos.x - 600.0) < 8.0).override_failure_message("he waits at the gate while it is still closed, x=%.0f" % b._pos.x).is_true()
			arena.collapse_done(&"gate")  # the arena's collapsed(id) signal: the east wing is open
			assert_bool(b._den_broke).is_true()
	assert_bool(done).override_failure_message("the break ends (the hero never comes: the calm runs out)").is_true()
	assert_bool(absf(b._pos.x - 1620.0) < 8.0).override_failure_message("he ends in the east wing at the new spawn, x=%.0f" % b._pos.x).is_true()
	assert_int(arena.calls.count("collapse:gate")).override_failure_message("the collapse is asked once").is_equal(1)
	assert_float(b.stand_y()).is_equal(1000.0)


func test_the_break_leap_lands_near_the_hero_inside_the_new_wing_and_off_the_falling_floor() -> void:
	var b: RimefangR46 = _den(1)
	b.begin_break()  # phase 1 -> 2: the east wing opens (the segment grows from 1280 to 1920)
	var near: Vector2 = b._den_break_to(900.0)
	assert_float(near.x).override_failure_message("340 px past a hero at 900, inside the wing (>= 1320), got %.0f" % near.x).is_equal(1320.0)  # 1240 clamps up to the wing's near edge
	assert_float(b._den_break_to(1500.0).x).override_failure_message("never past the wing's spawn").is_equal(1620.0)
	# the crown: no wing opens; he leaps to the footing that SURVIVES the collapse nearest the hero (floor_c and floor_cx fall), 340 px from him
	b = _den(3)
	b._den_cid = "crown"
	var safe_w: Vector2 = b._den_safe_spot(500.0)
	var safe_e: Vector2 = b._den_safe_spot(1700.0)
	assert_bool(safe_w.x >= 62.0 and safe_w.x <= 610.0).override_failure_message("a hero on the west floor: he stays on the west floor, got %.0f" % safe_w.x).is_true()
	assert_bool(safe_e.x >= 1310.0 and safe_e.x <= 1858.0).override_failure_message("a hero on the east floor: the east floor, got %.0f" % safe_e.x).is_true()
	assert_bool(safe_w.x < 640.0 or safe_w.x > 1280.0).override_failure_message("never on the piece that falls (640-1280)").is_true()


func test_the_flame_leaves_one_burning_strip_where_it_lands() -> void:
	var b: RimefangR46 = _den(2)
	b._pos = Vector2(900, 1000)
	var r: Dictionary = (RimefangR46.r46_data()["moves"] as Dictionary)["flame_pounce"] as Dictionary
	assert_bool(bool(r.get("flame", false)) and int(r.get("strike_f", 99)) < 16).override_failure_message("the flame pounce is a faster pounce").is_true()
	var cur: Dictionary = {"id": &"flame_pounce", "row": r, "from": Vector2(500, 960)}
	var n0: int = b._hazards_root.get_child_count()
	R49Moves.flame_land(b, cur, r)
	R49Moves.flame_land(b, cur, r)
	assert_int(b._hazards_root.get_child_count() - n0).override_failure_message("one strip, however often it is asked").is_equal(1)
	var fire: RimefangHazards.FirePatch = b._hazards_root.get_child(b._hazards_root.get_child_count() - 1) as RimefangHazards.FirePatch
	assert_bool(fire != null).is_true()
	assert_float(fire.w).is_between(60.0, 230.0)
	assert_int(fire.life).is_equal(int(r.get("trail_f", 100)))
	assert_bool(fire.x0 + fire.w <= 901.0 and fire.x0 >= 600.0).override_failure_message("the strip lies back toward where he came from (x0 %.0f w %.0f)" % [fire.x0, fire.w]).is_true()


func _ball(teach: bool, phase_n: int = 2) -> Dictionary:
	var b: RimefangR46 = _den(phase_n)
	b._pos = Vector2(400, 1000)
	b.foot = b.geo.footing_at(400.0, 1000.0)
	var r: Dictionary = (RimefangR46.r46_data()["moves"] as Dictionary)["bounce_ball"] as Dictionary
	var cur: Dictionary = {"id": &"bounce_ball", "row": r, "sight": 0 if teach else 3}
	R49Moves.ball_strike_begin(b, cur)
	return cur


func test_the_ball_is_crimson_and_gold_only_in_the_last_hops_last_ticks() -> void:
	var cur: Dictionary = _ball(false)
	var r: Dictionary = cur["row"] as Dictionary
	var s: Dictionary = cur["ball"] as Dictionary
	assert_bool(not bool(s["teach"]) and int(s["hops"]) >= 3).is_true()
	var gold_ticks: Array[int] = []
	var t: int = 0
	var done: bool = false
	while t < 1200 and not done:
		t += 1
		done = R49Moves.ball_strike_tick(boss, cur, r)
		if bool(s.get("in_window", false)):
			gold_ticks.append(t)
	assert_bool(done).is_true()
	var w: int = int(s["gold_w"])
	assert_int(gold_ticks.size()).override_failure_message("gold for exactly the window, got %d ticks" % gold_ticks.size()).is_equal(w)
	assert_int(w).is_between(8, 12)
	var hop_f: int = int(s["hop_f"])
	var last_hop_end: int = hop_f * int(s["hops"])
	assert_int(gold_ticks[gold_ticks.size() - 1]).override_failure_message("the window ends where the last hop lands").is_equal(last_hop_end)
	assert_int(gold_ticks[0]).is_equal(last_hop_end - w + 1)
	assert_float(boss._pos.y).override_failure_message("he lands on the floor").is_equal(1000.0)


func test_the_first_ball_is_the_teaching_one_slower_two_hops_gold_early() -> void:
	var cur: Dictionary = _ball(true)
	var s: Dictionary = cur["ball"] as Dictionary
	var norm: Dictionary = _ball(false)["ball"] as Dictionary
	assert_bool(bool(s["teach"])).is_true()
	assert_int(int(s["hops"])).is_equal(2)
	assert_int(int(s["gold_hop"])).override_failure_message("its first hop is the gold one").is_equal(0)
	assert_float(float(s["spd"])).is_less(float(norm["spd"]))
	assert_int(int(s["hop_f"])).is_greater(int(norm["hop_f"]))


func test_a_parry_in_the_window_sends_it_back_and_opens_the_ride_and_one_outside_does_nothing() -> void:
	var cur: Dictionary = _ball(false)
	var r: Dictionary = cur["row"] as Dictionary
	var s: Dictionary = cur["ball"] as Dictionary
	var hp0: int = boss.health.hp
	# a parried flag outside the window is ignored (gold shows only in the window)
	for _i: int in 10:
		boss.parried = true
		R49Moves.ball_strike_tick(boss, cur, r)
	assert_int(int(s["back_t"])).override_failure_message("a parry outside the window is not a parry").is_equal(-1)
	boss.parried = false
	var guard: int = 0
	while not bool(s.get("in_window", false)) and guard < 1000:
		guard += 1
		R49Moves.ball_strike_tick(boss, cur, r)
	assert_bool(bool(s.get("in_window", false))).is_true()
	boss.parried = true
	R49Moves.ball_strike_tick(boss, cur, r)
	assert_int(int(s["back_t"])).override_failure_message("the parry sends it back").is_equal(0)
	assert_bool(boss.pending_open).override_failure_message("and the stagger (the ride) opens").is_true()
	assert_bool(boss.health.hp < hp0).override_failure_message("the parry damage lands").is_true()
	var n: int = 0
	var done: bool = false
	while not done and n < 40:
		n += 1
		done = R49Moves.ball_strike_tick(boss, cur, r)
	assert_int(n).override_failure_message("12 ticks back along an arc").is_equal(12)
	assert_float(boss._pos.y).is_equal(1000.0)


func test_the_gold_window_shrinks_on_a_spammed_parry_to_8_and_no_further() -> void:
	var b: RimefangR46 = _den(2)
	var r: Dictionary = (RimefangR46.r46_data()["moves"] as Dictionary)["bounce_ball"] as Dictionary
	b.tick = 1000
	assert_int(R49Moves.gold_window_f(b, r)).is_equal(12)
	b._parry_ticks = [990]
	assert_int(R49Moves.gold_window_f(b, r)).override_failure_message("one press is a parry, not spam").is_equal(12)
	b._parry_ticks = [900, 960, 990]
	assert_int(R49Moves.gold_window_f(b, r)).is_equal(8)
	b._parry_ticks = [900, 940, 960, 980, 990]
	assert_int(R49Moves.gold_window_f(b, r)).override_failure_message("never under 8").is_equal(8)
	b._parry_ticks = [100, 200, 300]
	assert_int(R49Moves.gold_window_f(b, r)).override_failure_message("old presses are forgotten").is_equal(12)


func test_the_ball_centre_follows_the_clip_set_in_use() -> void:
	var r: Dictionary = (RimefangR46.r49_data()["moves"] as Dictionary)["bounce_ball"] as Dictionary
	F2Tunables.register_r49()
	F2Tunables.set_value(&"r49_rig_anim", false)
	assert_float(R49Moves.centre_f(r)).override_failure_message("Run 46's roll: the ball's middle 42 px over its feet line").is_equal(42.0)
	F2Tunables.set_value(&"r49_rig_anim", true)
	assert_float(R49Moves.centre_f(r)).override_failure_message("lane R's rig roll (center_above_ground 53)").is_equal(53.0)


func test_the_anti_hug_back_leap_needs_room_a_pillar_top_gets_the_claws() -> void:
	var b: RimefangR46 = _den(1)
	b._hug_f = 60
	b.foot = {"pos": Vector2(336, 1000), "kind": &"floor", "x0": 32.0, "x1": 1248.0}
	assert_str(String(b._camp_force())).override_failure_message("a wide floor: a hugged boss hops away (the back leap) as in Run 46").is_equal("hug")
	b.foot = {"pos": Vector2(176, 560), "kind": &"ledge", "x0": 144.0, "x1": 208.0}
	assert_str(String(b._camp_force())).override_failure_message("a 64 px pillar top has no room to hop: no hug rule (the claws answer), it looped 40 times in 45 s").is_equal("")


func test_the_den_table_keeps_every_tell_above_the_floors_and_the_new_moves_are_in() -> void:
	var t: Dictionary = RimefangR46.r49_data()
	var moves: Dictionary = t["moves"] as Dictionary
	assert_bool(moves.has("flame_pounce") and moves.has("bounce_ball")).is_true()
	assert_int(R49Utility.refused_moves(moves, (t["den"] as Dictionary)["floors"] as Dictionary).size()).override_failure_message("no den move shows a tell under 30 first / 14 learned").is_equal(0)
	var rw: Array = (moves["tumble_roll"] as Dictionary)["weight"] as Array
	assert_bool(float(rw[0]) == 0.0 and float(rw[1]) == 0.0 and float(rw[2]) == 0.0).override_failure_message("the old crimson-only roll is replaced by the ball in the den").is_true()
	var bb: Dictionary = moves["bounce_ball"] as Dictionary
	assert_bool(int(bb["gold_f"]) <= 12 and int(bb["gold_min_f"]) >= 8).is_true()
	assert_bool(int(((moves["flame_pounce"] as Dictionary)["tell"] as Array)[0]) >= 30).is_true()


class DenArena:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null
	var calls: Array[String] = []

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(300, 900)
		add_child(cam)
		cam.make_current()

	func is_den() -> bool:
		return true

	func collapse_done(id: StringName) -> void:
		collapsed.emit(id)

	func set_phase(n: int) -> void:
		calls.append("set_phase:%d" % n)

	func collapse(id: String) -> void:
		calls.append("collapse:" + id)

	func segment_rect(n: int) -> Rect2:
		return Rect2(0, 0, 1280 if n == 1 else 1920, 1080)

	func boss_spawn(n: int) -> Vector2:
		return Vector2(1100, 1000) if n == 1 else Vector2(1620, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	func perches(n: int) -> Array:
		if n == 3:
			return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 640}, {"pos": [944, 1000], "kind": "floor", "x0": 640, "x1": 1248, "breaks": "crown"},
				{"pos": [1264, 1000], "kind": "floor", "x0": 1248, "x1": 1280, "breaks": "crown"}, {"pos": [1584, 1000], "kind": "floor", "x0": 1280, "x1": 1888},
				{"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000}, {"pos": [1888, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]
		var out: Array = [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248 if n == 1 else 1888}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248 if n == 1 else 1888, 512], "kind": "wall_r", "y0": 24, "y1": 1000},
			{"pos": [176, 780], "kind": "pillar", "id": "pillar_w", "x0": 144, "x1": 208, "y0": 560, "y1": 1000}]
		return out
