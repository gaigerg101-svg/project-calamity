extends GdUnitTestSuite
## Run 48 lane A: THE LYING BREATH (F2 DESIRE > R48 LYING BREATH, key r48_lying_breath). ON: while he chooses, it breathes on the shore with Run 47's
## 7-drawing loop (assets/cutscenes/end/desire_lying_r48.png + .json: [0 1 2 3 4 5 6 5 4 3 2 1], holds 6/5, 66 ticks a cycle); OFF: Run 47's
## 4-drawing ping-pong ([0 1 2 3 2 1] x 11 ticks on desire_lying.png; pinned tick by tick in tests/r48_a_r47_fixtures_test.gd).

const ROW: StringName = &"r48_lying_breath"
const JSON_PATH: String = "res://assets/cutscenes/end/desire_lying_r48.json"
const PNG_PATH: String = "res://assets/cutscenes/end/desire_lying_r48.png"


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	CinemaShot.seen.clear()
	EndingShot.auto_choice = &""
	# Run 51 Q (the Run 50 gate flake: "drawings seen: [100, 101, 102, 103]" only inside the sharded gate): an earlier suite's finale (r13a_finale_test)
	# left a Bottom PREPARED and held in the root, built while this row was OFF; EndingShot.play() hands that one out first, so it breathed Run 47's
	# 4 drawings. Start with no prepared shot.
	_drop_prepared()


## Free the finale's shots built ahead and held in the root (EndingShot / RideShot / DropShot.prepare) by an earlier suite.
static func _drop_prepared() -> void:
	for p: Variant in [EndingShot._prepared, RideShot._prepared, DropShot._prepared]:
		if is_instance_valid(p):
			(p as Node).free()
	EndingShot._prepared = null
	RideShot._prepared = null
	DropShot._prepared = null


func after_test() -> void:
	_drop_prepared()
	EndingShot.auto_choice = &""
	CinemaShot.seen.clear()
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Runs of the same drawing: [[d_i, ticks], ...].
static func runs(seq: Array) -> Array:
	var out: Array = []
	for v: Variant in seq:
		if not out.is_empty() and int((out[out.size() - 1] as Array)[0]) == int(v):
			(out[out.size() - 1] as Array)[1] = int((out[out.size() - 1] as Array)[1]) + 1
		else:
			out.append([int(v), 1])
	return out


## The choice shot's drawings, tick by tick (shot 2 only), until the prompts have been up for `ticks` ticks.
func _choice(on: bool, ticks: int) -> Array:
	F2Tunables.set_value(ROW, on)
	var s: EndingShot = EndingShot.play(get_tree())
	var di: Array = []
	var n: int = 0
	while n < 600 + ticks:
		await _wait(1)
		n += 1
		if s.shot == 2:
			di.append(s.d_i)
			if di.size() >= ticks:
				break
	s.skip()
	return di


func test_the_per_entry_hold_helper_plays_each_entry_its_own_ticks() -> void:
	var seq: Array = [0, 1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1]
	var holds: Array = [6, 5, 6, 5, 6, 5, 6, 5, 6, 5, 6, 5]
	var got: Array = []
	for s: int in 132:
		got.append(EndingShot._seq_holds(seq, holds, s, true))
	var r: Array = runs(got)
	assert_int(r.size()).is_equal(24)  # two cycles of 12 entries
	for i: int in r.size():
		assert_int(int((r[i] as Array)[0])).is_equal(int(seq[i % 12]))
		assert_int(int((r[i] as Array)[1])).is_equal(int(holds[i % 12]))
	assert_int(EndingShot._seq_holds(seq, holds, 66, true)).is_equal(0)  # a cycle is 66 ticks, as the old [0,1,2,3,2,1] x 11
	assert_int(EndingShot._seq_holds(seq, holds, 500, false)).is_equal(1)  # not looping: held on its last


func test_the_new_sheet_matches_the_old_frame() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH)) as Dictionary
	var tex: Texture2D = load(PNG_PATH) as Texture2D
	assert_int(tex.get_width()).is_equal(1120)
	assert_int(tex.get_height()).is_equal(160)
	assert_int(int(j["n"])).is_equal(tex.get_width() / 160)
	assert_int(int((j["anchor"] as Array)[0])).is_equal(EndingShot.LYING_ANCHOR.x)
	assert_int(int((j["anchor"] as Array)[1])).is_equal(EndingShot.LYING_ANCHOR.y)
	var total: int = 0
	for h: Variant in j["holds"] as Array:
		total += int(h)
	assert_int(total).is_equal(66)
	assert_int((j["holds"] as Array).size()).is_equal((j["sequence"] as Array).size())


func test_on_it_breathes_on_seven_drawings_none_held_past_seven_ticks() -> void:
	var di: Array = await _choice(true, 200)
	assert_int(di.size()).is_equal(200)
	var seen: Dictionary = {}
	for v: Variant in di:
		seen[int(v)] = true
	assert_int(seen.size()).override_failure_message("drawings seen: %s" % str(seen.keys())).is_equal(7)
	for k: int in 7:
		assert_bool(seen.has(100 + k)).is_true()
	var longest: int = 0
	for r: Variant in runs(di):
		longest = maxi(longest, int((r as Array)[1]))
	assert_int(longest).override_failure_message("a lying drawing held %d ticks" % longest).is_less_equal(7)  # 6 + the cut's repeated first tick


func test_off_it_keeps_run_47s_four_drawings_at_eleven_ticks() -> void:
	var di: Array = await _choice(false, 200)
	var seen: Dictionary = {}
	for v: Variant in di:
		seen[int(v)] = true
	assert_int(seen.size()).is_equal(4)
	var r: Array = runs(di)
	assert_int(int((r[1] as Array)[1])).is_equal(11)
	assert_int(int((r[2] as Array)[1])).is_equal(11)


func test_on_both_endings_still_play_through() -> void:
	for choice: StringName in [&"killed", &"spared"]:
		CinemaShot.seen.clear()
		GameState.reset()
		F2Tunables.set_value(ROW, true)
		EndingShot.auto_choice = choice
		var s: EndingShot = EndingShot.play(get_tree())
		var fin: Array[bool] = [false]
		s.finished.connect(func() -> void: fin[0] = true)
		var lo: int = 1000
		var hi: int = -1
		var n: int = 0
		while not fin[0] and n < 4200:
			await _wait(1)
			n += 1
			if not is_instance_valid(s):
				break
			if s.d_i >= 100 and s.d_i < 200:
				lo = mini(lo, s.d_i)
				hi = maxi(hi, s.d_i)
		assert_bool(fin[0]).override_failure_message("%s never ended" % choice).is_true()
		assert_int(lo).is_equal(100)
		assert_int(hi).is_equal(106)
		assert_str(String(GameState.desire_result)).is_equal(String(choice))
		EndingShot.auto_choice = &""
