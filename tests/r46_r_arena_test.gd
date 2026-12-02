extends GdUnitTestSuite
## Run 46 lane R: Rimefang's frozen shaft (rooms/snow/boss46/arena46.gd, docs/goal46/ITER_R.md).
##   * not a box: >= 3 screens tall, three segments, the slab, the bridge and the rib stubs are collision;
##   * the API F drives: set_phase(n) -> phase_changed(n) + its rings frost in (hookable only when live), collapse(id) telegraphs >= 60 ticks then breaks
##     (its collision off, collapsed(id), its rings crack out over >= 20 ticks, its perches gone), checkpoints, windows, the auto-fire;
##   * density: from every footing and every ring of a phase, the nearest live anchor is inside the hook's range (300 px);
##   * the entrance's beat sheet is a legal Beats scene, 20-30 s, every beat >= 90 ticks, a short retry of <= 60.

const SCENE: String = "res://rooms/snow/boss46/arena46.tscn"
const HOOK_PX: float = 300.0

var _room: Arena46 = null
var _bridge_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	Bridge.playing = false
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r49_den", false)  # Run 49: this suite tests the R46 shaft and its fight (the R49 DEN row is the den's: tests/r49_f_*)
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Arena46.fresh_visit()
	Arena46.log.clear()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	HeroHud.enabled = true
	GameState.reset()
	Arena46.fresh_visit()
	Bridge.playing = _bridge_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _open() -> Arena46:
	_room = (load(SCENE) as PackedScene).instantiate() as Arena46
	_room.name = "Arena46Test"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await _wait(4)
	return _room


func _live_ids(a: Arena46) -> Array[String]:
	var out: Array[String] = []
	for id: String in a.rings.keys():
		if a.rings[id].is_in_group(&"grapple_ring"):
			out.append(id)
	out.sort()
	return out


func test_a_tall_shaft_not_a_box() -> void:
	var a: Arena46 = await _open()
	assert_float(a.rect.size.y / 360.0).is_greater_equal(3.0)
	assert_bool(a.bodies.has("floor") and a.bodies.has("bridge_mid") and a.bodies.has("rib_l")).is_true()
	assert_vector(a.checkpoint(2)).is_equal(Vector2(96, 1060))
	assert_float(a.segment_rect(1).position.y).is_equal(1236.0)
	assert_array(_live_ids(a)).is_equal(["A", "B", "C"] as Array[String])
	assert_int(a.phase).is_equal(1)


func test_phase_two_frosts_in_then_the_floor_breaks() -> void:
	var a: Arena46 = await _open()
	var got: Array[int] = []
	var broke: Array[StringName] = []
	a.phase_changed.connect(func(n: int) -> void: got.append(n))
	a.collapsed.connect(func(id: StringName) -> void: broke.append(id))
	a.set_phase(2)
	assert_array(got).is_equal([2] as Array[int])
	assert_bool(a.rings["D"].is_in_group(&"grapple_ring")).is_false()  # frosting: not hookable yet
	await _wait(int(a.d.get("frost_in_f", 24)) + 2)
	assert_bool(a.rings["D"].is_in_group(&"grapple_ring") and a.rings["H"].is_in_group(&"grapple_ring")).is_true()
	a.collapse("floor")
	await _wait(60)
	assert_array(broke).is_empty()  # still telegraphing (>= 60 ticks)
	await _wait(40)
	assert_array(broke).is_equal([&"floor"] as Array[StringName])
	var cs: CollisionShape2D = a.bodies["floor"].get_child(0) as CollisionShape2D
	assert_bool(cs.disabled).is_true()
	assert_bool(a.rings["A"].state == &"crack").is_true()  # a warning first, never a vanish
	await _wait(22)
	assert_bool(a.rings["A"].is_in_group(&"grapple_ring")).is_false()
	for p: Dictionary in a.perches(1):
		assert_bool(String(p.get("breaks", "")) == "floor").is_false()


func test_the_floor_auto_fires_if_f_never_calls_it() -> void:
	var a: Arena46 = await _open()
	a.d["collapses"]["floor"]["auto_f"] = 10
	a.set_phase(2)
	await _wait(10 + int(a.d["collapses"]["floor"]["telegraph_f"]) + 4)
	assert_bool(a.broken.has("floor")).is_true()


func test_a_death_reload_resumes_at_the_phase() -> void:
	Arena46.resume_phase = 3
	Arena46.resume_cp = 3
	Arena46._from_death = true
	var a: Arena46 = await _open()
	assert_int(a.phase).is_equal(3)
	assert_bool(a.broken.has("floor") and a.broken.has("bridge")).is_true()
	assert_bool(a.swinging).is_true()
	assert_float(a.hero.global_position.distance_to(a.checkpoint(3))).is_less(40.0)
	assert_array(_live_ids(a)).contains(["K", "M", "N", "H"])


