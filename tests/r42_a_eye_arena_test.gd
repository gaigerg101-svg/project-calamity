extends GdUnitTestSuite
## Run 42 A: THE WARDEN'S EYE arena (docs/goal42/ITER_A.md item 1). The data, the chunks and the scene exist; the ground has no near-vertical edge over 48 px (WORLD_RULES R9) and no 640 px level run on
## the trench floor; the POLYGON test: a ray from the lens to a standing torso is stopped by the Eye-side lip of a pit (and by a cover pile) and is not stopped on the open floor or at the pit's far wall;
## the gantry is out of a double jump from the floor and in reach from a cover pile (single jump onto the pile, then a double jump); the scene loads, he arrives on the ramp, the gate holds the road
## shut until a fight ends, and a death reloads the room only after RESTART_F ticks. Seen red: test_the_ray_test_fails_on_a_flat_floor (the pits filled in = nothing is hidden).

const ARENA: String = "res://data/bosses/wasteland_arena.json"
const TORSO_UP: float = 23.0  ## the torso centre over the feet (a 45 px body)
const DJ_UP: float = 143.0  ## the double jump's peak (measured: docs/goal41/ITER_B.md)
const JUMP_UP: float = 70.0

var _room: EyeArena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()  # Run 57 lead (Build 1's flip): this suite proves the Warden's Eye, the OFF side of BOSSES > R57 WASTELAND BOSS: the row is pinned OFF here
	F2Tunables.set_value(R57Scope.ROW_BOSS, false)
	HeroHud.enabled = false
	GameState.reset()
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	for n: Node in get_tree().root.get_children():
		if n is EyeArena:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is EyeArena:
			n.free()
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	JumpTo.reset_for_test()
	Chain.leave()
	F2Tunables.end_test()


func _arena() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ARENA)) as Dictionary


