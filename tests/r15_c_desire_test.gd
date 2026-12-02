extends GdUnitTestSuite
## Run 15 lane C: Desire's new body (direction C, THE HUNGER; tools/r15/desire_build.py -> assets/bosses/desire_r15/). Lane A's pose names exist,
## the Run 14 names stay as aliases with their old lengths, her rearing poses reach 2x the hero, and her halo is a broken arc, never a ring.

const CHAMBER: Array[StringName] = [&"idle", &"drift", &"reach_windup", &"reach_strike", &"reach_recover", &"fan_windup", &"fan_release", &"fan_recover",
	&"pillar_windup", &"pillar_release", &"pillar_recover", &"parried_reel", &"stagger_open", &"veil_out", &"veil_in", &"gift_lean_1", &"gift_lean_2",
	&"gift_lean_3", &"embrace_windup", &"last_gift_draw", &"last_gift_strike"]


func before_test() -> void:
	F2Tunables.clear_for_test()
	DesireVisual.reset_assets()


func after_test() -> void:
	F2Tunables.end_test()
	DesireVisual.reset_assets()


func _meta_r15() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR_R15 + "desire.json")) as Dictionary


func test_the_new_body_is_the_default_and_the_old_one_is_one_switch_away() -> void:
	DesireVisual.load_assets()
	assert_str(DesireVisual.dir()).is_equal(DesireVisual.DIR_R15)
	assert_str(String(DesireVisual.meta().get("source", ""))).contains("desire_build")
	F2Tunables.set_value(DesireVisual.LOOK_ROW, false)
	DesireVisual.reset_assets()
	DesireVisual.load_assets()
	assert_str(DesireVisual.dir()).is_equal(DesireVisual.DIR)


func test_lane_as_chamber_names_exist_with_their_lengths() -> void:
	var anims: Dictionary = _meta_r15()["animations"]
	var want: Dictionary = {&"reach_windup": 52, &"reach_strike": 6, &"reach_recover": 44, &"fan_windup": 44, &"fan_release": 8, &"fan_recover": 40,
		&"pillar_windup": 56, &"pillar_release": 6, &"pillar_recover": 44, &"parried_reel": 12, &"stagger_open": 90, &"veil_out": 16, &"veil_in": 14}
	for n: StringName in CHAMBER:
		assert_bool(anims.has(String(n))).override_failure_message("missing %s" % n).is_true()
	for n2: StringName in want.keys():
		assert_int(((anims[String(n2)] as Dictionary)["tick_to_frame"] as Array).size()).is_equal(int(want[n2]))


func test_the_run_14_names_stay_with_their_old_lengths() -> void:
	var old: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR + "desire.json")) as Dictionary)["animations"]
	var anims: Dictionary = _meta_r15()["animations"]
	for n: String in old.keys():
		if n == "hurt" or n == "calamity_idle" or n == "tumble":
			continue  # Run 17 B (GG: "animations don't work in the sky"): the two loops were one frozen drawing; they are full loops now  # Run 16 B: lane A's contract names `hurt` and makes it 10 ticks (three drawings); it was the reel held 12
		assert_bool(anims.has(n)).override_failure_message("old name %s lost" % n).is_true()
		assert_int(((anims[n] as Dictionary)["tick_to_frame"] as Array).size()).override_failure_message(n).is_equal(((old[n] as Dictionary)["tick_to_frame"] as Array).size())


func _drawing(m: Dictionary, img: Image, name: String) -> Image:
	for f: Variant in (m["frames"] as Array):
		if String((f as Dictionary)["filename"]) == name:
			var r: Dictionary = (f as Dictionary)["frame"]
			return img.get_region(Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])))
	return null


