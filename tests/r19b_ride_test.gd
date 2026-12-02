extends GdUnitTestSuite
## Run 19 lane B: THE RIDE DOWN (GG's 07_ride_cutscene.png: "a pasted, stiff hero on a limp body"; the brief: fully animated, cinematic).
##   * it is a drawn shot of 5 shots that starts the moment it is made and ends by itself (about 9 s, plus at most a beat a cut);
##   * it is animated: its wings beat (12 drawings), fold, dive; his coat ripples (6 drawings); no drawing is held over 12 ticks;
##   * he is always ON it: his feet on the seat of the drawing on screen (its shoulders), never off its body;
##   * the camera moves (eased), there is one instant 2x and never a value between 1 and 2;
##   * it is skippable once seen; in the room it starts on the tick the dive connects and the choice waits for it.

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.enabled = false
	CinemaShot.seen.clear()


func after_test() -> void:
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	CinemaShot.seen.clear()
	F2Tunables.end_test()
	# Run 35 lead (gate leak 2/2): the ride's end asks for a deferred change to the showcase title; in the shared gdUnit process that
	# title became current_scene and stayed, so every later suite read "story room" (r22_b_level / r22_b_ichor / r21_lead_hud / r22_b_trials).
	await get_tree().process_frame
	var cs: Node = get_tree().current_scene
	if cs != null and cs.scene_file_path.begins_with("res://rooms/"):
		get_tree().current_scene = null
		cs.get_parent().remove_child(cs)
		cs.free()
	for n: Node in get_tree().root.get_children():
		if n.name == &"ShowcaseTitle":
			n.free()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_it_plays_animated_and_ends_by_itself() -> void:
	var s: RideShot = RideShot.play(get_tree())
	var fin: Array[bool] = [false]
	s.finished.connect(func() -> void: fin[0] = true)
	var cams: Dictionary = {}
	var smashes: Dictionary = {}
	var fly: Dictionary = {}
	var hero_drawings: Dictionary = {}
	var off_seat: int = 0
	var n: int = 0
	while not fin[0] and n < 900:
		await _wait(1)
		n += 1
		if not is_instance_valid(s) or s.done:
			break
		cams[s.cam.round()] = true
		smashes[s.smash] = true
		fly["%s%d" % [s.d_strip, s.d_i]] = true
		hero_drawings["%s%d" % [s.h_strip, s.h_i]] = true
		# his feet are on the seat of the drawing on screen (within 1 px of the rounding)
		var seats: Array = RideShot.meta().get(String(s.d_strip), []) as Array
		var sa: Array = seats[s.d_i] as Array
		var want: Vector2 = s.desire.position + Vector2(float(sa[0]) - 80.0, float(sa[1]) - 80.0) * Vector2(float(s.facing), 1.0)
		if s.facing < 0:
			want.x -= 1.0
		if s.rider.position.distance_to(want) > 1.5:
			off_seat += 1
	assert_bool(fin[0]).override_failure_message("the ride never ended (%d ticks)" % n).is_true()
	assert_int(n).is_between(480, 720)
	assert_int(off_seat).override_failure_message("he left its shoulders on %d ticks" % off_seat).is_equal(0)
	assert_int(fly.size()).override_failure_message("only %d of its drawings played" % fly.size()).is_greater_equal(18)
	assert_int(hero_drawings.size()).is_greater_equal(10)
	assert_int(cams.size()).override_failure_message("the camera never moved").is_greater(100)
	assert_bool(smashes.keys().all(func(v: Variant) -> bool: return int(v) == 1 or int(v) == 2)).is_true()
	assert_bool(smashes.has(2)).override_failure_message("no closer framing").is_true()
	assert_bool(CinemaShot.seen.has(&"ride")).is_true()


func test_no_drawing_is_held_over_12_ticks() -> void:
	var s: RideShot = RideShot.play(get_tree())
	var last: String = ""
	var run: int = 0
	var worst: int = 0
	var worst_key: String = ""
	for i: int in 560:
		await _wait(1)
		if not is_instance_valid(s) or s.done or s.shot == 5:
			break  # shot 4 is inside the cloud: they are hidden
		var key: String = "%s%d/%s%d" % [s.d_strip, s.d_i, s.h_strip, s.h_i]
		var dk: String = "%s%d" % [s.d_strip, s.d_i]
		run = run + 1 if dk == last else 1
		last = dk
		if run > worst:
			worst = run
			worst_key = key
	assert_int(worst).override_failure_message("its drawing %s held %d ticks" % [worst_key, worst]).is_less_equal(12)


func test_skippable_only_once_seen() -> void:
	var s: RideShot = RideShot.play(get_tree())
	await _wait(2)
	assert_bool(s.skippable).is_false()
	s.skip()
	assert_bool(s.done).is_true()
	await _wait(2)
	var s2: RideShot = RideShot.play(get_tree())
	await _wait(2)
	assert_bool(s2.skippable).is_true()
	s2.skip()
	await _wait(1)


func test_in_the_room_it_starts_when_the_dive_connects_and_the_choice_waits() -> void:
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(20)
	_room.desire.visual.set_form(&"true")
	_room._begin_freeze()
	assert_object(_room.ride_shot).is_not_null()  # the same tick
	await _wait(200)
	assert_str(String(_room.stage)).is_equal("freeze")  # the choice waits for the ride
	_room.ride_shot.skip()
	await _wait(3)
	assert_object(_room.ending_shot).override_failure_message("the drawn Bottom did not follow the ride").is_not_null()
	await _wait(260)
	assert_str(String(_room.stage)).is_equal("choose")  # the drawn Bottom's prompts are up (the room's stage follows: lane C's near-silence)
	_room.ending_shot.choose(&"spared")
	await _wait(2)
	assert_str(String(_room.stage)).is_equal("ending")
	assert_str(String(_room.result)).is_equal("spared")
	_room.ending_shot.skip()
	await _wait(2)
	assert_str(String(_room.stage)).is_equal("over")


func test_prepared_ahead_it_warms_hidden_and_starts_on_release() -> void:
	# Run 19 B (the lead's hitch trace: the ride's first draw cost 84 + 127 ms): built ahead, drawn behind the world, hidden, released at the cut
	RideShot.prepare(get_tree())
	await _wait(CinemaShot.WARM_F + 3)
	var p: RideShot = RideShot._prepared
	assert_object(p).is_not_null()
	assert_bool(p.held).is_true()
	assert_bool(p.visible).is_false()
	var s: RideShot = RideShot.play(get_tree())
	assert_object(s).is_same(p)
	assert_bool(s.held).is_false()
	assert_bool(s.visible).is_true()
	assert_int(s.layer).is_equal(CinemaShot.LAYER)
	await _wait(10)
	assert_int(s.t).is_greater_equal(9)
	s.skip()
