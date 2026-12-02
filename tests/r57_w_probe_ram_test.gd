extends GdUnitTestSuite
## Run 57 lane W: the RAM's lanes as a person plays them (docs/goal57/BOSS_DESIGN.md section 4; Run 21 lesson 2). The boss at x 1100 facing left, he stands 300 px
## in front (x 800): the lock on move tick 1 (the stop line = his x - 24 px), the stripe from tick 8, the charge from tick 41 at 7.5 px/tick, red for >= 60 px, then GOLD.
##   standing still: hit once by the gold blade, and no SCRIPT ERROR on the gold hit (W4: the shared hit rule read `shot.parried` on the boss);
##   running away past the stop line from tick 38 (8 + 30 ticks after the stripe): not hit;
##   PARRY pressed when the blade turns gold (read from the drawn marks, never the move id): no hit, the boss kneels.
## Pins: R57 WASTELAND BOSS ON. Seen red: test_standing_still_is_hit_by_the_gold_blade on 3853b3e3a (the SCRIPT ERROR, the lead's stage 00:27).

var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)  # the moonshot pinned OFF here (r57_w_moonshot_test holds the ON side): a default flip never changes this suite
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R57ProbeKit.release_all()
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	Kit.force_active = -1
	Kit.reset_story()
	F2Tunables.end_test()


func _make() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"ram", 1100.0, 300.0, 1)


func test_standing_still_is_hit_by_the_gold_blade() -> void:
	await _make()
	var r: Dictionary = await R57ProbeKit.run(get_tree(), _room, 120, {})
	assert_int(int(r["hits"])).is_equal(1)
	assert_int(int(r["marked"])).is_equal(1)


func test_running_past_the_stop_line_is_safe() -> void:
	await _make()
	var r: Dictionary = await R57ProbeKit.run(get_tree(), _room, 120, {38: [["move_left", 40]]})
	assert_int(int(r["hits"])).is_equal(0)


func test_a_parry_on_the_gold_end_kneels_it() -> void:
	await _make()
	var b: R57Boss = _room.boss
	var hurt: Array[int] = [0]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hurt[0] += 1
	Events.hero_hurt.connect(cb)
	var pressed: bool = false
	var kneeled: bool = false
	for t: int in 160:
		var gold: bool = false
		for m: Dictionary in b.danger_marks():
			if m["kind"] == &"gold" and (m["rect"] as Rect2).position.x - _room.hero.global_position.x < 40.0:
				gold = true
		if gold and not pressed:
			pressed = true
			_room.hero.input.mouse_override = b.global_position + Vector2(0.0, -40.0)
			Input.action_press(&"parry")
		elif pressed:
			Input.action_release(&"parry")
		await get_tree().physics_frame
		if b.state != &"move" and b.state != &"kneel":
			b.gap_f = 9999
		kneeled = kneeled or b.state == &"kneel"
	Input.action_release(&"parry")
	Events.hero_hurt.disconnect(cb)
	assert_bool(pressed).is_true()
	assert_int(hurt[0]).is_equal(0)
	assert_bool(kneeled).is_true()
	assert_int(b.parries).is_greater_equal(1)


func test_from_under_the_belly_it_hops_back_and_still_rams() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	R57ProbeKit.start(_room, &"ram", 900.0, 0.0, 1)  # he stands under its belly: the ram makes its own distance (the lead 01:07: no gold beat was ever in play)
	var b: R57Boss = _room.boss
	var x0: float = b.global_position.x
	var saw_gold: Array[bool] = [false]
	var hurt: Array[int] = [0]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hurt[0] += 1
	Events.hero_hurt.connect(cb)
	var backed: float = 0.0
	for t: int in 200:
		await get_tree().physics_frame
		backed = maxf(backed, absf(b.global_position.x - x0))
		for m: Dictionary in b.danger_marks():
			if m["kind"] == &"gold":
				saw_gold[0] = true
		if b.state != &"move" and t > 10:
			break
	Events.hero_hurt.disconnect(cb)
	assert_float(backed).is_greater_equal(150.0)
	assert_bool(saw_gold[0]).is_true()
	assert_int(hurt[0]).is_equal(1)


## The lead's 01:44 finding: on a short run the plate stayed RED where he stood (a stand-and-parry met red). At the SHORTEST run the brain allows (no room to hop:
## the boss at the east clamp, he stands 200 px in front), the blade is GOLD on the tick its front reaches his locked x, and on every tick after until the stop.
func test_at_the_shortest_run_the_blade_is_gold_when_it_reaches_him() -> void:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var bx: float = 1512.0 - 110.0
	R57ProbeKit.start(_room, &"ram", bx, 200.0, 1)
	var b: R57Boss = _room.boss
	var hx: float = bx - 200.0
	var seen_front_at_him: bool = false
	var red_at_him: int = 0
	for t: int in 140:
		_room.hero.global_position.x = hx  # he holds his ground (as a stand-and-parry does)
		await get_tree().physics_frame
		b.gap_f = 9999
		var front: float = b.global_position.x - 105.0
		if b.state == &"move" and b.mv.has("lock") and int(b.mv["lock"]) > 0 and front <= hx + 6.0:
			for m: Dictionary in b.danger_marks():
				if m["shape"] == &"plate":
					seen_front_at_him = true
					if m["kind"] != &"gold":
						red_at_him += 1
		if b.state != &"move" and t > 10:
			break
	assert_bool(seen_front_at_him).is_true()
	assert_int(red_at_him).is_equal(0)
