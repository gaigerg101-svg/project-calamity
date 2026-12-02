extends GdUnitTestSuite
## Run 45 lane B (GG, 22 Nov: "the ice boss needs to be completely overhauled, it's awful and there's no fluid animation"): Rimefang on the NEW BODY (F2 R45 RIMEFANG NEW BODY ON).
##   * the strips are there, whole-pixel (alpha 0 or 255), with the drawings each move was planned on (walk 8, coil 4, land 4, rake 12, rear 12, death 4, leap 11 angles, ball 8, cling 1);
##   * every move meets the bar from its own data (a first-met tell >= 30 ticks, a pant >= 30, a strike of 2-4 ticks) and the cut move (frost_breath) never rolls;
##   * the two new moves spawn their own shots: ice_lances = >= 3 lances that show a path for >= 20 ticks first, ground_wave = one low wave that travels the floor;
##   * anti-camping: high for 2.5 s or far for 3 s makes the next move a REACH move;
##   * the end: the plea is the lying drawing dimmed, the kill plays four DIFFERENT drawn collapse poses then the dither, the spare gets up through the collapse drawings played back.

const SNOW: String = "res://rooms/snow/boss/rimefang_arena.tscn"
const STRIPS: Dictionary = {"walk": 8, "coil": 4, "land": 4, "rake": 12, "rear": 12, "death": 5, "cling": 2, "idle": 8, "pant": 8, "roll": 15}

var _room: Node2D = null
var _bridge_was: bool = false
var _approach_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	_approach_was = R35Move.approach_seen
	Bridge.playing = false
	R35Move.approach_seen = true
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Rimefang.register_f2()
	RimefangR45.register_r45()
	Rimefang.result_memory = &""
	F2Tunables.set_value(RimefangR45.NEW_ROW, true)
	F2Tunables.set_value(BossDeath.ROW, true)
	# R58B begin: BOSSES > R58 BOSS STANDARD pinned OFF (the kill's dissolve and the body gone are Run 45's); its ON side: the R58B case below
	R58Scope.register_f2()
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, false)
	# R58B end
	BossDeath.log.clear()


func after_test() -> void:
	BossDeath.release_all()
	if is_instance_valid(_room):
		_room.free()
	_room = null
	ForestHazards.clear(get_tree())
	HeroHud.enabled = true
	GameState.reset()
	Rimefang.result_memory = &""
	Rimefang.use_data(Rimefang.DATA_PATH)  # the next suite starts on Run 44's numbers again
	Bridge.playing = _bridge_was
	R35Move.approach_seen = _approach_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _open() -> RimefangR45:
	_room = (load(SNOW) as PackedScene).instantiate() as Node2D
	_room.name = "RimefangR45BTest"
	get_tree().root.add_child(_room)
	var boss: Node2D = _room.get(&"boss") as Node2D
	var hero: Hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	hero.input.set_lock(&"sapheart_approach", false)
	hero.invulnerable = true
	boss.set(&"intro_f", 99999)
	boss.set(&"gap_f", 99999)
	await _wait(6)
	return boss as RimefangR45


func _force(b: RimefangR45, id: StringName) -> void:
	b.set(&"intro_f", 1)
	b.set(&"gap_f", 6)
	await _wait(20)
	b.forced_queue.append(id)


func test_the_new_strips_are_whole_pixel_and_complete() -> void:
	for nm: String in STRIPS.keys():
		var t: Texture2D = RimefangR45.strip(nm)
		assert_object(t).override_failure_message("strip %s is missing" % nm).is_not_null()
		if t == null:
			continue
		var cell_w: int = RimefangR45.CLING_CELL.x if nm == "cling" else RimefangR45.CELL_W
		assert_int(t.get_width() / cell_w).override_failure_message("strip %s has %d drawings, planned %d" % [nm, t.get_width() / cell_w, int(STRIPS[nm])]).is_equal(int(STRIPS[nm]))
		var img: Image = t.get_image()
		var mixed: int = 0
		for y: int in range(0, img.get_height(), 1):
			for x: int in range(0, img.get_width(), 1):
				var a: float = img.get_pixel(x, y).a
				if a > 0.01 and a < 0.99:
					mixed += 1
		assert_int(mixed).override_failure_message("strip %s has %d translucent pixels (alpha must be 0 or 255)" % [nm, mixed]).is_equal(0)
	assert_int(RimefangR45.strip("leap").get_width() / RimefangR45.LEAP_CELL.x).is_equal(11)
	assert_int(RimefangR45.strip("ball").get_width() / RimefangR45.BALL_CELL.x).is_equal(8)


