extends GdUnitTestSuite
## Run 61 O (GG's notes 1 Dec, docs/kickoff/V3_RUN_61.md): the yard.
##   N4 (a plain defect fix, both sides of STORY > R61 YARD): THE WEAPON's lamps count ANY special that lands on the lit iron, whatever paid
##      the bar (the earned rule refused a person who waited for the bar: tools/r61o/repro.py n4 --order=still was 3 refused specials, 58 s);
##      the 20 s fail-safe lights a step lit 20 s with two deliberate tries, and logs it; one try is not enough.
##   N3 (the row): no red bag in the 11-room yard with R61 YARD ON; Run 60's five with it OFF.
##   N1 (the row): Seren's spar health 41 with R61 YARD ON (81 OFF); a third holds for 2 started attacks (3 OFF), her breath 30 (50 OFF).
## Every case pins R61 YARD (and the R58 / R59 / R60 tutorial rows it reads) on its own side.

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
	R60Scope.register_f2()
	R61Scope.register_f2()
	Story.register_f2()
	F2Tunables.set_value(Story.F2_ROUTE30, true)
	F2Tunables.set_value(Story.F2_ROUTE, true)
	F2Tunables.set_value(R58Scope.ROW_TUTORIAL, true)
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, true)
	F2Tunables.set_value(R60Scope.ROW_OPENING, true)
	F2Tunables.set_value(R61Scope.ROW_YARD, false)
	# Run 63 flip proof (the lead's list, 05:52): R62 CONCISE (ON since Run 62, 4e9c237a2) draws the mana hint in R62_LINES; this suite reads LINES (the OFF side): pinned OFF, value only
	R62Scope.register_f2()
	F2Tunables.set_value(R62Scope.ROW_CONCISE, false)
	R58Lessons.pass59_pin = -1
	R58Lessons.failsafe_log.clear()
	T58.set_jump_lesson(0)
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	var hw: Variant = HINT.watcher
	if hw is Node and is_instance_valid(hw as Node):
		(hw as Node).free()
	HINT.reset()
	for b: Node in get_tree().get_nodes_in_group(&"bosses"):
		b.free()
	T58.set_jump_lesson(0)
	R58Lessons.failsafe_log.clear()
	Kit.force_active = -1
	Kit.reset_for_test()
	Story.reset_for_test()
	Story.headless_on = false
	F2Tunables.end_test()


func _open(room_id: String, yard: bool) -> R58Lessons:
	F2Tunables.set_value(R61Scope.ROW_YARD, yard)
	Kit.force_active = 1
	Kit.reset_story()
	var probe: Dictionary = StorySpar._load_json("res://data/story/r60_tutorial.json")
	var at: int = 0
	for k: int in (probe.get("rooms", []) as Array).size():
		if String(((probe["rooms"] as Array)[k] as Dictionary).get("id", "")) == room_id:
			at = k
	T58.set_jump_lesson(at)
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return _room.get(&"lessons") as R58Lessons


## A special that starts and lands on the iron this tick (what HeroCombat and the iron's hurtbox report).
func _special_on_iron(ls: R58Lessons, i: int) -> void:
	var hero: Hero = _room.get(&"hero") as Hero
	hero.combat.specials += 1
	ls.tick(i)  # the judge sees the special start
	var ip: R58Trainers.IronPost = ls.piece(i, "iron") as R58Trainers.IronPost
	ip.hits += 1
	ls.tick(i)


func _n4_case(yard: bool) -> void:
	var ls: R58Lessons = await _open("weapon", yard)
	var i: int = ls.index_of("weapon")
	assert_int(i).is_greater_equal(0)
	ls._step_done(i, "test: the target struck")
	assert_str(ls.judge_of(i)).is_equal("special")
	_special_on_iron(ls, i)
	assert_int(ls.reps[i]).override_failure_message("yard %s: the first special lights lamp 2" % yard).is_equal(2)
	assert_int(ls.earned_since(i)).override_failure_message("yard %s: nothing earned since lamp 2" % yard).is_equal(0)
	_special_on_iron(ls, i)
	assert_int(ls.reps[i]).override_failure_message("yard %s: a special on the lit iron lights lamp 3 with nothing earned (Run 60 refused it)" % yard).is_equal(3)
	if yard:
		assert_str(ls.judge_of(i)).override_failure_message("ON: the Tab step (N18) is the 4th lamp").is_equal("tab")
	else:
		assert_bool(((_room.get(&"gates") as Array)[i] as R58Gate).is_open()).is_true()
	_room.free()


func test_n4_any_special_on_the_lit_iron_lights_its_lamp_row_off() -> void:
	await _n4_case(false)


func test_n4_any_special_on_the_lit_iron_lights_its_lamp_row_on() -> void:
	await _n4_case(true)


