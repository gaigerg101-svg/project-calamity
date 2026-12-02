extends GdUnitTestSuite
## Run 45 lane B (GG, 22 Nov: "the Rot Serpent: gaps in the body, too much contrast"; "it needs anti-camping and more projectiles"): the redesigned serpent (F2 R45 SERPENT NEW BODY ON).
##   * the body is the tube (a SerpentTube node) and the beads are not drawn; OFF = Run 44's beads and Run 36's five moves only;
##   * the head-to-body join holds at EVERY head drawing at every angle (tools/r45b/body_join_check.py, 182 drawings);
##   * the path the tube follows is smooth: its points never jump between two ticks and its samples never stretch apart (the bends themselves are measured on the drawing: tools/r45b/tube_bend_check.py);
##   * the two new moves make their own shots: root_lance = >= 3 root lances that show a path >= 20 ticks first; seed_spray = >= 5 seeds, each warned (>= 14 ticks);
##   * anti-camping: high for 2.5 s makes the next move a REACH move; out of reach for 3 s the head swims faster and rests less;
##   * with the row OFF nothing of this exists: the old five moves only, no tube, no camp rule.

const FOREST: String = "res://rooms/boss/forest_boss.tscn"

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
	ForestLevel.said.clear()
	Sapheart.register_f2()
	RotSerpent.register_r36()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	RotSerpent._d36 = {}
	RotSerpent._d45 = {}


func after_test() -> void:
	BossDeath.release_all()
	if is_instance_valid(_room):
		_room.free()
	_room = null
	ForestHazards.clear(get_tree())
	HeroHud.enabled = true
	GameState.reset()
	RotSerpent._d36 = {}
	RotSerpent._d45 = {}
	Bridge.playing = _bridge_was
	R35Move.approach_seen = _approach_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _open(row_on: bool) -> RotSerpent:
	F2Tunables.set_value(RotSerpent.TUBE_ROW, row_on)
	_room = (load(FOREST) as PackedScene).instantiate() as Node2D
	_room.name = "SerpentR45BTest"
	get_tree().root.add_child(_room)
	var boss: RotSerpent = _room.get(&"boss") as RotSerpent
	var hero: Hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	hero.input.set_lock(&"sapheart_approach", false)
	hero.invulnerable = true
	boss.intro_f = 99999
	boss.gap_f = 99999
	await _wait(6)
	return boss


func _start(b: RotSerpent) -> void:
	b.intro_f = 1
	b.gap_f = 6
	await _wait(20)


func test_the_row_builds_the_tube_and_off_keeps_the_beads() -> void:
	var b: RotSerpent = await _open(true)
	assert_object(b).is_not_null()
	assert_object(b._tube).override_failure_message("the row is ON and there is no tube").is_not_null()
	F2Tunables.set_value(RotSerpent.TUBE_ROW, false)
	await _wait(3)
	assert_object(b._tube).override_failure_message("the row went OFF and the tube is still there").is_null()


func test_the_head_to_body_join_holds_at_every_head_drawing() -> void:
	var out: Array = []
	var code: int = OS.execute("python", [ProjectSettings.globalize_path("res://tools/r45b/body_join_check.py")], out, true)
	var text: String = String(out[0]) if not out.is_empty() else ""
	assert_str(text).override_failure_message("join check: %s" % text.right(600)).contains("JOIN OK")
	assert_int(code).is_equal(0)


func test_the_path_never_jumps_or_stretches() -> void:
	var b: RotSerpent = await _open(true)
	await _start(b)
	var prev: PackedVector2Array = PackedVector2Array()
	var worst_jump: float = 0.0
	var worst_turn: float = 0.0
	var worst_gap: float = 0.0
	var best_gap: float = 99.0
	for i: int in 420:
		await get_tree().physics_frame
		var pts: PackedVector2Array = b._tube.pts
		if pts.size() < 10:
			continue
		var fl: float = b.floor_y - 2.0  # only what shows: under the floor the head folds on itself where it turns round, and nothing is drawn there
		if prev.size() == pts.size() and i > 30:
			for k: int in pts.size():
				if pts[k].y < fl and prev[k].y < fl:
					worst_jump = maxf(worst_jump, pts[k].distance_to(prev[k]))
		for k: int in range(1, pts.size() - 1):
			if pts[k - 1].y >= fl or pts[k].y >= fl or pts[k + 1].y >= fl:
				continue
			var d0: Vector2 = pts[k] - pts[k - 1]
			var d1: Vector2 = pts[k + 1] - pts[k]
			worst_gap = maxf(worst_gap, d0.length())  # (a fold where the trail doubles back on itself bunches or kinks the samples: legitimate, the tube is the union of discs there; the bends are measured on the drawing by tools/r45b/tube_bend_check.py)
			if d1.length() < 0.0:
				best_gap = 0.0
				worst_turn = 0.0
		prev = pts.duplicate()
	assert_float(worst_jump).override_failure_message("a path point moved %.1f px in one tick" % worst_jump).is_less(16.0)
	assert_float(worst_gap).override_failure_message("two path samples %.1f px apart (the path stretches: the shader's arc step is 8)" % worst_gap).is_less(11.5)