func test_the_roll_strip_is_real_drawings_not_one_turned_still() -> void:
	# GG, 22 Nov: "boss roll animation or trail looks bad". The roll is 15 drawings: curl-in 3, tumble 8, uncurl-and-land 4 (tools/r45b/pack_roll.py).
	for nm: String in ["roll", "roll_red", "roll_gold"]:
		var t: Texture2D = RimefangR45.strip(nm)
		assert_object(t).override_failure_message("strip %s is missing" % nm).is_not_null()
		if t == null:
			continue
		assert_int(t.get_width()).is_equal(15 * RimefangR45.CELL_W)
		var img: Image = t.get_image()
		var mixed: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var a: float = img.get_pixel(x, y).a
				if a > 0.01 and a < 0.99:
					mixed += 1
		assert_int(mixed).override_failure_message("strip %s has %d translucent pixels" % [nm, mixed]).is_equal(0)
	# the eight tumble drawings are all different, and the body (not just a swirl) turns: the silhouettes of neighbours differ by 400+ pixels
	var img2: Image = RimefangR45.strip("roll").get_image()
	var masks: Array[PackedByteArray] = []
	for k: int in range(3, 11):
		var m: PackedByteArray = PackedByteArray()
		for y: int in img2.get_height():
			for x: int in RimefangR45.CELL_W:
				m.append(1 if img2.get_pixel(k * RimefangR45.CELL_W + x, y).a > 0.5 else 0)
		masks.append(m)
	var turning: int = 0
	for i: int in masks.size():
		var j: int = (i + 1) % masks.size()
		var diff: int = 0
		for p: int in masks[i].size():
			if masks[i][p] != masks[j][p]:
				diff += 1
		if diff >= 400:
			turning += 1
	assert_int(turning).override_failure_message("only %d of 8 neighbouring tumble drawings differ in silhouette by 400+ px" % turning).is_greater_equal(6)
	for nm: String in ["roll_red", "roll_gold"]:
		assert_object(RimefangHazards.fx_strip("roll_trail_red" if nm == "roll_red" else "roll_trail_gold")).is_not_null()
	assert_bool(not RimefangHazards.fx_strip("roll_trail_red").is_empty() and not RimefangHazards.fx_strip("roll_trail_gold").is_empty()).override_failure_message("the pixelfx roll trail strips are missing").is_true()


func test_the_roll_curls_in_tumbles_and_lands_as_drawings_with_a_pixelfx_trail() -> void:
	var b: RimefangR45 = await _open()
	await _force(b, &"ember_roll_red")
	var seen: Dictionary = {}
	var last_idx: int = -1
	var hold: int = 0
	var longest_hold: int = 0
	var trail_ticks: int = 0
	var ribbon_ticks: int = 0
	for i: int in 420:
		await get_tree().physics_frame
		if b._cur_clip == "roll":
			var idx: int = b._cur_frame
			seen[idx] = true
			if idx == last_idx:
				hold += 1
			else:
				hold = 1
				last_idx = idx
			longest_hold = maxi(longest_hold, hold)
			if b._trail_fx != null and b._trail_fx.visible:
				trail_ticks += 1
			if not (b.get(&"_ribbon") as Dictionary).is_empty():
				ribbon_ticks += 1
		else:
			hold = 0
			last_idx = -1
	var tumble: int = 0
	for k: int in range(3, 11):
		if seen.has(k):
			tumble += 1
	assert_int(tumble).override_failure_message("the roll showed %d of 8 tumble drawings (%s)" % [tumble, str(seen.keys())]).is_greater_equal(8)
	assert_bool(seen.has(0) and seen.has(1) and seen.has(2)).override_failure_message("the curl-in drawings 0-2 were not all shown (%s)" % str(seen.keys())).is_true()
	assert_bool(seen.has(11) and seen.has(12) and seen.has(13) and seen.has(14)).override_failure_message("the uncurl/land drawings 11-14 were not all shown (%s)" % str(seen.keys())).is_true()
	assert_int(longest_hold).override_failure_message("a roll drawing was held %d ticks (> 12)" % longest_hold).is_less_equal(12)
	assert_int(trail_ticks).override_failure_message("the pixelfx trail showed %d ticks" % trail_ticks).is_greater(40)
	assert_int(ribbon_ticks).override_failure_message("the code ribbon drew %d ticks beside the pixelfx trail" % ribbon_ticks).is_equal(0)
	assert_bool(b._trail_fx == null or not b._trail_fx.visible).override_failure_message("the trail is still showing after the roll").is_true()

