extends GdUnitTestSuite
## The Leviathan Line's proving strips and the combo section in the real movement lab (night 01 E2): every tape in tests/tapes/relic/
## relic_grapple_*.json is played in rooms/test/movement_lab.tscn and the hero's log says where it ended up, each next to a control that
## shows the section is closed without the relic (or without the double jump). The same tapes make the proof clips.
## Day 01: every tape runs on Classic (the new default) with the re-tuned rope (pull 11 px/f, no boost, hang at the anchor, latching
## refills the air jump and the air dash); the tapes were re-timed for it and each changed assertion says why.

const LAB: String = "res://rooms/test/movement_lab.tscn"
const FLOOR_Y: float = 448.0

var _lab: Node


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"a3_grapple_v2", false)  # Run 03 A3: this suite is about the Night 02 grapple (the new feel has its own tests: r3_a3_test)
	F2Tunables.set_value(&"a3_attack_hooked", false)


func after_test() -> void:
	F2Tunables.end_test()
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Bridge.stop()


func _run(tape_name: String) -> Array[Dictionary]:
	if is_instance_valid(_lab):
		# Day 01: a test that runs two tapes used to leak the first lab, whose hero then played every later tape too
		_lab.get_parent().remove_child(_lab)
		_lab.queue_free()
	var tape: Dictionary = Bridge.load_tape("res://tests/tapes/relic/%s.json" % tape_name)
	Bridge.play(tape)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	while Bridge.playing:
		await get_tree().physics_frame
	var rows: Array[Dictionary] = []
	for r: Dictionary in Bridge.log_rows:
		rows.append(r["Hero"] as Dictionary)
	return rows


func _events(what: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in Bridge.events:
		if e.get("kind", "") == "grapple" and e.get("what", "") == what:
			out.append(e)
	return out


func _hurt_rows(rows: Array[Dictionary]) -> int:
	return MoveKit.count_state(rows, "hurt")


# ------------------------------------------------------------------ L1: the ring gap (26 tiles of spikes)
func test_the_ring_gap_is_crossed_with_two_rings_and_a_slingshot() -> void:
	var rows: Array[Dictionary] = await _run("relic_grapple_gap")
	var last: Dictionary = rows[rows.size() - 1]
	assert_int(int(last["hp"])).override_failure_message("fell on the spikes").is_equal(5)
	assert_int(_hurt_rows(rows)).is_equal(0)
	assert_float(float(last["x"])).override_failure_message("ended at x %.1f" % float(last["x"])).is_greater(5872.0)  # the far floor starts at col 367
	assert_float(float(last["y"])).is_equal_approx(FLOOR_Y, 1.0)
	# two latches (ring A, ring B), one re-hook, one slingshot
	var lat: Array[Dictionary] = _events("latch")
	assert_int(lat.size()).is_equal(2)
	assert_str(String(lat[0]["anchor"])).is_equal("ring")
	assert_float(float(lat[0]["x"])).is_equal_approx(5544.0, 0.5)
	assert_float(float(lat[1]["x"])).is_equal_approx(5656.0, 0.5)
	var rel: Array[Dictionary] = _events("release")
	assert_str(String(rel[0]["how"])).is_equal("rehook")
	assert_str(String(rel[1]["how"])).is_equal("jump")
	assert_str(String(rel[1]["from"])).is_equal("pull")
	# Day 01: the jump off the pull keeps 90 percent of the 11 px/f pull and adds nothing (was 12 px/f + a 2 px/f boost)
	assert_float(float(rel[1]["speed"])).is_greater_equal(0.9 * 11.0 * 60.0)
	assert_float(float(rel[1]["boost"])).is_equal(0.0)


func test_the_same_gap_without_the_relic_is_a_fall_into_the_spikes() -> void:
	var rows: Array[Dictionary] = await _run("relic_grapple_gap_control")
	assert_int(_hurt_rows(rows)).override_failure_message("no fall into the spikes").is_greater(0)
	assert_int(_events("latch").size()).is_equal(0)
	for r: Dictionary in rows:
		assert_float(float(r["x"])).is_less(5872.0)


# ------------------------------------------------------------------ L2: the high ledge (160 px up)
## Day 01: the rope now hangs at the ring and the jump from the hang is a full Classic jump (was: a 14 px/f slingshot from the pull).
## Run 13 E (GG: "the grapple can slingshot") made a jump within 10 ticks of arriving a slingshot; this tape jumps that soon, so the Day 01 numbers are
## pinned behind the GRAPPLE SLINGSHOT OFF row, and the next test checks the ledge with the slingshot on (the default).


# ------------------------------------------------------------------ L3: the combo
## Day 01 (Classic): the far ledge needs four verbs now: dash-jump, the rope, the double jump and the air dash (the air speed is
## 3 px/f, so the old three-verb line fell about 45 px short; the latch gives the air dash back).
func test_the_combo_needs_dash_jump_slingshot_and_double_jump() -> void:
	var rows: Array[Dictionary] = await _run("relic_grapple_combo")
	var last: Dictionary = rows[rows.size() - 1]
	assert_float(float(last["y"])).override_failure_message("ended at y %.1f" % float(last["y"])).is_equal_approx(176.0, 1.0)  # the far ledge top
	assert_bool(bool(last["floor"])).is_true()
	assert_float(float(last["x"])).is_greater(6928.0)
	assert_int(_hurt_rows(rows)).is_equal(0)
	# the three verbs, each at least once, in order: a dash, a rope slingshot, an air jump
	var dash: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return r["state"] == "dash")
	var pull: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return r["gp"] == "pull")
	var dj: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return int(r["dj"]) >= 1)
	assert_int(dash).is_greater_equal(0)
	assert_int(pull).is_greater(dash)
	assert_int(dj).is_greater(pull)
	var air_dash: int = MoveKit.first(rows, dj, func(r: Dictionary) -> bool: return r["state"] == "dash")
	assert_int(air_dash).is_greater(dj)
	assert_int(_events("release").size()).is_equal(1)
	assert_str(String(_events("release")[0]["how"])).is_equal("jump")
	# the dash-jump carried 8 px/f into the air before the hook was thrown
	var thrown: int = MoveKit.first(rows, 0, func(r: Dictionary) -> bool: return r["gp"] == "throw")
	assert_float(absf(float(rows[thrown]["vx"]))).is_equal_approx(480.0, 1.0)


