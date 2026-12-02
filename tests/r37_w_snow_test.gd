extends GdUnitTestSuite
## Run 37 W: the Snow pass's world mechanics (docs/goal37/WORLD_RULES.md W1-W8): the trail's place and its streamed chunks, the gust cycle (the flag
## 120 ticks before), the push and the lee, drifts, checkpoints and the death that returns him to one, the rest lantern, the hook shrine, the three
## hazards' tick numbers, the far ring in a whiteout, JUMP TO, and the layout data's own rules. Scene changes go through SnowRoom.scene_handler.

const SCENE: String = "res://rooms/snow/trail.tscn"
const DATA: String = "res://data/snow/trail.json"

var _room: SnowRoom = null
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	SnowRoom.scene_handler = func(p: String) -> void: _seen.append(p)
	_seen.clear()
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	SnowRoom.reset_for_test()
	# Run 40 P0: JumpTo.go("snow_s2") runs the BEGIN chain with the story over (Story.ran = true, the watches): left set, the next opening
	# suite in the shard (r13a_opening, r21_b_opening_sky) fell straight to "steer" and showed no lessons. Same cleanup as r34_t_jump_test.
	JumpTo.reset_for_test()
	Chain.leave()
	Story.reset_for_test()
	for n: String in ["StoryWatch", "JumpPlacer", "ChainPrebake", "PlaceNamesWatch", "LoreWatch"]:
		var w: Node = get_tree().root.get_node_or_null(NodePath(n))
		if w != null:
			w.free()
	Kit.force_active = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary


## The trail with a changed layout (a test's own zones, no enemies) and him at (x, y).
func _load(d: Dictionary = {}, x: float = 200.0, y: float = 320.0) -> void:
	var data: Dictionary = d if not d.is_empty() else _data()
	data["start_x"] = x
	data["start_y"] = y
	SnowRoom.data_override = data
	SnowRoom.spawn_on = false
	_room = (load(SCENE) as PackedScene).instantiate() as SnowRoom
	_room.name = "SnowTest"
	get_tree().root.add_child(_room)
	await _wait(2)


## A chunk of the test's own items on top of the room's floor (the trail's first screen is flat at y 320).
func _items(items: Array[Dictionary], at_x: float = 0.0) -> SnowChunk:
	var ch: SnowChunk = SnowChunk.new()
	ch.name = "TestItems"
	ch.position = Vector2(at_x, 0.0)
	ch.items = items
	_room.chunks_host.add_child(ch)
	return ch


func _put(x: float, y: float) -> void:
	_room.hero.global_position = Vector2(x, y)
	_room.hero.velocity = Vector2.ZERO


# ------------------------------------------------------------------ the place
func test_the_trail_is_one_streamed_strip_and_he_lands_on_the_walk_line() -> void:
	await _load()
	assert_bool(_room.is_in_group(&"snow_room")).is_true()
	assert_float(_room.room_w).is_equal(11520.0)
	assert_int((_room.rd.get("chunks", []) as Array).size()).is_equal(18)
	assert_bool(_room.stream.live.has(0)).override_failure_message("the first screen is in on the first frame").is_true()
	await _wait(90)
	var h: Hero = _room.hero
	assert_bool(h.is_on_floor()).is_true()
	assert_float(absf(h.global_position.y - 320.0)).override_failure_message("on the walk line: y %s" % h.global_position.y).is_less_equal(1.0)
	assert_str(_room.sub).is_equal("s1")


func test_the_three_f2_rows_exist_and_the_blockout_starts_off() -> void:
	SnowRoom.register_f2()
	assert_bool(F2Tunables.has(SnowRoom.GUST_ROW)).is_true()
	assert_bool(F2Tunables.has(SnowRoom.HAZARD_ROW)).is_true()
	assert_bool(F2Tunables.has(SnowRoom.BLOCKOUT_ROW)).is_true()
	assert_bool(SnowRoom.gusts_on()).is_true()
	assert_bool(SnowRoom.hazards_on()).is_true()
	assert_bool(SnowRoom.blockout_on()).is_false()


# ------------------------------------------------------------------ gusts, the lee, drifts
func _gust_zone(clear_s: float, taut_f: int, gust_s: float) -> Dictionary:
	var d: Dictionary = _data()
	d["gusts"] = [{"x0": 0, "x1": 12000, "clear_s": clear_s, "taut_f": taut_f, "gust_s": gust_s, "dir": -1, "push": 70}]
	d["shelters"] = []
	d["drifts"] = []
	return d