func test_the_solid_body_key_is_off_and_on_it_shoulders_him_out_of_her() -> void:
	var b: RimefangR45 = await _open()
	assert_bool(bool(Rimefang.data().get("solid_body", true))).override_failure_message("data solid_body must be false in Run 45 (the walk bots stand inside her; Run 46 first item)").is_false()
	var hero: Hero = _room.get(&"hero") as Hero
	b.set(&"intro_f", 1)  # the fight starts (started = true), then she stands: no move is due
	await _wait(30)
	b.set(&"gap_f", 99999)
	await _wait(4)
	assert_bool(b.started).is_true()
	assert_str(String(b.state)).is_equal("idle")
	hero.global_position = Vector2(b.global_position.x - 20.0 * float(b.facing_f), b.global_position.y)  # standing in her chest
	await _wait(12)
	var inside: int = DrawnOverlap.shared(b, hero)
	assert_int(inside).override_failure_message("OFF: he stays where he stands (%d shared px)" % inside).is_greater_equal(40)
	(Rimefang.data() as Dictionary)["solid_body"] = true  # (the data is reloaded by the next suite: use_data in after_test)
	await _wait(12)
	var after: int = DrawnOverlap.shared(b, hero)
	assert_int(after).override_failure_message("ON: he was not shouldered out of her (%d shared px)" % after).is_less(RimefangR45.BLOCK_PX)
	assert_int(b._block.resolves).is_greater(0)
	(Rimefang.data() as Dictionary)["solid_body"] = false

func test_every_move_meets_the_bar_from_its_own_data() -> void:
	var b: RimefangR45 = await _open()
	assert_object(b).is_not_null()
	assert_str(b._data_path()).is_equal(RimefangR45.R45_DATA)
	var d: Dictionary = Rimefang.data()
	var tell_min: int = int(d.get("tell_min_f", 30))
	assert_int(tell_min).is_greater_equal(30)
	assert_int(int(d.get("pant_min_f", 30))).is_greater_equal(30)
	for p: Variant in d.get("pant_f", [66, 36]) as Array:
		assert_int(int(p)).override_failure_message("a pant of %d ticks (< 30)" % int(p)).is_greater_equal(30)
	var moves: Dictionary = d.get("moves", {}) as Dictionary
	var live: int = 0
	for id: String in moves.keys():
		var m: Dictionary = moves[id] as Dictionary
		var w: Array = m.get("weight", [1, 1]) as Array
		if int(w[0]) <= 0 and int(w[1]) <= 0:
			continue  # cut (frost_breath)
		live += 1
		assert_int(int(m.get("tell_f", 0))).override_failure_message("%s: tell %d ticks (< %d)" % [id, int(m.get("tell_f", 0)), tell_min]).is_greater_equal(tell_min)
		if m.has("active_f"):
			assert_int(int(m["active_f"])).override_failure_message("%s: strike of %d ticks (want 2-4)" % [id, int(m["active_f"])]).is_between(2, 4)
	assert_int(live).override_failure_message("%d live attacks (want 5-8)" % live).is_between(5, 8)
	assert_float(float((moves["frost_breath"] as Dictionary).get("weight", [0])[0])).is_equal(0.0)
	assert_bool(moves.has("ice_lances") and moves.has("ground_wave")).is_true()


func test_ice_lances_make_three_or_more_lances_with_a_long_warning() -> void:
	var b: RimefangR45 = await _open()
	await _force(b, &"ice_lances")
	var most: int = 0
	var warn: int = 99999
	for i: int in 220:
		await get_tree().physics_frame
		var n: int = 0
		for h: Node in get_tree().get_nodes_in_group(RimefangHazards.GROUP):
			if h is RimefangHazards.Lance:
				n += 1
				warn = mini(warn, (h as RimefangHazards.Lance).warn_f)
		most = maxi(most, n)
	assert_int(most).override_failure_message("ice_lances showed %d lances at most" % most).is_greater_equal(3)
	assert_int(warn).override_failure_message("a lance warned for %d ticks (< 20)" % warn).is_greater_equal(20)


func test_the_ground_wave_travels_the_floor() -> void:
	var b: RimefangR45 = await _open()
	await _force(b, &"ground_wave")
	var seen: RimefangHazards.Wave = null
	var made: bool = false  # (the wave frees itself at the end of its run: keep what we saw as plain values)
	var x0: float = 0.0
	var moved: float = 0.0
	for i: int in 220:
		await get_tree().physics_frame
		for h: Node in get_tree().get_nodes_in_group(RimefangHazards.GROUP):
			if h is RimefangHazards.Wave:
				var w: RimefangHazards.Wave = h as RimefangHazards.Wave
				if seen == null:
					seen = w
					made = true
					x0 = w.x
				if seen == w:
					moved = maxf(moved, absf(w.x - x0))
	assert_bool(made).override_failure_message("ground_wave never made a wave").is_true()
	assert_float(moved).override_failure_message("the wave moved %.0f px" % moved).is_greater(60.0)


