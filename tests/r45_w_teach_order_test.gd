extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "like Zelda ... where you unlock something new and it immediately challenges you with that item in a natural way"): the DASH is shown, tried, used and combined in this order on the Forest's
## stretch (docs/goal30/BEATS.md row 11 and the room_design law "show, try safely, use under pressure"): the key is found (DASH_SPOT) BEFORE the pit it opens; the pit (190 px, wider than a jump) has
## no enemy over it or on its lips (tried where failure is cheap: a fall is a respawn); the first enemy after the pit stands within 400 px of its far lip (used under pressure at once); and a later screen
## combines it (a second enemy kind after that). Read from the level's own constants and the chunk rows, so a move of any of them is caught here.

const S4: String = "res://rooms/forest/chunks/s4.tscn"
const S5: String = "res://rooms/forest/chunks/s5.tscn"
const S4_X0: float = 2560.0  ## chunk s4 starts here (five screens of 640 and the edge)


func _rows(path: String, key: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var txt: String = FileAccess.get_file_as_string(path)
	var re: RegEx = RegEx.create_from_string(key + ' = Array\\[Dictionary\\]\\(\\[(.*)\\]\\)')
	var m: RegExMatch = re.search(txt)
	if m == null:
		return out
	for r: RegExMatch in RegEx.create_from_string('"scene": "([^"]+)", "x": ([0-9.]+)').search_all(m.get_string(1)):
		out.append(Vector2(float(r.get_string(2)), float(String(r.get_string(1)).hash() % 1000)))  # y holds a hash of the scene, only to tell kinds apart
	return out


func test_a_the_dash_is_found_before_the_pit_and_the_pit_is_empty() -> void:
	assert_float(ForestLevel.DASH_SPOT.x).override_failure_message("the key is found before the pit it opens").is_less(ForestLevel.PIT_X0)
	assert_float(ForestLevel.PIT_X1 - ForestLevel.PIT_X0).override_failure_message("a gap wider than a jump").is_greater_equal(150.0)
	for r: Vector2 in _rows(S4, "r30_enemies"):
		var wx: float = S4_X0 + r.x
		assert_bool(wx > ForestLevel.PIT_X0 - 40.0 and wx < ForestLevel.PIT_X1 + 10.0).override_failure_message("an enemy at x %d over / on the lips of the pit (tried where failure is cheap)" % roundi(wx)).is_false()


func test_b_the_first_enemy_after_the_pit_is_close_and_a_later_screen_combines() -> void:
	var rows: Array[Vector2] = _rows(S4, "r30_enemies")
	var first: float = INF
	for r: Vector2 in rows:
		first = minf(first, S4_X0 + r.x)
	assert_bool(first < INF).is_true()
	assert_float(first - ForestLevel.PIT_X1).override_failure_message("the first enemy after the pit must be within 400 px of its far lip (used under pressure at once)").is_less_equal(400.0)
	assert_float(first).is_greater(ForestLevel.PIT_X1 - 1.0)
	var kinds: Dictionary = {}
	for r2: Vector2 in rows + _rows(S5, "r30_enemies"):
		kinds[int(r2.y)] = true
	assert_int(kinds.size()).override_failure_message("a later screen combines two enemy kinds after the pit").is_greater_equal(2)


# ---- the DOUBLE JUMP (given after the Sapheart, so the Snow trail is where it is shown, tried, used and combined; docs/goal30/BEATS.md row 12)
const SNOW_TRAIL: String = "res://data/snow/trail_r38.json"


## True when the first double-jump crossing comes before the first crossing that also needs the dash (shown / tried / used alone, THEN combined).
static func order_ok(first_dj_x: float, first_combined_x: float) -> bool:
	return first_dj_x < first_combined_x


func _trail() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SNOW_TRAIL)) as Dictionary


func test_c_the_double_jump_crossing_comes_alone_before_the_one_that_needs_the_dash_too() -> void:
	assert_bool(order_ok(1928.0, 3466.0)).is_true()
	assert_bool(order_ok(3466.0, 1928.0)).override_failure_message("the check can fail: a combined crossing first is wrong").is_false()
	var first_dj: float = INF
	var first_combined: float = INF
	for r: Dictionary in (_trail()["route"] as Array):
		if int(r.get("dj", 0)) == 1:
			first_dj = minf(first_dj, float(r["x"]))
			if int(r.get("dash", 0)) == 1:
				first_combined = minf(first_combined, float(r["x"]))
	assert_bool(first_dj < INF and first_combined < INF).is_true()
	assert_bool(order_ok(first_dj, first_combined)).override_failure_message("the first double jump crossing (x %d) must come before the first dash + double jump crossing (x %d)" % [roundi(first_dj), roundi(first_combined)]).is_true()


func test_d_the_first_double_jump_pit_is_empty_and_an_enemy_follows_within_400_px() -> void:
	var d: Dictionary = _trail()
	var first_dj: float = INF
	for r: Dictionary in (d["route"] as Array):
		if int(r.get("dj", 0)) == 1:
			first_dj = minf(first_dj, float(r["x"]))
	var pit: Array = []
	for p: Array in (d["pits"] as Array):
		if float(p[0]) >= first_dj - 60.0 and float(p[0]) <= first_dj + 60.0:
			pit = p
	assert_bool(not pit.is_empty()).override_failure_message("the first double jump crossing is over a pit").is_true()
	var after: float = INF
	for it: Dictionary in (d["items"] as Array):
		if String(it.get("k", "")) != "spawn":
			continue
		var x: float = float(it["x"])
		assert_bool(x > float(pit[0]) - 40.0 and x < float(pit[1]) + 10.0).override_failure_message("an enemy at x %d over / on the lips of the first double jump pit (tried where failure is cheap)" % roundi(x)).is_false()
		if x >= float(pit[1]):
			after = minf(after, x)
	assert_bool(after < INF).is_true()
	assert_float(after - float(pit[1])).override_failure_message("the first enemy after the pit must be within 400 px of its far lip (used under pressure at once)").is_less_equal(400.0)
