extends GdUnitTestSuite
## Run 18 lane B (GG: "when the screen goes black or flashes, it should cut to a real drawn sprite of the hand grabbing him"): the opening's
## catch is a cut to a drawn close-up (HandCatchShot) and back: no silhouette, no panel, no flash; 7 hand drawings at native size, the
## fingers in front of him from drawing 3, the shot frees itself.

func test_the_catch_beat_cuts_to_the_closeup_and_has_no_black_or_flash() -> void:
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beats/opening_catch.json")) as Dictionary
	var ops: Array[String] = []
	for st: Variant in b["steps"] as Array:
		ops.append(str((st as Dictionary).get("op", "")))
	assert_bool(ops.has("closeup")).is_true()
	for bad: String in ["silhouette", "panel", "flash", "impact"]:
		assert_bool(ops.has(bad)).override_failure_message("opening_catch still has %s" % bad).is_false()
	assert_bool(BeatBook.OPS.has("closeup")).is_true()


func test_the_hand_drawings_are_native_and_clean() -> void:
	for k: int in 9:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/cutscenes/hand_catch/hand_%d.png" % k))
		assert_vector(Vector2(img.get_size())).is_equal(Vector2(256, 256))
		assert_int(img.detect_alpha()).is_not_equal(Image.ALPHA_BLEND)
		var front: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/approved/cutscenes/hand_catch/hand_%d_front.png" % k))
		var used: Rect2i = front.get_used_rect()
		if k < 3:
			assert_int(used.size.x).override_failure_message("drawing %d has fingers in front of him before they close" % k).is_equal(0)
		else:
			assert_int(used.size.x).override_failure_message("drawing %d: no fingers over him" % k).is_greater(40)


func test_the_shot_plays_and_frees_itself() -> void:
	var n0: int = HandCatchShot.shown
	var s: HandCatchShot = HandCatchShot.show_shot(get_tree(), &"hand_catch", 80)  # Run 19 B: the closing takes 13 drawings (ends tick 69)
	assert_object(s).is_not_null()
	assert_int(HandCatchShot.shown).is_equal(n0 + 1)
	assert_object(HandCatchShot.show_shot(get_tree(), &"something_else", 60)).is_null()
	var landed: bool = false
	var closed: bool = false
	for i: int in 78:
		await get_tree().physics_frame
		if is_instance_valid(s):
			landed = landed or s.hero_on_palm
			closed = closed or s.hand_k >= 6
	assert_bool(landed).is_true()
	assert_bool(closed).is_true()
	# the grip is never one drawing held: from the squeeze on, at least 3 different drawings in 30 ticks
	var s2: HandCatchShot = HandCatchShot.show_shot(get_tree(), &"hand_catch", HandCatchShot.SQUEEZE_AT + 40)  # Run 19 B: more drawings and a still beat before the squeeze
	var seen: Dictionary = {}
	for i: int in HandCatchShot.SQUEEZE_AT + 34:
		await get_tree().physics_frame
		if is_instance_valid(s2) and s2.t >= HandCatchShot.SQUEEZE_AT and s2.t < HandCatchShot.SQUEEZE_AT + 30:
			seen[s2.hand_k] = true
	assert_int(seen.size()).is_greater_equal(3)
	assert_bool(is_instance_valid(s)).override_failure_message("the shot never freed itself").is_false()


func test_the_spare_is_a_drawn_closeup_and_the_hand_never_closes() -> void:
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beats/finale_spare.json")) as Dictionary
	var ops: Array[String] = []
	for st: Variant in b["steps"] as Array:
		ops.append(str((st as Dictionary).get("op", "")))
	assert_bool(ops.has("panel")).is_false()
	assert_bool(ops.has("closeup")).is_true()
	var s: HandCatchShot = HandCatchShot.show_shot(get_tree(), &"spare", 80)
	var worst: int = 0
	var caught_at: int = -1
	for i: int in 78:
		await get_tree().physics_frame
		if is_instance_valid(s):
			worst = maxi(worst, s.hand_k)
			if s.caught and caught_at < 0:
				caught_at = s.t
	assert_int(worst).override_failure_message("the spare's hand closed (drawing %d)" % worst).is_less_equal(1)
	# GG (K17): "you reach out and catch her, as she caught you": HE catches IT, part way through the shot
	assert_int(caught_at).override_failure_message("he never caught it").is_equal(HandCatchShot.SPARE_CATCH)
