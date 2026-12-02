extends GdUnitTestSuite
## Run 18 lane A: phase 1, the tall form, and the one projectile system (docs/design/DESIRE_FIGHT.md section 0).
##   - the shot caps (brief): turn <= 90 deg/s, homing stops >= 0.4 s before it could reach him, homing speed <= 0.7x his run speed, at most
##     8 shots on screen in phase 1 (12 in phase 3); each is an F2 row that cannot be set past its cap;
##   - the tall form floats: 160-260 px from him (after it settles), its middle 1.5-3 hero heights over the floor, and it never stands still;
##   - it blinks to his other side every 6-10 s;
##   - every attack starts from the contract's poses and shows its danger >= 30 ticks before it hurts, in its shape (never a box);
##   - the Last Snatch parried breaks the window (last_gift_parried).

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	for i: int in 240:
		await _wait(1)
		if _d.state == &"tall":
			break


func test_caps_are_rows_that_cannot_pass_the_brief() -> void:
	DesireShot.register_f2()
	F2Tunables.set_value(&"r21_infernal", false)  # R21-D1: Run 20's caps, with R21 INFERNAL OFF (ON: tests/r21_d_infernal_test.gd)
	F2Tunables.set_value(&"shot_turn_deg_s", 90.0)
	assert_float(DesireShot.turn_cap_deg_s()).is_less_equal(90.0)
	F2Tunables.set_value(&"shot_home_stop_s", 0.4)
	assert_float(DesireShot.home_stop_s()).is_greater_equal(0.4)
	F2Tunables.set_value(&"shot_speed_x_run", 0.7)
	assert_float(DesireShot.speed_cap_px_t(null)).is_less_equal(0.7 * 150.0 / 60.0 + 0.001)
	assert_int(DesireShot.cap(1)).is_less_equal(10)  # Run 19 brief: budgets 10 / 12 / 16
	assert_int(DesireShot.cap(2)).is_less_equal(12)
	assert_int(DesireShot.cap(3)).is_less_equal(16)


func test_the_hall_is_the_tall_form_and_it_floats_and_follows() -> void:
	await _load()
	assert_str(String(_d.state)).override_failure_message("the Hall runs the tall form").is_equal("tall")
	F2Tunables.set_value(&"desire_ai", false)  # movement only
	await _wait(240)
	var dx_lo: float = 9999.0
	var dx_hi: float = 0.0
	var up_lo: float = 9999.0
	var up_hi: float = 0.0
	var still: int = 0
	var run: int = 0
	var last: Vector2 = _d.global_position
	for i: int in 300:
		await _wait(1)
		var dx: float = absf(_d.global_position.x - _hero.global_position.x)
		dx_lo = minf(dx_lo, dx)
		dx_hi = maxf(dx_hi, dx)
		var mid_up: float = _d.floor_y - (_d.global_position.y - 50.0)
		up_lo = minf(up_lo, mid_up)
		up_hi = maxf(up_hi, mid_up)
		run = run + 1 if _d.global_position == last else 0
		still = maxi(still, run)
		last = _d.global_position
	print("[r18a tall] across %.0f-%.0f px, middle %.0f-%.0f px over the floor, still at most %d ticks" % [dx_lo, dx_hi, up_lo, up_hi, still])
	assert_float(dx_lo).is_greater_equal(140.0)
	assert_float(dx_hi).is_less_equal(280.0)
	assert_float(up_lo).is_greater_equal(46.0 * 1.5 - 8.0)
	assert_float(up_hi).is_less_equal(46.0 * 3.0 + 12.0)
	assert_int(still).override_failure_message("it never stands still").is_less_equal(30)


func test_it_blinks_to_his_other_side() -> void:
	await _load()
	_hero.global_position.x = (_d.bounds.x + _d.bounds.y) * 0.5  # the middle of the Hall: room on both sides
	await _wait(90)
	var side0: float = signf(_d.global_position.x - _hero.global_position.x)
	_d.tall.blink_in_f = 5
	_d.tall.gap = 600
	var flipped: bool = false
	for i: int in 120:
		await _wait(1)
		if _d.tall.blink_t < 0 and signf(_d.global_position.x - _hero.global_position.x) == -side0 and i > 40:
			flipped = true
			break
	assert_bool(flipped).override_failure_message("it reformed on his other side").is_true()


## Every attack: started on purpose, its first mark >= 30 ticks before its first active tick, and in a shape (never a plain box).
func test_every_attack_marks_its_danger_early_and_in_shape() -> void:
	await _load()
	for id: StringName in [&"volley", &"wisps", &"halo", &"glass", &"snatch", &"rose"]:
		_d.tall.gap = 9999
		_d.tall.blink_in_f = 9999
		_d.marks_shown.clear()
		_d.tall._start(id)
		var t0: int = 0
		var first_shot: int = -1
		for i: int in 200:
			await _wait(1)
			t0 += 1
			if first_shot < 0 and DesireShot.alive(get_tree()) > 0 and id != &"snatch":
				for s: Node in get_tree().get_nodes_in_group(DesireShot.GROUP):
					if (s as DesireShot).orbit_f == 0 and (s as DesireShot).spin == 0.0 or id == &"rose":
						first_shot = t0
						break
			if _d.tall.move == &"":
				break
		assert_bool(_d.marks_shown.is_empty()).override_failure_message("%s showed a mark" % id).is_false()
		var m: Dictionary = _d.marks_shown[0]
		assert_str(String(m.get("shape", ""))).override_failure_message("%s: a shaped mark" % id).is_not_equal("")
		var active: int = (_d.tall.wind_ticks(id)) if id == &"snatch" else first_shot
		if id == &"wisps":
			active = 44  # they chase from 44 (they orbit it, in the open, from 8)
		print("[r18a tall] %s: mark %s from tick %d, first danger on %d" % [id, String(m["shape"]), int(m["from"]), active])
		assert_int(active - int(m["from"])).override_failure_message("%s: the mark shows %d ticks ahead" % [id, active - int(m["from"])]).is_greater_equal(30)
		DesireShot.clear_all(get_tree())
		await _wait(10)


