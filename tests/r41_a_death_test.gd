extends GdUnitTestSuite
## Run 41 (the lead, the route ON): a death in the Snow restarts the ROOM at the last checkpoint he took, never the area: in every piece (the Trail, the Falls, the Ridge incl. the exam yard, the
## Mountain, the Rib Gate) he takes a checkpoint by passing it, is killed somewhere else in the same piece, and is back on that checkpoint with full health, in the same scene (the scene handler
## is never called). One deliberate death per sub-area; the R38 layouts (the ones BEGIN plays).

const CASES: Array[Dictionary] = [
	{"scene": "trail", "data": "trail_r38", "cp": "cp_s2_gap", "away_x": 120.0, "away_y": 0.0},
	{"scene": "falls", "data": "falls_r38", "cp": "cp_s3_2", "away_x": -200.0, "away_y": 0.0},
	{"scene": "ridge", "data": "ridge_r38", "cp": "cp_s5_1", "away_x": 150.0, "away_y": 0.0},
	{"scene": "ridge", "data": "ridge_r38", "cp": "cp_s5_yard", "away_x": 300.0, "away_y": 0.0},
	{"scene": "mountain", "data": "mountain_r38", "cp": "cp_s6_mid", "away_x": -120.0, "away_y": 0.0},
	{"scene": "join", "data": "join_r38", "cp": "cp_j_0", "away_x": 400.0, "away_y": 0.0},
]

var _room: SnowRoom = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	SnowRoom.scene_handler = func(p: String) -> void: _seen.append(p)
	_seen.clear()
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	SnowRoom.reset_for_test()
	JumpTo.reset_for_test()
	Chain.leave()
	Story.reset_for_test()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _one(c: Dictionary) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s.json" % String(c["data"]))) as Dictionary
	var cp: Dictionary = {}
	for k: Variant in (d["checkpoints"] as Array):
		if String((k as Dictionary)["id"]) == String(c["cp"]):
			cp = k as Dictionary
	assert_bool(cp.is_empty()).override_failure_message("no checkpoint %s in %s" % [c["cp"], c["data"]]).is_false()
	var cx: float = float(cp["x"])
	var cy: float = float(cp["y"])
	d["start_x"] = cx
	d["start_y"] = cy
	SnowRoom.data_override = d
	SnowRoom.spawn_on = false
	_room = (load("res://rooms/snow/%s.tscn" % String(c["scene"])) as PackedScene).instantiate() as SnowRoom
	_room.name = "DeathTest"
	get_tree().root.add_child(_room)
	await _wait(12)
	var h: Hero = _room.hero
	h.global_position = Vector2(cx, cy)
	h.velocity = Vector2.ZERO
	await _wait(6)
	assert_array(_room.cps_taken).override_failure_message("%s: %s not taken (%s)" % [c["scene"], c["cp"], _room.cps_taken]).contains([String(c["cp"])])
	h.global_position = Vector2(cx + float(c["away_x"]), cy + float(c["away_y"]))
	h.velocity = Vector2.ZERO
	await _wait(2)
	h.last_safe_pos = h.global_position  # as in play: the hero keeps the last place he stood safe; the room's handler must put the CHECKPOINT there instead
	h.take_hit(99, h.global_position + Vector2(30.0, 0.0))
	await _wait(h.tuning.hazard_freeze_f + 40)
	var off: float = h.global_position.distance_to(Vector2(cx, cy))
	assert_float(off).override_failure_message("%s: back %.0f px from %s (hero %s)" % [c["scene"], off, c["cp"], h.global_position]).is_less(24.0)
	assert_int(h.hp).override_failure_message("%s: a death gives the health back" % c["scene"]).is_equal(h.max_hp)
	assert_array(_seen).override_failure_message("%s: a death left the room: %s" % [c["scene"], _seen]).is_empty()
	_room.free()
	_room = null


func test_a_death_in_the_trail_returns_him_to_the_last_checkpoint_in_the_same_room() -> void:
	await _one(CASES[0])


func test_a_death_in_the_falls_returns_him_to_the_last_checkpoint_in_the_same_room() -> void:
	await _one(CASES[1])


func test_a_death_on_the_ridge_returns_him_to_the_last_checkpoint_in_the_same_room() -> void:
	await _one(CASES[2])


func test_a_death_in_the_exam_yard_returns_him_to_the_yard_post() -> void:
	await _one(CASES[3])


func test_a_death_in_the_mountain_returns_him_to_the_last_checkpoint_in_the_same_room() -> void:
	await _one(CASES[4])


func test_a_death_at_the_rib_gate_returns_him_to_its_checkpoint() -> void:
	await _one(CASES[5])
