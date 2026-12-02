extends GdUnitTestSuite
## Run 59 T (N14, GG 30 Nov: "fight with sister needs to be like a min long not just one hit"; the lead's rulings 20:20 / 20:37): the spar
## as a short real fight (data/story/spar.json "r59", SerenSpar r59). One blow = one step of her bar (Run 58 counted one blow twice: the
## film's "ended after 2 landed blows"); a blow on her guard moves the bar too and two bring her answer; the thirds light two of the ring's
## three lamps and heal him; a third's line holds until her third attack in it has started, never while he is at 1 HP; at 1 HP the spar still
## ends. Every case pins r59_tutorial on its own side.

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


## The yard opened in the ring, Seren sparring (the lines skipped).
func _ring() -> SerenSpar:
	Kit.force_active = 1
	Kit.reset_story()
	var probe: Dictionary = StorySpar._load_json("res://data/story/r59_tutorial.json" if F2Tunables.get_b(R59Scope.ROW_TUTORIAL, false) else "res://data/story/r58_tutorial.json")
	var ring: int = 0
	for k: int in (probe.get("rooms", []) as Array).size():
		if String(((probe["rooms"] as Array)[k] as Dictionary).get("id", "")) == "spar":
			ring = k
	T58.set_jump_lesson(ring)
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var s: SerenSpar = _room.get(&"seren") as SerenSpar
	s.mode = &"spar"
	s.set_state(&"idle")  # past her spawn (a blow on a spawning body is ignored)
	return s


func _blow(s: SerenSpar) -> void:
	var info: HitInfo = HitInfo.new()
	info.team = &"hero"
	info.attacker = _room.get(&"hero") as Hero
	info.damage = 1
	info.source_pos = s.global_position + Vector2(-20.0, -20.0)
	s.on_hit(info)


func test_one_blow_moves_her_bar_once_and_run_58_counted_it_twice() -> void:
	var s: SerenSpar = await _ring()
	var hp0: int = s.r59_hp
	_blow(s)
	assert_int(s.r59_blows).override_failure_message("ON: one blow = one blow").is_equal(1)
	assert_int(hp0 - s.r59_hp).override_failure_message("ON: a guard blow moves her bar by its chip").is_equal(1)
	_room.free()
	_room = null
	F2Tunables.set_value(R59Scope.ROW_TUTORIAL, false)
	var o: SerenSpar = await _ring()
	var c0: int = o.hits_taken_r28 + o.hits_taken + o.blocked_hits
	_blow(o)
	var c1: int = o.hits_taken_r28 + o.hits_taken + o.blocked_hits
	assert_int(c1 - c0).override_failure_message("OFF = Run 58 exactly: its spar count took one blow as %d (the film's 'one hit')" % (c1 - c0)).is_equal(2)


func test_an_opening_blow_is_worth_more_and_two_guard_blows_bring_her_answer() -> void:
	var s: SerenSpar = await _ring()
	s.set_state(&"recover")
	var hp0: int = s.r59_hp
	_blow(s)
	assert_int(hp0 - s.r59_hp).override_failure_message("an opening blow: open_blow units").is_equal(int(s.r59c.get("open_blow", 3)))
	s.set_state(&"idle")
	s._open_f = 0
	_blow(s)
	_blow(s)
	assert_bool(s._answer).override_failure_message("two guard blows in a row: she answers").is_true()
	assert_int(s.r59_guard_blows).is_equal(2)


func test_a_thirds_line_holds_until_her_third_attack_and_a_third_lights_a_lamp_and_heals_him() -> void:
	var s: SerenSpar = await _ring()
	var hero: Hero = _room.get(&"hero") as Hero
	var gates: Array = _room.get(&"gates") as Array
	var ring: int = int(_room.call(&"index_of", "spar"))
	var gate: R58Gate = gates[ring] as R58Gate
	var line: int = s.r59_max * 2 / 3
	s._take59(s.r59_max)  # far more than a third, no attack of hers yet
	assert_int(s.r59_hp).override_failure_message("the line holds before her 3rd attack").is_equal(line + 1)
	assert_int(gate.reps_done).is_equal(0)
	hero.hp = 2
	s._attacks_third = 3
	s._take59(5)
	assert_int(s.r59_third_n).is_equal(1)
	assert_int(s.r59_hp).is_equal(line)
	await get_tree().physics_frame
	assert_int(gate.reps_done).override_failure_message("a third = a lamp of the ring").is_equal(1)
	assert_int(hero.hp).override_failure_message("healed at a third").is_equal(hero.max_hp)
	assert_bool(gate.is_open()).override_failure_message("the ring stays shut while she spars").is_false()


func test_at_1_hp_every_point_taken_still_ends_the_spar() -> void:
	var s: SerenSpar = await _ring()
	var hero: Hero = _room.get(&"hero") as Hero
	hero.hp = 1
	for k: int in 200:
		if s.r59_done():
			break
		hero.hp = 1  # the third's heal would lift him: he stays at 1 HP for the whole case
		s.set_state(&"recover")
		_blow(s)
	assert_bool(s.r59_done()).override_failure_message("at 1 HP her bar still empties (hp %d of %d, thirds %d, held %d)" % [s.r59_hp, s.r59_max, s.r59_third_n, s.r59_held]).is_true()
	assert_bool(_room.call(&"lesson_ok", "spar")).override_failure_message("her empty bar ends the spar").is_true()