func test_without_the_double_jump_the_combo_ends_short_on_the_floor() -> void:
	Hero.walls_on()
	Hero.float_on()
	F2Tunables.set_value(&"r12a_walls", false)  # Run 12 A3 / A5: with walls and the float he can still save himself; this pins the old strip behind their OFF rows
	F2Tunables.set_value(&"r12a_float", false)
	var rows: Array[Dictionary] = await _run("relic_grapple_combo_nodj")
	var last: Dictionary = rows[rows.size() - 1]
	assert_float(float(last["y"])).override_failure_message("ended at y %.1f" % float(last["y"])).is_equal_approx(FLOOR_Y, 1.0)
	assert_int(int(last["dj"])).is_equal(0)
	assert_int(_events("release").size()).override_failure_message(str(_events("release"))).is_equal(1)  # the jump off the rope itself worked


func test_without_the_line_the_combo_never_reaches_the_ledge() -> void:
	var rows: Array[Dictionary] = await _run("relic_grapple_combo_control")  # dash-jump and double jump only
	assert_int(_events("latch").size()).is_equal(0)
	var top: float = FLOOR_Y
	for r: Dictionary in rows:
		top = minf(top, float(r["y"]))
	# Day 01: Classic jumps higher (98.8 + 79 px: y 270 at best; crisp reached y 300), still far below the ledge top (y 176)
	assert_float(top).override_failure_message("got up to y %.1f" % top).is_greater(250.0)
	var last: Dictionary = rows[rows.size() - 1]
	assert_bool(float(last["y"]) > 400.0 or int(last["hp"]) < 5).is_true()  # on the floor below it, or in the spikes


## Run 13 E default: the same tape with the slingshot on still lands on the slab, and the jump off the hang is the faster slingshot.
func test_the_high_ledge_with_the_slingshot_on() -> void:
	var rows: Array[Dictionary] = await _run("relic_grapple_ledge")
	var last: Dictionary = rows[rows.size() - 1]
	assert_float(float(last["y"])).override_failure_message("ended at y %.1f" % float(last["y"])).is_equal_approx(288.0, 1.0)
	assert_bool(bool(last["floor"])).is_true()
	var rel: Array[Dictionary] = _events("release")
	assert_int(rel.size()).is_equal(1)
	assert_str(String(rel[0]["how"])).is_equal("jump")
	assert_float(float(rel[0]["vy"])).is_less(-300.0)
