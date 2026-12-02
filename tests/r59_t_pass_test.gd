extends GdUnitTestSuite
## Run 59 T (WORLD > R59 TUTORIAL PASS, docs/goal59/TUTORIAL_PASS.md): the 11-room table with 3 lamps (N1, N2), the response probe (N3: a
## lamp within 3 ticks of the act, the trapdoor's edge), the air room's one deliberate press (N4), the parry trainer's slow shot sent back at
## three press timings and a late press told (N5), the JUMP TO kit by id (the critic's 8). Every case pins r59_tutorial on its own side.

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	Kit.reset_for_test()
	Story.reset_for_test()
	Story.headless_on = true
	R58Scope.register_f2()
	R59Scope.register_f2()
	Story.register_f2()
	F2Tunables.set_value(Story.F2_ROUTE30, true)
	F2Tunables.set_value(Story.F2_ROUTE, true)
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, true)
	R58Lessons.pass59_pin = -1
	T58.set_jump_lesson(0)
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	T58.set_jump_lesson(0)
	R58Lessons.pass59_pin = -1
	Kit.force_active = -1
	Kit.reset_for_test()
	Story.reset_for_test()
	Story.headless_on = false
	F2Tunables.end_test()


func _open(room_i: int = 0) -> Node2D:
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(room_i)
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return _room


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Ticks until room i's lamps reach `want` (or `limit`): -1 when they never did.
func _lamp_in(ls: R58Lessons, i: int, want: int, limit: int) -> int:
	for k: int in limit:
		if ls.reps[i] >= want:
			return k
		await get_tree().physics_frame
	return -1 if ls.reps[i] < want else limit


# ------------------------------------------------------------------ N1 / N2: the table
func test_row_on_eleven_rooms_three_lamps_each_and_off_is_run_58s_seventeen() -> void:
	var room: Node2D = await _open(0)
	var gates: Array = room.get(&"gates") as Array
	assert_int(gates.size()).override_failure_message("N2: at most 12 rooms").is_equal(11)
	for g: Variant in gates:
		assert_int((g as R58Gate).reps_needed).override_failure_message("N1: 3 lamps (room %d)" % (g as R58Gate).lesson_index).is_equal(3)
	room.free()
	_room = null
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, false)
	var old: Node2D = await _open(0)
	assert_int((old.get(&"gates") as Array).size()).override_failure_message("OFF = Run 58's 17 rooms").is_equal(17)
	assert_int(((old.get(&"gates") as Array)[1] as R58Gate).reps_needed).override_failure_message("OFF = Run 58's 6 lamps in JUMP").is_equal(6)


# ------------------------------------------------------------------ N3: the response probe
func test_n3_a_stop_on_a_plate_lights_its_lamp_within_3_ticks_even_on_its_edge() -> void:
	var room: Node2D = await _open(0)
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var m: R58Trainers.Mark = ls.piece(0, "L") as R58Trainers.Mark
	hero.global_position = Vector2(m.global_position.x + m.w * 0.5 + 4.0, 320.0)  # his centre OFF the plate, his feet on its edge
	hero.velocity = Vector2.ZERO
	var k: int = await _lamp_in(ls, 0, 1, 10)
	assert_int(k).override_failure_message("the lamp within 3 ticks of the stop (took %d)" % k).is_between(0, 3)


func test_n3_down_on_the_trapdoors_edge_drops_and_lights_the_lamp_on_the_drop() -> void:
	var room: Node2D = await _open(3)  # DROP
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var d0: R58Trainers.Mark = ls.piece(3, "D0") as R58Trainers.Mark
	hero.global_position = Vector2(d0.global_position.x - 24.0 - 4.0, d0.global_position.y)  # straddling the door's left edge (the solid layer was his floor)
	hero.velocity = Vector2.ZERO
	await _ticks(6)
	assert_bool(hero.is_on_floor()).is_true()
	Input.action_press(&"move_down")
	var k: int = await _lamp_in(ls, 3, 1, 20)
	Input.action_release(&"move_down")
	assert_int(k).override_failure_message("Down on the door's edge: the drop and its lamp within 6 ticks (took %d; events %s)" % [k, ls.events.slice(-3)]).is_between(0, 6)


func test_n3_a_blow_on_the_lit_target_lights_its_lamp_within_3_ticks() -> void:
	var room: Node2D = await _open(4)  # ATTACK
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var t1: R58Trainers.Struck = ls.piece(4, "T1") as R58Trainers.Struck
	var info: HitInfo = HitInfo.new()
	info.team = &"hero"
	info.attacker = hero
	t1._on_hit(info)
	var k: int = await _lamp_in(ls, 4, 1, 10)
	assert_int(k).override_failure_message("the target's lamp within 3 ticks (took %d)" % k).is_between(0, 3)


func test_n3_touch_at_the_lever_lights_its_lamp_within_3_ticks() -> void:
	var room: Node2D = await _open(8)  # TOUCH
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var lever: Node2D = ls.piece(8, "lever") as Node2D
	hero.global_position = Vector2(lever.global_position.x - 20.0, 320.0)  # inside the drawn lever's half width + his feet
	hero.velocity = Vector2.ZERO
	await _ticks(4)
	Input.action_press(&"interact")
	var k: int = await _lamp_in(ls, 8, 1, 10)
	Input.action_release(&"interact")
	assert_int(k).override_failure_message("the lever's lamp within 3 ticks (took %d)" % k).is_between(0, 3)