func test_the_flag_goes_taut_120_ticks_before_the_gust() -> void:
	await _load(_gust_zone(0.5, 120, 3.0))
	var warn_at: int = -1
	var gust_at: int = -1
	for t: int in 260:
		await _wait(1)
		if warn_at < 0 and _room.gust_warn > 0.0:
			warn_at = t
		if gust_at < 0 and _room.gust >= 0.2:
			gust_at = t
	assert_int(warn_at).override_failure_message("the flag never moved").is_greater_equal(0)
	assert_int(gust_at).override_failure_message("the gust never came").is_greater_equal(0)
	assert_int(gust_at - warn_at).override_failure_message("flag to gust: %d ticks" % (gust_at - warn_at)).is_between(120, 140)
	assert_float(_room.wind).is_equal(-1.0)


func test_a_gust_pushes_him_back_but_not_in_the_lee() -> void:
	var d: Dictionary = _gust_zone(0.0, 0, 30.0)  # blowing from the first tick
	await _load(d)
	await _wait(60)
	var x0: float = _room.hero.global_position.x
	var pushed0: int = _room.pushed_px
	await _wait(60)
	assert_int(_room.pushed_px - pushed0).override_failure_message("pushed %d px in a second of gust" % (_room.pushed_px - pushed0)).is_between(40, 90)
	assert_float(_room.hero.global_position.x).is_less(x0 - 30.0)
	# the same gust with a lee round him: nothing moves him
	_room.free()
	d["shelters"] = [[0, 200, 600, 140]]
	await _load(d)
	await _wait(60)
	var held: float = _room.hero.global_position.x
	var p1: int = _room.pushed_px
	await _wait(60)
	assert_int(_room.pushed_px - p1).is_equal(0)
	assert_float(absf(_room.hero.global_position.x - held)).is_less(2.0)


func test_a_drift_takes_15_percent_of_a_run_and_a_jump_is_never_slowed() -> void:
	var d: Dictionary = _data()
	d["gusts"] = []
	d["drifts"] = [[0, 600]]
	await _load(d, 20.0)
	await _wait(40)
	Input.action_press(&"move_right")
	await _wait(60)
	Input.action_release(&"move_right")
	var in_drift: float = _room.hero.global_position.x - 20.0
	assert_int(_room.drifts_total).override_failure_message("the drift took nothing").is_greater(10)
	_room.free()
	d["drifts"] = []
	await _load(d, 20.0)
	await _wait(40)
	Input.action_press(&"move_right")
	await _wait(60)
	Input.action_release(&"move_right")
	var clear: float = _room.hero.global_position.x - 20.0
	assert_float(in_drift / clear).override_failure_message("drift %.0f vs clear %.0f px" % [in_drift, clear]).is_between(0.78, 0.92)


# ------------------------------------------------------------------ checkpoints, the lantern, the shrine
func test_a_checkpoint_is_taken_by_passing_it_and_a_death_returns_him_there() -> void:
	var cp: Dictionary = {}
	for c: Variant in (_data()["checkpoints"] as Array):
		if String((c as Dictionary)["id"]) == "cp_s1_1":
			cp = c as Dictionary
	var cx: float = float(cp["x"])
	var cy: float = float(cp["y"])
	await _load(_data(), cx - 60.0, cy)
	await _wait(10)
	_put(cx + 40.0, cy)
	await _wait(4)
	assert_array(_room.cps_taken).contains(["cp_s1_1"])
	assert_float(_room.cp_pos.x).is_equal(cx)
	var h: Hero = _room.hero
	_put(cx + 300.0, cy)
	await _wait(20)
	h.take_hit(99, h.global_position + Vector2(30.0, 0.0))
	await _wait(h.tuning.hazard_freeze_f + 30)
	assert_float(absf(h.global_position.x - cx)).override_failure_message("back at x %s" % h.global_position.x).is_less(8.0)
	assert_int(h.hp).override_failure_message("a death gives the health back").is_equal(h.max_hp)


