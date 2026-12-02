extends GdUnitTestSuite
## Run 54 lane B (docs/goal54/BUGS.md C2, B1, B2; R54 BOSS FIXES). The Warden's Eye's arena (game/world/wasteland/eye_arena.gd):
## C2  the held approach rests on the DARK mast, not on the empty ramp (Run 53: 3.5 s held still with the mast off the view), with the lamp and the fight's
##     start on Run 53's ticks;
## B1  a death reload starts at the fight (R35 FORGIVING, as the Sapheart's arena): he is not held again and the Eye wakes within ~1 s (Run 53: the whole
##     8.8 s approach again, 640 ticks from death to control);
## B2  an entry past the ramp (JUMP TO "W5 EYE TRENCH") wakes the Eye (Run 53: it stayed dark and the gate shut forever: a soft-lock);
## and with the row OFF everything is Run 53. Seen red on Run 53's code (C2 held 210 ticks on a still view of the ramp, B1 held, B2 dark).

const ROW: StringName = &"r54_boss_fixes"
const MAX_BLIND_HOLD_F: int = 60  ## ticks he may be held while the view stands still with the mast off it (the arrival beat)

var _room: EyeArena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	R35Move.register_f2()  # R35 FORGIVING ON, as in the game
	HeroHud.enabled = false
	GameState.reset()
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	R54Scope.force = 2
	for n: Node in get_tree().root.get_children():
		if n is EyeArena:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is EyeArena:
			n.free()
	EyeArena.reset_for_test()
	WastelandRoom.entry = Vector2.INF
	R54Scope.force = -1
	JumpTo.reset_for_test()
	Chain.leave()
	F2Tunables.end_test()


func _load(row_on: bool, at: Vector2 = Vector2.INF) -> void:
	F2Tunables.set_value(ROW, row_on)
	WastelandRoom.entry = at
	_room = (load(EyeArena.SCENE) as PackedScene).instantiate() as EyeArena
	_room.name = "EyeR54Test"
	get_tree().root.add_child(_room)


