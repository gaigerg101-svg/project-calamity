extends GdUnitTestSuite
## Run 47 lane A: the Hall's segment folders (assets/bosses/desire_r47/src/hall/, F's format; tools/r47/build_hall.py from tools/r47/clean_desire.py takes).
##   * every <clip>.clip.json: its segments exist, belong to that clip, and their holds sum to the r15 clip's own ticks (timing never changes); loop equals r15's;
##     an "ext" loop is an idle segment of that clip that starts and ends on the clip's last drawing;
##   * every segment: frames.png / glow.png are n cells of 160x128, one socket row per new frame, alpha only 0 and 255, no parry gold and no danger crimson in the body,
##     every opaque pixel in the segment's own recorded ramp, the glow is a subset of the body (same colour), the hand/chest sockets sit on the drawn body.
## The sources live in .gdignore folders (never imported): read through the file system.

const SRC: String = "res://assets/bosses/desire_r47/src/"
const R15: String = "res://assets/bosses/desire_r15/desire.json"
const PHASES: PackedStringArray = ["hall"]
const GOLD: Array[int] = [0xffc934, 0xfff08a, 0xe08a14, 0xe0314a, 0x9a1d3c, 0xff7a66]  ## the parry's gold and the danger crimsons: never in the body
const CELL_W: int = 160
const CELL_H: int = 128

var _r15: Dictionary = {}


func before_test() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(R15))
	_r15 = parsed as Dictionary if parsed is Dictionary else {}


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