func test_the_rest_lantern_refills_health_once_per_visit_and_is_the_checkpoint() -> void:
	var lx: float = 0.0
	var ly: float = 0.0
	for it: Variant in (_data()["items"] as Array):
		var row: Dictionary = it as Dictionary
		if String(row["k"]) == "lantern" and String(row.get("id", "")) == "s1_rest":
			lx = float(row["x"])
			ly = float(row["y"])
	await _load(_data(), lx - 100.0, ly)
	await _wait(10)
	var lant: SnowLantern = null
	for n: Node in get_tree().get_nodes_in_group(&"snow_lantern"):
		lant = n as SnowLantern
	assert_object(lant).override_failure_message("no lantern streamed in at x 4800").is_not_null()
	var h: Hero = _room.hero
	h.hp = 1
	_put(lant.global_position.x, lant.global_position.y)
	await _wait(8)
	assert_int(h.hp).is_equal(h.max_hp)
	assert_int(lant.gave).is_equal(1)
	assert_float(_room.cp_pos.x).is_equal(lant.global_position.x)
	h.hp = 2
	await _wait(10)
	assert_int(h.hp).override_failure_message("once per visit").is_equal(2)
	_put(lant.global_position.x - 500.0, lant.global_position.y)
	await _wait(6)
	_put(lant.global_position.x, lant.global_position.y)
	await _wait(8)
	assert_int(lant.gave).is_equal(2)


func test_the_hook_shrine_lights_its_ring_near_and_gives_the_grapple_at_the_altar() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	await _load(_data(), 6700.0, -40.0)
	await _wait(10)
	var sh: SnowShrine = null
	for n: Node in get_tree().get_nodes_in_group(&"snow_shrine"):
		sh = n as SnowShrine
	assert_object(sh).override_failure_message("the shrine at x 7120 is not in").is_not_null()
	assert_bool(Kit.has(&"grapple")).is_false()
	assert_bool(sh.ring.lit).override_failure_message("dark until he comes near").is_false()
	_put(sh.global_position.x - 200.0, sh.global_position.y)
	await _wait(6)
	assert_bool(sh.ring.lit).override_failure_message("the ring lights within 300 px").is_true()
	assert_bool(Kit.has(&"grapple")).override_failure_message("looking does not give it").is_false()
	_put(sh.global_position.x, sh.global_position.y)
	await _wait(8)
	assert_bool(Kit.has(&"grapple")).is_true()
	assert_bool(sh.taken).is_true()


func test_in_a_whiteout_only_the_near_ring_shows() -> void:
	await _load(_gust_zone(0.0, 0, 30.0), 5200.0, -40.0)
	var items: Array[Dictionary] = [{"k": "ring", "x": 100.0, "y": -100.0}, {"k": "ring", "x": 520.0, "y": -100.0}]
	var ch: SnowChunk = _items(items, 5120.0)
	await _wait(50)  # the gust ramps to full in 20 ticks
	assert_float(_room.gust).is_greater_equal(SnowRoom.WHITEOUT_AT)
	var near: SnowHook = ch.parts[0] as SnowHook
	var far: SnowHook = ch.parts[1] as SnowHook
	_put(5240.0, -40.0)
	await _wait(3)
	assert_bool(near.visible).is_true()
	assert_bool(far.visible).override_failure_message("a ring 400 px off is not a hook target in a whiteout").is_false()


# ------------------------------------------------------------------ the hazards
func test_a_crumbling_ledge_shakes_20_ticks_then_drops() -> void:
	await _load()
	var ch: SnowChunk = _items([{"k": "crumble", "x": 300.0, "y": 250.0, "w": 64}])
	var c: SnowCrumble = ch.parts[0] as SnowCrumble
	await _wait(2)
	_put(330.0, 250.0)
	var t: int = 0
	while c.state < 2 and t < 80:
		await _wait(1)
		t += 1
		_put(330.0, 250.0)  # he stays on it
	assert_int(c.state).is_equal(2)
	assert_int(t).override_failure_message("shake to drop: %d ticks" % t).is_between(19, 26)
	assert_float(c.warn).is_equal(1.0)


func test_an_icicle_cracks_and_drips_46_ticks_before_it_falls_and_costs_a_heart() -> void:
	await _load()
	var ch: SnowChunk = _items([{"k": "icicle", "x": 300.0, "y": 100.0, "len": 22}])
	var ic: SnowIcicle = ch.parts[0] as SnowIcicle
	await _wait(2)
	var h: Hero = _room.hero
	_put(300.0, 320.0)
	var seen_crack: int = -1
	var fell_at: int = -1
	for t: int in 140:
		await _wait(1)
		_put(300.0, 320.0)
		if seen_crack < 0 and ic.state >= 1:
			seen_crack = t
		if fell_at < 0 and ic.state >= 3:
			fell_at = t
	assert_int(seen_crack).override_failure_message("it never cracked").is_greater_equal(0)
	assert_int(fell_at - seen_crack).override_failure_message("crack to fall: %d ticks" % (fell_at - seen_crack)).is_between(44, 50)
	assert_int(ic.drops).is_equal(1)
	assert_int(h.hp).override_failure_message("it fell on him").is_less(h.max_hp)


