extends GdUnitTestSuite
## Run 39 lane E item 1 + 2 (rule P10): the Votive Ram and the Rime Stump judged in their REAL rooms (the R38 Snow layouts, collision streamed in):
##   * every ram spawn in the Snow's layouts stands on a LEVEL floor (the floor under every px of its chain's reach within 4 px of the stake's), and at FULL reach (both ends of the chain) its body and its
##     chain clear every wall and every plank (no clipping through a platform or a wall, GG 20 Nov: "ALOT OF CLIPPING");
##   * the rams are where the progression table says (S2, S3, S5, and the S6 gauntlet) and the stump is alone on its screen in S1;
##   * the stump shows no gold until its tell's gold tick (gold = parry only).

const PIECES: Dictionary = {"trail": "res://rooms/snow/trail.tscn", "falls": "res://rooms/snow/falls.tscn", "ridge": "res://rooms/snow/ridge.tscn", "mountain": "res://rooms/snow/mountain.tscn"}
const LEASH: float = 110.0
const BODY: Vector2 = Vector2(44.0, 36.0)
const HORN_PAD: float = 4.0

var _room: SnowRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	_drop_room()


func after_test() -> void:
	_drop_room()
	SnowRoom.reset_for_test()
	Kit.force_active = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _drop_room() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	SnowRoom.spawn_on = true
	SnowRoom.data_override = {}


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


