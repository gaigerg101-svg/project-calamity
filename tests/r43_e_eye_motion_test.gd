extends GdUnitTestSuite
## Run 43 lane E (docs/goal43/ITER_E.md item 4): the Warden's Eye in motion, F2 BOSSES > R43 EYE MOTION (ON by default since the lead's 1x look; OFF = Run 42's five still poses exactly).
##   * the sheet has idle (6) / tell (8: a tell of >= 6 drawings) / hot (6) and its cell is the padded canvas the housing is centred on;
##   * OFF: no clip is loaded and the idle pose is Run 42's texture; ON: the idle plays its 6 drawings, a tell steps through all 8 drawings and holds the last, the overheat plays its loop;
##   * the Drone Flight's drones fly on the Kite's own clips (the Run 43 edit: the old fixed crop of the Run 42 kite sheet is gone).

var _st: Dictionary = {}
var _eye: WardenEye = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R43Soldiers.register_f2()
	HeroHud.enabled = false
	WardenEye.reset_for_test()


func after_test() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_eye = null
	_st = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _stage() -> void:
	_st = EyeStage.build(get_tree(), 400.0)
	_hero = _st["hero"] as Hero
	_eye = _st["eye"] as WardenEye
	_hero.invulnerable = true
	_eye.begin_fight()
	_eye.gap_f = 100000


func test_the_sheet_has_the_clips_and_a_tell_of_at_least_six_drawings() -> void:
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/bosses/wasteland/eye_r43.json"))
	assert_bool(js is Dictionary).is_true()
	var d: Dictionary = js as Dictionary
	assert_int(int((d["cell"] as Array)[0])).is_equal(128)
	assert_int(int((d["cell"] as Array)[1])).is_equal(96)
	var clips: Dictionary = d["clips"] as Dictionary
	assert_int(int((clips["idle"] as Dictionary)["frames"])).is_equal(6)
	assert_int(int((clips["tell"] as Dictionary)["frames"])).is_greater_equal(6)
	assert_int(int((clips["hot"] as Dictionary)["frames"])).is_equal(6)
	for c: String in clips.keys():
		assert_bool(int((clips[c] as Dictionary)["fps"]) >= 5).override_failure_message(c + " holds a drawing > 12 ticks").is_true()


func test_off_plays_the_still_poses_and_on_plays_the_clips() -> void:
	assert_bool(R43Soldiers.eye_motion_on()).is_true()  # ON by default since the lead's 1x look
	F2Tunables.set_value(R43Soldiers.EYE_ROW, false)  # pinned OFF (after clear_for_test)
	_stage()
	await _wait(3)
	assert_bool(_eye._motion.is_empty()).is_true()
	assert_object(_eye.body.texture).is_same(_eye.tex["idle"])
	_eye.queue_free()
	await _wait(2)
	F2Tunables.set_value(R43Soldiers.EYE_ROW, true)  # pins AFTER clear_for_test
	_stage()
	await _wait(3)
	assert_int((_eye._motion["idle"] as Array).size()).is_equal(6)
	assert_int((_eye._motion["tell"] as Array).size()).is_equal(8)
	var seen: Dictionary = {}
	for i: int in 40:  # a tell: the pose changes to "tell" and steps through every drawing
		_eye._show_pose("tell")
		seen[_eye.body.texture] = true
	assert_int(seen.size()).override_failure_message("a tell must show every one of its 8 drawings, saw %d" % seen.size()).is_equal(8)
	var last: Texture2D = _eye.body.texture
	for i2: int in 10:
		_eye._show_pose("tell")
	assert_object(_eye.body.texture).is_same(last)  # the last drawing is held, never looped
	var idle_seen: Dictionary = {}
	for i3: int in 70:
		_eye._show_pose("idle")
		idle_seen[_eye.body.texture] = true
	assert_int(idle_seen.size()).is_equal(6)


func test_the_drones_fly_on_the_kites_clips() -> void:
	_stage()
	var dr: WardenEye.Drone = WardenEye.Drone.new()
	dr.eye = _eye
	_eye.add_child(dr)
	await _wait(2)
	assert_bool(dr.art != null and dr.art.ok).is_true()
	assert_str(String(dr.art.id)).is_equal("wl_kite")
	var texs: Dictionary = {}
	dr.a = Vector2(900, 100)
	dr.b = Vector2(960, 132)
	dr.fly_f = 80
	for i: int in 70:
		await _wait(1)
		texs[dr.spr.texture] = true
	assert_int(texs.size()).override_failure_message("the drone must animate (saw %d drawings)" % texs.size()).is_greater(3)


func test_the_dark_mast_is_seen_at_least_six_seconds_before_the_lens_lights() -> void:
	# the approach: the camera rests (HOLD_F), pans out to the mast (PAN_F), the lamp opens 10 ticks later (the lead's ask, 21 Nov: Run 42's dark beat was ~3 s)
	assert_int(EyeArena.HOLD_F + EyeArena.PAN_F + 10).is_greater_equal(360)


func test_the_saved_settings_follow_the_eye_flip() -> void:
	var tbl: Dictionary = F2Tunables.MIGRATIONS[5] as Dictionary
	assert_bool(tbl.has(&"r43e_eye_motion")).is_true()
	assert_bool(tbl.has(&"r43e_drawn_soldiers")).is_true()
