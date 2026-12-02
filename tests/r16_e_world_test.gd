extends GdUnitTestSuite
## Run 16 lane E: the finale is one place (docs/design/FINALE_WORLD.md sections 2 and 3). The joins, in the real room:
##   - the hole in the Hall's east wall is one rect: shut before the wall breaks, a clear line through it after;
##   - after the break he walks from inside the Hall out over the Lip and down the two steps onto the Cloister's deck with no jump;
##   - the fall box hangs under the Edge: its left edge is the tongue's root, the tongue is inside its x range, its top is under the Cloister's view;
##   - checkpoint 2 is the Lip, where the scene C2 leaves him;
##   - a refused scene (headless: no beat plays) leaves the story exactly as it ran before: wall open, Desire hidden, the walk, then the Cloister.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(3)


func _ray_blocked(a: Vector2, b: Vector2) -> bool:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(a, b, Actor.L_WORLD)
	return not _room.get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func test_the_map_numbers_are_the_contract() -> void:
	assert_that(FinaleRoom.BREACH).is_equal(Rect2(1136.0, 176.0, 16.0, 128.0))
	assert_int(FinaleRoom.LEDGE_X0).is_equal(1344)
	assert_int(FinaleRoom.LEDGE_Y).is_equal(400)
	assert_int(FinaleRoom.LEDGE_END).is_equal(2944)
	assert_int(FinaleRoom.LEDGE_END - FinaleRoom.LEDGE_X0).is_equal(1600)
	assert_that(FinaleRoom.FALL_BOX).is_equal(Rect2(2736.0, 960.0, 960.0, 480.0))
	# the Cloister's broken edge is the top of the fall: the tongue's root is the box's left edge, and the tongue hangs over the box
	assert_float(FinaleRoom.FALL_BOX.position.x).is_equal(float(FinaleRoom.EDGE_X0))
	assert_float(float(FinaleRoom.LEDGE_END)).is_less(FinaleRoom.FALL_BOX.end.x)
	# the box is out of the Cloister's sight: its top is under the bottom of the Cloister's view
	assert_float(FinaleRoom.FALL_BOX.position.y).is_greater_equal(FinaleRoom.CLOISTER_VIEW.end.y)
	# the ground line is inside the box, 64 px over its bottom
	assert_float(FinaleRoom.FALL_BOX.end.y - FinaleRoom.GROUND_Y).is_equal(64.0)
	# the scenes' own marks sit on the map: he stops on the Lip, it comes to rest over the deck, the tilt ends inside the box
	assert_float(FinaleScenes.C2_HERO_X).is_between(FinaleRoom.BREACH.end.x, float(FinaleRoom.LIP_END))
	assert_float(FinaleScenes.C2_REST_X).is_between(float(FinaleRoom.LEDGE_X0), float(FinaleRoom.LEDGE_END))
	assert_float(FinaleScenes.C2_CRASH.y).is_equal(float(FinaleRoom.LEDGE_Y))
	assert_bool(FinaleRoom.FALL_BOX.has_point(FinaleScenes.C3_HERO_END)).is_true()
	assert_bool(FinaleRoom.FALL_BOX.has_point(FinaleScenes.C3_IT_END)).is_true()


func test_the_hole_is_shut_then_a_clear_line_and_he_walks_out_with_no_jump() -> void:
	await _load(1)
	F2Tunables.set_value(&"desire_ai", false)
	var a: Vector2 = Vector2(1100.0, 260.0)
	var b: Vector2 = Vector2(1300.0, 260.0)
	assert_bool(_ray_blocked(a, b)).override_failure_message("the wall must be whole before the last parry").is_true()
	_room._on_last_gift_parried()  # headless: the beat is refused, the story runs on its marks
	await _wait(60)
	assert_bool(_room.breached).is_true()
	assert_bool(_ray_blocked(a, b)).override_failure_message("after the break a line through the hole at y 260 must be clear").is_false()
	assert_str(String(_room.stage)).is_equal("walk")
	# a refused scene: the story as it always ran (nothing of C2 happened)
	assert_bool(FinaleScenes.of(_room).c2_done).is_false()
	assert_bool(_room.desire.visible).is_false()
	_room.hero.global_position = Vector2(1100.0, FinaleRoom.FLOOR_Y)
	_room.hero.velocity = Vector2.ZERO
	await _wait(4)
	Input.action_press(&"move_right")
	var on_deck: bool = false
	for i: int in 240:
		await _wait(1)
		assert_bool(Input.is_action_pressed(&"jump")).is_false()
		if _room.hero.global_position.x >= 1400.0:
			on_deck = true
			break
	Input.action_release(&"move_right")
	assert_bool(on_deck).override_failure_message("he did not reach x 1400 by walking: stuck at %s" % str(_room.hero.global_position)).is_true()
	await _wait(30)
	assert_float(_room.hero.global_position.y).override_failure_message("he should stand on the deck at y 400").is_equal_approx(float(FinaleRoom.LEDGE_Y), 1.0)
	assert_str(String(_room.stage)).is_equal("ledge")
	assert_bool(_room.desire.visible).is_true()


func test_checkpoint_two_is_the_lip_with_it_over_the_near_deck() -> void:
	await _load(2)
	assert_str(String(_room.stage)).is_equal("ledge")
	assert_float(_room.hero.global_position.x).is_equal_approx(FinaleScenes.C2_HERO_X, 2.0)
	assert_float(_room.hero.global_position.y).is_equal_approx(FinaleRoom.FLOOR_Y, 2.0)
	assert_bool(_room.breached).is_true()
	assert_float(_room.desire.global_position.x - _room.hero.global_position.x).is_between(200.0, 280.0)


func test_a_story_scene_is_not_lost_to_a_small_beat() -> void:
	# the rule in game/beats/beats.gd: finale_t1 and finale_t2 carry "story": true
	for id: String in ["finale_t1", "finale_t2"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beats/%s.json" % id)) as Dictionary
		assert_bool(bool(d.get("story", false))).override_failure_message(id + " must be a story scene").is_true()
		var ops: Array[String] = []
		for s: Variant in d["steps"] as Array:
			ops.append(String((s as Dictionary)["op"]))
		assert_bool(ops.has("letterbox")).is_true()
		assert_bool(ops.has("cloud")).override_failure_message(id + ": no cloud card, no cut").is_false()
		assert_bool(ops.has("flash")).is_false()
	var t2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beats/finale_t2.json")) as Dictionary
	var marks: Array[String] = []
	for s: Variant in t2["steps"] as Array:
		if String((s as Dictionary)["op"]) == "mark":
			marks.append(String((s as Dictionary)["name"]))
	assert_array(marks).contains(["drag", "break", "drop", "black"])