## The R38 layout of a piece (F2 R38 SNOW WHOLE is on by default; the file is the shaped one beside Run 37's).
func _layout(piece: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s_r38.json" % piece)) as Dictionary


func _spawns(d: Dictionary, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Variant in (d.get("items", []) as Array):
		var item: Dictionary = it as Dictionary
		if String(item.get("k", "")) == "spawn" and String(item.get("kind", "")) == kind:
			out.append(item)
	return out


func _load(piece: String, d: Dictionary, x: float, y: float) -> void:
	d["start_x"] = x
	d["start_y"] = y
	SnowRoom.data_override = d
	SnowRoom.spawn_on = false  # only the colliders: the ram is placed by the test, never by the layout
	_room = (load(String(PIECES[piece])) as PackedScene).instantiate() as SnowRoom
	_room.name = "R39ERoom"
	get_tree().root.add_child(_room)
	await _wait(2)
	_room.stream.warm(x)
	_room.stream.step(x)
	await _wait(3)


func _ray_floor(x: float, y: float) -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, y), Vector2(x, y + 90.0), Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = _room.get_world_2d().direct_space_state.intersect_ray(q)
	return float((hit["position"] as Vector2).y) if not hit.is_empty() else INF


## True when a solid or one-way collider overlaps the box (centre c, size s).
func _boxed(c: Vector2, s: Vector2) -> int:
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = s
	var p: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	p.shape = shape
	p.transform = Transform2D(0.0, c)
	p.collision_mask = Actor.L_WORLD | Actor.L_ONEWAY
	return _room.get_world_2d().direct_space_state.intersect_shape(p, 4).size()


## Every ram spawn of a piece: level floor round the stake, body clear at both ends of the chain (full reach), the chain's line clear.
func _check_rams(piece: String) -> Array[String]:
	var bad: Array[String] = []
	var d: Dictionary = _layout(piece)
	var rams: Array[Dictionary] = _spawns(d, "ram")
	for r: Dictionary in rams:
		var sx: float = float(r["x"])
		var sy: float = float(r["y"])
		await _load(piece, _layout(piece), sx, sy - 40.0)
		var fy: float = _ray_floor(sx, sy - 14.0)
		if fy == INF:
			bad.append("%s: no floor under the stake (%d, %d)" % [String(r.get("id", "")), int(sx), int(sy)])
			_drop_room()
			continue
		var x: float = sx - LEASH - BODY.x * 0.5 - HORN_PAD
		while x <= sx + LEASH + BODY.x * 0.5 + HORN_PAD:
			var f2: float = _ray_floor(x, fy - 14.0)
			if f2 == INF or absf(f2 - fy) > 4.0:
				bad.append("%s: the floor at x %d is %s (stake floor %d): not level" % [String(r.get("id", "")), int(x), "missing" if f2 == INF else str(int(f2)), int(fy)])
				break
			x += 8.0
		for end_x: float in [sx - LEASH, sx + LEASH, sx]:
			var c: Vector2 = Vector2(end_x, fy - 2.0 - (BODY.y - 4.0) * 0.5 - 2.0)
			var n: int = _boxed(c, Vector2(BODY.x + HORN_PAD * 2.0, BODY.y - 4.0))
			if n > 0:
				bad.append("%s: the ram's body at x %d (%s of the chain) overlaps %d collider(s)" % [String(r.get("id", "")), int(end_x), "end" if end_x != sx else "stake", n])
		# the chain: a line from the stake's top to the far end's collar, 9 samples, each a 3 px box
		for i: int in 9:
			var t: float = float(i) / 8.0
			var pt: Vector2 = Vector2(lerpf(sx - LEASH, sx + LEASH, t), fy - 22.0)
			if _boxed(pt, Vector2(3.0, 3.0)) > 0:
				bad.append("%s: the chain at x %d runs through a collider" % [String(r.get("id", "")), int(pt.x)])
		_drop_room()
	return bad


func test_every_rams_chain_stands_on_a_level_floor_and_never_clips_at_full_reach_trail() -> void:
	var bad: Array[String] = await _check_rams("trail")
	assert_array(bad).override_failure_message(", ".join(bad)).is_empty()


func test_every_rams_chain_stands_on_a_level_floor_and_never_clips_at_full_reach_falls() -> void:
	var bad: Array[String] = await _check_rams("falls")
	assert_array(bad).override_failure_message(", ".join(bad)).is_empty()


func test_every_rams_chain_stands_on_a_level_floor_and_never_clips_at_full_reach_ridge() -> void:
	var bad: Array[String] = await _check_rams("ridge")
	assert_array(bad).override_failure_message(", ".join(bad)).is_empty()


func test_every_rams_chain_stands_on_a_level_floor_and_never_clips_at_full_reach_mountain() -> void:
	var bad: Array[String] = await _check_rams("mountain")
	assert_array(bad).override_failure_message(", ".join(bad)).is_empty()


func test_the_rams_are_where_the_progression_table_says_and_the_stump_is_alone() -> void:
	var ids: Array[String] = []
	for piece: String in PIECES.keys():
		for r: Dictionary in _spawns(_layout(piece), "ram"):
			ids.append(String(r.get("id", "")))
	for want: String in ["s2_ram", "s3_ram", "s5_ram"]:
		assert_bool(ids.has(want)).override_failure_message("no ram %s (have %s)" % [want, str(ids)]).is_true()
	# the S6 spawn W placed stays in the layout but is inert (lead 14:40: +1.0 hit a run in a room already over the bar): skip_ids in data/enemies/snow_ram.json
	assert_array(IchorEnemy.load_data(&"snow_ram").get("skip_ids", []) as Array).override_failure_message("s6_ram is on the skip list").contains(["s6_ram"])
	# the stump: one, in S1, and nothing else within 600 px of it (one new thing a screen, taught alone: rule P7)
	var d: Dictionary = _layout("trail")
	var stumps: Array[Dictionary] = _spawns(d, "stump")
	assert_int(stumps.size()).is_equal(1)
	var sx: float = float(stumps[0]["x"])
	for it: Variant in (d.get("items", []) as Array):
		var item: Dictionary = it as Dictionary
		if String(item.get("k", "")) == "spawn" and String(item.get("id", "")) != String(stumps[0]["id"]):
			assert_float(absf(float(item["x"]) - sx)).override_failure_message("%s stands %d px from the stump" % [item.get("id", ""), int(absf(float(item["x"]) - sx))]).is_greater(600.0)


func test_the_stump_shows_no_gold_until_the_tell_reaches_the_gold_tick() -> void:
	F2Tunables.set_value(RimeStump.ROW, true)
	SnowEnemies.busy_until = 0
	var d: Dictionary = _layout("trail")
	var st: Array[Dictionary] = _spawns(d, "stump")
	await _load("trail", _layout("trail"), float(st[0]["x"]) - 120.0, float(st[0]["y"]) - 20.0)
	var e: RimeStump = (load("res://game/enemies/snow/rime_stump.tscn") as PackedScene).instantiate() as RimeStump
	e.position = Vector2(float(st[0]["x"]), float(st[0]["y"]))
	_room.add_child(e)
	await _wait(3)
	assert_bool(e.gold_now()).override_failure_message("idle: no gold").is_false()
	_room.hero.global_position = e.global_position + Vector2(-60.0, 0.0)
	e.begin_attack(&"bite")
	await _wait(10)
	assert_bool(e.gold_now()).override_failure_message("tick 10 of the tell: the shape first, no gold").is_false()
	var seen_gold_f: int = -1
	for _i: int in 40:
		await _wait(1)
		if e.gold_now() and seen_gold_f < 0:
			seen_gold_f = e.state_f
	assert_int(seen_gold_f).override_failure_message("the gold glints from the tell's 24th tick (it was %d)" % seen_gold_f).is_greater_equal(int(e.data.get("gold_from_f", 24)))
	if is_instance_valid(e):
		e.free()


func test_a_ram_on_the_skip_list_stays_an_empty_marker_and_the_others_stand() -> void:
	F2Tunables.set_value(VotiveRam.ROW, true)
	SnowEnemies.busy_until = 0
	var root: Node2D = Node2D.new()
	get_tree().root.add_child(root)
	var inert: IchorEnemy = (load("res://game/enemies/snow/votive_ram.tscn") as PackedScene).instantiate() as IchorEnemy
	inert.set_meta(&"snow_key", "mountain_r38_1:s6_ram")
	root.add_child(inert)
	var live: IchorEnemy = (load("res://game/enemies/snow/votive_ram.tscn") as PackedScene).instantiate() as IchorEnemy
	live.set_meta(&"snow_key", "trail_r38_9:s2_ram")
	root.add_child(live)
	await _wait(3)
	assert_bool(not is_instance_valid(inert) or inert.is_queued_for_deletion()).override_failure_message("s6_ram is inert").is_true()
	assert_bool(is_instance_valid(live) and not live.is_queued_for_deletion()).override_failure_message("s2_ram stands").is_true()
	root.free()