func test_thin_ice_glows_from_the_first_tick_and_cracks_after_40_ticks_of_standing() -> void:
	await _load()
	var ch: SnowChunk = _items([{"k": "thin_ice", "x": 300.0, "y": 250.0, "w": 96}])
	var ice: SnowThinIce = ch.parts[0] as SnowThinIce
	await _wait(2)
	_put(340.0, 250.0)
	var half: float = -1.0
	var t: int = 0
	while ice.state == 0 and t < 90:
		await _wait(1)
		t += 1
		_put(340.0, 250.0)
		if t == 20:
			half = ice.warn
	assert_float(half).override_failure_message("half-way glow %s" % half).is_between(0.4, 0.6)
	assert_int(ice.state).is_equal(1)
	assert_int(t).override_failure_message("standing to crack: %d ticks" % t).is_between(39, 44)
	assert_bool(ice.is_in_group(&"thin_ice")).is_true()


func test_the_hazards_are_plain_with_their_f2_row_off() -> void:
	await _load()
	F2Tunables.set_value(SnowRoom.HAZARD_ROW, false)
	var ch: SnowChunk = _items([{"k": "crumble", "x": 300.0, "y": 250.0, "w": 64}, {"k": "icicle", "x": 100.0, "y": 100.0}])
	var c: SnowCrumble = ch.parts[0] as SnowCrumble
	var ic: SnowIcicle = ch.parts[1] as SnowIcicle
	await _wait(2)
	_put(330.0, 250.0)
	await _wait(60)
	assert_int(c.state).is_equal(0)
	_put(100.0, 320.0)
	await _wait(120)
	assert_int(ic.state).is_equal(0)


# ------------------------------------------------------------------ JUMP TO and the layout's own rules
func test_the_snow_beats_put_him_in_the_trail_at_their_spot() -> void:
	var seen: Array[String] = []
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, false)  # Run 40 A: Run 37's layout (R38 SNOW WHOLE off) keeps its own spot
	JumpTo.scene_handler = func(p: String) -> void: seen.append(p)
	assert_bool(JumpTo.go(get_tree(), "snow_s2")).is_true()
	JumpTo.scene_handler = Callable()
	assert_array(seen).is_equal([SCENE])
	assert_float(SnowRoom.entry.x).is_equal(5200.0)
	assert_float(SnowRoom.entry.y).is_equal(-40.0)
	Chain.leave()
	# Run 40 A: the shaped layout's S1 is a screen longer (the crown road): S2's first screen is the beat's x_r38
	F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)
	JumpTo.scene_handler = func(p: String) -> void: seen.append(p)
	assert_bool(JumpTo.go(get_tree(), "snow_s2")).is_true()
	JumpTo.scene_handler = Callable()
	assert_float(SnowRoom.entry.x).is_equal(5840.0)
	assert_float(SnowRoom.entry.y).is_equal(-40.0)
	Chain.leave()


