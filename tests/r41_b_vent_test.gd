extends GdUnitTestSuite
## Run 41 B: THE UPDRAFT (docs/goal41/ITER_B.md). A hot vent lifts him only in the air, inside its column, with Jump held and while it BLOWS; a breathing vent cycles dormant -> tell -> blow
## on one shared clock; outside a column Jump behaves as it always did (the lead's pin: it must not change jump, double jump, wings or glide anywhere outside a column); it is the place's
## rule, never a power: the Kit's float and the relics are untouched.

const SCENE: String = "res://rooms/wasteland/place41.tscn"

var _room: WastelandRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	HotVent.ridden_once = false
	WastelandRoom.data_override = {}
	WastelandRoom.killed.clear()
	WastelandRoom.entry = Vector2.INF
	WastelandChunk.spawn_on = false
	for n: Node in get_tree().root.get_children():
		if n is WastelandRoom:
			n.free()


func after_test() -> void:
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	if is_instance_valid(_room):
		_room.free()
	_room = null
	WastelandChunk.spawn_on = true
	WastelandRoom.entry = Vector2.INF
	HotVent.ridden_once = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(at: Vector2) -> void:
	WastelandRoom.entry = at
	_room = (load(SCENE) as PackedScene).instantiate() as WastelandRoom
	_room.name = "WastelandVentTest"
	get_tree().root.add_child(_room)
	await _wait(3)


func _first_vent() -> HotVent:
	var best: HotVent = null
	for n: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		if _room.is_ancestor_of(n) and (best == null or n.global_position.x < best.global_position.x):
			best = n as HotVent
	return best


func test_the_breath_cycles_dormant_tell_blow_on_one_clock() -> void:
	var v: HotVent = HotVent.new()
	v.period = 240
	v.blow = 100
	v.tell = 30
	v.clock_override = 0
	assert_int(v.state()).is_equal(HotVent.BLOW)
	v.clock_override = 99
	assert_int(v.state()).is_equal(HotVent.BLOW)
	v.clock_override = 100
	assert_int(v.state()).is_equal(HotVent.DORMANT)
	v.clock_override = 209
	assert_int(v.state()).is_equal(HotVent.DORMANT)
	v.clock_override = 210
	assert_int(v.state()).is_equal(HotVent.TELL)
	v.clock_override = 239
	assert_int(v.state()).is_equal(HotVent.TELL)
	v.clock_override = 240
	assert_int(v.state()).is_equal(HotVent.BLOW)
	v.clock_override = 150
	assert_int(v.frames_to_blow()).is_equal(90)
	v.phase = 90  # a vent a beat later in the wave
	v.clock_override = 150
	assert_int(v.state()).is_equal(HotVent.BLOW)  # (150 + 90) % 240 = 0
	var steady: HotVent = HotVent.new()
	steady.clock_override = 77
	assert_int(steady.state()).override_failure_message("a steady vent (period 0) always blows").is_equal(HotVent.BLOW)
	v.free()
	steady.free()


func test_the_vent_lifts_in_the_air_in_the_column_with_jump_held() -> void:
	await _load(Vector2(1500.0, 320.0))
	var v: HotVent = _first_vent()
	assert_object(v).override_failure_message("the sump's vent").is_not_null()
	var h: Hero = _room.hero
	var foot: float = v.global_position.y + v.column.size.y
	var cx: float = v.global_position.x + v.column.size.x * 0.5
	h.global_position = Vector2(cx, foot)
	h.velocity = Vector2.ZERO
	await _wait(30)
	assert_bool(h.is_on_floor()).is_true()
	var before: int = v.lift_ticks
	await _wait(20)
	assert_int(v.lift_ticks).override_failure_message("standing in the column gives no lift").is_equal(before)
	Input.action_press(&"jump")
	await _wait(70)
	Input.action_release(&"jump")
	assert_int(v.lift_ticks).override_failure_message("holding Jump in the air in the column lifts").is_greater(before + 10)
	assert_float(h.global_position.y).override_failure_message("the ride took him up the column: y %.0f from %.0f" % [h.global_position.y, foot]).is_less(foot - 120.0)
	assert_bool(HotVent.ridden_once).is_true()


func test_no_lift_outside_the_column_without_jump_or_while_dormant() -> void:
	await _load(Vector2(1500.0, 320.0))
	var v: HotVent = _first_vent()
	var h: Hero = _room.hero
	var foot: float = v.global_position.y + v.column.size.y
	var cx: float = v.global_position.x + v.column.size.x * 0.5
	# in the air in the column, Jump NOT held: no lift
	h.global_position = Vector2(cx, foot - 100.0)
	h.velocity = Vector2.ZERO
	var before: int = v.lift_ticks
	await _wait(15)
	assert_int(v.lift_ticks).override_failure_message("no Jump held: no lift").is_equal(before)
	# Jump held in the air 200 px beside the column: no lift
	h.global_position = Vector2(cx - 200.0, foot - 100.0)
	h.velocity = Vector2.ZERO
	Input.action_press(&"jump")
	await _wait(15)
	assert_int(v.lift_ticks).override_failure_message("outside the column: no lift").is_equal(before)
	# the same vent dormant: no lift with Jump held in the column
	v.period = 240
	v.blow = 100
	v.tell = 30
	v.clock_override = 150
	h.global_position = Vector2(cx, foot - 100.0)
	h.velocity = Vector2.ZERO
	await _wait(15)
	Input.action_release(&"jump")
	assert_int(v.lift_ticks).override_failure_message("dormant: no lift").is_equal(before)


func test_jump_outside_a_column_is_the_old_jump_and_nothing_is_unlocked() -> void:
	await _load(Vector2(300.0, 320.0))
	var h: Hero = _room.hero
	await _wait(40)
	assert_bool(h.is_on_floor()).is_true()
	var float_before: bool = Kit.has(&"float")
	var relics_before: int = h.relics.ids_on().size()
	var y0: float = h.global_position.y
	var apex: float = y0
	Input.action_press(&"jump")
	for i: int in 50:
		await get_tree().physics_frame
		apex = minf(apex, h.global_position.y)
	Input.action_release(&"jump")
	var lifts: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"hot_vent"):
		if _room.is_ancestor_of(n):
			lifts += int((n as HotVent).lift_ticks)
	assert_int(lifts).override_failure_message("no vent lifted him on the open plain").is_equal(0)
	assert_float(y0 - apex).override_failure_message("a held jump on the plain is one jump (rise %.0f)" % (y0 - apex)).is_between(40.0, 100.0)
	assert_bool(Kit.has(&"float")).override_failure_message("the float is the card's, not the Wasteland's").is_equal(float_before)
	assert_int(h.relics.ids_on().size()).is_equal(relics_before)