func test_n4_a_blow_that_is_not_a_special_lights_nothing() -> void:
	var ls: R58Lessons = await _open("weapon", false)
	var i: int = ls.index_of("weapon")
	ls._step_done(i, "test: the target struck")
	var ip: R58Trainers.IronPost = ls.piece(i, "iron") as R58Trainers.IronPost
	for k: int in 100:
		ls.tick(i)  # no special for 100 ticks
	ip.hits += 1
	ls.tick(i)
	assert_int(ls.reps[i]).override_failure_message("a plain blow on the iron is no special").is_equal(1)
	_room.free()


func _failsafe_case(yard: bool) -> void:
	var ls: R58Lessons = await _open("parry", yard)
	var i: int = ls.index_of("parry")
	ls.tick(i)  # its step's clock starts
	ls._fs_try(i, "test 1")
	ls.ticks += R58Lessons.TRY_GAP_F
	ls._fs_try(i, "test 2 too soon")
	ls.ticks -= 1
	ls._fs_try(i, "test 2 inside the gap: not counted")
	assert_int(int(ls._fs_tries.get(i, 0))).override_failure_message("yard %s: two tries, the third inside the gap" % yard).is_equal(2)
	ls.ticks = int(ls._fs_from[i]) + R58Lessons.FAILSAFE_F - 2
	ls.tick(i)
	assert_int(ls.reps[i]).override_failure_message("yard %s: not before 20 s" % yard).is_equal(0)
	ls.ticks = int(ls._fs_from[i]) + R58Lessons.FAILSAFE_F
	ls.tick(i)
	assert_int(ls.reps[i]).override_failure_message("yard %s: 20 s and two tries light the step" % yard).is_equal(1)
	assert_int(R58Lessons.failsafe_log.size()).is_equal(1)
	assert_str(R58Lessons.failsafe_log[0]).starts_with("parry thrower")
	assert_bool(Story.log.has("r61o_failsafe:parry:thrower")).is_true()
	var logged: bool = false
	for e: String in ls.events:
		logged = logged or e.contains("failsafe")
	assert_bool(logged).is_true()
	assert_int(int(ls._fs_tries.get(i, 0))).override_failure_message("the next step starts with no try").is_equal(0)
	_room.free()


func test_n4_failsafe_row_off() -> void:
	await _failsafe_case(false)


func test_n4_failsafe_row_on() -> void:
	await _failsafe_case(true)


func test_n4_failsafe_one_try_is_not_enough() -> void:
	var ls: R58Lessons = await _open("parry", false)
	var i: int = ls.index_of("parry")
	ls.tick(i)
	ls._fs_try(i, "test 1")
	ls.ticks = int(ls._fs_from[i]) + R58Lessons.FAILSAFE_F * 3
	ls.tick(i)
	assert_int(ls.reps[i]).is_equal(0)
	assert_int(R58Lessons.failsafe_log.size()).is_equal(0)
	_room.free()


func _bags(ls: R58Lessons) -> int:
	var n: int = 0
	for b: Variant in ls.bags:
		if b != null:
			n += 1
	for d: Dictionary in ls.pieces:
		for p: Variant in d.values():
			if p is R58Trainers.RedBag and not ls.bags.has(p):
				n += 1
	return n


func test_n3_no_red_bag_with_the_row_on() -> void:
	var ls: R58Lessons = await _open("move", true)
	assert_int(_bags(ls)).is_equal(0)
	var sacks: int = 0
	for d: Dictionary in ls.pieces:
		for p: Variant in d.values():
			if p is R58Trainers.Sack:
				sacks += 1
	assert_int(sacks).override_failure_message("the AIR ATTACK sacks stay").is_equal(3)
	_room.free()


func test_n3_red_bags_with_the_row_off() -> void:
	var ls: R58Lessons = await _open("move", false)
	assert_int(_bags(ls)).override_failure_message("Run 60: move, drop, dash, touch, weapon").is_equal(5)
	_room.free()


func _spar(yard: bool) -> SerenSpar:
	await _open("spar", yard)
	var s: SerenSpar = _room.get(&"seren") as SerenSpar
	return s


func test_n1_spar_health_halved_with_the_row_on() -> void:
	var s: SerenSpar = await _spar(true)
	assert_bool(s.r59).is_true()
	assert_int(s.r59_max).is_equal(41)
	assert_int(s.r59_hp).is_equal(41)
	assert_float(s._cfg("min_attacks_third", 0.0)).is_equal(2.0)
	assert_float(s._cfg("breath_f", 0.0)).is_equal(30.0)
	_room.free()


func test_n1_spar_health_as_run_60_with_the_row_off() -> void:
	var s: SerenSpar = await _spar(false)
	assert_int(s.r59_max).is_equal(81)
	assert_float(s._cfg("min_attacks_third", 0.0)).is_equal(3.0)
	assert_float(s._cfg("breath_f", 0.0)).is_equal(50.0)
	_room.free()