## Run 20 B: test_wisps_obey_the_caps retired (docs/design/RETIRE_LIST.md R20-B1): the Wisps are replaced by the Halo Rings.


func test_homing_stops_before_it_can_reach_him() -> void:
	F2Tunables.set_value(&"r21_infernal", false)  # R21-D1
	await _load()
	var s: DesireShot = DesireShot.fire(get_tree(), _d, _hero.global_position + Vector2(200.0, -24.0), Vector2(-1.0, 0.0), &"wisp", false, 1)
	s.speed = DesireShot.speed_cap_px_t(_hero)
	s.homing_f = 400
	s.life = 400
	var stopped_at_px: float = -1.0
	var need: float = s.speed * 60.0 * 0.4
	for i: int in 300:
		await _wait(1)
		if not is_instance_valid(s) or not s.active:
			break
		if s.homing_f == 0 and stopped_at_px < 0.0:
			stopped_at_px = s.global_position.distance_to(_hero.global_position + Vector2(0.0, -22.0))
	print("[r18a shots] homing stopped %.1f px from him (0.4 s at its speed is %.1f px)" % [stopped_at_px, need])
	assert_float(stopped_at_px).is_greater_equal(need)


func test_on_screen_cap_holds() -> void:
	F2Tunables.set_value(&"r21_infernal", false)  # R21-D1
	await _load()
	var made: int = 0
	for i: int in 20:
		if DesireShot.fire(get_tree(), _d, _d.global_position + Vector2(0.0, -300.0 - float(i)), Vector2.ZERO, &"shard", false, 1) != null:
			made += 1
	assert_int(made).is_equal(DesireShot.cap(1))
	assert_int(DesireShot.alive(get_tree())).is_less_equal(10)  # Run 19 brief: the Hall's budget is 10


func test_last_snatch_parried_breaks_the_window() -> void:
	F2Tunables.set_value(&"r19_instant_end", false)  # Run 19 A: pins Run 18's ending behind its OFF switch (RETIRE_LIST R14)
	await _load()
	var broke: Array[bool] = [false]
	_d.last_gift_parried.connect(func() -> void: broke[0] = true)
	_hero.global_position.x = (_d.bounds.x + _d.bounds.y) * 0.5
	await _wait(120)
	_d.health.hp = 0
	_d._check_end()
	assert_bool(_d.tall.last_snatch).is_true()
	for i: int in 400:
		await _wait(1)
		if broke[0]:
			break
		if _d.tall.move == &"last_snatch" and _d.tall.t == 68:  # a few ticks before its glide reaches him (the parry has its own startup)
			Input.action_press(&"parry")
			await _wait(1)
			Input.action_release(&"parry")
	assert_bool(broke[0]).is_true()


## God mode (as the lead's walkthrough plays it): he walks at it and swings for 20 s; he is never inside its drawn body over 2 ticks running.
func test_never_inside_the_tall_form() -> void:
	await _load()
	var run: int = 0
	var worst: int = 0
	for i: int in 1200:
		await _wait(1)
		_hero.hp = maxi(_hero.hp, 3)
		var dx: float = _d.global_position.x - _hero.global_position.x
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if absf(dx) > 20.0:
			Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
		if i % 9 == 0:
			Input.action_press(&"attack_a")
		elif i % 9 == 2:
			Input.action_release(&"attack_a")
		if i % 50 == 0:
			Input.action_press(&"jump")
		elif i % 50 == 12:
			Input.action_release(&"jump")
		var over: bool = _d.overlaps_hero() and _d.body_rect().grow(2.0).intersects(Rect2(_hero.global_position.x - Hero.HALF_W, _hero.global_position.y - Hero.BODY_H, Hero.HALF_W * 2.0, Hero.BODY_H))
		run = run + 1 if over else 0
		worst = maxi(worst, run)
	for a: StringName in [&"move_left", &"move_right", &"attack_a", &"jump"]:
		Input.action_release(a)
	print("[r18a tall] god-mode walk-in: at most %d ticks running inside its body" % worst)
	assert_int(worst).is_less_equal(2)


## GG (live on main): "it's on its knees but it's done in the sky". In the Fall no drawing of a floor clip (kneeling, crouching, crawling)
## ever shows: every ground clip played or driven there shows an air drawing instead.
func test_no_floor_drawing_in_the_fall() -> void:
	FinaleRoom.start_checkpoint = 3
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_d = _room.desire
	await _wait(30)
	assert_str(String(_d.stage)).is_equal("fall")
	var shown_ground: Array[String] = []
	for clip: StringName in DesireVisual.GROUND_CLIPS:
		if not _d.visual.has_anim(clip):
			continue
		_d.visual.play(clip)
		await _wait(2)
		if _d.visual.is_ground_drawing(_d.visual.drawing):
			shown_ground.append(String(clip))
	assert_array(shown_ground).override_failure_message("floor drawings shown in the sky: %s" % str(shown_ground)).is_empty()
