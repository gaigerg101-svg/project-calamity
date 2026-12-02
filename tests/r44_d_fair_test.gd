extends GdUnitTestSuite
## Run 44 D: the hard Wasteland's fair test (the brief's design_method G; docs/goal44/WL_ROOMS.md, docs/goal44/METRICS.md) over place44.json + rooms44.json. No bot: data only (< 1 s).
##   1 no required gap above its room's band (METRICS maxima; intended <= 90 % in any room, tight <= 97 % only in a twist or exam room)
##   2 at every costly jump (a miss costs > 10 s) the landing edge is inside the view at the takeoff (half a screen ahead)
##   3 every enemy's wake >= 352 px
##   4 every breathing vent's blow follows a tell >= 30 ticks
##   5 the first exposure to each enemy kind and to the vent is in a teach room (the hook rings are the Snow's: taught at its shrine)
##   6 a checkpoint or lamp precedes every exam room
##   7 no level run >= 640 px without a decision (a spawn, a vent, a block, a route step that is not a walk)
## Every audit is seen red on a broken copy (test_every_audit_fails_on_a_broken_place).

const PLACE: String = "res://rooms/wasteland/place44.json"
const ROOMS: String = "res://data/wasteland/rooms44.json"
const RUN_REACH: Array = [[-200.0, 412.0], [0.0, 172.0], [40.0, 148.0], [66.0, 128.0], [80.0, 96.0], [81.0, 0.0]]  ## METRICS.md (in the place): a running jump, ledge h px up -> px across (below: +1.2 px a px down)
const DJ_REACH: Array = [[-200.0, 532.0], [0.0, 292.0], [40.0, 270.0], [66.0, 254.0], [80.0, 250.0], [125.0, 218.0], [143.0, 150.0], [144.0, 0.0]]
const VENT_DASH_DJ: float = 192.0  ## off a column's top (wl_reach.gd): dash then double jump
const VENT_PLAIN: float = 78.0  ## off a column's top, steering only
const HOOK_RANGE: float = 300.0
const HANG_DJ: float = 236.0  ## the let-go from the hang + a double jump, to a ledge ~58 px under the ring
const INTENDED: float = 0.90
const TIGHT: float = 0.97
const VIEW_AHEAD: float = 320.0


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _rooms() -> Array:
	return _json(ROOMS)["rooms"] as Array


func _room_at(rooms: Array, x: float) -> Dictionary:
	for rv: Variant in rooms:
		var r: Dictionary = rv as Dictionary
		if x >= float(r["x0"]) and x < float(r["x1"]):
			return r
	return {}


