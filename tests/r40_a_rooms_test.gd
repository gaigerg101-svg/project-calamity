extends GdUnitTestSuite
## Run 40 A: the Snow's length through rooms (docs/kickoff/V3_RUN_40.md lane A item 1). The shaped trail (data/snow/trail_r38.json, written by
## rooms/snow/_build/build_snow.py) has S1's crown road + laden descent and S2's gorge (the hook ascent, the high road, the plank descent), every new pit is a
## NOTCH in the continuous ground line (a gap() pit floor high in the view is its own slab: dark slits to the base between its caps and the walls), the new
## route steps are within the hero's reach, and S2's last Warden pair stands far enough apart that no spot is inside both 260 px beams (E's fairness ask).
## Data only: no room is loaded.

const TRAIL: String = "res://data/snow/trail_r38.json"
const NEW_BEATS: Array[String] = ["s1_n1", "s1_n2", "s2_n3", "s2_n4", "s2_n5"]
const BEAM_PX: float = 260.0  ## a Warden's beam along its row (data/enemies, Run 37)


func _data(path: String = TRAIL) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _beat(d: Dictionary, id: String) -> Dictionary:
	for b: Variant in (d.get("beats", []) as Array):
		if String((b as Dictionary).get("id", "")) == id:
			return b as Dictionary
	return {}


func _spawn_x(d: Dictionary, id: String) -> float:
	for it: Variant in (d.get("items", []) as Array):
		var item: Dictionary = it as Dictionary
		if String(item.get("k", "")) == "spawn" and String(item.get("id", "")) == id:
			return float(item.get("x", 0.0))
	return -1.0


## Flat slabs (a polyline whose every point has one y) whose top is above y_max and that start inside [x0, x1]: pit floors made by gap() high in the view.
func _cp_x(d: Dictionary, id: String) -> float:
	for c: Variant in (d.get("checkpoints", []) as Array):
		if String((c as Dictionary).get("id", "")) == id:
			return float((c as Dictionary).get("x", 0.0))
	return -1.0


func _slabs(d: Dictionary, x0: float, x1: float, y_max: float) -> int:
	var n: int = 0
	for pl: Variant in (d.get("ground", []) as Array):
		var pts: Array = pl as Array
		if pts.size() < 2:
			continue
		var y0: float = float((pts[0] as Array)[1])
		var flat: bool = true
		for q: Variant in pts:
			if absf(float((q as Array)[1]) - y0) > 0.5:
				flat = false
				break
		var sx: float = float((pts[0] as Array)[0])
		if flat and y0 < y_max and sx >= x0 and sx <= x1:
			n += 1
	return n


func test_the_shaped_trail_has_the_new_rooms_and_room_for_the_high_road() -> void:
	var d: Dictionary = _data()
	assert_float(float(d.get("room_w", 0.0))).is_equal(15360.0)  # S1 + 640 (the crown road), S2 + 2240 (the gorge) + 320 (the Wardens spaced) + 640 (the last crossing)
	assert_float(float(d.get("top", 0.0))).override_failure_message("the camera must reach above the high road (y -345)").is_less_equal(-545.0)
	for id: String in NEW_BEATS:
		assert_bool(_beat(d, id).is_empty()).override_failure_message("no beat %s" % id).is_false()
	var cps: Array[String] = []
	for c: Variant in (d.get("checkpoints", []) as Array):
		cps.append(String((c as Dictionary).get("id", "")))
	for want: String in ["cp_s1_crown", "cp_s2_high", "cp_s2_climber"]:
		assert_bool(cps.has(want)).override_failure_message("no checkpoint %s (have %s)" % [want, str(cps)]).is_true()