# ------------------------------------------------------------------ N4: the air room
func test_n4_an_air_blow_after_a_mash_does_not_count_and_one_press_does() -> void:
	var room: Node2D = await _open(5)  # AIR ATTACK
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var s1: R58Trainers.Sack = ls.piece(5, "S1") as R58Trainers.Sack
	var now: int = Engine.get_physics_frames()
	ls._atk_presses.append(now - 8)
	ls._atk_presses.append(now - 2)  # two presses 6 ticks apart: a mash
	s1.hits = 1
	s1.last_air = true
	s1.last_hit_frame = now
	await _ticks(2)
	assert_int(ls.reps[5]).override_failure_message("a mashed air blow never counts").is_equal(0)
	ls._atk_presses.clear()
	ls._atk_presses.append(Engine.get_physics_frames() - 4)  # one press
	s1.hits = 1
	s1.last_air = true
	s1.last_hit_frame = Engine.get_physics_frames()
	await _ticks(2)
	assert_int(ls.reps[5]).override_failure_message("one deliberate air blow counts (events %s)" % [ls.events.slice(-3)]).is_equal(1)
	assert_bool(hero != null).is_true()


# ------------------------------------------------------------------ N5: the parry trainer's slow shot
func _trial(room: Node2D, th: R58Trainers.Thrower, hero: Hero, lead: int) -> bool:
	var spd: float = 1.5
	hero.facing = 1  # he faces the thrower (a stagger or a parry's catch can leave him turned: his hurtbox then meets the shot later)
	var s: R58Trainers.Shot = th._spawn(true, spd)
	s.global_position = Vector2(hero.global_position.x + 10.0 + spd * float(lead), hero.global_position.y - 28.0)
	var r0: int = th.returns
	var busy0: bool = hero.combat.is_busy()
	Input.action_press(&"parry")
	await get_tree().physics_frame
	Input.action_release(&"parry")
	var seen: Array[String] = []
	for k2: int in 120:  # the shot back home (or into him), his guard over, his hands free
		await get_tree().physics_frame
		if k2 < lead + 3:
			seen.append("%s%s" % [String(hero.combat.guard_window()).substr(0, 1), "s" if is_instance_valid(s) and not s.returned else "-"])
		if (not is_instance_valid(s)) and not hero.combat.is_busy():
			break
	if th.returns == r0:
		print("R59T PARRY MISS lead %d busy0 %s hp %d inv %s seen %s state %s" % [lead, busy0, hero.hp, hero.invulnerable, "".join(seen), hero.state])
	await _ticks(4)
	hero.hp = hero.max_hp
	return th.returns > r0


func test_n5_any_press_inside_the_guard_sends_the_slow_shot_back_20_of_20_at_three_timings() -> void:
	var room: Node2D = await _open(7)  # PARRY
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var th: R58Trainers.Thrower = ls.piece(7, "thrower") as R58Trainers.Thrower
	hero.global_position = Vector2(640.0 * 7.0 + 340.0, 320.0)
	hero.facing = 1
	await _ticks(4)
	var guard: int = R58Lessons.guard_ticks()
	var timings: Array[int] = [2, guard / 2, guard - 6]  # late, middle, early inside his guard
	for lead: int in timings:
		var ok: int = 0
		for n: int in 20:
			th.set_active(false)
			var r0: int = th.returns
			if await _trial(room, th, hero, lead):
				ok += 1
			assert_int(th.returns).override_failure_message("lead %d trial %d" % [lead, n]).is_greater_equal(r0)
		assert_int(ok).override_failure_message("a press %d ticks before the shot reaches him: %d of 20 sent back (guard %d)" % [lead, ok, guard]).is_equal(20)


func test_n5_a_late_press_is_told_on_the_timing_bar() -> void:
	var room: Node2D = await _open(7)
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	var th: R58Trainers.Thrower = ls.piece(7, "thrower") as R58Trainers.Thrower
	th.set_active(false)
	hero.global_position = Vector2(640.0 * 7.0 + 340.0, 320.0)
	hero.facing = 1
	await _ticks(4)
	th.last_throw_frame = Engine.get_physics_frames()
	var s: R58Trainers.Shot = th._spawn(true, 1.5)
	s.global_position = Vector2(hero.global_position.x + 12.0, hero.global_position.y - 28.0)
	await _ticks(8)  # it reached him first
	Input.action_press(&"parry")  # too late
	await _ticks(2)
	Input.action_release(&"parry")
	await _ticks(30)
	assert_str(String(ls.meter.get("result", ""))).override_failure_message("the bar tells the shot hit him (%s)" % [ls.meter]).is_equal("hit")
	assert_int(int(ls.meter.get("rel", -999))).override_failure_message("his press is shown AFTER the moment it reached him").is_greater(0)
	assert_int(ls.reps[7]).is_equal(0)


# ------------------------------------------------------------------ the critic's 8: the kit by the room's id
func test_a_jump_into_the_r59_dash_and_parry_rooms_has_their_moves() -> void:
	await _open(7)  # PARRY (index 7 in the R59 table; Run 58's kit_for keyed 8 / 9)
	assert_bool(Kit.has(&"dash")).override_failure_message("JUMP TO PARRY: the dash (taught one room before)").is_true()
	assert_bool(Kit.has(&"parry")).override_failure_message("JUMP TO PARRY: the parry").is_true()


# ------------------------------------------------------------------ N6: nothing a lesson needs is off screen
func test_n6_every_piece_and_plate_of_every_room_is_inside_its_camera_and_clear_of_the_hud() -> void:
	var room: Node2D = await _open(0)
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var bad: Array[String] = []
	for i: int in (room.get(&"rooms") as Array).size():
		for o: String in ls.offscreen(i):
			bad.append("room %d %s: %s" % [i, ls.room_id(i), o])
	assert_array(bad).override_failure_message("off screen or under the HUD: %s" % [bad]).is_empty()


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_yard"]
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
	return false
