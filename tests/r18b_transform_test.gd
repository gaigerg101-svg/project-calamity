extends GdUnitTestSuite
## Run 18 lane B: the transformation (docs/design/TRANSFORMATION.md) and the tall form's sheet.
##   * every phase 1 pose of lane A's contract (desire_moves.json > hall_r18 > poses) is on the sheet at exactly its tick length;
##   * p1_transform is drawn (no drawing held over 12 ticks), and the beat waits for it to end before the throw;
##   * the beat has no ring, no impact frame, no silhouette and no flash (the brief: no flash, no cut to black, no black-and-white frame);
##   * the tall form's base art has no gold pixel (gold means parry: the claws are on the glow layer only);
##   * the transformation's crash clip exists, and the F2 row is ON by default.

const SHEET: String = "res://assets/bosses/desire_r15/desire.json"
const MOVES: String = "res://data/bosses/desire_moves.json"
const BEAT: String = "res://data/beats/finale_t1.json"
const GOLD: Array[Color] = [Color8(255, 201, 52), Color8(224, 138, 20), Color8(255, 240, 138), Color8(242, 169, 59)]


func _sheet() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SHEET)) as Dictionary


func test_every_phase1_pose_is_drawn_at_its_contract_length() -> void:
	var anims: Dictionary = _sheet()["animations"] as Dictionary
	var poses: Dictionary = ((JSON.parse_string(FileAccess.get_file_as_string(MOVES)) as Dictionary)["hall_r18"] as Dictionary)["poses"] as Dictionary
	for clip: Variant in poses.keys():
		assert_bool(anims.has(clip)).override_failure_message("%s is not on the sheet" % clip).is_true()
		var want: int = int((poses[clip] as Dictionary)["ticks"])
		assert_int(((anims[clip] as Dictionary)["tick_to_frame"] as Array).size()).override_failure_message("%s length" % clip).is_equal(want)


func test_the_transformation_is_drawn_and_never_holds_a_drawing_over_12_ticks() -> void:
	var a: Dictionary = (_sheet()["animations"] as Dictionary)["p1_transform"] as Dictionary
	var t2f: Array = a["tick_to_frame"]
	var distinct: Dictionary = {}
	var run: int = 1
	var worst: int = 1
	for i: int in t2f.size():
		distinct[int(t2f[i])] = true
		if i > 0:
			run = run + 1 if int(t2f[i]) == int(t2f[i - 1]) else 1
			worst = maxi(worst, run)
	assert_int(distinct.size()).is_greater_equal(30)
	assert_int(worst).override_failure_message("a drawing is held %d ticks" % worst).is_less_equal(12)
	assert_bool((_sheet()["animations"] as Dictionary).has("t_crash")).is_true()
	assert_bool((_sheet()["animations"] as Dictionary).has("c3_grab")).is_true()  # the Cloister-to-Fall grab (no hook)
	assert_bool((_sheet()["animations"] as Dictionary).has("c3_haul")).is_true()


func test_the_beat_waits_for_the_change_and_has_no_flash_ring_or_silhouette() -> void:
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BEAT)) as Dictionary
	var waited: int = 0
	var shatter: bool = false
	for st: Variant in b["steps"] as Array:
		var s: Dictionary = st as Dictionary
		var op: String = str(s.get("op", ""))
		assert_bool(op in ["ring", "flash", "silhouette", "impact"]).override_failure_message("finale_t1 still has a %s step" % op).is_false()
		if op == "mark" and str(s.get("name", "")) == "shatter":
			shatter = true
		elif op == "mark" and str(s.get("name", "")) == "thrown":
			break
		elif shatter and op == "wait":
			waited += int(s.get("f", 0))
	var clip_ticks: int = (((_sheet()["animations"] as Dictionary)["p1_transform"] as Dictionary)["tick_to_frame"] as Array).size()
	assert_bool(shatter).is_true()
	assert_int(waited).override_failure_message("the throw comes after %d ticks; the change lasts %d" % [waited, clip_ticks]).is_greater_equal(clip_ticks)


func test_the_tall_form_has_no_gold_in_its_base_art() -> void:
	var d: Dictionary = _sheet()
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/bosses/desire_r15/desire.png"))
	var frames: Array = d["frames"]
	var gold: int = 0
	for f: Variant in frames:
		var fr: Dictionary = f as Dictionary
		var n: String = str(fr["filename"])
		if not (n.begins_with("r16_p1") or n.begins_with("r16_c_") or n.begins_with("r16_t") or n.begins_with("r16_p3") or n.begins_with("r16_c3_")):
			continue
		var r: Dictionary = fr["frame"]
		for y: int in range(int(r["y"]), int(r["y"]) + int(r["h"]), 1):
			for x: int in range(int(r["x"]), int(r["x"]) + int(r["w"]), 1):
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5 and GOLD.has(Color8(c.r8, c.g8, c.b8)):
					gold += 1
	assert_int(gold).override_failure_message("%d gold pixels in the tall form's base art" % gold).is_equal(0)