## N9 (lane F's SKIP ROOM calls it): a lesson room opens and he stands at the next room's entry; the ring ends the spar as won (the pick stays his);
## a room already open says false.
func test_r61_skip_a_lesson_room_opens_it_and_moves_him_on() -> void:
	var ls: R58Lessons = await _open("dash", false)
	var i: int = ls.index_of("dash")
	var gate: R58Gate = (_room.get(&"gates") as Array)[i] as R58Gate
	assert_bool(gate.is_open()).is_false()
	assert_bool(bool(_room.call(&"r61_skip"))).is_true()
	assert_bool(gate.is_open()).is_true()
	assert_bool(Story.log.has("r61o_skip:dash")).is_true()
	var hero: Hero = _room.get(&"hero") as Hero
	var e: Vector2 = _room.call(&"entry_of", i + 1) as Vector2
	assert_float(hero.global_position.x).is_equal(e.x)
	assert_bool(bool(_room.call(&"r61_skip"))).override_failure_message("an open gate: nothing to skip").is_false()
	_room.free()


func test_r61_skip_the_spar_empties_her_bar() -> void:
	var s: SerenSpar = await _spar(true)
	assert_bool(bool(_room.call(&"r61_skip"))).is_true()
	assert_int(s.r59_hp).is_equal(0)
	assert_bool(s.r59_done()).is_true()
	assert_bool(Story.log.has("r61o_skip:spar")).is_true()
	_room.free()


## N18: with the row ON THE WEAPON has a 4th step (Tab opened and closed) and a 4th lamp, and gives Tab as he enters; OFF = Run 60's 3 lamps.
func test_n18_tab_step_with_the_row_on() -> void:
	var ls: R58Lessons = await _open("weapon", true)
	var i: int = ls.index_of("weapon")
	var gate: R58Gate = (_room.get(&"gates") as Array)[i] as R58Gate
	assert_bool(ls.has_tab_step(i)).is_true()
	assert_int(gate.reps_needed).is_equal(4)
	assert_bool(Kit.has(&"tab")).override_failure_message("Tab given as he enters THE WEAPON").is_true()
	ls._step_done(i, "test")
	ls._step_done(i, "test")
	ls._step_done(i, "test")
	assert_str(ls.judge_of(i)).is_equal("tab")
	assert_bool(gate.is_open()).is_false()
	ls._tab_open_seen[i] = true
	ls.tick(i)  # the book is shut on this tick: opened, then closed
	ls.tick(i)
	assert_bool(gate.is_open()).override_failure_message("the 4th lamp: the book opened and closed").is_true()
	_room.free()


func test_n18_no_tab_step_with_the_row_off() -> void:
	var ls: R58Lessons = await _open("weapon", false)
	var i: int = ls.index_of("weapon")
	assert_bool(ls.has_tab_step(i)).is_false()
	assert_int(((_room.get(&"gates") as Array)[i] as R58Gate).reps_needed).is_equal(3)
	assert_bool(Kit.has(&"tab")).is_false()
	_room.free()


## N13: the mana hint (R61 YARD ON): the three moments, each once, at most 3; a moment in a fight waits; OFF = no watcher.
const HINT: GDScript = preload("res://rooms/story/r61/r61_mana_hint.gd")


func _boss_stub(started: bool) -> Node:
	var g: GDScript = GDScript.new()
	g.source_code = "extends Node\nvar started: bool = false\nvar dead: bool = false\n"
	g.reload()
	var n: Node = g.new() as Node
	n.set(&"started", started)
	n.add_to_group(&"bosses")
	get_tree().root.add_child(n)
	return n


func _hint_ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func test_n13_mana_hint_three_moments_once_each() -> void:
	HINT.reset()
	await _open("move", true)
	await _hint_ticks(2)
	var w: CanvasLayer = HINT.watcher
	assert_object(w).override_failure_message("ON: the yard starts the watcher").is_not_null()
	Events.mana_refused.emit(Vector2.ZERO)
	await _hint_ticks(2)
	assert_array(HINT.log).contains_exactly([&"empty"])
	assert_bool(w.visible).is_true()
	assert_str(String(w.get(&"text"))).is_equal(String(HINT.LINES[&"empty"]))
	Events.mana_refused.emit(Vector2.ZERO)  # the same moment again: never twice
	w.set(&"left", 0)
	await _hint_ticks(2)
	assert_int(HINT.shown).is_equal(1)
	var fighting: Node = _boss_stub(true)
	var hero: Hero = _room.get(&"hero") as Hero
	hero.combat.mana = 0.0
	Events.hero_died.emit(hero.global_position)
	await _hint_ticks(3)
	assert_int(HINT.shown).override_failure_message("a boss in its fight: the death moment waits").is_equal(1)
	fighting.free()
	await _hint_ticks(2)
	assert_array(HINT.log).contains_exactly([&"empty", &"death"])
	w.set(&"left", 0)
	var intro: Node = _boss_stub(false)
	await _hint_ticks(2)
	assert_array(HINT.log).contains_exactly([&"empty", &"death", &"boss"])
	assert_int(HINT.shown).is_equal(HINT.MAX_SHOWN)
	intro.free()
	_room.free()
	await _hint_ticks(1)
	if is_instance_valid(w):
		w.free()
	HINT.reset()