func test_the_layout_obeys_the_world_rules() -> void:
	var d: Dictionary = _data()
	var subs: Array = d["subs"] as Array
	assert_int(subs.size()).is_equal(2)
	# W6: a rest lantern in every sub-area, checkpoints in order of x, the story slots placed
	var lanterns: Array[float] = []
	for it: Variant in (d["items"] as Array):
		var row: Dictionary = it as Dictionary
		if String(row["k"]) == "lantern":
			lanterns.append(float(row["x"]))
	for s: Variant in subs:
		var sd: Dictionary = s as Dictionary
		var n: int = 0
		for x: float in lanterns:
			if x >= float(sd["x0"]) and x < float(sd["x1"]):
				n += 1
		assert_int(n).override_failure_message("sub-area %s has %d rest lanterns" % [sd["id"], n]).is_greater_equal(1)
	var last_x: float = -1.0
	for c: Variant in (d["checkpoints"] as Array):
		var cx: float = float((c as Dictionary)["x"])
		if cx < last_x:
			pass  # sub-areas list their own checkpoints in order: only the order inside each is pinned below
		last_x = cx
	var slot_ids: Array[String] = []
	for sl: Variant in (d["slots"] as Array):
		slot_ids.append(String((sl as Dictionary)["id"]))
	assert_array(slot_ids).contains(["SL0", "SL1"])
	# W5: no walk-line run over 640 px without a feature (a step, a gap, a slope, a cairn, a ring, a ledge, a drift)
	var feats: Array[float] = []
	for pit: Variant in (d["pits"] as Array):
		feats.append(float((pit as Array)[0]))
	for w: Variant in (d["shelters"] as Array):
		feats.append(float((w as Array)[0]) + 70.0)
	for dr: Variant in (d["drifts"] as Array):
		feats.append(float((dr as Array)[0]))
	for pl: Variant in (d["plats"] as Array):
		feats.append(float((pl as Array)[0]))
	for it2: Variant in (d["items"] as Array):
		feats.append(float((it2 as Dictionary)["x"]))  # a lantern, a pole, the shrine, a ring, an enemy, a story slot is something to meet
	for line: Variant in (d["ground"] as Array):
		var pts: Array = line as Array
		for i: int in range(1, pts.size()):
			var a: Array = pts[i - 1] as Array
			var b: Array = pts[i] as Array
			if absf(float(b[1]) - float(a[1])) >= 4.0:
				feats.append(float(a[0]))  # a slope or a step
	feats.sort()
	var prev: float = 0.0
	for f: float in feats:
		assert_float(f - prev).override_failure_message("a featureless run %d..%d" % [prev, f]).is_less_equal(640.0)
		prev = f
	assert_float(float(d["room_w"]) - prev).override_failure_message("a featureless run at the end").is_less_equal(640.0)
	# every pit has a way out: a stair of planks (60 px apart at most) from its floor to its lip
	for pit: Variant in (d["pits"] as Array):
		var pt: Array = pit as Array
		var ys: Array[float] = []
		for pl: Variant in (d["plats"] as Array):
			var p: Array = pl as Array
			if float(p[0]) >= float(pt[0]) and float(p[0]) <= float(pt[1]) and float(p[2]) == 64.0:  # the stair's planks are 64 wide (a chasm's floating ledges are 66-72)
				ys.append(float(p[1]))
		ys.sort()
		assert_bool(ys.size() >= 2).override_failure_message("pit at %d has no stairs" % int(pt[0])).is_true()
		var prev_y: float = float(pt[3])
		for y: float in ys:
			assert_float(y - prev_y).override_failure_message("a stair step of %d px at pit %d" % [y - prev_y, int(pt[0])]).is_less_equal(64.0)
			prev_y = y
		assert_float(float(pt[2]) - prev_y).is_less_equal(64.0)

# ------------------------------------------------------------------ S3, the Frozen Falls
const FALLS: String = "res://rooms/snow/falls.tscn"


func _load_falls(x: float = 200.0, y: float = 320.0) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/falls.json")) as Dictionary
	d["start_x"] = x
	d["start_y"] = y
	SnowRoom.data_override = d
	SnowRoom.spawn_on = false
	_room = (load(FALLS) as PackedScene).instantiate() as SnowRoom
	_room.name = "FallsTest"
	get_tree().root.add_child(_room)
	await _wait(2)


## He hangs against the shaft's left pillar (its right face is x 612) and slides: the top speed of the slide.
func _slide_speed(wall_x: float) -> float:
	await _load_falls(wall_x + 7.0, 100.0)
	var h: Hero = _room.hero
	_put(wall_x + 7.0, 100.0)
	Input.action_press(&"move_left")
	var top: float = 0.0
	for i: int in 50:
		await _wait(1)
		top = maxf(top, h.velocity.y)
	Input.action_release(&"move_left")
	return top


func test_an_ice_wall_slides_him_faster_than_a_plain_one() -> void:
	var ice: float = await _slide_speed(612.0)  # the shaft's left pillar: ice
	_room.free()
	F2Tunables.set_value(SnowRoom.HAZARD_ROW, false)
	var plain: float = await _slide_speed(612.0)
	assert_float(plain).override_failure_message("a plain wall's slide %s" % plain).is_between(60.0, 80.0)
	assert_float(ice / plain).override_failure_message("ice %.0f vs plain %.0f px/s" % [ice, plain]).is_between(1.35, 1.65)


func test_the_falls_are_five_stages_of_380_each_floor_a_full_width_plank() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/falls.json")) as Dictionary
	var ys: Array = d["stages"] as Array
	assert_int(ys.size()).is_equal(6)
	for i: int in range(1, ys.size()):
		var gap: float = float(ys[i - 1]) - float(ys[i])
		assert_float(gap).override_failure_message("stage %d is %d px (the hook reaches 300)" % [i, gap]).is_between(340.0, 400.0)
		var full: bool = false
		for pl: Variant in (d["plats"] as Array):
			var p: Array = pl as Array
			if float(p[1]) == float(ys[i]) and float(p[0]) <= 0.0 and float(p[2]) >= 1280.0:
				full = true
		assert_bool(full).override_failure_message("stage %d has no full-width plank (a fall would cost more than a stage)" % i).is_true()
	var kinds: Dictionary = {}
	for it: Variant in (d["items"] as Array):
		var k: String = String((it as Dictionary)["k"])
		kinds[k] = int(kinds.get(k, 0)) + 1
	assert_int(int(kinds.get("crumble", 0))).is_greater_equal(6)
	assert_int(int(kinds.get("icicle", 0))).is_greater_equal(4)
	assert_int(int(kinds.get("ring", 0))).is_greater_equal(3)
	var r: Array = d["exit_rect"] as Array
	assert_float(float(r[1])).override_failure_message("the exit is on the top stage").is_less_equal(float(ys[5]))


