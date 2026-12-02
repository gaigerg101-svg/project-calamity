extends GdUnitTestSuite
## Run 42 A: the Wasteland's ARRIVALS (docs/goal42/ITER_A.md T2 and T3). F2 WORLD > R42 ARRIVALS is OFF by default and OFF = Run 41's place (the far edge at x 15360, no extra layers, no grade);
## ON: the first Wasteland screen starts in the Rib Gate's cold dusk (blue above red in the grade) and warms to white by x 1800, a night approach of two more screens lies past the old far edge (the grade
## darkens, the far edge moves to 16640), the ARRIVALS-only layers (the rib's fallen tip, the approach's mid and near pieces) exist and are built only when ON, the ground under the new screens is
## continuous and level enough (no jump), Flare Kite spawns for lane E sit on a floor and not on a chunk cut. The grade audit is seen to fail on a warm start (test_the_grade_audit_fails_on_a_warm_start).

const DATA: String = "res://rooms/wasteland/place41.json"
var _room: WastelandRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	WastelandRoom.entry = Vector2.INF
	WastelandRoom.register_f2()
	for n: Node in get_tree().root.get_children():
		if n is WastelandRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is WastelandRoom:
			n.free()
	WastelandRoom.entry = Vector2.INF
	JumpTo.reset_for_test()
	Chain.leave()
	F2Tunables.end_test()


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary


## A grade table starts cold (blue over red), warms to white and (for the approach) darkens: [[x, r, g, b], ...].
func _grade_ok(keys: Array) -> bool:
	if keys.size() < 3:
		return false
	var first: Array = keys[0] as Array
	if not (float(first[3]) > float(first[1]) + 0.2):
		return false  # not cold at the start
	var last: Array = keys[keys.size() - 1] as Array
	if not (float(last[1]) < 0.8 and float(last[2]) < 0.8 and float(last[3]) < 0.95):
		return false  # not darker at the end
	var prev: float = -1.0
	for k: Variant in keys:
		if float((k as Array)[0]) <= prev:
			return false
		prev = float((k as Array)[0])
	return true


func test_the_row_is_on_by_default_the_t1_row_is_on_since_run_43_and_the_place_keeps_its_old_far_edge() -> void:
	assert_bool(WastelandRoom.arrivals_on()).is_true()  # T2 + T3 go ON with the Wasteland (the lead 12:25)
	assert_bool(WastelandRoom.t1_on()).is_true()  # Run 43 (the lead): T1 redone with drawn art, ON
	F2Tunables.set_value(WastelandRoom.T1_ROW, false)  # the OFF side stays a tested system: Run 42's warm dusk with the village
	assert_bool(WastelandRoom.t1_on()).is_false()
	F2Tunables.set_value(WastelandRoom.T1_ROW, true)
	assert_bool(WastelandRoom.assets_on()).is_true()
	F2Tunables.set_value(WastelandRoom.GRADE_ROW, false)
	assert_bool(WastelandRoom.arrivals_on()).is_false()
	var d: Dictionary = _data()
	assert_int(int(d["exit_off"])).is_equal(15360)
	assert_int(int(d["room_w"])).is_equal(16640)


func test_the_grade_runs_cold_to_white_to_night() -> void:
	var d: Dictionary = _data()
	assert_bool(_grade_ok(d["grade"] as Array)).is_true()
	var keys: Array = d["grade"] as Array
	var white_from: float = 0.0
	for k: Variant in keys:
		var a: Array = k as Array
		if float(a[1]) >= 0.999 and float(a[2]) >= 0.999 and float(a[3]) >= 0.999 and white_from == 0.0:
			white_from = float(a[0])
	assert_float(white_from).is_between(1200.0, 2400.0)  # white well before W1's sump, and not after it


func test_the_grade_audit_fails_on_a_warm_start() -> void:
	assert_bool(_grade_ok([[0, 1.0, 0.9, 0.8], [1000, 1.0, 1.0, 1.0], [2000, 0.5, 0.5, 0.7]])).is_false()
	assert_bool(_grade_ok([[0, 0.8, 0.9, 1.15], [1000, 1.0, 1.0, 1.0]])).is_false()  # no night at the end
	assert_bool(_grade_ok([[0, 0.8, 0.9, 1.15], [1000, 1.0, 1.0, 1.0], [900, 0.5, 0.5, 0.7]])).is_false()  # keys out of order


func test_the_arrive_layers_exist_and_are_only_built_when_the_row_is_on() -> void:
	var d: Dictionary = _data()
	var arrive: Array[String] = []
	for lv: Variant in (d["layers"] as Array):
		var ld: Dictionary = lv as Dictionary
		if bool(ld.get("arrive", false)):
			arrive.append(String(ld["id"]))
			assert_bool(ResourceLoader.exists(String(ld["path"]))).override_failure_message("missing " + String(ld["path"])).is_true()
	assert_array(arrive).contains_exactly_in_any_order(["mid_1", "near_1", "arr_ribtip"])
	# OFF: the room has no arrive layer sprite
	F2Tunables.set_value(WastelandRoom.GRADE_ROW, false)
	_room = (load(WastelandRoom.PLACE_SCENE) as PackedScene).instantiate() as WastelandRoom
	_room.name = "ArriveOff"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_float(_room.exit_x).is_equal(15360.0)
	assert_bool(_room.find_child("arr_ribtip", true, false) == null).is_true()
	_room.free()
	_room = null
	# ON: the sprites exist and the far edge moves
	F2Tunables.set_value(WastelandRoom.GRADE_ROW, true)
	_room = (load(WastelandRoom.PLACE_SCENE) as PackedScene).instantiate() as WastelandRoom
	_room.name = "ArriveOn"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_float(_room.exit_x).is_equal(16640.0)
	assert_bool(_room.find_child("arr_ribtip", true, false) != null).is_true()
	assert_bool(_room.find_child("mid_1", true, false) != null).is_true()
	# the grade at the start is cold, and the room's far edge hands over (to the card route, or the arena with lane E's row ON)
	_room._grade(0.0)
	assert_float(_room.grade_now.b).is_greater(_room.grade_now.r)
	_room._grade(2000.0)
	assert_bool(_room.grade_now.is_equal_approx(Color.WHITE)).is_true()