func test_rearing_poses_reach_twice_the_hero_and_she_is_never_small() -> void:
	var m: Dictionary = _meta_r15()
	var img: Image = (load(DesireVisual.DIR_R15 + "desire.png") as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	for n: String in ["reach_wu", "fan_wu", "pil_wu"]:
		assert_int(_drawing(m, img, n).get_used_rect().size.y).override_failure_message(n).is_greater_equal(96)  # the hero is 48
	for n2: String in (m["frame_names"] as Array):
		if n2.begins_with("r20_pad_"):
			continue  # Run 20: empty pad cells between lane B's 861-866 and lane C's 900+
		var r: Rect2i = _drawing(m, img, String(n2)).get_used_rect()
		# Run 16 B: an in-between of a Run 16 clip (shown 1-3 ticks) may squash as it gathers to spring; a key or a held drawing never may
		var least: int = 96
		for pre: String in ["r16_tw_", "r16_rel_", "r16_rk_", "r16_rb_", "r16_turn_m", "r16_lance_dn", "r16_lance_s", "r16_rec0_h", "r16_bk_tw_", "r16_dive_lv", "r16_hurl_s", "r16_scy_cut", "r16_vs8_", "r16_sc8_", "r16_vb8_", "r16_rk8_", "r16_gs8_", "r16_lancedn", "r16_ld_"]:  # Run 17 B: its smears and blade drawings (1-3 ticks)
			if String(n2).begins_with(pre):
				least = 80
		if String(n2).begins_with("r16_blast") or String(n2).begins_with("r16_yank"):
			least = 80  # Run 17 B: cutscene keys, folded round a blast (95 px) and dragged kneeling with its arms flung back (88 px)
		if String(n2).begins_with("r16_aircoil"):
			least = 90  # the Feast's coil in the air is a tight wedge by design (95 px)
		if String(n2).begins_with("r16_veil_"):
			least = 0  # the veil closing to a slit
		if String(n2).begins_with("r16_t_fold") or String(n2).begins_with("r16_tc_fold_") or String(n2).begins_with("r16_tf_") or String(n2) == "r16_p1_wrap_gone":
			least = 0  # Run 18 B: the transformation folds it into a tight cocoon (cutscene only, under the 2x smash); the blink ends on an empty drawing
		if String(n2).begins_with("r19_tf_in_") or String(n2).begins_with("r19_tu_"):
			least = 0  # Run 19 B: the transformation's fold / unfold in-betweens (the same cocoon opening, cutscene only)
		assert_int(maxi(r.size.x, r.size.y)).override_failure_message(String(n2)).is_greater_equal(least)


func test_the_halo_is_a_broken_arc_never_a_ring() -> void:
	var m: Dictionary = _meta_r15()
	var img: Image = (load(DesireVisual.DIR_R15 + "desire.png") as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	for n: String in (m["frame_names"] as Array):
		if n.begins_with("r20_pad_") or not (m["sockets"] as Dictionary).has(n):
			continue  # Run 20: empty pad cells (867-899, so lane C's cells stay at 900+) and lane B's rig-baked rear (no socket data)
		var d: Image = _drawing(m, img, n)
		var h: Array = ((m["sockets"] as Dictionary)[n] as Dictionary)["halo"]
		var bins: Dictionary = {}
		for y: int in range(maxi(0, int(h[1]) - 9), mini(d.get_height(), int(h[1]) + 9)):
			for x: int in range(maxi(0, int(h[0]) - 14), mini(d.get_width(), int(h[0]) + 14)):
				var c: Color = d.get_pixel(x, y)
				if c.a8 == 255 and c.h > 0.05 and c.h < 0.17 and c.s > 0.35 and c.v > 0.45:
					bins[int(fposmod(atan2(float(y) - float(h[1]), float(x) - float(h[0])) + PI, TAU) / TAU * 12.0)] = true
		assert_int(bins.size()).override_failure_message("%s: the halo covers %d of 12 directions" % [n, bins.size()]).is_less_equal(10)


func test_held_wind_ups_stay_alive() -> void:
	# session 4 (lead): a wind-up held 40-70 ticks cycles its drawing and pixel-edited hold variants, so no drawing sits still for long
	var anims: Dictionary = _meta_r15()["animations"]
	for n: String in ["reach_windup", "fan_windup", "pillar_windup", "sweep_windup", "dive_hang", "throw_windup", "shard_gather", "last_gift_draw", "embrace_windup", "lance_point", "stagger_open"]:
		var t2f: Array = (anims[n] as Dictionary)["tick_to_frame"]
		var run: int = 0
		var longest: int = 0
		for i: int in t2f.size():
			run = run + 1 if i > 0 and t2f[i] == t2f[i - 1] else 1
			longest = maxi(longest, run)
		assert_int(longest).override_failure_message("%s holds one drawing %d ticks" % [n, longest]).is_less_equal(13)


func test_the_new_face_panel_matches_the_old_panels_size() -> void:
	var old: Texture2D = load("res://assets/approved/panels/her_eye.png") as Texture2D
	var new_: Texture2D = load("res://assets/panels_r15/her_eye.png") as Texture2D
	assert_object(new_).is_not_null()
	assert_vector(new_.get_size()).is_equal(old.get_size())  # same size: shown at native size, never scaled