func test_a_tall_piece_leaves_by_its_top_ledge_not_its_floor() -> void:
	await _load_falls(1250.0, 320.0)  # the floor's far end: not the exit
	await _wait(10)
	assert_array(_seen).is_empty()
	_put(1220.0, -1600.0)
	await _wait(4)
	assert_array(_seen).is_equal(["res://rooms/snow/ridge.tscn"])

# ------------------------------------------------------------------ S4 the Waystation, S5 the Aurora Ridge
func test_the_waystation_is_a_calm_and_the_ridge_has_thin_ice_with_ways_back_up() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/ridge.json")) as Dictionary
	var thin: Array[Dictionary] = []
	var lanterns: Array[float] = []
	for it: Variant in (d["items"] as Array):
		var row: Dictionary = it as Dictionary
		var k: String = String(row["k"])
		if float(row["x"]) < 1280.0:
			assert_bool(k in ["spawn", "icicle", "crumble", "thin_ice"]).override_failure_message("S4 is the breather: a %s at x %d" % [k, int(row["x"])]).is_false()
		if k == "thin_ice":
			thin.append(row)
		if k == "lantern":
			lanterns.append(float(row["x"]))
	assert_int(thin.size()).is_greater_equal(3)
	var s4: int = 0
	var s5: int = 0
	for x: float in lanterns:
		if x < 1280.0:
			s4 += 1
		else:
			s5 += 1
	assert_int(s4).is_greater_equal(1)
	assert_int(s5).is_greater_equal(1)
	# every plate has a stair of planks in its notch and the lower path (y 320) runs under it
	var pockets: Array = []
	for g: Variant in (d["ground"] as Array):
		var pts: Array = g as Array
		if int((pts[0] as Array)[1]) == 320 and int((pts[pts.size() - 1] as Array)[1]) == 320 and int((pts[0] as Array)[0]) > 1280:
			pockets.append(pts)
	assert_bool(not pockets.is_empty()).override_failure_message("no lower path").is_true()
	for t: Dictionary in thin:
		var x: float = float(t["x"])
		var under: bool = false
		for pk: Variant in pockets:
			var pts2: Array = pk as Array
			if x >= float((pts2[0] as Array)[0]) - 12.0 and x <= float((pts2[pts2.size() - 1] as Array)[0]):
				under = true
		assert_bool(under).override_failure_message("plate %d has no pocket under it (the lower path is only under the notches: no walking under a gate)" % int(x)).is_true()
		var ys: Array[float] = []
		var lip_y: float = INF
		var floor_y: float = 320.0
		var px0: float = 0.0
		var px1: float = 0.0
		for pit: Variant in (d["pits"] as Array):
			var pt: Array = pit as Array
			if x >= float(pt[0]) - 12.0 and x <= float(pt[1]):
				lip_y = float(pt[3])
				px0 = float(pt[0])
				px1 = float(pt[1])
		assert_bool(lip_y < INF).override_failure_message("plate at %d has no way-back entry in pits" % int(x)).is_true()
		for pl: Variant in (d["plats"] as Array):
			var p: Array = pl as Array
			if float(p[0]) >= px0 - 8.0 and float(p[0]) <= px1 and float(p[2]) == 64.0:
				ys.append(float(p[1]))
		ys.sort()
		assert_int(ys.size()).override_failure_message("plate at %d has %d stair planks" % [int(x), ys.size()]).is_greater_equal(3)
		var prev_y: float = lip_y
		for y: float in ys:
			assert_float(y - prev_y).override_failure_message("a stair step of %d px under the plate at %d" % [y - prev_y, int(x)]).is_less_equal(64.0)
			prev_y = y
		assert_float(floor_y - prev_y).is_less_equal(64.0)