func test_the_approach_ground_is_continuous_and_level_enough() -> void:
	var d: Dictionary = _data()
	var line: Array = []
	for pl: Variant in (d["ground"] as Array):
		for pt: Variant in (pl as Array):
			if float((pt as Array)[0]) >= 15200.0 and float((pt as Array)[1]) < 400.0:
				line.append(pt)
	assert_int(line.size()).is_greater(4)
	var last: Array = line[line.size() - 1] as Array
	assert_float(float(last[0])).is_between(16638.0, 16644.0)  # the shaper keeps x strictly increasing: the last point may be 16641
	assert_float(float(last[1])).is_between(230.0, 290.0)
	for i: int in line.size() - 1:
		var a: Array = line[i] as Array
		var b: Array = line[i + 1] as Array
		assert_float(absf(float(b[1]) - float(a[1]))).override_failure_message("a step in the approach at x %d" % int(float(a[0]))).is_less(30.0)


func test_lane_es_kites_stand_on_a_floor_and_off_the_chunk_cuts() -> void:
	var d: Dictionary = _data()
	var found: Dictionary = {}
	for it: Variant in (d["items"] as Array):
		var id: Dictionary = it as Dictionary
		if String(id.get("kind", "")) == "kite":
			found[String(id["id"])] = id
			var cut: float = roundf(float(id["x"]) / 640.0) * 640.0
			assert_bool(absf(float(id["x"]) - cut) > 40.0).override_failure_message("kite %s sits on a chunk cut" % String(id["id"])).is_true()
	assert_bool(found.has("w3_kite")).is_true()
	assert_bool(found.has("w4_kite")).is_true()
	assert_bool(found.has("w5_kite")).override_failure_message("the approach has one kite to look up at").is_true()
	assert_float(float((found["w3_kite"] as Dictionary)["y"])).is_equal(430.0)  # the ditch floor under its vent
	assert_float(float((found["w4_kite"] as Dictionary)["y"])).is_equal(330.0)  # the duckboards before the Mule's room


func test_the_approach_has_a_lamp_then_a_kite() -> void:
	var d: Dictionary = _data()
	var lamp_x: float = -1.0
	var kite_x: float = -1.0
	for it: Variant in (d["items"] as Array):
		var id: Dictionary = it as Dictionary
		if String(id.get("id", "")) == "w5_rest":
			lamp_x = float(id["x"])
		if String(id.get("id", "")) == "w5_kite":
			kite_x = float(id["x"])
	assert_float(lamp_x).is_greater(15360.0)
	assert_float(kite_x).is_greater(lamp_x + 200.0)  # a rest first, then the first look up
	var cp_hit: bool = false
	for c: Variant in (d["checkpoints"] as Array):
		if absf(float((c as Dictionary)["x"]) - lamp_x) < 4.0:
			cp_hit = true
	assert_bool(cp_hit).is_true()


## T1 (the climb out's top, Forest -> Snow): join_hall carries a `grade_snow` table that is cold at its end (blue over red: the Hall's own table ends warm), the Snow-route vista and road pictures exist
## with the same size as the originals, and the vista has no village (the old picture's lantern-orange pixels are gone from the village's box).
func test_the_climb_outs_snow_grade_is_cold_where_the_halls_is_warm() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/forest/join_hall.json")) as Dictionary
	var hall: Array = d["grade"] as Array
	var snow: Array = d["grade_snow"] as Array
	var hl: Array = hall[hall.size() - 1] as Array
	var sl: Array = snow[snow.size() - 1] as Array
	assert_float(float(hl[1])).is_greater(float(hl[3]))  # the Hall's: warm
	assert_float(float(sl[3])).is_greater(float(sl[1]))  # the Snow's: cold
	assert_float(float(sl[0])).is_less_equal(1920.0)  # reached before the join's far edge


func test_the_snow_route_pictures_exist_and_the_village_lights_are_gone() -> void:
	var vb: Image = (load("res://art/arenas/forest/join42_vb.png") as Texture2D).get_image()
	var old: Image = (load("res://art/arenas/forest/join29_vb_r30.png") as Texture2D).get_image()
	assert_vector(Vector2(vb.get_width(), vb.get_height())).is_equal(Vector2(old.get_width(), old.get_height()))
	var road: Image = (load("res://art/arenas/forest/join42_road.png") as Texture2D).get_image()
	assert_int(road.get_width()).is_equal(1280)
	var orange_old: int = 0
	var orange_new: int = 0
	for y: int in range(585, 700):
		for x: int in range(455, 596):
			var co: Color = old.get_pixel(x, y)
			var cn: Color = vb.get_pixel(x, y)
			if co.a > 0.5 and co.r > 0.5 and co.r - co.b > 0.3:
				orange_old += 1
			if cn.a > 0.5 and cn.r > 0.5 and cn.r - cn.b > 0.3:
				orange_new += 1
	assert_int(orange_old).override_failure_message("the old picture should have lantern orange in the village box").is_greater(10)
	assert_int(orange_new).is_equal(0)