func test_a_hero_who_camps_high_gets_a_reach_move() -> void:
	var b: RimefangR45 = await _open()
	var hero: Hero = _room.get(&"hero") as Hero
	b.opening_left.clear()  # the opening list goes first in a real fight; this is the camp rule alone
	b.set(&"intro_f", 1)
	await _wait(30)
	b.set(&"gap_f", 99999)
	hero.global_position.y = b.floor_y - 140.0
	hero.velocity = Vector2.ZERO
	var camp: Dictionary = Rimefang.data().get("camp", {}) as Dictionary
	for i: int in int(camp.get("high_f", 150)) + 30:
		hero.global_position.y = b.floor_y - 140.0
		hero.velocity = Vector2.ZERO
		await get_tree().physics_frame
	assert_array(b.log_ev).override_failure_message("the log shows no camp_high: %s" % str(b.log_ev)).contains(["camp_high"])
	var pick: StringName = b.choose_attack()
	var reach: Array = camp.get("reach_moves", []) as Array
	assert_bool(reach.has(String(pick))).override_failure_message("the next move was %s, not one of %s" % [pick, str(reach)]).is_true()


func test_the_plea_is_the_lying_drawing_dimmed() -> void:
	var b: RimefangR45 = await _open()
	b._begin_plea()
	await _wait(120)
	assert_str(b._cur_clip).is_equal("death")
	assert_int(b._cur_frame).is_equal(3)
	assert_float(b.body.modulate.r).override_failure_message("the plea is not dimmed (%s)" % str(b.body.modulate)).is_less(0.9)


func test_the_kill_plays_four_different_drawn_poses() -> void:
	var b: RimefangR45 = await _open()
	b._begin_plea()
	await _wait(60)
	var order: Array[int] = []
	b._begin_kill()
	for i: int in 420:
		await get_tree().physics_frame
		if String(b.get(&"state")) == "done":
			break
		if b._cur_clip == "death" and (order.is_empty() or order[order.size() - 1] != b._cur_frame):
			order.append(b._cur_frame)
	assert_array(order).override_failure_message("collapse drawings shown: %s" % str(order)).is_equal([0, 1, 2, 3])
	assert_bool(b.visible).is_false()


func test_the_spare_gets_up_slowly_and_leaves_beaten() -> void:
	var b: RimefangR45 = await _open()
	b._begin_plea()
	await _wait(60)
	b._begin_spare()
	var order: Array[String] = []
	for i: int in 110:
		await get_tree().physics_frame
		var id: String = "%s%d" % [b._cur_clip, b._cur_frame]
		if order.is_empty() or order[order.size() - 1] != id:
			order.append(id)
	assert_array(order.slice(0, 3)).override_failure_message("the spare showed %s" % str(order)).is_equal(["death3", "death1", "death4"])
	var walked: bool = false
	for id: String in order.slice(3):
		if id.begins_with("walk"):
			walked = true
	assert_bool(String(order[3]).begins_with("idle") or String(order[3]).begins_with("walk")).override_failure_message("after getting up it showed %s" % str(order)).is_true()
	assert_bool(walked).override_failure_message("it never walked off: %s" % str(order)).is_true()


# R58B begin
## Run 58 lane B: with BOSSES > R58 BOSS STANDARD ON the same four collapse drawings play and the last one STAYS drawn (no dissolve into gold-edged Ichor).
func test_the_kill_leaves_its_last_drawing_with_the_standard() -> void:
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, true)
	var b: RimefangR45 = await _open()
	b._begin_plea()
	await _wait(60)
	var order: Array[int] = []
	b._begin_kill()
	for i: int in 420:
		await get_tree().physics_frame
		if String(b.get(&"state")) == "done":
			break
		if b._cur_clip == "death" and (order.is_empty() or order[order.size() - 1] != b._cur_frame):
			order.append(b._cur_frame)
	assert_array(order).override_failure_message("collapse drawings shown: %s" % str(order)).is_equal([0, 1, 2, 3])
	assert_str(String(b.get(&"state"))).is_equal("done")
	assert_bool(b.visible).override_failure_message("its last drawing is gone").is_true()
# R58B end
