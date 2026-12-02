extends GdUnitTestSuite
## Run 40 lane B: S6's way back up is a CLIMB (docs/goal40/ITER_B.md), not one ring chain. The layout's own route (data/snow/mountain_r38.json) must keep every step
## in the hero's reach (snowlib.Walker's numbers: a jump <= 66 up / 150 across, a double jump <= 125 up / 250 across, a dash <= 340 across; the hook's 240 px range, kept
## to <= 230 between anchors), and lane E's rule for the climb (18:40): no enemy beside a ring or on a hook line; the pair stands on a level rest ledge >= 200 px.
## The checker runs on a broken copy too (a ring moved out of reach, an enemy on the chain): the proof it can fail.

const DATA: String = "res://data/snow/mountain_r38.json"
const HOOK_MAX: float = 230.0
const CHEST: float = 30.0


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary


## Every problem the climb has, as text lines (empty = clean).
func _problems(d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var route: Array = d.get("route", []) as Array
	var rings: Array[Vector2] = []
	for iv: Variant in (d.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "ring":
			rings.append(Vector2(float(it["x"]), float(it["y"])))
	var segs: Array = []  # hook lines: [from, to]
	var cy: float = float(d.get("start_y", -760.0))  # the mouth: the descent first
	var climbing: bool = false
	for sv: Variant in route:
		var st: Dictionary = sv as Dictionary
		var op: String = String(st.get("op", ""))
		if op == "walk" and cy >= 319.0:
			climbing = true  # the cavern floor: the climb starts here
		if not climbing:
			if st.has("ty"):
				cy = float(st["ty"])
			continue
		if op == "jump":
			var up: float = cy - float(st["ty"])
			var dx: float = absf(float(st["tx"]) - float(st["x"]))
			if up > 125.0 or dx > 340.0:
				out.append("jump out of reach at x %d: up %d across %d" % [int(st["x"]), int(up), int(dx)])
			if up > 66.0 and int(st.get("dj", 0)) != 1:
				out.append("jump at x %d rises %d with no double jump" % [int(st["x"]), int(up)])
			if dx > 250.0 and int(st.get("dash", 0)) != 1:
				out.append("jump at x %d crosses %d with no dash" % [int(st["x"]), int(dx)])
		elif op == "hook":
			var anchors: Array[Vector2] = [Vector2(float(st["rx"]), float(st["ry"]))]
			for mv: Variant in (st.get("more", []) as Array):
				var m: Array = mv as Array
				anchors.append(Vector2(float(m[0]), float(m[1])))
			var from: Vector2 = Vector2(float(st["x"]), cy - CHEST)
			for a: Vector2 in anchors:
				if from.distance_to(a) > HOOK_MAX:
					out.append("hook from (%d,%d) to (%d,%d): %d px > %d" % [int(from.x), int(from.y), int(a.x), int(a.y), int(from.distance_to(a)), int(HOOK_MAX)])
				var known: bool = false
				for r: Vector2 in rings:
					if r.distance_to(a) < 1.0:
						known = true
				if not known:
					out.append("hook aims at (%d,%d): no ring there" % [int(a.x), int(a.y)])
				segs.append([from, a])
				from = a
		if st.has("ty"):
			cy = float(st["ty"])
	if segs.is_empty():
		out.append("the climb has no hook (the chains are its middle room)")
	for iv: Variant in (d.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) != "spawn" or String(it.get("kind", "")) == "ram":
			continue
		var at: Vector2 = Vector2(float(it["x"]), float(it["y"]))
		for r: Vector2 in rings:
			if at.distance_to(r) < 110.0:
				out.append("%s stands %d px from a ring" % [String(it.get("id", "")), int(at.distance_to(r))])
		for sg: Variant in segs:
			var pair: Array = sg as Array
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(at + Vector2(0.0, -20.0), pair[0] as Vector2, pair[1] as Vector2)
			if q.distance_to(at + Vector2(0.0, -20.0)) < 60.0:
				out.append("%s is on a hook line" % String(it.get("id", "")))
	return out


## The level run (px) of the ground polylines at y round x.
func _level_run(d: Dictionary, x: float, y: float) -> float:
	for gv: Variant in (d.get("ground", []) as Array):
		var g: Array = gv as Array
		for i: int in range(g.size() - 1):
			var a: Array = g[i] as Array
			var b: Array = g[i + 1] as Array
			if float(a[0]) <= x and x <= float(b[0]):
				var lo: float = x
				var hi: float = x
				for j: int in range(i, -1, -1):
					var p: Array = g[j] as Array
					if absf(float(p[1]) - y) > 3.0:
						break
					lo = float(p[0])
				for j: int in range(i + 1, g.size()):
					var p2: Array = g[j] as Array
					if absf(float(p2[1]) - y) > 3.0:
						break
					hi = float(p2[0])
				return hi - lo
	return 0.0


func test_the_climb_is_in_reach_and_fair() -> void:
	var d: Dictionary = _data()
	var probs: Array[String] = _problems(d)
	assert_array(probs).override_failure_message("S6 climb: %s" % "; ".join(probs)).is_empty()
	var hooks: int = 0
	var jumps_up: int = 0
	for sv: Variant in (d["route"] as Array):
		var st: Dictionary = sv as Dictionary
		if String(st.get("op", "")) == "hook":
			hooks += 1
		elif String(st.get("op", "")) == "jump" and float(st.get("ty", 999.0)) < 300.0:
			jumps_up += 1
	assert_int(hooks).override_failure_message("a climb, not one chain: %d hook steps" % hooks).is_greater_equal(2)
	assert_int(jumps_up).override_failure_message("a climb has its own jumps: %d" % jumps_up).is_greater_equal(6)
	var ids: Array[String] = []
	for cv: Variant in (d["checkpoints"] as Array):
		ids.append(String((cv as Dictionary)["id"]))
	assert_bool(ids.has("cp_s6_mid")).override_failure_message("a checkpoint halfway up the climb: %s" % str(ids)).is_true()


func test_the_pair_has_a_level_rest_ledge() -> void:
	var d: Dictionary = _data()
	for iv: Variant in (d["items"] as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("id", "")) == "s6_g":
			var run: float = _level_run(d, float(it["x"]), float(it["y"]))
			assert_float(run).override_failure_message("the Bell's ledge is %d px level (E: >= 200)" % int(run)).is_greater_equal(200.0)
			return
	fail("no s6_g spawn")


func test_the_checker_catches_a_broken_climb() -> void:
	var d: Dictionary = _data()
	var bad: Dictionary = d.duplicate(true)
	for sv: Variant in (bad["route"] as Array):
		var st: Dictionary = sv as Dictionary
		if String(st.get("op", "")) == "hook":
			st["rx"] = float(st["rx"]) - 400.0  # a ring out of reach (and no ring there)
			break
	for iv: Variant in (bad["items"] as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "ring":
			var w: Dictionary = {"k": "spawn", "kind": "wisp", "id": "test_wisp", "x": float(it["x"]) + 20.0, "y": float(it["y"])}
			(bad["items"] as Array).append(w)
			break
	var probs: Array[String] = _problems(bad)
	var reach: bool = false
	var near: bool = false
	for p: String in probs:
		if p.contains("px >"):
			reach = true
		if p.contains("test_wisp"):
			near = true
	assert_bool(reach).override_failure_message("a ring 400 px off must fail: %s" % str(probs)).is_true()
	assert_bool(near).override_failure_message("an enemy beside a ring must fail: %s" % str(probs)).is_true()
