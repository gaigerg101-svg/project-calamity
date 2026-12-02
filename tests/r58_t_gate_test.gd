extends GdUnitTestSuite
## Run 58 T (WORLD > R58 TUTORIAL, docs/goal58/TUTORIAL_DESIGN.md v3): the swap (OFF = today's yard exactly), every gate sealed above the view
## and opened ONLY by its lamps (no timer path), the in-lesson restart (a fall: THAT lesson's place in under 2 s, HP full, lamps kept), the
## quiet unlock, the JUMP TO rows. Every case pins the rows it reads (r58_tutorial, r30_first_act) on its own side.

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
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, false)  # Run 59 T: these cases are Run 58's 17-room yard (WORLD > R59 TUTORIAL PASS OFF); tests/r59_t_pass_test.gd is the ON twin
	Story.register_f2()
	F2Tunables.set_value(Story.F2_ROUTE30, true)
	F2Tunables.set_value(Story.F2_ROUTE, true)
	T58.set_jump_lesson(0)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	T58.set_jump_lesson(0)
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


# ------------------------------------------------------------------ the swap
func test_the_row_on_loads_the_tutorial_and_off_loads_todays_yard_exactly() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	assert_str(Story.scene_path(&"training")).is_equal(SCENE)
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, false)
	assert_str(Story.scene_path(&"training")).override_failure_message("OFF = rooms/story/training.tscn").is_equal(Story.TRAINING)


# ------------------------------------------------------------------ the gates
func test_every_gate_is_sealed_above_the_view_and_opens_only_on_its_last_lamp() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open()
	var gates: Array = room.get(&"gates") as Array
	assert_int(gates.size()).override_failure_message("17 lessons, 17 gates").is_equal(17)
	for g: Variant in gates:
		var gate: R58Gate = g as R58Gate
		var r: Rect2 = gate.seal_rect()
		assert_float(r.position.y).override_failure_message("%s: sealed above the view (top %s)" % [gate.get_parent().name, r.position.y]).is_less_equal(-400.0)
		assert_float(r.end.y).override_failure_message("%s: down to its foot" % gate.get_parent().name).is_equal_approx(gate.bottom_y, 0.5)
		assert_bool(gate.is_open()).is_false()
		assert_bool(gate.is_in_group(&"r58t_gate")).is_true()
	var g0: R58Gate = gates[0] as R58Gate
	for k: int in g0.reps_needed - 1:
		g0.add_rep()
		assert_bool(g0.is_open()).override_failure_message("lamp %d of %d: still shut" % [k + 1, g0.reps_needed]).is_false()
	g0.add_rep()
	assert_bool(g0.is_open()).override_failure_message("the last lamp opens it").is_true()
	await _ticks(2)
	assert_bool((g0.get_node(^"Seal") as CollisionShape2D).disabled).override_failure_message("open = the collision is off").is_true()


func test_the_gate_has_no_timer_path() -> void:
	var src: String = (load("res://game/world/r58/tutorial/r58_gate.gd") as GDScript).source_code
	for bad: String in ["Timer", "create_timer", "await ", "get_ticks", "OS.get_"]:
		assert_bool(src.contains(bad)).override_failure_message("R58Gate must not wait on time (%s)" % bad).is_false()
	var calls: int = 0
	for line: String in src.split(String.chr(10)):
		if line.contains("_open()") and not line.contains("is_open()") and not line.contains("func _open"):
			calls += 1
	assert_int(calls).override_failure_message("_open() is called from add_rep() only").is_equal(1)
	assert_int(src.count("state = 1")).override_failure_message("only _open() starts it opening").is_equal(1)


func test_a_gate_stays_shut_while_he_stands_and_waits() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open(1)
	await _ticks(300)
	assert_bool(((room.get(&"gates") as Array)[1] as R58Gate).is_open()).override_failure_message("no timer opens a gate").is_false()


# ------------------------------------------------------------------ the restart
func test_a_fall_restarts_that_lesson_in_under_2_s_with_full_hp_and_the_lamps_kept() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open(2)  # JUMP ACROSS: the pits
	var hero: Hero = room.get(&"hero") as Hero
	var gate: R58Gate = (room.get(&"gates") as Array)[2] as R58Gate
	gate.add_rep()
	hero.hp = 2
	hero.global_position = Vector2(640.0 * 2.0 + 232.0, 340.0)  # in pit 1's mud
	var t0: int = int(room.get(&"ticks"))
	var back: int = -1
	for i: int in 150:
		await get_tree().physics_frame
		var log: Array = room.get(&"restart_log") as Array
		if not log.is_empty() and int((log.back() as Dictionary).get("back_at", -1)) >= 0:
			back = int((log.back() as Dictionary)["back_at"]) - t0
			break
	assert_int(back).override_failure_message("control back after the fall").is_greater_equal(0)
	assert_int(back).override_failure_message("in under 2 s (%d ticks)" % back).is_less(120)
	assert_int(int(room.get(&"cur_room"))).override_failure_message("THAT lesson's room").is_equal(2)
	assert_float(hero.global_position.y).is_equal_approx(320.0, 2.0)
	assert_float(hero.global_position.x).override_failure_message("before the pit (%s)" % hero.global_position).is_less(640.0 * 2.0 + 200.0)
	assert_int(hero.hp).override_failure_message("HP full at a restart").is_equal(hero.max_hp)
	assert_int(gate.reps_done).override_failure_message("the lit lamp kept").is_equal(1)
	assert_bool(hero.input.is_locked(&"r58t_restart")).override_failure_message("his hands back").is_false()


