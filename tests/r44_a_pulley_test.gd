extends GdUnitTestSuite
## Run 44 A (3b2's let-go cue): a pulley block over each of the Long Swing's three rings in place44 (data/live_wasteland.json r44 rows), its drawing follows the rope on its ring:
## slack when free, taut on the pull, SNAP for the first 8 ticks of the hold (the arrival: the tick a let-go flings him), taut after.

func before_test() -> void:
	F2Tunables.clear_for_test()
	LivePlace.register_f2()
	LivePlace.override = {}


func after_test() -> void:
	LivePlace.override = {}
	F2Tunables.clear_for_test()


func test_the_pulley_follows_the_rope() -> void:
	assert_str(LivePlace.pulley_state(Grapple.PHASE_NONE, 0, 8)).is_equal("slack")
	assert_str(LivePlace.pulley_state(Grapple.PHASE_THROW, 0, 8)).is_equal("slack")
	assert_str(LivePlace.pulley_state(Grapple.PHASE_PULL, -5, 8)).is_equal("taut")
	assert_str(LivePlace.pulley_state(Grapple.PHASE_HOLD, 0, 8)).is_equal("snap")
	assert_str(LivePlace.pulley_state(Grapple.PHASE_HOLD, 7, 8)).is_equal("snap")
	assert_str(LivePlace.pulley_state(Grapple.PHASE_HOLD, 8, 8)).is_equal("taut")
	assert_str(LivePlace.pulley_state(Grapple.PHASE_RELEASE, 2, 8)).is_equal("slack")


func test_a_pulley_sits_over_every_long_swing_ring() -> void:
	var rows: Array = (LivePlace.data("wasteland").get("scenes_a", {}) as Dictionary).get("place44", []) as Array
	var pulleys: Array[Vector2] = []
	for r: Variant in rows:
		if String((r as Dictionary).get("kind", "")) == "lm_pulley":
			pulleys.append(Vector2(float((r as Dictionary)["x"]), float((r as Dictionary)["y"])))
	assert_int(pulleys.size()).is_equal(3)
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/place44.json"))
	var rings: Array[Vector2] = []
	for it: Variant in ((v as Dictionary)["items"] as Array):
		var d: Dictionary = it as Dictionary
		if String(d.get("k", "")) == "ring" and float(d["x"]) > 9300.0 and float(d["x"]) < 10100.0:
			rings.append(Vector2(float(d["x"]), float(d["y"])))
	assert_int(rings.size()).is_equal(3)
	for rg: Vector2 in rings:
		var found: bool = false
		for p: Vector2 in pulleys:
			if absf(p.x - rg.x) <= 1.0 and rg.y - p.y > 0.0 and rg.y - p.y <= 40.0:
				found = true
		assert_bool(found).override_failure_message("no pulley over the ring at %s" % rg).is_true()
	var meta: Dictionary = LiveSprite.load_kind("r44_lm_pulley_9").get("meta", {}) as Dictionary
	assert_bool((meta.get("sets", {}) as Dictionary).has("snap")).is_true()
