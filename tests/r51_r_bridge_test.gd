extends GdUnitTestSuite
## Run 51 lane R item 2 (transition bridges): RimefangClips.resolve serves x_pounce_flight when the flight starts while the pounce's coil is on the
## body, keeps it while its drawings last (indexed as the flight's), hands back to the flight on its last drawing (the flight's own), and never with
## the row OFF or from a pounce drawing it was not drawn from. R46Look.pick computes the bridge's frame on the flight's own segments.

var _last_id: String = ""
var _last_f: int = -1


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, false)  # Run 52 lead: this suite reads the Run 50/51 clips the R52 folder shadows (R52 RIMEFANG default ON); tests/r52_r_* read the R52 side
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	_last_id = RimefangClips.r51_last_id
	_last_f = RimefangClips.r51_last_f
	RimefangClips.clear_cache()


func after_test() -> void:
	RimefangClips.r51_last_id = _last_id
	RimefangClips.r51_last_f = _last_f
	RimefangClips.clear_cache()
	F2Tunables.end_test()


func _show(id: String, f: int) -> void:
	RimefangClips.region(RimefangClips.clip(StringName(id)), f)  # what _put_a does: region() records the drawing on the body


func test_bridge_clip_is_its_drawings_then_the_whole_flight_and_answers_as_the_flight() -> void:
	var b: Dictionary = RimefangClips.clip(&"x_pounce_flight")
	var fl: Dictionary = RimefangClips.clip(&"flight")
	assert_bool(b.is_empty()).is_false()
	assert_int(int(b["frames"])).is_equal(int(fl["frames"]))
	assert_str(String(b["id"])).is_equal("flight")  # code that asks "is the flight on the body?" (a bare flight's squash) keeps working
	assert_str(String(b["r51_id"])).is_equal("x_pounce_flight")
	assert_bool(RimefangClips.clip(&"x_pounce_flight_red").is_empty()).is_false()
	# its red twin rides on the dict: _put_a's variant lookup by id would find the flight's own (the lane check caught the coil cutting to flight_red)
	assert_bool(b.get("texture_red", null) == RimefangClips.clip(&"x_pounce_flight_red").get("texture", null)).is_true()
	# past its own drawings the bridge IS the flight, pixel for pixel
	var drawn: int = int(((RimefangClips.r51_index()["clips"] as Dictionary)["x_pounce_flight"] as Dictionary)["drawn"])
	var ib: Image = (b["texture"] as Texture2D).get_image()
	var iflt: Image = (fl["texture"] as Texture2D).get_image()
	for f: int in [drawn, int(fl["frames"]) - 2]:
		var rb: Rect2 = RimefangClips.region(b, f)
		var rf: Rect2 = RimefangClips.region(fl, f)
		assert_bool(ib.get_region(Rect2i(rb)).get_data() == iflt.get_region(Rect2i(rf)).get_data()).override_failure_message("drawing %d" % f).is_true()


func test_a_flight_entered_midway_from_idle_is_the_flight_after_one_tick() -> void:
	_show("idle", 4)
	assert_str(RimefangClips.resolve("flight", 0, "idle")).is_equal("x_idle_flight")
	_show("x_idle_flight", 12)  # a caller that starts the flight on its drawing 12 (the bare flight's squash test)
	assert_str(RimefangClips.resolve("flight", 0, "flight")).is_equal("flight")


func test_pounce_coil_into_flight_plays_the_bridge_then_hands_back() -> void:
	_show("pounce", 13)  # the coil on the body
	assert_str(RimefangClips.resolve("flight", 0, "pounce")).is_equal("x_pounce_flight")
	assert_str(RimefangClips.resolve("x_pounce_flight", 0, "pounce")).is_equal("x_pounce_flight")  # _put_a's second call: itself
	_show("x_pounce_flight", 0)
	assert_str(RimefangClips.resolve("flight", 2, "flight")).is_equal("x_pounce_flight")  # the bridge answers as "flight" (_put_a's prev)
	_show("x_pounce_flight", 1)
	assert_str(RimefangClips.resolve("flight", 2, "flight")).is_equal("x_pounce_flight")
	_show("x_pounce_flight", 2)  # its first <to> drawing (the flight's own) has shown
	assert_str(RimefangClips.resolve("flight", 2, "flight")).is_equal("flight")


func test_no_bridge_with_the_row_off_or_from_another_drawing() -> void:
	_show("pounce", 30)  # the pounce's landing, not its coil
	assert_str(RimefangClips.resolve("flight", 0, "pounce")).is_equal("flight")
	_show("pounce", 13)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)
	RimefangClips.clear_cache()
	assert_str(RimefangClips.resolve("flight", 0, "pounce")).is_equal("flight")
	assert_bool(RimefangClips.clip(&"x_pounce_flight").is_empty()).is_true()


func test_pick_frames_the_bridge_on_the_flight() -> void:
	var look: R46Look = R46Look.new()
	_show("pounce", 14)
	look.r51_prev = "pounce"
	var pk: Dictionary = look.pick("flight", &"tell", 0.0)
	assert_str(String((pk["clip"] as Dictionary)["r51_id"])).is_equal("x_pounce_flight")
	assert_int(int(pk["frame"])).is_equal(look._a_frame(RimefangClips.clip(&"flight"), &"tell", 0.0))


func test_the_kill_from_the_plea_stays_lying() -> void:
	# Q's audit 3: the killing blow while he lies in the plea played the death from its STANDING drawing 0 (a stand-up pop); the bridge keeps him lying
	_show("plea", 10)
	assert_str(RimefangClips.resolve("death", 0, "plea")).is_equal("x_plea_death")
	var b: Dictionary = RimefangClips.clip(&"x_plea_death")
	assert_str(String(b["id"])).is_equal("death")
	var drawn: int = int(((RimefangClips.r51_index()["clips"] as Dictionary)["x_plea_death"] as Dictionary)["drawn"])
	assert_int(drawn).is_greater_equal(17)  # the death's whole standing part and its cut
	_show("idle", 4)
	assert_str(RimefangClips.resolve("death", 0, "idle")).is_equal("death")  # killed standing: the death as drawn
