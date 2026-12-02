extends GdUnitTestSuite
## The camera (night doc 6.4): whole-pixel steps, no judder at constant speed, look-ahead, a vertical dead
## zone that ignores an ordinary hop, extra lead during a dash. Runs the real lab with a Bridge tape.

const LAB: String = "res://rooms/test/movement_lab.tscn"

var _lab: Node


func after_test() -> void:
	if F2Tunables.has(&"r12a_sprint"):
		F2Tunables.reset(&"r12a_sprint")
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Bridge.stop()


## Run 13 C: `no_sprint_lead` pins the Run 12 look-ahead numbers: R13 SPRINT LEAD (default ON) adds up to 44 px once he sprints, and these tapes run long
## enough to sprint. Set on this lab's camera only (no F2 row is touched). The sprint lead has its own test in tests/r13c_beats_test.gd.
func _run(tape_name: String, no_sprint_lead: bool = false) -> Array[Dictionary]:
	var tape: Dictionary = Bridge.load_tape("res://tests/tapes/move/%s.json" % tape_name)
	Bridge.play(tape)
	_lab = (load(LAB) as PackedScene).instantiate()
	if no_sprint_lead:
		(_lab.get_node(^"Camera") as PixelCamera).sprint_lead_px = 0
	get_tree().root.add_child(_lab)
	while Bridge.playing:
		await get_tree().physics_frame
	return Bridge.log_rows.duplicate()


func test_constant_run_scrolls_a_constant_whole_number_of_pixels_per_frame() -> void:
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", false)  # Run 12 A4: pins the plain run behind the SPRINT OFF row
	var rows: Array[Dictionary] = await _run("cam_run")
	var steps: Dictionary = {}
	for i: int in range(100, 168):
		var dx: float = float((rows[i]["Camera"] as Dictionary)["x"]) - float((rows[i - 1]["Camera"] as Dictionary)["x"])
		assert_float(dx).override_failure_message("camera step %.2f at f%d is not a whole pixel" % [dx, i]).is_equal(roundf(dx))
		steps[dx] = true
	assert_int(steps.size()).override_failure_message("camera steps at constant speed: %s" % str(steps.keys())).is_equal(1)
	assert_float(float(steps.keys()[0])).is_equal(4.0)  # follows the hero's 4 px/f exactly
	# so the hero sits at a constant screen x too
	var h0: float = float((rows[100]["Hero"] as Dictionary)["x"]) - float((rows[100]["Camera"] as Dictionary)["x"])
	var h1: float = float((rows[167]["Hero"] as Dictionary)["x"]) - float((rows[167]["Camera"] as Dictionary)["x"])
	assert_float(h1).is_equal_approx(h0, 0.01)


func test_look_ahead_leads_in_the_running_direction() -> void:
	var rows: Array[Dictionary] = await _run("cam_run", true)
	var f: int = 160
	var cam_x: float = float((rows[f]["Camera"] as Dictionary)["x"])
	var hero_x: float = float((rows[f]["Hero"] as Dictionary)["x"])
	assert_int(int((rows[f]["Camera"] as Dictionary)["look"])).is_equal(48)
	# the camera sits ahead of the hero's lag: the hero is in the back half of the screen while running right
	assert_float(hero_x - cam_x).is_less(0.0)


func test_a_plain_hop_does_not_bob_the_screen() -> void:
	var rows: Array[Dictionary] = await _run("cam_hop")
	var y0: float = float((rows[19]["Camera"] as Dictionary)["y"])
	var worst: float = 0.0
	for i: int in range(20, 110):
		worst = maxf(worst, absf(float((rows[i]["Camera"] as Dictionary)["y"]) - y0))
	assert_float(worst).override_failure_message("camera y moved %.0f px during one full hop" % worst).is_less_equal(16.0)
	# the hero rose ~80 px, so the screen moved well under a quarter of that
	var rise: float = 448.0 - float(rows.map(func(r: Dictionary) -> float: return float((r["Hero"] as Dictionary)["y"])).min())
	assert_float(rise).is_greater(70.0)


func test_extra_lead_during_a_dash() -> void:
	var rows: Array[Dictionary] = await _run("cam_dash", true)
	var peak: int = 0
	for r: Dictionary in rows:
		peak = maxi(peak, int((r["Camera"] as Dictionary)["look"]))
	assert_int(peak).is_equal(80)  # 48 look-ahead + 32 dash lead
	assert_int(int((rows[119]["Camera"] as Dictionary)["look"])).is_less(80)  # and it eases back out
	# every step is still whole pixels
	for i: int in range(1, rows.size()):
		var dx: float = float((rows[i]["Camera"] as Dictionary)["x"]) - float((rows[i - 1]["Camera"] as Dictionary)["x"])
		assert_float(dx).is_equal(roundf(dx))