func test_the_crown_road_asks_for_the_dash_and_the_gorge_for_a_hook_chain_up() -> void:
	var d: Dictionary = _data()
	var s1_a: float = _cp_x(d, "cp_s1_crown") - 100.0  # the crown road: from tower B's crown on
	var s1_b: float = s1_a + 1200.0
	var s2_a: float = _cp_x(d, "cp_s2_high") - 100.0  # the high road: from the first spire to the far floor
	var s2_b: float = _cp_x(d, "cp_s2_climber")
	assert_float(s1_a).is_greater(0.0)
	assert_float(s2_a).is_greater(0.0)
	var dash_s1: int = 0
	var dash_s2: int = 0
	var chain_up: float = 0.0
	for s: Variant in (d.get("route", []) as Array):
		var st: Dictionary = s as Dictionary
		var op: String = String(st.get("op", ""))
		var x: float = float(st.get("x", 0.0))
		if op == "jump" and int(st.get("dash", 0)) == 1 and ((x >= s1_a and x < s1_b) or (x >= s2_a and x < s2_b)):
			# a new room's dash step really is wider than a double jump (292 px) and within dash + double jump (384 px, the layout keeps 340)
			var dx: float = absf(float(st.get("tx", x)) - x)
			assert_float(dx).override_failure_message("a dash step %d px across at x %d" % [int(dx), int(x)]).is_between(293.0, 340.0)
			if x < s1_b:
				dash_s1 += 1
			else:
				dash_s2 += 1
		if op == "hook" and (st.get("more", []) as Array).size() >= 2:
			chain_up = maxf(chain_up, _floor_y(d, x) - float(st.get("ty", 0.0)))
	assert_int(dash_s1).override_failure_message("the crown road's dash gaps").is_greater_equal(2)
	assert_int(dash_s2).override_failure_message("the high road's dash gap").is_greater_equal(1)
	assert_float(chain_up).override_failure_message("the hook ascent rises %d px" % int(chain_up)).is_greater_equal(250.0)


## The top of the ground at world x (the highest walk line over x in the layout's polylines).
func _floor_y(d: Dictionary, x: float) -> float:
	var best: float = 1.0e9
	for pl: Variant in (d.get("ground", []) as Array):
		var pts: Array = pl as Array
		for i: int in pts.size() - 1:
			var a: Array = pts[i] as Array
			var b: Array = pts[i + 1] as Array
			var ax: float = float(a[0])
			var bx: float = float(b[0])
			if bx > ax and ax <= x and x <= bx:
				best = minf(best, float(a[1]) + (float(b[1]) - float(a[1])) * (x - ax) / (bx - ax))
	return best


func test_every_new_pit_is_a_notch_not_a_slab_high_in_the_view() -> void:
	var d: Dictionary = _data()
	var s1_from: float = _cp_x(d, "cp_s1_crown") - 200.0
	var s1_to: float = s1_from + 1800.0
	var s2_from: float = _cp_x(d, "cp_s2_ring")
	var s2_to: float = _cp_x(d, "cp_s2_climber")
	assert_int(_slabs(d, s1_from, s1_to, 250.0)).override_failure_message("pit slabs in the crown road").is_equal(0)
	assert_int(_slabs(d, s2_from, s2_to, 250.0)).override_failure_message("pit slabs in the gorge").is_equal(0)
	# the check can fail: a gap()-style slab at y 20 in the crown road is found
	var bad: Dictionary = d.duplicate(true)
	(bad["ground"] as Array).append([[s1_from + 800.0, 20.0], [s1_from + 1090.0, 20.0]])
	assert_int(_slabs(bad, s1_from, s1_to, 250.0)).is_equal(1)


func test_the_last_warden_pair_has_no_spot_inside_both_beams() -> void:
	var d: Dictionary = _data()
	var b: float = _spawn_x(d, "s2_b")
	var c: float = _spawn_x(d, "s2_c")
	assert_float(b).is_greater(0.0)
	assert_float(c).is_greater(0.0)
	assert_float(absf(c - b)).override_failure_message("s2_b and s2_c stand %d px apart: a spot between them is inside both 260 px beams" % int(absf(c - b))).is_greater(2.0 * BEAM_PX)
	# Run 38's layout had them 250 px apart (the check can fail)
	var old: Dictionary = _data("res://data/snow/trail.json")
	assert_float(absf(_spawn_x(old, "s2_c") - _spawn_x(old, "s2_b"))).is_less(2.0 * BEAM_PX)


func test_the_new_enemies_stand_on_level_floors_with_nothing_else_near() -> void:
	var d: Dictionary = _data()
	for id: String in ["s1_d", "s2_ram2"]:
		var x: float = _spawn_x(d, id)
		assert_float(x).override_failure_message("no spawn %s" % id).is_greater(0.0)
		for it: Variant in (d.get("items", []) as Array):
			var item: Dictionary = it as Dictionary
			if String(item.get("k", "")) == "spawn" and String(item.get("id", "")) != id:
				assert_float(absf(float(item.get("x", 0.0)) - x)).override_failure_message("%s stands %d px from %s" % [item.get("id", ""), int(absf(float(item.get("x", 0.0)) - x)), id]).is_greater(640.0)