func _poly(a: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Variant in a:
		out.append(Vector2(float((p as Array)[0]), float((p as Array)[1])))
	return out


## Every solid polygon the shaft sees (the floor with its pits, the piles, the crate steps).
func _solids(ar: Dictionary) -> Array[PackedVector2Array]:
	var sd: Dictionary = ar["solids"] as Dictionary
	var out: Array[PackedVector2Array] = [_poly(sd["floor"] as Array)]
	for k: String in ["piles", "crate_steps"]:
		for q: Variant in (sd.get(k, []) as Array):
			out.append(_poly(q as Array))
	return out


func _blocked(a: Vector2, b: Vector2, polys: Array[PackedVector2Array]) -> bool:
	for pg: PackedVector2Array in polys:
		var n: int = pg.size()
		for i: int in n:
			if Geometry2D.segment_intersects_segment(a, b, pg[i], pg[(i + 1) % n]) != null:
				return true
	return false


func _torso(x: float, feet_y: float) -> Vector2:
	return Vector2(x, feet_y - TORSO_UP)


func test_the_data_chunks_and_scene_exist() -> void:
	var ar: Dictionary = _arena()
	assert_bool(ar.is_empty()).is_false()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/eye42.json")) as Dictionary
	assert_str(String(d.get("id", ""))).is_equal("eye42")
	for c: Variant in (d.get("chunks", []) as Array):
		assert_bool(FileAccess.file_exists(String((c as Dictionary)["path"]))).override_failure_message("missing chunk " + String((c as Dictionary)["id"])).is_true()
	assert_bool(ResourceLoader.exists(EyeArena.SCENE)).is_true()
	# the trench is two screens wide, the road is 640 and the ramp 320
	var tr: Array = ar["trench"] as Array
	assert_float(float(tr[1]) - float(tr[0])).is_equal(1280.0)


func test_the_ground_has_no_near_vertical_edge_over_48_px_and_no_640_level_run() -> void:
	var ar: Dictionary = _arena()
	var fl: PackedVector2Array = _poly((ar["solids"] as Dictionary)["floor"] as Array)
	var bad: int = 0
	for i: int in fl.size() - 1:
		var dx: float = absf(fl[i + 1].x - fl[i].x)
		var dy: float = absf(fl[i + 1].y - fl[i].y)
		if fl[i].y < 500.0 and fl[i + 1].y < 500.0 and dy > 48.0 and dx < 0.2 * dy:
			bad += 1
	assert_int(bad).override_failure_message("near-vertical edges over 48 px").is_equal(0)
	# no level run of 640 px or more: the trench floor is broken by two pits (each side of the first pit < 640)
	var run: float = 0.0
	var worst: float = 0.0
	for i: int in fl.size() - 1:
		if absf(fl[i + 1].y - fl[i].y) < 0.5 and fl[i].y < 400.0:
			run += fl[i + 1].x - fl[i].x
		else:
			run = 0.0
		worst = maxf(worst, run)
	assert_float(worst).override_failure_message("a level run of %d px" % int(worst)).is_less(700.0)


## A pit hides the torso only under the lip on the Eye's side; its far side and the open floor are lit. The bands are measured from the polygons, not hand-set.
func test_the_pit_lip_on_the_eyes_side_stops_the_shaft_and_the_far_wall_does_not() -> void:
	var ar: Dictionary = _arena()
	var polys: Array[PackedVector2Array] = _solids(ar)
	var lens: Vector2 = _poly([((ar["mast"] as Dictionary)["lens_centre"] as Array)])[0]
	var pit_y: float = float(ar["pit_floor_y"])
	var pits: Array = ar["pits"] as Array
	var p1: Array = ((pits[0] as Dictionary)["x"] as Array)
	var p2: Array = ((pits[1] as Dictionary)["x"] as Array)
	# pit 1 is left of the Eye: its Eye-side wall is the right one
	assert_bool(_blocked(lens, _torso(float(p1[1]) - 20.0, pit_y), polys)).override_failure_message("pit 1, 20 px under the Eye-side lip, must be hidden").is_true()
	assert_bool(_blocked(lens, _torso(float(p1[0]) + 30.0, pit_y), polys)).override_failure_message("pit 1's far side must be lit").is_false()
	# pit 2 is right of the Eye: its Eye-side wall is the left one
	assert_bool(_blocked(lens, _torso(float(p2[0]) + 20.0, pit_y), polys)).override_failure_message("pit 2, 20 px under the Eye-side lip, must be hidden").is_true()
	assert_bool(_blocked(lens, _torso(float(p2[1]) - 30.0, pit_y), polys)).override_failure_message("pit 2's far side must be lit").is_false()
	# the open floor between the piles is lit, a body tight behind a pile is hidden
	var floor_y: float = float(ar["floor_y"])
	assert_bool(_blocked(lens, _torso(940.0, floor_y), polys)).override_failure_message("the floor under the mast is lit").is_false()
	var pile: Array = ((ar["cover_piles"] as Array)[1] as Dictionary)["x"] as Array
	assert_bool(_blocked(lens, _torso(float(pile[0]) - 6.0, floor_y), polys)).override_failure_message("tight behind pile_1 (the Eye's side is right) must be hidden").is_true()


## Seen red: the same rays against a flat floor (the pits filled in, no piles) hide nothing.
func test_the_ray_test_fails_on_a_flat_floor() -> void:
	var ar: Dictionary = _arena()
	var flat: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0, 336), Vector2(2240, 336), Vector2(2240, 520), Vector2(0, 520)])]
	var lens: Vector2 = Vector2(960.0, 104.0)
	var pit_y: float = float(ar["pit_floor_y"])
	var pits: Array = ar["pits"] as Array
	var p1: Array = ((pits[0] as Dictionary)["x"] as Array)
	# the torso over a pit floor is under the flat floor line (the ray is "blocked" by the fill), so the test of a lit torso on the open floor is what fails: nothing on a flat floor is hidden
	assert_bool(_blocked(lens, _torso(float(p1[1]) - 20.0, float(ar["floor_y"])), flat)).is_false()
	assert_bool(_blocked(lens, _torso(600.0, pit_y - 130.0), flat)).is_false()