# ------------------------------------------------------------------ the quiet unlock and the JUMP TO rows
func test_the_dash_room_gives_the_dash_silently() -> void:
	Kit.force_active = 1
	Kit.reset_story()
	assert_bool(Kit.has(&"dash")).is_false()
	assert_bool(Kit.unlock_quiet(&"dash", Vector2.ZERO)).is_true()
	assert_bool(Kit.has(&"dash")).is_true()
	assert_bool(Kit.has(&"run_trail")).override_failure_message("its bundle").is_true()
	assert_array(Kit.log).contains(["quiet:dash"])
	assert_bool(Kit.unlock_quiet(&"dash", Vector2.ZERO)).override_failure_message("once").is_false()


func test_there_is_one_jump_to_row_per_lesson() -> void:
	for k: int in 17:
		var b: Dictionary = JumpTo.beat("t58_%02d" % (k + 1))
		assert_bool(b.is_empty()).override_failure_message("t58_%02d" % (k + 1)).is_false()
		assert_str(String(b.get("step", ""))).is_equal("training")


# ------------------------------------------------------------------ lesson 15's refill foe (finding 3)
func test_the_hollow_is_a_real_foe_so_its_hits_pay_story_mana() -> void:
	var h: R58Hollow = R58Hollow.new()
	get_tree().root.add_child(h)
	assert_bool(ManaMomentum.is_dummy(h)).override_failure_message("the Hollow pays +5 a hit: not a dummy").is_false()
	h.add_to_group(&"dummies")
	assert_bool(ManaMomentum.is_dummy(h)).override_failure_message("the red side: in group dummies a hit pays nothing").is_true()
	h.free()


# ------------------------------------------------------------------ the class rooms need the waking (a JUMP TO picks the sword)
func test_a_jump_into_the_special_room_has_the_weapon_and_he_is_alone_there() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open(16)
	assert_bool(Kit.has(&"weapon")).override_failure_message("the pick was made").is_true()
	assert_str(String(room.get(&"t58"))).is_equal("class")
	var seren: Node2D = room.get(&"seren") as Node2D
	assert_bool(absf(seren.global_position.x - (640.0 * 16.0 + 320.0)) > 400.0).override_failure_message("Seren is not in the class room (she stays in the ring)").is_true()
	assert_bool(((room.get(&"gates") as Array)[14] as R58Gate).is_open()).override_failure_message("the ring's gate: the spar was won").is_true()


# ------------------------------------------------------------------ "can he always get out" (the lead, 12:32)
func test_a_place_that_holds_him_restarts_the_lesson_within_6_s() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open(4)  # DROP: press LEFT into the room's left wall on a layer, far from the gate
	var hero: Hero = room.get(&"hero") as Hero
	hero.global_position = Vector2(640.0 * 4.0 + 20.0, 129.0)
	Input.action_press(&"move_left")
	var restarted: bool = false
	for i: int in 380:
		await get_tree().physics_frame
		if int(room.get(&"traps")) > 0:
			restarted = true
			break
	Input.action_release(&"move_left")
	assert_bool(restarted).override_failure_message("pressing into a wall for 5 s away from the gate restarts the lesson").is_true()


func test_pressing_into_a_shut_gate_is_waiting_not_a_trap() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open(5)
	var hero: Hero = room.get(&"hero") as Hero
	hero.global_position = Vector2(640.0 * 5.0 + 600.0, 320.0)
	Input.action_press(&"move_right")
	for i: int in 360:
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	assert_int(int(room.get(&"traps"))).override_failure_message("at the shut gate he is waiting").is_equal(0)


# ------------------------------------------------------------------ the behind target with the keys only (the lead, 15:06)
func test_turn_left_by_key_and_press_j_once_the_behind_target_counts() -> void:
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	var room: Node2D = await _open(15)  # the weapon room: T1, then T2 behind it
	var ls: R58Lessons = room.get(&"lessons") as R58Lessons
	var hero: Hero = room.get(&"hero") as Hero
	ls._step_done(15, "test: T1")
	var t2: Node2D = ls.piece(15, "T2") as Node2D
	assert_str(String(ls.cur_step(15)[0])).is_equal("T2")
	hero.global_position = Vector2(t2.global_position.x + 26.0, 320.0)
	hero.input.mouse_override = null
	Input.action_press(&"move_left")  # turn by the keys
	await _ticks(4)
	Input.action_release(&"move_left")
	await _ticks(30)
	Input.action_press(&"attack_a")  # J once
	await _ticks(2)
	Input.action_release(&"attack_a")
	await _ticks(40)
	assert_int(ls.reps[15]).override_failure_message("one deliberate blow, faced by the keys: T2 counts (events %s)" % [ls.events.slice(-4)]).is_equal(2)
