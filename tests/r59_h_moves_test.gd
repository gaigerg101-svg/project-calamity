extends GdUnitTestSuite
## Run 59 lane H (N18; docs/goal59/BOSS_DESIGN.md section 4 v2 with the critic's fixes 2-4, 7-9): the grey box's three moves keep the paper's
## numbers ON SCREEN: the crook sweep's warn from tick 8 and its first LIVE tick at 46 (a full hop clears its 32 px); the lantern motes' first
## shot at 42 with its own 14-tick flash, and no gold anywhere on that move (not a mark, not one pixel of the crimson lantern's drawings); the
## gold question's seed at 42, gone the tick its path ends (no gold lying on the floor); phase 2 keeps every tell (speed from gaps and counts).
## The brain is held (gap_f huge) and each move is started by hand. R59 FINAL BOSS pinned ON (the arena does not read it).
## Seen red: with crook_sweep "tell_f" 36 (the paper's first P2 number) test_crook_first_live_tick fails (36 < 46).

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
var _room: R59Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	HeroHud.enabled = false
	GameState.reset()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _make(hero_dx: float) -> R59Boss:
	R59Arena.hero_spawn = Vector2(1500.0 + hero_dx, 296.0)
	_room = (load(SCENE) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	return _room.boss


func _hold(b: R59Boss) -> void:
	b.gap_f = 1000000
	_room.hero.invulnerable = true


## Steps until the move ends (or `max_f`), returning per tick: the move tick, the marks' stages and kinds.
func _run(b: R59Boss, id: StringName, max_f: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	b._begin_move(id)
	for i: int in max_f:
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		if b.move_id != id:
			break
		var st: Array[String] = []
		for m: Dictionary in b.danger_marks():
			st.append("%s:%s:%s" % [String(m["kind"]), String(m["stage"]), String(m["shape"])])
		out.append({"t": b.move_t, "marks": st})
	return out


func _first(rows: Array[Dictionary], needle: String) -> int:
	for r: Dictionary in rows:
		for s: String in (r["marks"] as Array):
			if s.contains(needle):
				return int(r["t"])
	return -1


func test_crook_first_live_tick() -> void:
	var b: R59Boss = _make(-80.0)
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _run(b, &"crook_sweep", 200)
	assert_int(_first(rows, "red:warn:sweep")).is_equal(8)
	assert_int(_first(rows, "red:live:sweep")).is_greater_equal(46)
	assert_int(_first(rows, "gold")).is_equal(-1)
	var d: Dictionary = R59Boss.move_data(&"crook_sweep")
	assert_int(int(d["height_px"])).is_less_equal(32)


func test_motes_fire_at_42_with_no_gold() -> void:
	var b: R59Boss = _make(-200.0)
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _run(b, &"lantern_motes", 300)
	assert_int(_first(rows, "red:warn:glint")).is_equal(8)
	assert_int(_first(rows, "red:warn:shot")).is_greater_equal(42)  # the first mote's own spawn flash
	assert_int(_first(rows, "red:live:shot")).is_greater_equal(42 + 14)
	assert_int(_first(rows, "gold")).is_equal(-1)


func test_the_crimson_lantern_has_no_gold_pixel() -> void:
	var clips: Dictionary = R59StandinArt.clips()
	for c: StringName in [&"mote_tell_red", &"mote_strike_red"]:
		assert_bool(clips.has(c)).is_true()
		for tex: Variant in ((clips[c] as Dictionary)["frames"] as Array):
			var at: AtlasTexture = tex as AtlasTexture
			var img: Image = at.atlas.get_image().get_region(Rect2i(at.region))
			var gold: int = 0
			for y: int in img.get_height():
				for x: int in img.get_width():
					var px: Color = img.get_pixel(x, y)
					if px.a > 0.5 and px.r > 0.75 and px.g > 0.5 and px.b < 0.45 and px.s > 0.45:
						gold += 1
			assert_int(gold).override_failure_message("%s has %d gold pixels" % [String(c), gold]).is_equal(0)


func test_the_seed_leaves_at_42_and_never_lies_on_the_floor() -> void:
	var b: R59Boss = _make(-220.0)
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _run(b, &"gold_question", 200)
	assert_int(_first(rows, "gold:warn:glint")).is_equal(12)
	assert_int(_first(rows, "gold:live:shot")).is_greater_equal(42)
	var s: GoldSeed = b._seed
	if s != null and is_instance_valid(s):
		var left: int = s.flight_f - s.age + 2
		for i: int in maxi(0, left):
			await get_tree().physics_frame
			_room.hero.invulnerable = true
		assert_bool(is_instance_valid(s) and not s.is_queued_for_deletion()).is_false()


func test_phase_two_keeps_every_tell() -> void:
	var b: R59Boss = _make(-80.0)
	await get_tree().physics_frame
	_hold(b)
	b.phase = 2
	await get_tree().physics_frame
	var rows: Array[Dictionary] = await _run(b, &"crook_sweep", 200)
	assert_int(_first(rows, "red:live:sweep")).is_greater_equal(46)
	for k: Variant in (R59Boss.data().get("moves", {}) as Dictionary).keys():
		var d: Dictionary = R59Boss.move_data(StringName(String(k)))
		assert_bool(d.has("tell_f_p2")).is_false()  # no shorter P2 tell exists in the data