func test_the_f2_row_defaults_on() -> void:
	F2Tunables.clear_for_test()
	FinaleTransform.register_f2()
	assert_bool(FinaleTransform.on()).is_true()
	F2Tunables.end_test()


## Run 18 B "P3 POSES" (the lead, 17:20) and the phase 2 crawl: every clip at its tick length, no drawing held over 12 ticks, every wind-up's
## key held at least 8 (GG: phase 3 was hard to read).
const P3: Dictionary = {"p3_glide": 48, "p3_cast_open": 40, "p3_cast_open_hold": 32, "p3_cast_open_recover": 24, "p3_plunge_windup": 44, "p3_plunge": 12,
	"p3_plunge_recover": 24, "p3_lance": 44, "p3_curtain": 40, "p3_eyes": 40, "p3_eyes_recover": 24, "p3_hurt": 10, "p3_stagger": 90,
	"stalk_wall": 48, "stalk_under": 48, "leap": 14, "crawl": 48, "crawl_fast": 24, "p1_cast_a": 40, "p1_cast_b": 40, "p1_cast_c": 44, "p1_lunge_windup": 44}


func test_the_phase3_poses_and_the_crawl_read() -> void:
	var anims: Dictionary = _sheet()["animations"] as Dictionary
	for clip: Variant in P3.keys():
		assert_bool(anims.has(clip)).override_failure_message("%s missing" % clip).is_true()
		var t2f: Array = (anims[clip] as Dictionary)["tick_to_frame"]
		assert_int(t2f.size()).override_failure_message("%s length" % clip).is_equal(int(P3[clip]))
		var run: int = 1
		var worst: int = 1
		for i: int in range(1, t2f.size()):
			run = run + 1 if int(t2f[i]) == int(t2f[i - 1]) else 1
			worst = maxi(worst, run)
		assert_int(worst).override_failure_message("%s holds a drawing %d ticks" % [clip, worst]).is_less_equal(12)
		if String(clip) in ["p3_cast_open", "p3_plunge_windup", "p3_lance", "p3_curtain", "p3_eyes"]:
			assert_int(worst).override_failure_message("%s: its key is held only %d ticks" % [clip, worst]).is_greater_equal(8)


## The Build 1 critic (hard fail) and GG live: in the sky it never lies or kneels on the cloud tops. The true form's end-of-Fall clips use no
## floor drawing (land_*, breath_*, reachup_*: on all fours).
func test_the_true_form_never_kneels_in_the_sky() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DesireVisual.DIR_TRUE + "desire.json")) as Dictionary
	var names: Array = meta["frame_names"]
	for clip: String in ["true_impact", "true_downed", "true_spare_reach", "true_dive", "idle"]:
		for f: Variant in ((meta["animations"] as Dictionary)[clip] as Dictionary)["tick_to_frame"] as Array:
			var n: String = str(names[int(f)])
			assert_bool(n.begins_with("land_") or n.begins_with("breath_") or n.begins_with("reachup_")).override_failure_message("%s shows the floor drawing %s" % [clip, n]).is_false()


## Lane A (18:10): `crawl` is the Hunger walking on all fours on the deck (8 real drawings), every drawing's planted claw or foot on the
## anchor's row (the node's feet), one x for all (no slide inside the cell).
func test_the_ground_crawl_walks_on_all_fours_on_the_anchor_row() -> void:
	var d: Dictionary = _sheet()
	var a: Dictionary = (d["animations"] as Dictionary)["crawl"] as Dictionary
	assert_bool(bool(a["loop"])).is_true()
	var names: Array = d["frame_names"]
	var frames: Array = d["frames"]
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/bosses/desire_r15/desire.png"))
	var seen: Dictionary = {}
	for f: Variant in a["tick_to_frame"] as Array:
		seen[int(f)] = true
	assert_int(seen.size()).is_equal(8)
	for fi: Variant in seen.keys():
		var r: Dictionary = (frames[int(fi)] as Dictionary)["frame"] as Dictionary
		var cell: Image = img.get_region(Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])))
		var used: Rect2i = cell.get_used_rect()
		assert_int(used.end.y - 1).override_failure_message("%s: its lowest pixel is on row %d, not the anchor's 121" % [names[int(fi)], used.end.y - 1]).is_equal(121)
		var feet: Array = ((d["sockets"] as Dictionary)[names[int(fi)]] as Dictionary)["feet"]
		assert_int(int(feet[1])).is_equal(122)