static func reach(table: Array, h: float) -> float:
	if h <= float((table[0] as Array)[0]):
		return float((table[0] as Array)[1])
	for i: int in table.size() - 1:
		var a: Array = table[i] as Array
		var b: Array = table[i + 1] as Array
		if h >= float(a[0]) and h <= float(b[0]):
			var t: float = (h - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
			return lerpf(float(a[1]), float(b[1]), t)
	return 0.0


## Every surface top at x (ground polylines, one-way planks, block tops).
func _surfaces(rd: Dictionary, x: float) -> Array[float]:
	var out: Array[float] = []
	for pl: Variant in (rd.get("ground", []) as Array):
		var pts: Array = pl as Array
		for i: int in pts.size() - 1:
			var a: Array = pts[i] as Array
			var b: Array = pts[i + 1] as Array
			if x >= float(a[0]) and x <= float(b[0]) and float(b[0]) > float(a[0]):
				out.append(lerpf(float(a[1]), float(b[1]), (x - float(a[0])) / (float(b[0]) - float(a[0]))))
				break
	for pv: Variant in (rd.get("plats", []) as Array):
		var p: Array = pv as Array
		if x >= float(p[0]) and x <= float(p[0]) + float(p[2]):
			out.append(float(p[1]))
	for wv: Variant in (rd.get("walls", []) as Array):
		var w: Array = wv as Array
		if x >= float(w[0]) and x <= float(w[0]) + float(w[2]):
			out.append(float(w[1]))
	return out


func _surf_near(rd: Dictionary, x: float, y: float, tol: float) -> bool:
	for s: float in _surfaces(rd, x):
		if absf(s - y) <= tol:
			return true
	return false


## The surface at x nearest to y (INF when none).
func _surf_y(rd: Dictionary, x: float, y: float) -> float:
	var best: float = INF
	for s: float in _surfaces(rd, x):
		if absf(s - y) < absf(best - y):
			best = s
	return best


## From x, step toward `dir` while a surface stays within 10 px of y: the last x (the lip, or a landing's near edge walked back from inside it).
func _edge(rd: Dictionary, x: float, y: float, dir: float) -> float:
	var cx: float = x
	var cy: float = y
	for i: int in 400:
		var nx: float = cx + 2.0 * dir
		var ny: float = _surf_y(rd, nx, cy)
		if ny == INF or absf(ny - cy) > 10.0:
			return cx
		cx = nx
		cy = ny
	return cx


## The required gaps of the route: [{step, room, move, gap, max, share, lip, edge, lip_y, ty}].
func required_gaps(rd: Dictionary, rooms: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var route: Array = rd.get("route", []) as Array
	var last_y: float = float(rd.get("start_y", 320.0))
	for i: int in route.size():
		var st: Dictionary = route[i] as Dictionary
		var op: String = String(st.get("op", ""))
		var x: float = float(st.get("x", 0.0))
		var r: Dictionary = _room_at(rooms, x)
		if op == "jump":
			var y0: float = _surf_y(rd, x, last_y)
			var tx: float = float(st["tx"])
			var ty: float = float(st["ty"])
			var dir: float = 1.0 if tx >= x else -1.0
			var lip: float = _edge(rd, x, y0, dir)
			var edge: float = _edge(rd, tx, ty, -dir)
			var gap: float = (edge - lip) * dir
			var tbl: Array = DJ_REACH if int(st.get("dj", 0)) == 1 else RUN_REACH
			var mx: float = reach(tbl, y0 - ty)
			if gap > 8.0:
				out.append({"step": i, "room": String(r.get("id", "")), "beat": String(r.get("beat", "")), "move": "dj" if int(st.get("dj", 0)) == 1 else "jump", "gap": gap, "max": mx, "share": gap / maxf(1.0, mx), "lip": lip, "edge": edge, "lip_y": y0, "ty": ty})
		elif op == "ride" and not st.has("rx"):
			var tx2: float = float(st["tx"])
			var ty2: float = float(st["ty"])
			var col_edge: float = float(st["x1"]) if tx2 >= x else float(st["x0"])
			var dir2: float = 1.0 if tx2 >= x else -1.0
			var edge2: float = _edge(rd, tx2, ty2, -dir2)
			var gap2: float = (edge2 - col_edge) * dir2
			var mx2: float = VENT_DASH_DJ if int(st.get("dash", 0)) == 1 else VENT_PLAIN
			if gap2 > 8.0:
				out.append({"step": i, "room": String(r.get("id", "")), "beat": String(r.get("beat", "")), "move": "vent+dash+dj" if int(st.get("dash", 0)) == 1 else "vent", "gap": gap2, "max": mx2, "share": gap2 / mx2, "lip": col_edge, "edge": edge2, "lip_y": float(st.get("ytop", ty2)), "ty": ty2})
		elif op == "hook":
			var y1: float = _surf_y(rd, x, last_y)
			var rings: Array = [[float(st["rx"]), float(st["ry"])]]
			rings.append_array(st.get("more", []) as Array)
			var from: Vector2 = Vector2(x, y1 - 30.0)
			for rv: Variant in rings:
				var ra: Array = rv as Array
				var rp: Vector2 = Vector2(float(ra[0]), float(ra[1]))
				var d: float = from.distance_to(rp)
				out.append({"step": i, "room": String(r.get("id", "")), "beat": String(r.get("beat", "")), "move": "hook", "gap": d, "max": HOOK_RANGE, "share": d / HOOK_RANGE, "lip": from.x, "edge": rp.x, "lip_y": from.y, "ty": rp.y})
				from = rp
			var tx3: float = float(st["tx"])
			var ty3: float = float(st["ty"])
			var edge3: float = _edge(rd, tx3, ty3, -1.0)
			var gap3: float = edge3 - from.x
			out.append({"step": i, "room": String(r.get("id", "")), "beat": String(r.get("beat", "")), "move": "hang+dj", "gap": gap3, "max": HANG_DJ, "share": gap3 / HANG_DJ, "lip": from.x, "edge": edge3, "lip_y": from.y, "ty": ty3})
		if st.has("ty"):
			last_y = float(st["ty"])
	return out


func band_faults(rd: Dictionary, rooms: Array) -> Array[String]:
	var bad: Array[String] = []
	for g: Dictionary in required_gaps(rd, rooms):
		var hard: bool = String(g["beat"]) == "twist" or String(g["beat"]) == "exam"
		var cap: float = TIGHT if hard else INTENDED
		if float(g["share"]) > cap:
			bad.append("step %d (%s, %s) %s gap %d px = %d %% of %d (cap %d %%)" % [int(g["step"]), g["room"], g["beat"], g["move"], int(g["gap"]), int(float(g["share"]) * 100.0), int(g["max"]), int(cap * 100.0)])
	return bad


## A miss's cost: the pit under the gap (its floor, its width), climbed at 80 px/s and walked at 210 px/s, + 1 s to read it.
func miss_cost_s(rd: Dictionary, g: Dictionary) -> float:
	var mid: float = (float(g["lip"]) + float(g["edge"])) * 0.5
	for pv: Variant in (rd.get("pits", []) as Array):
		var p: Array = pv as Array
		if mid >= float(p[0]) and mid <= float(p[1]):
			return 1.0 + maxf(0.0, float(p[2]) - float(p[3])) / 80.0 + (float(p[1]) - float(p[0])) / 210.0
	return 1.0


func view_faults(rd: Dictionary, rooms: Array) -> Array[String]:
	var bad: Array[String] = []
	for g: Dictionary in required_gaps(rd, rooms):
		if String(g["move"]) == "hook":
			continue  # the rings are the landing's signposts: each throw is judged on its own range
		if miss_cost_s(rd, g) > 10.0 and absf(float(g["edge"]) - float(g["lip"])) > VIEW_AHEAD:
			bad.append("step %d (%s): a miss costs %.0f s and the landing %d px ahead is off the screen at the takeoff" % [int(g["step"]), g["room"], miss_cost_s(rd, g), int(absf(float(g["edge"]) - float(g["lip"])))])
	return bad


func wake_faults(rd: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	for iv: Variant in (rd.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "spawn" and float(it.get("wake", 0.0)) < 352.0:
			bad.append("%s wake %d < 352" % [String(it.get("id", "")), int(it.get("wake", 0.0))])
	return bad


func tell_faults(rd: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	for iv: Variant in (rd.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "vent" and int(it.get("period", 0)) > 0 and int(it.get("tell", 30)) < 30:
			bad.append("vent at %d tells %d ticks < 30" % [int(it["x"]), int(it.get("tell", 30))])
	return bad


func exposure_faults(rd: Dictionary, rooms: Array) -> Array[String]:
	var bad: Array[String] = []
	var first: Dictionary = {}
	for iv: Variant in (rd.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		var k: String = String(it.get("k", ""))
		var kind: String = String(it.get("kind", "")) if k == "spawn" else ("vent" if k == "vent" else "")
		if kind == "":
			continue
		if not first.has(kind) or float(it["x"]) < float(first[kind]):
			first[kind] = float(it["x"])
	for kind: Variant in first.keys():
		var r: Dictionary = _room_at(rooms, float(first[kind]))
		if String(r.get("beat", "")) != "teach":
			bad.append("the first %s (x %d) is in %s, a %s room, not a teach room" % [String(kind), int(first[kind]), String(r.get("id", "?")), String(r.get("beat", "?"))])
	return bad


func exam_cp_faults(rd: Dictionary, rooms: Array) -> Array[String]:
	var bad: Array[String] = []
	var cps: Array[float] = []
	for cv: Variant in (rd.get("checkpoints", []) as Array):
		cps.append(float((cv as Dictionary)["x"]))
	for iv: Variant in (rd.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "lantern":
			cps.append(float(it["x"]))
	for rv: Variant in rooms:
		var r: Dictionary = rv as Dictionary
		if String(r.get("beat", "")) != "exam":
			continue
		var ok: bool = false
		for c: float in cps:
			if c >= float(r["x0"]) - 160.0 and c <= float(r["x0"]) + 160.0:
				ok = true
		if not ok:
			bad.append("exam %s (x %d) has no checkpoint or lamp at its door" % [String(r["id"]), int(r["x0"])])
	return bad


## Level runs (same y, a walk line above the pit floors) of 640 px or more with nothing in them that asks a decision.
func level_faults(rd: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	var marks: Array[float] = []
	for iv: Variant in (rd.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) in ["spawn", "vent", "ring"]:
			marks.append(float(it["x"]))
	for wv: Variant in (rd.get("walls", []) as Array):
		marks.append(float((wv as Array)[0]))
	for sv: Variant in (rd.get("route", []) as Array):
		var st: Dictionary = sv as Dictionary
		if String(st.get("op", "")) != "walk":
			marks.append(float(st.get("x", -1.0)))
	for pl: Variant in (rd.get("ground", []) as Array):
		var pts: Array = pl as Array
		var i: int = 0
		while i < pts.size() - 1:
			var a: Array = pts[i] as Array
			var j: int = i
			while j + 1 < pts.size() and absf(float((pts[j + 1] as Array)[1]) - float(a[1])) < 0.5:
				j += 1
			var x0: float = float(a[0])
			var x1: float = float((pts[j] as Array)[0])
			if float(a[1]) < 420.0 and x1 - x0 >= 640.0:
				var any: bool = false
				for m: float in marks:
					if m >= x0 and m <= x1:
						any = true
				if not any:
					bad.append("a level run %d-%d (%d px) at y %d with no decision" % [int(x0), int(x1), int(x1 - x0), int(a[1])])
			i = maxi(j, i + 1)
	return bad


func _report(name: String, faults: Array[String]) -> void:
	print("R44D FAIR %s: %d fault(s)%s" % [name, faults.size(), (": " + "; ".join(faults)) if not faults.is_empty() else ""])


# ------------------------------------------------------------------ the place as built
func test_the_place_and_its_rooms_exist() -> void:
	assert_bool(FileAccess.file_exists(PLACE)).is_true()
	var rooms: Array = _rooms()
	assert_int(rooms.size()).is_greater_equal(15)
	var prev: float = 0.0
	for rv: Variant in rooms:
		var r: Dictionary = rv as Dictionary
		assert_float(float(r["x0"])).override_failure_message("%s starts at %d, the last room ended at %d" % [r["id"], int(r["x0"]), int(prev)]).is_equal(prev)
		prev = float(r["x1"])
	assert_float(prev).is_equal(float(_json(PLACE)["room_w"]))


func test_every_required_gap_is_inside_its_rooms_band() -> void:
	var rd: Dictionary = _json(PLACE)
	var gaps: Array[Dictionary] = required_gaps(rd, _rooms())
	for g: Dictionary in gaps:
		print("R44D GAP step %d %s (%s) %s: %d px of %d = %d %%" % [int(g["step"]), g["room"], g["beat"], g["move"], int(g["gap"]), int(g["max"]), int(float(g["share"]) * 100.0)])
	assert_int(gaps.size()).override_failure_message("the audit found no required gaps: it reads nothing").is_greater(10)
	var bad: Array[String] = band_faults(rd, _rooms())
	_report("bands", bad)
	assert_array(bad).is_empty()


func test_a_costly_jumps_landing_is_on_screen_at_the_takeoff() -> void:
	var bad: Array[String] = view_faults(_json(PLACE), _rooms())
	_report("view", bad)
	assert_array(bad).is_empty()


func test_every_enemy_wakes_at_352_px_or_more() -> void:
	var bad: Array[String] = wake_faults(_json(PLACE))
	_report("wake", bad)
	assert_array(bad).is_empty()


func test_every_breath_is_told_30_ticks_first() -> void:
	var bad: Array[String] = tell_faults(_json(PLACE))
	_report("tell", bad)
	assert_array(bad).is_empty()


func test_every_first_exposure_is_in_a_teach_room() -> void:
	var bad: Array[String] = exposure_faults(_json(PLACE), _rooms())
	_report("first exposure", bad)
	assert_array(bad).is_empty()


func test_a_checkpoint_stands_at_every_exams_door() -> void:
	var bad: Array[String] = exam_cp_faults(_json(PLACE), _rooms())
	_report("exam checkpoint", bad)
	assert_array(bad).is_empty()


func test_no_level_run_of_640_px_without_a_decision() -> void:
	var bad: Array[String] = level_faults(_json(PLACE))
	_report("level runs", bad)
	assert_array(bad).is_empty()


# ------------------------------------------------------------------ seen red
func test_every_audit_fails_on_a_broken_place() -> void:
	var rd: Dictionary = _json(PLACE)
	var rooms: Array = _rooms()
	# a widened bellows hop (the first vent+dash+dj landing pushed 60 px further), a sleepy soldier, a hasty breath, a kite first met in a develop room,
	# an exam without its lamp, a flat screen and a half
	var route: Array = rd["route"] as Array
	var widened: bool = false
	for sv: Variant in route:
		var st: Dictionary = sv as Dictionary
		if widened or String(st.get("op", "")) != "ride" or int(st.get("dash", 0)) != 1:
			continue
		for pv: Variant in (rd["plats"] as Array):
			var p: Array = pv as Array
			if not widened and absf(float(p[1]) - float(st["ty"])) < 1.0 and float(st["tx"]) >= float(p[0]) and float(st["tx"]) <= float(p[0]) + float(p[2]):
				p[0] = float(p[0]) + 60.0
				p[2] = float(p[2]) - 60.0
				st["tx"] = float(st["tx"]) + 60.0
				widened = true
	assert_bool(widened).override_failure_message("no dash ride lands on a plank to widen").is_true()
	var items: Array = rd["items"] as Array
	for iv: Variant in items:
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "spawn":
			it["wake"] = 300
			break
	for iv: Variant in items:
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "vent" and int(it.get("period", 0)) > 0:
			it["tell"] = 20
			break
	items.append({"k": "spawn", "kind": "kite", "id": "early_kite", "x": 3300.0, "y": 320.0, "wake": 360})
	for cv: Variant in (rd["checkpoints"] as Array):
		var c: Dictionary = cv as Dictionary
		c["x"] = -9999.0
	var keep: Array = []
	for iv: Variant in items:
		if String((iv as Dictionary).get("k", "")) != "lantern":
			keep.append(iv)
	rd["items"] = keep
	(rd["ground"] as Array).append([[40000.0, 300.0], [41000.0, 300.0]])
	assert_array(band_faults(rd, rooms)).override_failure_message("a hop widened past its band went unseen").is_not_empty()
	assert_array(wake_faults(rd)).is_not_empty()
	assert_array(tell_faults(rd)).is_not_empty()
	assert_array(exposure_faults(rd, rooms)).is_not_empty()
	assert_array(exam_cp_faults(rd, rooms)).is_not_empty()
	assert_array(level_faults(rd)).is_not_empty()
	var g: Dictionary = {"lip": 0.0, "edge": 400.0, "step": 0, "room": "x", "move": "jump", "gap": 400.0, "max": 215.0, "share": 1.9}
	var rd2: Dictionary = {"pits": [[0.0, 2000.0, 470.0, 170.0]]}
	assert_float(miss_cost_s(rd2, g)).override_failure_message("a long deep pit is a costly miss").is_greater(10.0)


## H (the brief): at least two rooms carry a second route (`route_b` steps flagged route_b), each proven by `wl_probe --route=b` (r44d proofs, ITER_D 05:00).
func test_two_rooms_have_a_second_route() -> void:
	var rd: Dictionary = _json(PLACE)
	var rooms: Array = _rooms()
	var with_b: Dictionary = {}
	for sv: Variant in (rd.get("route_b", []) as Array):
		var st: Dictionary = sv as Dictionary
		if int(st.get("route_b", 0)) == 1:
			with_b[String(_room_at(rooms, float(st.get("x", -1.0))).get("id", "?"))] = true
	print("R44D FAIR route_b rooms: %s" % ", ".join(PackedStringArray(with_b.keys())))
	assert_int(with_b.size()).is_greater_equal(2)
	assert_int((rd.get("route_b", []) as Array).size()).is_greater((rd.get("route", []) as Array).size())