func _ticks(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _eye_started() -> bool:
	return _room.eye != null and is_instance_valid(_room.eye) and bool(_room.eye.get(&"started"))


func _mast_x() -> float:
	var m: Dictionary = (_room.arena.get("mast", {}) as Dictionary)
	return float((m.get("lens_centre", [960, 104]) as Array)[0])


## Walks the approach tick by tick: the longest run of ticks he is held while the view stands still with the mast off it, and the ticks "lamp" and "go" land on.
func _walk_approach() -> Dictionary:
	var blind: int = 0
	var worst: int = 0
	var lamp_t: int = -1
	var go_t: int = -1
	var last_cx: float = INF
	for t: int in 700:
		await get_tree().physics_frame
		var held: bool = _room.hero.input.is_locked(&"eye_approach")
		var cx: float = _room.cam.get_screen_center_position().x
		var mast_seen: bool = absf(_mast_x() - cx) < 320.0 - 24.0
		var still: bool = absf(cx - last_cx) < 0.5  # a pan is something happening: only a still view counts
		last_cx = cx
		if held and still and not mast_seen:
			blind += 1
			worst = maxi(worst, blind)
		else:
			blind = 0
		if lamp_t < 0 and _room.approach_log.has("lamp"):
			lamp_t = t
		if go_t < 0 and _room.approach_log.has("go"):
			go_t = t
			break
	return {"worst": worst, "lamp": lamp_t, "go": go_t}


func test_c2_the_held_approach_rests_on_the_dark_mast_and_keeps_its_ticks() -> void:
	_load(true)
	var r: Dictionary = await _walk_approach()
	assert_int(int(r["worst"])).override_failure_message("held %d ticks in a row on a still view without the mast (bar %d)" % [int(r["worst"]), MAX_BLIND_HOLD_F]).is_less_equal(MAX_BLIND_HOLD_F)
	var lamp0: int = EyeArena.HOLD_F + EyeArena.PAN_F + 10
	assert_int(int(r["lamp"])).override_failure_message("the lamp at %d (Run 53: %d)" % [int(r["lamp"]), lamp0]).is_between(lamp0 - 2, lamp0 + 2)
	var go0: int = lamp0 + EyeArena.LAMP_F + EyeArena.HOME_F
	assert_int(int(r["go"])).override_failure_message("the fight at %d (Run 53: %d)" % [int(r["go"]), go0]).is_between(go0 - 2, go0 + 2)
	assert_bool(_room.hero.input.is_locked(&"eye_approach")).is_false()


func test_b1_a_death_reload_starts_at_the_fight() -> void:
	_load(true)
	await _ticks(3)
	_room._on_died(Vector2.ZERO)  # the death the reload follows
	_room.free()
	_load(true)  # the reload (reload_current_scene builds the same scene again)
	await _ticks(3)
	assert_bool(_room.hero.input.is_locked(&"eye_approach")).override_failure_message("a retry holds him for the approach again").is_false()
	await _ticks(75)
	assert_bool(_eye_started()).override_failure_message("the Eye has not begun 78 ticks after the retry (approach log %s)" % str(_room.approach_log)).is_true()


func test_b2_an_entry_past_the_ramp_wakes_the_eye() -> void:
	_load(true, Vector2(400, 336))  # JUMP TO "W5 EYE TRENCH"
	await _ticks(80)
	assert_bool(_eye_started()).override_failure_message("the Eye is still dark 80 ticks after an entry in the trench (a soft-lock)").is_true()


func test_the_row_off_is_run_53() -> void:
	_load(false)
	await _ticks(EyeArena.HOLD_F - 20)
	assert_bool(_room.approach_log.has("pan")).override_failure_message("Run 53 holds on the ramp until HOLD_F").is_false()
	await _ticks(24)
	assert_bool(_room.approach_log.has("pan")).override_failure_message("Run 53 pans at HOLD_F").is_true()
	_room.free()
	_load(false, Vector2(400, 336))
	await _ticks(80)
	assert_bool(_eye_started()).override_failure_message("Run 53: an entry in the trench leaves the Eye dark").is_false()


## B3: the Eye's cover breaker (warden_eye.gd _mv_cover -> _set_pile) dropped a pile from its own rays while the arena's pile kept its intact art and collider
## (arena_node was never set and the Eye has no pile_state()): he hid behind a whole pile and the shot came through it. A pile the Eye breaks breaks in the arena.
func test_b3_a_pile_the_eye_breaks_breaks_in_the_arena() -> void:
	_load(true)
	await _ticks(3)
	assert_bool(_room.piles.size() >= 1).is_true()
	_room.eye.call(&"_set_pile", 0, 1)
	assert_int(_room.piles[0].state).override_failure_message("the Eye sags pile_0, the arena's pile stays %d" % _room.piles[0].state).is_equal(1)
	_room.eye.call(&"_set_pile", 0, 2)
	assert_int(_room.piles[0].state).override_failure_message("the Eye's rays pass pile_0, the arena's pile still stands (state %d)" % _room.piles[0].state).is_equal(2)


## B6: the drones' ground mark was drawn only while they flew in (to t 30); the flare then fell ~45 ticks onto that spot unmarked.
func test_b6_a_falling_drone_flare_keeps_its_ground_mark() -> void:
	_load(true, Vector2(400, 336))  # in the trench: the Eye wakes at once
	await _ticks(80)
	assert_bool(_eye_started()).is_true()
	_room.eye.call(&"_begin_move", &"drones")
	var falling_ticks: int = 0
	var unmarked: int = 0
	for _t: int in 150:
		await get_tree().physics_frame
		var falling: bool = false
		for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			var f: KiteFlare = n as KiteFlare
			if f != null and not f.landed and not f.burning:
				falling = true
		if falling:
			falling_ticks += 1
			if (_room.eye.get(&"_gmarks") as Array).is_empty():
				unmarked += 1
	assert_int(falling_ticks).override_failure_message("no drone flare fell").is_greater(10)
	assert_int(unmarked).override_failure_message("a flare fell %d of %d ticks with no ground mark" % [unmarked, falling_ticks]).is_less_equal(2)


## B7 (R54 BOSS POLISH): the Eye gets the boss bar every other boss has; OFF: none (Run 53).
func test_b7_the_eye_has_the_boss_bar_with_polish_on() -> void:
	F2Tunables.set_value(&"r54_boss_polish", true)
	_load(true, Vector2(400, 336))
	await _ticks(80)
	var bars: Array[Node] = _bars()
	assert_int(bars.size()).override_failure_message("the Eye's arena has no boss bar").is_equal(1)
	if bars.size() == 1:
		var b: BossBar = bars[0] as BossBar
		assert_object(b.boss).is_same(_room.eye)
		assert_bool(b.is_shown()).override_failure_message("the bar is hidden while the Eye fights").is_true()
		assert_float(b.notch).is_equal(0.0)
	_room.free()
	F2Tunables.set_value(&"r54_boss_polish", false)
	_load(true, Vector2(400, 336))
	await _ticks(4)
	assert_int(_bars().size()).is_equal(0)


func _bars() -> Array[Node]:
	var out: Array[Node] = []
	for n: Node in _room.find_children("*", "", true, false):
		if n is BossBar:
			out.append(n)
	return out
