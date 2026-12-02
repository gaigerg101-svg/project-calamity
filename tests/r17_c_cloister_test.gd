extends GdUnitTestSuite
## Run 17 lane C: the Cloister's play pieces (mock-ups 16, 04, 11). Nothing walls him in; every gap can be crossed:
##   - from the Lip he walks the whole deck to the Edge holding right, no jump: over the rope bridge (section 3) and past the plinths;
##   - a crumbled stretch leaves a rope bridge, so he walks on to Desire across it;
##   - the broken buttress's ring is a grapple point in the rope's reach from the deck.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(3)


func _walk_right_to(x: float, max_f: int) -> void:
	Input.action_press(&"move_right")
	for i: int in max_f:
		await get_tree().physics_frame
		if _room.hero.global_position.x >= x:
			break
	Input.action_release(&"move_right")


func test_he_walks_the_whole_deck_with_no_jump() -> void:
	await _load(2)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	_room.desire.visible = false
	assert_bool(_room.sections[FinaleRoom.ROPE_SECTION].rope).is_true()
	assert_int(_room.sections[FinaleRoom.ROPE_SECTION].collision_layer).is_equal(Actor.L_ONEWAY)
	var lowest: float = -INF
	Input.action_press(&"move_right")
	for i: int in 900:
		await get_tree().physics_frame
		if _room.hero.global_position.x > 1400.0:
			lowest = maxf(lowest, _room.hero.global_position.y)
		if _room.hero.global_position.x >= float(FinaleRoom.LEDGE_END) - 60.0:
			break
	Input.action_release(&"move_right")
	assert_float(_room.hero.global_position.x).is_greater_equal(float(FinaleRoom.LEDGE_END) - 60.0)
	assert_float(lowest).is_less_equal(float(FinaleRoom.LEDGE_Y) + 1.0)  # he never fell through: the rope bridge holds him


func test_a_crumbled_stretch_leaves_a_rope_bridge() -> void:
	await _load(2)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	_room.desire.visible = false
	await _walk_right_to(1420.0, 200)
	_room.call(&"_set_stage", &"ledge")
	_room.sections[1].crack(1)
	await _wait(4)
	assert_int(_room.bridges.size()).is_equal(1)
	assert_bool(_room.sections[1].solid()).is_false()
	# the bots and Desire find floor through nearest_floor_x: the bridged stretch and the rope section are floor (the lead's 200 s stall)
	var mid1: float = float(FinaleRoom.LEDGE_X0 + FinaleRoom.SECTION_W) + float(FinaleRoom.SECTION_W) * 0.5
	assert_float(_room.nearest_floor_x(mid1)).is_equal_approx(mid1, 0.5)
	var mid3: float = float(FinaleRoom.LEDGE_X0 + FinaleRoom.ROPE_SECTION * FinaleRoom.SECTION_W) + float(FinaleRoom.SECTION_W) * 0.5
	assert_float(_room.nearest_floor_x(mid3)).is_equal_approx(mid3, 0.5)
	await _walk_right_to(1900.0, 400)
	assert_float(_room.hero.global_position.x).is_greater_equal(1900.0)
	assert_float(_room.hero.global_position.y).is_less_equal(float(FinaleRoom.LEDGE_Y) + 1.0)


## Run 18 A (GG: "no hooks anywhere" in phase 2): the buttress keeps its picture and loses its ring (retired: it pinned the old choice).
func test_the_buttress_has_no_ring() -> void:
	await _load(2)
	assert_object(_room.buttress_hook).is_null()


func test_plinths_are_low_one_way_steps() -> void:
	await _load(2)
	var n: int = 0
	for s: LedgeSection in _room.sections:
		var p: Node = s.get_node_or_null(^"Plinth")
		if p != null:
			n += 1
			assert_int((p as StaticBody2D).collision_layer).is_equal(Actor.L_ONEWAY)
	assert_int(n).is_equal(FinaleRoom.PLINTH_AT.size())


func test_at_most_two_stretches_crumble() -> void:
	await _load(2)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	for k: int in 4:
		_room.call(&"_on_crumble", 0.5)
		await _wait(70)
	var fallen: int = 0
	for s: LedgeSection in _room.sections:
		if not s.solid():
			fallen += 1
	assert_int(fallen).is_equal(FinaleRoom.MAX_CRUMBLED)


## Session 5: the Cloister's storm worsens with its health (the slant of the rain, how often lightning comes) and its bell tower has its
## own pictures for s1 (cracked) and s2 (the bell fallen).
func test_the_storm_worsens_with_the_stage() -> void:
	await _load(2)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	Events.boss_stage_changed.emit(_room.desire, &"ledge", 2)
	await _wait(4)
	assert_int(_room.sky.tilt).is_equal(FinaleRoom.LEDGE_TILT[2])
	var fl: Node = _room.get_node_or_null(^"FinaleLight")
	if fl != null:
		assert_float(float(fl.get(&"storm_boost"))).is_greater(2.0)
	# (Run 18 C: Run 17's converted bell-tower pictures left the build; tests/r18_c_step0_test.gd pins that)