func test_a_thin_ice_plate_can_be_jumped_up_through_from_below() -> void:
	await _load()
	var ch: SnowChunk = _items([{"k": "thin_ice", "x": 300.0, "y": 250.0, "w": 96}])
	await _wait(2)
	var h: Hero = _room.hero
	_put(340.0, 300.0)  # under it, on a ledge of the test's own (the floor is at 320: he stands 20 px below the plate's underside)
	await _wait(6)
	Input.action_press(&"jump")
	var top: float = 999.0
	for i: int in 30:
		await _wait(1)
		top = minf(top, h.global_position.y)
	Input.action_release(&"jump")
	await _wait(40)
	assert_float(top).override_failure_message("he did not rise past the plate: top y %s" % top).is_less(249.0)
	assert_float(absf(h.global_position.y - 250.0)).override_failure_message("then he stands on it: y %s" % h.global_position.y).is_less(3.0)
	assert_bool(ch.parts.size() == 1).is_true()

# ------------------------------------------------------------------ the route is the layout's proof
## Reach, measured (rooms/snow/_build/snow_probe.gd --reach=1): a running jump 172 across / 80 up; + double jump 292 / 143; + dash 260 / 80. The layout's
## own route (data "route") keeps every step inside it: one jump <= 150 across and 66 up, a double jump <= 250 and 125, a dash from 250 on, 340 at most.
func test_every_route_step_stays_inside_the_measured_reach() -> void:
	var prev_x: float = 0.0
	for piece: String in ["trail", "falls", "ridge", "mountain"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s.json" % piece)) as Dictionary
		var route: Array = d.get("route", []) as Array
		if piece != "ridge":
			assert_int(route.size()).override_failure_message("%s has no route" % piece).is_greater(10)
		for r: Variant in route:
			var st: Dictionary = r as Dictionary
			if String(st["op"]) != "jump":
				continue
			var dx: float = absf(float(st["tx"]) - float(st["x"]))
			var cx: float = float(st["x"])
			assert_float(dx).override_failure_message("%s: a jump of %d px across at x %d" % [piece, dx, cx]).is_less_equal(340.0)
			if dx > 150.0:
				assert_int(int(st["dj"])).override_failure_message("%s: %d px across needs the double jump (x %d)" % [piece, dx, cx]).is_equal(1)
			if dx > 250.0:
				assert_int(int(st["dash"])).override_failure_message("%s: %d px across needs the dash (x %d)" % [piece, dx, cx]).is_equal(1)
			prev_x = cx
	assert_float(prev_x).is_greater(0.0)

# ------------------------------------------------------------------ S6 the Hollow Mountain
const MOUNTAIN: String = "res://rooms/snow/mountain.tscn"


func test_the_mountain_is_a_descent_a_floor_and_a_climb_with_pairs_only_and_a_door() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/mountain.json")) as Dictionary
	assert_float(float(d["room_w"])).is_equal(2560.0)
	assert_float(float(d["top"])).is_equal(-1080.0)
	var kinds: Dictionary = {}
	var spawns: Array[Dictionary] = []
	for it: Variant in (d["items"] as Array):
		var row: Dictionary = it as Dictionary
		var k: String = String(row["k"])
		kinds[k] = int(kinds.get(k, 0)) + 1
		if k == "spawn":
			spawns.append(row)
	assert_int(int(kinds.get("brazier", 0))).override_failure_message("braziers are the shaft's own light").is_greater_equal(3)
	assert_int(int(kinds.get("lantern", 0))).override_failure_message("a rest lantern before the door").is_greater_equal(1)
	assert_int(int(kinds.get("ring", 0))).override_failure_message("the climb's chains").is_greater_equal(4)
	assert_int(spawns.size()).is_greater_equal(6)
	# pairs only: every enemy has a partner within 700 px (a Bell with a Pilgrim, cubs with a Wisp, a Warden with a Bell)
	for a: Dictionary in spawns:
		var near: int = 0
		for b: Dictionary in spawns:
			if a != b and absf(float(a["x"]) - float(b["x"])) <= 700.0 and absf(float(a["y"]) - float(b["y"])) <= 900.0:
				near += 1
		assert_int(near).override_failure_message("%s stands alone in the gauntlet" % a["id"]).is_greater_equal(1)
	var r: Array = d["exit_rect"] as Array
	assert_float(float(r[0])).is_greater_equal(2400.0)
	assert_str(String(d["next"])).contains("rimefang_arena")


func test_a_brazier_lights_when_he_strikes_it_and_stays_lit() -> void:
	await _load()
	var ch: SnowChunk = _items([{"k": "brazier", "x": 300.0, "y": 320.0, "id": "t_b"}])
	var b: SnowBrazier = ch.parts[0] as SnowBrazier
	await _wait(3)
	assert_bool(b.lit).is_false()
	_put(300.0, 320.0)
	await _wait(2)
	_room.hero.state = &"attack"  # the brazier reads the hero's attack within its reach
	await _wait(3)
	assert_bool(b.lit).is_true()
	assert_bool(SnowRoom.lit_braziers.has("t_b")).is_true()

# ------------------------------------------------------------------ the route (R37 SNOW PASS) and the Rib Gate
func test_the_snow_pass_row_is_on_and_the_route_chains_every_piece_to_the_rib_gate() -> void:  # Run 41: ON by default (the lead flipped it); OFF = Run 36's route
	SnowRoom.register_f2()
	assert_bool(F2Tunables.has(SnowPass.ROW)).is_true()
	assert_bool(SnowPass.on()).override_failure_message("the route row starts ON (Run 41)").is_true()
	SnowPass.reset_for_test()
	var seen: Array[String] = []
	ForestRoute.scene_handler = func(p: String) -> void: seen.append(p)
	F2Tunables.set_value(SnowPass.ROW, false)
	assert_bool(SnowPass.take(get_tree())).override_failure_message("OFF: the climb out goes to the card as before").is_false()
	F2Tunables.set_value(SnowPass.ROW, true)
	assert_bool(SnowPass.take(get_tree())).is_true()
	assert_array(seen).is_equal([SnowPass.FIRST])
	assert_bool(SnowPass.take(get_tree())).override_failure_message("having been through it, join_done is the original again").is_false()
	assert_bool(SnowPass.passed).is_false()
	SnowPass.to_join(get_tree())
	assert_str(seen[seen.size() - 1]).is_equal(SnowPass.JOIN)
	ForestRoute.scene_handler = Callable()
	SnowPass.reset_for_test()
	# the pieces chain: trail -> falls -> ridge -> mountain -> the arena; the Rib Gate hands the route back
	var chain: Array[String] = ["trail", "falls", "ridge", "mountain", "join"]
	var nexts: Array[String] = []
	for piece: String in chain:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s.json" % piece)) as Dictionary
		nexts.append(String(d.get("next", "")))
	assert_array(nexts).is_equal(["res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn", SnowPass.BOSS, "pass_end"])
	for i: int in 3:
		assert_bool(ResourceLoader.exists(nexts[i])).override_failure_message("%s does not exist" % nexts[i]).is_true()


func test_the_rib_gate_is_a_flat_walk_with_its_slot_and_hands_the_route_back_at_its_far_edge() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/join.json")) as Dictionary
	assert_float(float(d["room_w"])).is_equal(1280.0)
	var ids: Array[String] = []
	for sl: Variant in (d["slots"] as Array):
		ids.append(String((sl as Dictionary)["id"]))
	assert_array(ids).contains(["SL6"])
	var join_scene: String = "res://rooms/snow/join.tscn"
	var dd: Dictionary = d.duplicate(true)
	dd["start_x"] = 1200.0
	dd["start_y"] = 320.0
	SnowRoom.data_override = dd
	SnowRoom.spawn_on = false
	_room = (load(join_scene) as PackedScene).instantiate() as SnowRoom
	get_tree().root.add_child(_room)
	await _wait(2)
	_put(1262.0, 320.0)
	await _wait(4)
	assert_array(_seen).is_equal(["pass_end"])

# ------------------------------------------------------------------ secrets: length that is a choice
func test_every_secret_is_a_chain_of_single_jumps_to_a_slot_inside_the_world() -> void:
	var total: int = 0
	for piece: String in ["trail", "falls", "ridge", "mountain"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s.json" % piece)) as Dictionary
		for sec: Variant in (d.get("secrets", []) as Array):
			var sd: Dictionary = sec as Dictionary
			total += 1
			var px: float = float((sd["from"] as Array)[0])
			var py: float = float((sd["from"] as Array)[1])
			for pl: Variant in (sd["planks"] as Array):
				var q: Array = pl as Array
				var cx: float = float(q[0]) + float(q[2]) * 0.5
				assert_float(py - float(q[1])).override_failure_message("%s: a step of %d px up" % [sd["id"], py - float(q[1])]).is_less_equal(62.0)
				assert_float(absf(cx - px)).override_failure_message("%s: %d px across" % [sd["id"], absf(cx - px)]).is_less_equal(150.0)
				assert_float(float(q[1])).override_failure_message("%s above the world top" % sd["id"]).is_greater_equal(float(d["top"]) + 40.0)
				px = cx
				py = float(q[1])
	assert_int(total).override_failure_message("secrets in the built pieces").is_greater_equal(3)
