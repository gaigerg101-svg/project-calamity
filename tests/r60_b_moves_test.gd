extends GdUnitTestSuite
## Run 60 lane B (X4, docs/goal60/BOSS_FIGHT_PLAN.md section 1 + the critic's C1, C4, C5, H3): the three new moves and the brain's fixes ON SCREEN.
## ichor_rain: five columns lid -> floor (through the galleries), warn from 8, first live 50, and the REAL hero escapes the middle column by then when
## he starts running at 8 + 30 (C4's probe); hall_sweep: two moving FRONTS 24 px wide (the live rect moves 6 px a tick, never a growing band: C5);
## blink_step: lands 160..240 px from the hero, its mark is kind "move" (never red, never live), the hurtbox is off exactly while nothing is drawn;
## P2-only moves never start in P1; the 50 % beat waits for the move / the parried stagger (B3 / H3); C1: with no move fitting he walks or blinks and
## a tell starts within 150 ticks. R59 FINAL BOSS pinned ON (the arena does not read it); the stand-in body is forced (D's rig may land later).
## Seen red: the ichor columns at tell 46 with the hero starting at 38 (first live 46 < his clear tick).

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
	R59Boss.force_standin = true
	WastelandRoom.entry = Vector2.INF
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	for a: StringName in [&"move_left", &"move_right", &"jump"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	F2Tunables.end_test()


func _make(hero_at: Vector2) -> R59Boss:
	R59Arena.hero_spawn = hero_at
	_room = (load(SCENE) as PackedScene).instantiate() as R59Arena
	get_tree().root.add_child(_room)
	return _room.boss


func _hold(b: R59Boss) -> void:
	b.gap_f = 1000000
	_room.hero.invulnerable = true


func _marks_str(b: R59Boss) -> Array[String]:
	var st: Array[String] = []
	for m: Dictionary in b.danger_marks():
		st.append("%s:%s:%s" % [String(m["kind"]), String(m["stage"]), String(m["shape"])])
	return st


func test_rain_columns_reach_through_the_galleries() -> void:
	var b: R59Boss = _make(Vector2(1180.0, 208.0))  # on gallery B
	await get_tree().physics_frame
	_hold(b)
	var cols: Array[Rect2] = b.rain_columns(1180.0)
	assert_int(cols.size()).is_equal(5)
	for c: Rect2 in cols:
		assert_float(c.position.y).is_less_equal(16.0)
		assert_float(c.end.y).is_equal(296.0)
		assert_float(c.size.x).is_equal(24.0)
	assert_bool(cols[2].has_point(Vector2(1180.0, 200.0))).is_true()  # the middle one on him, on his gallery


func test_rain_warn_8_first_live_50_and_the_real_hero_gets_out() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	b.phase = 2
	await get_tree().physics_frame
	b._begin_move(&"ichor_rain")
	var first_warn: int = -1
	var first_live: int = -1
	var clear_at: int = -1
	var mid: Rect2 = Rect2()
	for i: int in 120:
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		if b.move_id != &"ichor_rain":
			break
		var t: int = b.move_t
		var ms: Array[String] = _marks_str(b)
		if first_warn < 0 and ms.has("red:warn:column_warn"):
			first_warn = t
		if first_live < 0 and ms.has("red:live:column"):
			first_live = t
		if t == 21:
			mid = b.rain_columns(float(b._mv.get("cx", 0.0)))[2]
		if t >= 38:
			Input.action_press(&"move_right")  # a person who read the mark at 8 starts at 8 + 30
		if t > 21 and clear_at < 0 and not b.hero_hurt_rect().intersects(mid):
			clear_at = t
	Input.action_release(&"move_right")
	assert_int(first_warn).is_equal(8)
	assert_int(first_live).is_greater_equal(50)
	assert_int(clear_at).override_failure_message("the real hero is out of the middle column at %d, first live %d" % [clear_at, first_live]).is_less(first_live)
	assert_int(clear_at).is_greater(38)


func test_hall_sweep_is_two_moving_fronts() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	b.phase = 2
	await get_tree().physics_frame
	b._begin_move(&"hall_sweep")
	var first_ring: int = -1
	var prev: Array[Rect2] = []
	var moved: int = 0
	for i: int in 120:
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		var waves: Array[Rect2] = []
		for m: Dictionary in b.danger_marks():
			if m["shape"] == &"wave_warn" and first_ring < 0:
				first_ring = b.move_t
			if m["shape"] == &"wave":
				waves.append(m["rect"] as Rect2)
				assert_float((m["rect"] as Rect2).size.x).is_equal(24.0)
				assert_str(String(m["stage"])).is_equal("live")
		if waves.size() == 2 and prev.size() == 2:
			assert_float(absf(waves[0].position.x - prev[0].position.x)).is_equal(6.0)
			moved += 1
		prev = waves
	assert_int(first_ring).is_equal(8)
	assert_int(moved).is_greater(10)


func test_blink_lands_160_to_240_away_and_is_never_danger() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	var hx: float = _room.hero.global_position.x
	b._begin_move(&"blink_step")
	var gone_ticks: int = 0
	for i: int in 40:
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		for m: Dictionary in b.danger_marks():
			if m["shape"] == &"blink":
				assert_str(String(m["kind"])).is_equal("move")
				assert_str(String(m["stage"])).is_equal("warn")
		if not b.art.visible:
			gone_ticks += 1
			assert_bool(b.body_box.enabled).is_false()
		elif b.state == &"move":
			assert_bool(b.body_box.enabled).is_true()
		if b.move_id != &"blink_step":
			break
	var d: float = absf(b.global_position.x - hx)
	assert_float(d).is_between(160.0, 240.0)
	assert_int(gone_ticks).is_between(4, 8)


func test_p2_moves_never_in_p1() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	for dx: float in [-300.0, -150.0, -60.0, 60.0, 200.0]:
		_room.hero.global_position = Vector2(b.global_position.x + dx, 296.0)
		var av: Array[StringName] = b.available_moves()
		assert_bool(av.has(&"ichor_rain") or av.has(&"hall_sweep")).is_false()
	b.phase = 2
	_room.hero.global_position = Vector2(b.global_position.x - 200.0, 296.0)
	assert_bool(b.available_moves().has(&"ichor_rain")).is_true()
	assert_bool(b.available_moves().has(&"hall_sweep")).is_true()


func test_the_beat_waits_for_the_move() -> void:
	var b: R59Boss = _make(Vector2(1420.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	b._begin_move(&"crook_sweep")
	await get_tree().physics_frame
	b.health.take(int(ceil(float(b.health.max_hp) * 0.55)))
	b._check_lines()
	assert_int(b.phase).is_equal(2)
	assert_str(String(b.state)).is_equal("move")
	assert_bool(b.beat_pending).is_true()
	var saw_beat: bool = false
	for i: int in 200:
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		if b.state == &"release":
			saw_beat = true
			break
	assert_bool(saw_beat).is_true()
	assert_str(String(b.drawn_pose())).is_equal("kneel")


func test_the_beat_never_cancels_the_parried_stagger() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	b.health.hp = int(float(b.health.max_hp) * 0.52)
	b.on_seed_returned(null, b.returned_dmg())
	assert_int(b.phase).is_equal(2)
	assert_str(String(b.state)).is_equal("parried")
	var parried_f: int = 0
	for i: int in 140:
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		if b.state == &"parried":
			parried_f += 1
		elif b.state == &"release":
			break
	assert_int(parried_f).is_greater_equal(58)
	assert_str(String(b.state)).is_equal("release")


func test_parry_reward_is_a_share_of_the_bar() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	b.health.max_hp = 800
	assert_int(b.returned_dmg()).is_equal(32)
	b.health.max_hp = 130
	assert_int(b.returned_dmg()).is_equal(16)


## C1: the spots where no move fitted (a gallery at dx 90, the floor at dx 100 after two crooks): a tell starts within 150 ticks, both phases.
func test_no_spot_freezes_him() -> void:
	for ph: int in [1, 2]:
		for spot: Array in [[90.0, 208.0], [100.0, 296.0]]:
			var b: R59Boss = _make(Vector2(1100.0 + float(spot[0]), float(spot[1])))
			b.global_position.x = 1100.0
			await get_tree().physics_frame
			_room.hero.invulnerable = true
			b.phase = ph
			b._last_moves.assign([&"crook_sweep", &"crook_sweep"])
			b.gap_f = 1
			var started: bool = false
			for i: int in 150:
				_room.hero.global_position = Vector2(b.global_position.x + float(spot[0]) if i < 1 else _room.hero.global_position.x, float(spot[1]))
				_room.hero.velocity = Vector2.ZERO
				await get_tree().physics_frame
				_room.hero.invulnerable = true
				if b.state == &"move":
					started = true
					break
			assert_bool(started).override_failure_message("phase %d spot %s: no move in 150 ticks (state %s)" % [ph, str(spot), String(b.state)]).is_true()
			_room.free()
			_room = null


## Found by the 6-fight look (01:30): his hit-stop froze him inside his own live window. While a mark of the running move is live he takes none.
func test_no_hitstop_inside_his_live_window() -> void:
	var b: R59Boss = _make(Vector2(1420.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	b._begin_move(&"crook_sweep")
	var live_ticks: int = 0
	var frames: int = 0
	while frames < 160 and b.move_id == &"crook_sweep":
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		frames += 1
		var live: bool = false
		for m: Dictionary in b.danger_marks():
			if m["stage"] == &"live" and m["shape"] == &"sweep":
				live = true
		if live:
			live_ticks += 1
			b.add_hitstop(6)  # a blow landing every tick of the live window
	assert_int(live_ticks).override_failure_message("the 8-tick arc was live %d ticks" % live_ticks).is_equal(8)


## Found by the look (02:10): a lantern move whose target walked inside lower_px by the lock is lowered: no shot spawns inside him.
func test_the_lantern_is_lowered_when_he_walks_in_under_it() -> void:
	var b: R59Boss = _make(Vector2(1300.0, 296.0))
	await get_tree().physics_frame
	_hold(b)
	await get_tree().physics_frame
	b._begin_move(&"lantern_motes")
	var shots: int = 0
	for i: int in 120:
		if b.move_t == 15:
			_room.hero.global_position = Vector2(b.global_position.x - 40.0, 296.0)
		await get_tree().physics_frame
		_room.hero.invulnerable = true
		shots = maxi(shots, b._shots.size())
		if b.move_id != &"lantern_motes":
			break
	assert_int(shots).is_equal(0)
	assert_bool(b._mv.has("lowered") or b.move_id != &"lantern_motes").is_true()


## Found by the soak (04:43, 8 of 10: two wanted spares ended killed): a blow already in flight when he kneels is not a choice. The plea's first
## plea_grace_f (30) ticks take no blow; after them a blow is the kill. Repro: python tools/r59h/soak.py --fights=10 (FAIL 8/10 before, PASS 10/10 after).
func test_the_plea_has_a_grace_before_a_blow_kills() -> void:
	var b: R59Boss = _make(Vector2(1460.0, 296.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_hold(b)
	b.health.take(b.health.max_hp)
	b._check_lines()
	assert_str(String(b.state)).is_equal("plea")
	var info: HitInfo = HitInfo.new()
	info.damage = 3
	info.team = &"hero"
	assert_bool(b._on_hit(info)).is_false()
	assert_str(String(b.state)).is_equal("plea")
	for i: int in int(R59Boss.data().get("plea_grace_f", 30)) + 1:
		await get_tree().physics_frame
	assert_bool(b._on_hit(info)).is_true()
	assert_str(String(b.state)).is_equal("kill")


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