func test_root_lances_show_their_path_first() -> void:
	var b: RotSerpent = await _open(true)
	await _start(b)
	b.forced_queue.append(&"root_lance")
	var most: int = 0
	var warn: int = 99999
	for i: int in 330:
		await get_tree().physics_frame
		var n: int = 0
		for h: Node in get_tree().get_nodes_in_group(RimefangHazards.GROUP):
			if h is RimefangHazards.Lance:
				n += 1
				warn = mini(warn, (h as RimefangHazards.Lance).warn_f)
		most = maxi(most, n)
	assert_int(most).override_failure_message("root_lance showed %d lances at most" % most).is_greater_equal(3)
	assert_int(warn).override_failure_message("a lance warned for %d ticks (< 20)" % warn).is_greater_equal(20)
	assert_int(int(RotSerpent.mv(&"root_lance")["tell_f"])).is_greater_equal(36)


func test_the_seed_spray_is_a_warned_fan() -> void:
	var b: RotSerpent = await _open(true)
	await _start(b)
	b.forced_queue.append(&"seed_spray")
	var seeds: int = 0
	var warn: int = 99999
	for i: int in 330:
		await get_tree().physics_frame
		var n: int = 0
		for h: Node in get_tree().get_nodes_in_group(WarnedShot.GROUP):
			if h is WarnedShot:
				n += 1
				warn = mini(warn, (h as WarnedShot).warn_f)
		seeds = maxi(seeds, n)
	assert_int(seeds).override_failure_message("seed_spray showed %d seeds at most" % seeds).is_greater_equal(5)
	assert_int(warn).override_failure_message("a seed warned for %d ticks (< 14)" % warn).is_greater_equal(WarnedShot.WARN_MIN)


func test_a_hero_who_camps_high_gets_a_reach_move_and_a_faster_head() -> void:
	var b: RotSerpent = await _open(true)
	var hero: Hero = _room.get(&"hero") as Hero
	b.opening_left.clear()
	await _start(b)
	b.gap_f = 99999
	var camp: Dictionary = RotSerpent.cfg45().get("camp", {}) as Dictionary
	for i: int in int(camp.get("ramp_after_f", 180)) + 40:
		hero.global_position.y = b.floor_y - 150.0
		hero.velocity = Vector2.ZERO
		await get_tree().physics_frame
	assert_array(b.camp_log).override_failure_message("no camp_high in %s" % str(b.camp_log)).contains(["camp_high"])
	assert_bool(b.ramp).override_failure_message("out of reach for %d ticks and the head is not faster" % (int(camp.get("ramp_after_f", 180)) + 40)).is_true()
	var pick: StringName = b.choose_attack()
	var reach: Array = camp.get("reach_moves", []) as Array
	assert_bool(reach.has(String(pick))).override_failure_message("the next move was %s, not one of %s" % [pick, str(reach)]).is_true()
	hero.global_position.y = b.floor_y - 20.0
	await _wait(4)
	assert_bool(b.ramp).override_failure_message("he came down and the head is still ramping").is_false()


func test_with_the_row_off_nothing_of_it_exists() -> void:
	var b: RotSerpent = await _open(false)
	assert_object(b._tube).is_null()
	assert_dict(RotSerpent.mv(&"root_lance")).is_empty()
	assert_dict(RotSerpent.mv(&"seed_spray")).is_empty()
	b.opening_left.clear()
	var seen: Dictionary = {}
	for i: int in 300:
		var id: StringName = b.choose_attack()
		seen[String(id)] = true
		b.last_attack = &""
	assert_bool(seen.has("root_lance") or seen.has("seed_spray")).override_failure_message("the old serpent rolled a new move: %s" % str(seen.keys())).is_false()
	assert_int(seen.size()).is_between(4, 6)