func _clip_files(phase: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(SRC + phase):
		if f.ends_with(".clip.json"):
			out.append(f)
	return out


func _r15_clip(clip: String) -> Dictionary:
	return (_r15.get("animations", {}) as Dictionary).get(clip, {}) as Dictionary


func _rgb(c: Color) -> int:
	return (c.r8 << 16) | (c.g8 << 8) | c.b8


func test_clips_keep_the_r15_timing_and_own_their_segments() -> void:
	var n: int = 0
	for phase: String in PHASES:
		for f: String in _clip_files(phase):
			var cj: Dictionary = _json(SRC + phase + "/" + f)
			var clip: String = String(cj.get("clip", ""))
			var r15: Dictionary = _r15_clip(clip)
			assert_bool(r15.is_empty()).override_failure_message(f + ": no r15 clip " + clip).is_false()
			var segs: Array = cj.get("segments", []) as Array
			if segs.is_empty():
				assert_bool(String(cj.get("ext", "")) != "").override_failure_message(f + ": no segments and no ext").is_true()
			var total: int = 0
			for sid: Variant in segs:
				var sj: Dictionary = _json(SRC + phase + "/" + String(sid) + "/seg.json")
				assert_bool(sj.is_empty()).override_failure_message(f + ": missing segment " + String(sid)).is_false()
				assert_str(String(sj.get("clip", ""))).override_failure_message(String(sid) + " belongs to another clip").is_equal(clip)
				for h: Variant in (sj.get("holds", []) as Array):
					assert_int(int(h)).is_greater_equal(1)
					total += int(h)
			if not segs.is_empty():
				assert_int(total).override_failure_message(clip + ": holds sum " + str(total) + " vs r15 ticks " + str((r15.get("tick_to_frame", []) as Array).size())).is_equal((r15.get("tick_to_frame", []) as Array).size())
				assert_bool(bool(cj.get("loop", false)) == bool(r15.get("loop", false))).override_failure_message(clip + ": loop differs from r15").is_true()
			var ext: String = String(cj.get("ext", ""))
			if ext != "":
				var ej: Dictionary = _json(SRC + phase + "/" + ext + "/seg.json")
				assert_str(String(ej.get("kind", ""))).override_failure_message(ext + ": an ext loop is idle").is_equal("idle")
				assert_str(String(ej.get("clip", ""))).is_equal(clip)
				var seq: Array = ej.get("sequence", []) as Array
				assert_bool(seq.size() >= 3).is_true()
				var first: Dictionary = seq[0] as Dictionary
				var last: Dictionary = seq[seq.size() - 1] as Dictionary
				assert_bool(first.has("ref") and last.has("ref") and int(first["ref"]) == int(last["ref"])).override_failure_message(ext + ": starts and ends on one drawing").is_true()
				if segs.is_empty():
					var t: Array = r15.get("tick_to_frame", []) as Array
					assert_int(int(first["ref"])).override_failure_message(ext + ": r15's last drawing of " + clip).is_equal(int(t[t.size() - 1]))
			n += 1
	assert_int(n).override_failure_message("hall clips found: " + str(n)).is_greater_equal(14)


func test_segment_drawings_are_clean_look_c() -> void:
	var nseg: int = 0
	for phase: String in PHASES:
		for sid: String in DirAccess.get_directories_at(SRC + phase):
			var dir: String = SRC + phase + "/" + sid + "/"
			if not FileAccess.file_exists(dir + "seg.json"):
				continue
			var sj: Dictionary = _json(dir + "seg.json")
			var n: int = int(sj.get("n", 0))
			var ramp: Dictionary = {}
			for c: Variant in ((sj.get("source", {}) as Dictionary).get("ramp", []) as Array):
				var a: Array = c as Array
				ramp[(int(a[0]) << 16) | (int(a[1]) << 8) | int(a[2])] = true
			assert_int(ramp.size()).override_failure_message(sid + ": no ramp recorded").is_greater(8)
			var socks: Array = sj.get("sockets", []) as Array
			assert_int(socks.size()).override_failure_message(sid + ": sockets vs frames").is_equal(n)
			var body: Image = Image.load_from_file(ProjectSettings.globalize_path(dir + "frames.png"))
			var glow: Image = Image.load_from_file(ProjectSettings.globalize_path(dir + "glow.png"))
			assert_bool(body != null and glow != null).override_failure_message(sid + ": frames/glow unreadable").is_true()
			assert_int(body.get_width()).override_failure_message(sid + ": frames width").is_equal(maxi(n, 1) * CELL_W)
			assert_int(body.get_height()).is_equal(CELL_H)
			assert_int(glow.get_width()).is_equal(body.get_width())
			body.convert(Image.FORMAT_RGBA8)
			glow.convert(Image.FORMAT_RGBA8)
			var bd: PackedByteArray = body.get_data()
			var gd: PackedByteArray = glow.get_data()
			var w: int = body.get_width()
			var bad: String = ""
			for i: int in range(0, bd.size(), 4):
				var ba: int = bd[i + 3]
				var ga: int = gd[i + 3]
				if ga > 0 and (ba != 255 or bd[i] != gd[i] or bd[i + 1] != gd[i + 1] or bd[i + 2] != gd[i + 2]):
					bad = "glow pixel %d,%d is not a body pixel" % [(i / 4) % w, (i / 4) / w]
					break
				if ba == 0:
					continue
				if ba != 255:
					bad = "translucent pixel %d,%d" % [(i / 4) % w, (i / 4) / w]
					break
				var k: int = (bd[i] << 16) | (bd[i + 1] << 8) | bd[i + 2]
				if GOLD.has(k):
					bad = "gold / danger colour %06x at %d,%d" % [k, (i / 4) % w, (i / 4) / w]
					break
				if not ramp.has(k):
					bad = "%06x at %d,%d is off the segment's ramp" % [k, (i / 4) % w, (i / 4) / w]
					break
			assert_str(bad).override_failure_message(sid + ": " + bad).is_empty()
			for f: int in n:
				var row: Dictionary = socks[f] as Dictionary
				for key: String in ["hand_r", "palm", "chest"]:
					var p: Array = row[key] as Array
					var ok: bool = false
					for dy: int in range(-1, 2):
						for dx: int in range(-1, 2):
							var px: int = int(p[0]) + dx
							var py: int = int(p[1]) + dy
							if px >= 0 and px < CELL_W and py >= 0 and py < CELL_H and body.get_pixel(f * CELL_W + px, py).a > 0.0:
								ok = true
					assert_bool(ok).override_failure_message("%s frame %d socket %s %s is off the body" % [sid, f, key, p]).is_true()
			nseg += 1
	assert_int(nseg).override_failure_message("hall segments found: " + str(nseg)).is_greater_equal(24)


func test_the_hall_family_is_there_and_opens_on_the_r15_stance() -> void:
	## the census's Hall order (docs/goal47/CENSUS.md): these clips exist, a clip with segments opens on the r15 clip's own first drawing (the CHAIN skip)
	var want: PackedStringArray = ["p1_idle", "p1_drift", "p1_cast_a", "p1_cast_a_release", "p1_cast_b", "p1_cast_b_release", "p1_cast_c", "p1_cast_c_hold", "p1_cast_c_release",
		"p1_cast_recover", "p1_lunge_windup", "p1_lunge_recover", "p1_hurt", "p1_stagger"]
	for clip: String in want:
		var path: String = SRC + "hall/" + clip + ".clip.json"
		assert_bool(FileAccess.file_exists(path)).override_failure_message("no clip file for " + clip).is_true()
		var cj: Dictionary = _json(path)
		var segs: Array = cj.get("segments", []) as Array
		if segs.is_empty():
			continue
		var sj: Dictionary = _json(SRC + "hall/" + String(segs[0]) + "/seg.json")
		var first: Dictionary = (sj.get("sequence", []) as Array)[0] as Dictionary
		var t: Array = _r15_clip(clip).get("tick_to_frame", []) as Array
		assert_bool(first.has("ref")).override_failure_message(clip + ": opens on a new drawing").is_true()
		assert_int(int(first["ref"])).override_failure_message(clip + ": r15 opens on " + str(t[0])).is_equal(int(t[0]))