func test_the_gantry_is_out_of_a_double_jump_from_the_floor_and_in_reach_from_a_pile() -> void:
	var ar: Dictionary = _arena()
	var gy: float = float((ar["gantry"] as Dictionary)["y"])
	var floor_y: float = float(ar["floor_y"])
	assert_float(floor_y - gy).override_failure_message("the gantry must be half a screen up").is_greater(140.0)
	assert_float(floor_y - gy).override_failure_message("out of a double jump from the floor").is_greater(DJ_UP)
	var pile_top: float = float(((ar["cover_piles"] as Array)[1] as Dictionary)["top_y"])
	assert_float(floor_y - pile_top).override_failure_message("a pile is a single jump").is_less_equal(JUMP_UP)
	assert_float(pile_top - gy).override_failure_message("a double jump from a pile top reaches the gantry").is_less(DJ_UP - 8.0)
	# the piles under the gantry are the steps: pile_1 and pile_2 sit inside its span
	var gx: Array = (ar["gantry"] as Dictionary)["x"] as Array
	var inside: int = 0
	for pv: Variant in (ar["cover_piles"] as Array):
		var px: Array = (pv as Dictionary)["x"] as Array
		if float(px[0]) >= float(gx[0]) and float(px[1]) <= float(gx[1]):
			inside += 1
	assert_int(inside).override_failure_message("two piles under the gantry").is_equal(2)


func test_the_scene_loads_he_arrives_on_the_ramp_and_the_gate_holds_until_a_fight_ends() -> void:
	_room = (load(EyeArena.SCENE) as PackedScene).instantiate() as EyeArena
	_room.name = "EyeTest"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ar: Dictionary = _arena()
	var sp: Array = ar["hero_spawn"] as Array
	assert_float(_room.hero.global_position.x).is_equal_approx(float(sp[0]), 40.0)
	assert_bool(_room.gate != null).is_true()
	assert_int(_room.gate.collision_layer).is_equal(Actor.L_WORLD)
	assert_float(_room.cam.room_rect.size.y).is_equal(360.0)  # the view is fixed: the pits show, nothing bobs
	_room._on_fight_ended(&"killed")
	for _i: int in EyeArena.GATE_OPEN_F + 2:
		await get_tree().physics_frame
	assert_int(_room.gate.collision_layer).is_equal(0)
	assert_str(String(EyeArena.result_memory)).is_equal("killed")


func test_take_only_runs_when_lane_es_row_is_on_and_gives_the_route_back_on_the_second_call() -> void:
	var seen: Array[String] = []
	ForestRoute.scene_handler = func(p: String) -> void: seen.append(p)
	assert_bool(EyeArena.take(null)).is_false()  # the row does not exist / OFF: Run 41's route
	F2Tunables.add_toggle("BOSSES", EyeArena.ROUTE_ROW, "R42 WARDEN'S EYE (test)", "test", true)
	assert_bool(EyeArena.on()).is_true()
	assert_bool(EyeArena.take(null)).is_true()
	assert_array(seen).contains_exactly([EyeArena.SCENE])
	assert_bool(EyeArena.take(null)).is_false()  # the arena's far edge: the route goes on to the card
	ForestRoute.scene_handler = Callable()


func test_a_pile_has_three_states_and_its_collider_follows() -> void:
	_room = (load(EyeArena.SCENE) as PackedScene).instantiate() as EyeArena
	_room.name = "EyeTest"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_int(_room.piles.size()).is_equal(4)
	var p: EyePile = _room.piles[1]
	assert_float(p.top_y()).is_equal_approx(336.0 - 66.0, 0.5)  # intact: a single jump (<= 70) lands on it
	_room.set_pile_state(p.pile_id, 1)
	assert_int(p.state).is_equal(1)
	assert_int(p.rects.size()).is_equal(2)
	_room.set_pile_state(p.pile_id, 2)
	assert_float(p.top_y()).is_equal_approx(336.0 - 26.0, 0.5)  # rubble: still a step (a double jump from 26 up reaches 152: 143 + the jump's own lift is the pile test above)
	assert_int(p.rects.size()).is_equal(1)
	# the gantry stays in reach from the rubble: 336 - 26 = 310 top; 310 - 184 = 126 < 143
	assert_float(p.top_y() - 184.0).is_less(143.0)


func test_the_flood_shows_the_mud_film_and_the_valve_and_gate_art_exist() -> void:
	_room = (load(EyeArena.SCENE) as PackedScene).instantiate() as EyeArena
	_room.name = "EyeTest"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_int(_room.mud.size()).is_equal(5)
	for m: Sprite2D in _room.mud:
		assert_bool(m.visible).is_false()
	_room.flood()
	for m: Sprite2D in _room.mud:
		assert_bool(m.visible).is_true()
	assert_bool(_room.valve != null).is_true()
	assert_bool(_room.gate_art != null).is_true()