func test_the_camera_opens_up_then_its_floor_rises_after_him_slowly() -> void:
	var a: Arena46 = await _open()
	assert_float(a.cam.room_rect.end.y).is_equal(1776.0)
	a.set_phase(2)
	await _wait(2)
	assert_float(a.cam.room_rect.position.y).is_equal(a.segment_rect(2).position.y)  # the top opens at once
	assert_float(a.cam.room_rect.end.y).is_equal(1776.0)  # the floor holds while he is still below
	a.hero.global_position = Vector2(160.0, 1058.0)
	a.hero.velocity = Vector2.ZERO
	var last: float = a.cam.room_rect.end.y
	var max_step: float = 0.0
	for _i: int in 140:
		await get_tree().physics_frame
		max_step = maxf(max_step, last - a.cam.room_rect.end.y)
		last = a.cam.room_rect.end.y
	assert_int(a.reached).is_equal(2)
	assert_float(last).is_equal(a.segment_rect(2).end.y)
	assert_float(max_step).is_less_equal(float(a.d.get("cam_step", 6)))  # never faster than his pull (11)


## The lead (09:35): a grapple pull outran the eased follow and left him at the top edge over empty shaft. The view's middle never trails his
## chest by more than base_hard_px (64): even a 650 px jump in one tick is framed within 3 ticks.
func test_a_fast_climb_never_leaves_him_at_the_edge() -> void:
	var a: Arena46 = await _open()
	a.set_phase(2)
	await _wait(4)
	a.hero.global_position = Vector2(160.0, 1058.0)
	a.hero.velocity = Vector2.ZERO
	await _wait(3)
	var chest: float = a.hero.global_position.y - 24.0
	assert_float(absf(a.cam.get_screen_center_position().y - chest)).is_less_equal(float(a.cam.base_hard_px) + 1.0)
	assert_int(a.cam.base_hard_px).is_equal(64)


func test_the_floor_break_trembles_then_drops_drawn_pieces() -> void:
	var a: Arena46 = await _open()
	a.set_phase(2)
	a.collapse("floor")
	await _wait(95)
	assert_bool(a.broken.has("floor")).is_true()
	assert_int(a.debris.pieces.size()).is_greater(2)  # the slab falls as drawn blocks, never a vanish
	var log_has_tremor: bool = a.cam.shake_log.size() > 0
	assert_bool(log_has_tremor).is_true()


func test_every_phase_keeps_an_anchor_in_hook_range() -> void:
	var a: Arena46 = await _open()
	for n: int in [1, 2, 3]:
		var anchors: Array[Vector2] = a.anchors_for_phase(n)
		var probes: Array[Vector2] = []
		for p: Dictionary in a.perches(n):
			if String(p["kind"]) in ["floor", "ledge"]:
				for x: float in [float(p["x0"]) + 8.0, (p["pos"] as Vector2).x, float(p["x1"]) - 8.0]:
					probes.append(Vector2(x, (p["pos"] as Vector2).y - 24.0))  # his chest over the footing
		probes.append_array(anchors)
		for q: Vector2 in probes:
			var best: float = INF
			for an: Vector2 in anchors:
				if an.distance_to(q) > 1.0:
					best = minf(best, an.distance_to(q))
			for id: String in a.bodies.keys():  # the hook also catches every solid and plank (grapple.gd): the nearest point of one above or beside him
				var b: StaticBody2D = a.bodies[id]
				var r: Rect2 = b.get_meta(&"rect") as Rect2
				if b.has_meta(&"broken") or (n > 1 and id == "floor") or (n > 2 and id == "bridge_mid") or r.position.y >= q.y - 4.0:
					continue
				var c: Vector2 = Vector2(clampf(q.x, r.position.x, r.end.x), clampf(q.y, r.position.y, r.end.y))
				best = minf(best, c.distance_to(q))
			assert_float(best).override_failure_message("phase %d: nothing in hook range from %s (nearest %.0f px)" % [n, str(q), best]).is_less_equal(HOOK_PX)


func test_the_entrance_sheet_is_legal_and_long_enough() -> void:
	var def: Dictionary = BeatBook.read("res://data/beats/rimefang_entrance.json")
	assert_array(Array(BeatBook.problems("rimefang_entrance", def))).is_empty()
	var steps: Array = def["steps"] as Array
	var total: int = BeatBook.length_of(steps)
	assert_int(total).is_between(1200, 1800)  # 20-30 s (GG_WANTS Q3)
	var at: int = 0
	var marks: Array[int] = []
	for v: Variant in steps:
		var s: Dictionary = v as Dictionary
		if String(s["op"]) == "wait":
			at += int(s.get("f", 0))
		elif String(s["op"]) == "mark" and String(s["name"]) != "fight":
			marks.append(at)
	marks.append(total)
	for i: int in range(1, marks.size()):
		assert_int(marks[i] - marks[i - 1]).override_failure_message("beat %d holds %d ticks" % [i, marks[i] - marks[i - 1]]).is_greater_equal(90)
	assert_int(BeatBook.length_of(def["short"] as Array)).is_less_equal(60)
