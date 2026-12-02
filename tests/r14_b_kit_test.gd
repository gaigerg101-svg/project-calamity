extends GdUnitTestSuite
## Run 14 lane B: the camera kit (docs/design/BEATS.md, "The camera kit") and the rule that no beat changes anything outside itself.

var room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	Beats.reset_for_test()
	Beats.headless_on = true
	Beats.persist = false
	Beats.book = BeatBook.load_all()
	Beats.aliases = BeatBook.load_aliases()


func after_test() -> void:
	Beats.reset_for_test()
	Beats.headless_on = false
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	F2Tunables.end_test()


func _sampler() -> Node2D:
	room = (load("res://rooms/test/beat_sampler.tscn") as PackedScene).instantiate() as Node2D
	add_child(room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return room


func _state(cam: PixelCamera, hero: Hero) -> Dictionary:
	return {"scale": Engine.time_scale, "hz": Engine.physics_ticks_per_second, "smash": Beats.overlay.smash_on, "bars": Beats.overlay.bars_px,
		"holding": cam.beat_holding(), "limits": [cam.limit_left, cam.limit_top, cam.limit_right, cam.limit_bottom], "room": cam.room_rect,
		"locked": hero.input.is_locked(Beats.INPUT_LOCK), "zoom": cam.zoom, "cloud": Beats.overlay.cloud_f, "ring": Beats.overlay.ring_f, "flash": Beats.overlay.flash_f}


func _expect(before: Dictionary, keep: Array) -> Dictionary:
	var e: Dictionary = before.duplicate()
	if "smash" in keep:
		e["smash"] = true
	if "letterbox" in keep:
		e.erase("bars")
	if "pan" in keep:
		e.erase("holding")
	if "control" in keep:
		e.erase("locked")
	return e


func _same(id: StringName, way: String, want: Dictionary, got: Dictionary) -> void:
	for k: Variant in want.keys():
		assert_str(str(got[k])).override_failure_message("%s (%s): %s is %s, was %s" % [id, way, k, str(got[k]), str(want[k])]).is_equal(str(want[k]))


## Every beat id and every alias, finished and skipped: time scale, tick rate, zoom, letterbox, camera limits and input are exactly as before
## (but for what the beat says it keeps).
func test_no_beat_changes_anything_outside_itself() -> void:
	var r: Node2D = await _sampler()
	var cam: PixelCamera = r.get_node(^"Camera") as PixelCamera
	var hero: Hero = r.get_node(^"Hero") as Hero
	var ids: Array[StringName] = Beats.book.keys()
	ids.append_array(Beats.aliases.keys())
	var n: int = 0
	for id: StringName in ids:
		var keep: Array = Beats.book[Beats.canon(id)].get("keep", []) as Array
		for way: String in ["finish", "skip"]:
			Beats.reset_for_test()
			Beats.overlay.clear()
			cam.beat_end()
			var before: Dictionary = _state(cam, hero)
			var idol: Variant = r.get(&"idol")
			var ctx: Dictionary = {"sampler": true, "boss": idol, "text": "A NAME", "hook": idol, "objective": idol, "shot": idol}
			assert_bool(Beats.play(id, ctx)).override_failure_message("%s did not play: %s" % [id, str(Beats.log.back())]).is_true()
			if Beats.is_playing():
				assert_str(String(Beats.current())).is_equal(String(id))
			var t: int = 0
			var limit: int = 4 if way == "skip" else 1500
			while Beats.is_playing() and t < limit:
				Beats.tick()
				cam._beat_tick()
				t += 1
			if Beats.is_playing():
				Beats.skip()
			assert_bool(Beats.is_playing()).is_false()
			_same(id, way, _expect(before, keep), _state(cam, hero))
			n += 1
	print("r14b: %d beat runs (%d ids, finished and skipped) left time, zoom, bars, limits and input as they were" % [n, ids.size()])


func test_every_kit_piece_has_a_beat_and_an_f2_row() -> void:
	Beats.register_f2()
	for id: StringName in [&"kit_shake_blow", &"kit_shake_quake", &"kit_impact", &"kit_letterbox", &"kit_pan_hold_cut", &"kit_dual_frame", &"kit_slow", &"kit_smash", &"kit_ring", &"kit_vignette", &"kit_cloud"]:
		assert_bool(Beats.book.has(id)).override_failure_message("no beat %s" % id).is_true()
		assert_array(Array(BeatBook.problems(String(id), Beats.book[id]))).is_empty()
		assert_bool(F2Tunables.get_b(Beats.row_of(id), false)).override_failure_message("no F2 row for %s" % id).is_true()


func test_the_storyboard_names_reach_the_old_beats_and_answer_by_the_name_asked() -> void:
	for pair: Array in [[&"fin_enter", &"finale_intro"], [&"fin_wall", &"finale_t1"], [&"fin_over", &"finale_t2"], [&"fin_ground", &"fall_ground_close"], [&"fin_choice", &"finale_freeze"]]:
		assert_str(String(Beats.canon(pair[0]))).is_equal(String(pair[1]))
		assert_bool(Beats.book.has(pair[1])).is_true()
	assert_bool(Beats.book.has(&"fin_ledge_reveal")).is_true()
	var got: Array[String] = []
	var on_mark: Callable = func(id: StringName, m: StringName) -> void: got.append("%s:%s" % [id, m])
	Beats.marked.connect(on_mark)
	assert_bool(Beats.play(&"fin_wall")).is_true()
	Beats.skip()
	Beats.reset_for_test()
	assert_bool(Beats.play(&"finale_t2")).is_true()
	Beats.skip()
	Beats.marked.disconnect(on_mark)
	# Run 15: T2's wall breaks on its own mark ("wall"), when she hits it
	assert_array(got).contains(["fin_wall:thrown", "fin_wall:wall", "finale_t2:break", "finale_t2:drop", "finale_t2:black"])


func test_the_finale_beats_have_no_full_screen_flash_and_keep_their_marks() -> void:
	var marks: Dictionary = {"finale_t1": ["thrown"], "finale_t2": ["break", "drop", "black"], "finale_kill": ["blow"], "finale_spare": ["reach", "catch"]}
	for id: StringName in Beats.book.keys():
		if not (String(id).begins_with("finale_") or String(id).begins_with("fin_")):
			continue
		var names: Array = []
		for v: Variant in Beats.book[id]["steps"] as Array:
			var s: Dictionary = v as Dictionary
			assert_str(String(s["op"])).override_failure_message("%s still has a %s step" % [id, s["op"]]).is_not_equal("flash")
			assert_str(String(s["op"])).override_failure_message("%s still has a %s step" % [id, s["op"]]).is_not_equal("silhouette")
			if String(s["op"]) == "mark":
				names.append(String(s["name"]))
		for m: Variant in marks.get(String(id), []) as Array:
			assert_array(names).override_failure_message("%s lost its mark %s" % [id, m]).contains([m])


func test_trauma_decays_is_capped_whole_pixels_and_kicks_along_the_blow() -> void:
	var cam: PixelCamera = auto_free(PixelCamera.new()) as PixelCamera
	add_child(cam)
	for i: int in 5:
		cam.add_trauma(&"burst", Vector2.RIGHT)
	assert_float(cam.trauma).is_equal(PixelCamera.TRAUMA_CAP)
	cam.clear_trauma()
	cam.add_trauma(&"heavy", Vector2.RIGHT)  # a blow travelling right (it came from the left)
	var first: Vector2 = cam._trauma_offset()
	assert_float(first.x).override_failure_message("a blow from the left must kick the view right, got %s" % str(first)).is_greater(0.0)
	var biggest: float = 0.0
	var t: int = 1
	while cam.trauma > 0.0 and t < 200:
		var o: Vector2 = cam._trauma_offset()
		assert_vector(o).is_equal(o.round())
		biggest = maxf(biggest, maxf(absf(o.x), absf(o.y)))
		t += 1
	assert_int(t).override_failure_message("trauma never decayed").is_less(60)
	assert_float(biggest).is_less_equal(10.0)
	for i: int in 12:
		cam._trauma_offset()  # the kick dies too
	assert_vector(cam._trauma_offset()).is_equal(Vector2.ZERO)


func test_kit_steps_set_what_they_say() -> void:
	Beats.book[&"x"] = {"id": "x", "kind": "scene", "label": "x", "cooldown": 100, "steps": [{"op": "ring", "target": [100, 100]}, {"op": "vignette", "f": 20}, {"op": "cloud", "rise": 4, "hold": 3, "open": 4}, {"op": "impact", "f": 3}, {"op": "hook", "id": "fin_test"}, {"op": "flash", "colour": "white", "f": 3}, {"op": "wait", "f": 5}]}
	Beats.hook_log.clear()
	await _sampler()
	assert_bool(Beats.play(&"x", {"sampler": true})).is_true()
	assert_int(Beats.overlay.ring_f).is_greater(0)
	assert_int(Beats.overlay.vignette_f).is_equal(20)
	assert_int(Beats.overlay.cloud_f).is_equal(11)
	assert_int(Beats.overlay.flash_f).override_failure_message("a flash step must not draw a full-screen flash").is_equal(0)
	assert_array(Beats.hook_log).contains([&"fin_test"])
	for i: int in 5:
		Beats.tick()
	assert_bool(Beats.overlay.cloud_covering()).is_true()
	Beats.skip()
	assert_int(Beats.overlay.cloud_f).is_equal(0)