func test_n13_no_mana_hint_with_the_row_off() -> void:
	HINT.reset()
	if HINT.watcher != null and is_instance_valid(HINT.watcher):
		HINT.watcher.free()
	await _open("move", false)
	await _hint_ticks(2)
	assert_bool(HINT.watcher != null and is_instance_valid(HINT.watcher)).is_false()
	Events.mana_refused.emit(Vector2.ZERO)
	await _hint_ticks(2)
	assert_int(HINT.shown).is_equal(0)
	_room.free()


## Lane B's SKIP ROOM walk (a SCRIPT ERROR at r58_trainers.gd reset_phase): a thrower whose shot was already freed resets cleanly.
func test_thrower_reset_with_a_freed_shot() -> void:
	var th: R58Trainers.Thrower = R58Trainers.Thrower.new("t")
	get_tree().root.add_child(th)
	var s: R58Trainers.Shot = R58Trainers.Shot.new()
	th.add_child(s)
	th.shot = s
	s.free()
	th.set_active(true)  # reset_phase with a freed shot in its slot
	assert_object(th.shot).is_null()
	assert_str(String(th.state)).is_equal("gap")
	th.free()


## NEXT 1 (one room) and the readers' round 2: with the row ON the DASH room's 3rd lamp is a Thrall across the pit (leashed to the far side),
## THE WEAPON's target / iron stand left to right in the steps' order, and skip_ok says false in an open-gate room; OFF = Run 60's.
func test_next1_dash_thrall_and_weapon_order_row_on() -> void:
	var ls: R58Lessons = await _open("dash", true)
	var i: int = ls.index_of("dash")
	var st: Array = ls.steps_of(i)
	assert_str(String((st[2] as Array)[0])).is_equal("thrall")
	assert_str(String((st[2] as Array)[2])).is_equal("felled")
	var ts: R60ThrallStep = ls.piece(i, "thrall") as R60ThrallStep
	assert_object(ts).is_not_null()
	assert_float(ts.leash_lo).is_equal(470.0)
	var w: int = ls.index_of("weapon")
	assert_float((ls.piece(w, "T1") as Node2D).position.x).is_less((ls.piece(w, "iron") as Node2D).position.x)
	_room.free()


func test_next1_off_is_run_60() -> void:
	var ls: R58Lessons = await _open("dash", false)
	var i: int = ls.index_of("dash")
	assert_str(String((ls.steps_of(i)[2] as Array)[0])).is_equal("DR2")
	assert_object(ls.piece(i, "thrall")).is_null()
	var w: int = ls.index_of("weapon")
	assert_float((ls.piece(w, "iron") as Node2D).position.x).is_less((ls.piece(w, "T1") as Node2D).position.x)
	_room.free()


func test_r61_skip_ok_false_in_an_open_room() -> void:
	await _open("dash", false)
	assert_bool(bool(_room.call(&"r61_skip_ok"))).is_true()
	assert_bool(bool(_room.call(&"r61_skip"))).is_true()
	_room.set(&"cur_room", int(_room.call(&"index_of", "dash")))
	assert_bool(bool(_room.call(&"r61_skip_ok"))).override_failure_message("its gate is open: nothing to skip").is_false()
	_room.free()


## NEXT 1 spread: with the row ON the AIR ATTACK room's 3rd lamp is a Thrall (its third sack still hangs); the current step's plate is marked
## (r61_lit) in a room with two plates and in none once the gate is open.
func test_next1_air_thrall_and_the_lit_plate_row_on() -> void:
	var ls: R58Lessons = await _open("air_attack", true)
	var i: int = ls.index_of("air_attack")
	assert_str(String((ls.steps_of(i)[2] as Array)[0])).is_equal("thrall")
	assert_object(ls.piece(i, "S3")).is_not_null()
	var w: int = ls.index_of("weapon")
	var lit: Array[String] = []
	for p: R58Plate in _room.get(&"plates") as Array:
		if int(p.get_meta(&"room", -1)) == w and bool(p.get_meta(&"r61_lit", false)):
			lit.append(String(p.get_meta(&"cap", "")))
	assert_array(lit).contains_exactly(["attack"])
	_room.free()


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_yard", &"r63_three_weapons"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false
