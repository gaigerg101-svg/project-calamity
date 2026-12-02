extends GdUnitTestSuite
## Run 16 lane C: the arena system. The Chamber is 1120 x 480 and the camera frames both fighters at 1x; the layer stack (far, mid far, mid near,
## foreground, light) is off by default, shows grey plates with F2 ARENA BLOCKOUT, and shows a dropped-in PNG with or without the switch; every back
## layer is behind Desire; a layer's parallax follows its size; a stage change follows Events.boss_stage_changed with a stepped dissolve.

const FINALE: String = "res://rooms/finale/finale.tscn"
const SCRATCH: String = "user://r16c_arena_test/"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false
	ArenaStack.art_dir = SCRATCH + "empty/"


func after_test() -> void:
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	ArenaStack.art_dir = "res://art/arenas/"
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(blockout: bool) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ROW, blockout)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(20)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED  # it holds still: these tests place it


func _put(hero_at: Vector2, it_at: Vector2, settle: int = 90) -> void:
	_room.desire.set(&"_fx", it_at.x)
	_room.desire.set(&"_fy", it_at.y)
	_room.desire.global_position = it_at
	_room.hero.global_position = hero_at
	_room.hero.velocity = Vector2.ZERO
	_room.hero.set_physics_process(is_equal_approx(hero_at.y, FinaleRoom.FLOOR_Y))
	await _wait(settle)


func _screen() -> Rect2:
	return Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func test_the_chamber_is_1120_by_480_and_bigger_than_the_screen() -> void:
	await _load(false)
	var a: Rect2 = _room.arena_rect()
	assert_vector(a.size).is_equal(Vector2(1120.0, 480.0))
	assert_float(a.end.y).is_equal(FinaleRoom.FLOOR_Y)
	assert_float(_room.wall_face_x()).is_equal(a.end.x)
	assert_float(_room.cam.room_rect.size.x).is_greater(640.0)
	assert_float(_room.cam.room_rect.size.y).is_greater(360.0)
	# the shell is real: floor under the whole hall, walls at both ends, a ceiling 480 px over the floor, nothing inside
	for x: float in [a.position.x + 8.0, a.get_center().x, a.end.x - 8.0]:
		assert_int(_room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(x, a.end.y + 8.0)))).is_not_equal(-1)
		assert_int(_room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(x, a.position.y - 8.0)))).is_not_equal(-1)
		assert_int(_room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(x, a.position.y + 8.0)))).is_equal(-1)
		assert_int(_room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(x, a.end.y - 8.0)))).is_equal(-1)
	for y: float in [a.position.y + 8.0, a.get_center().y, a.end.y - 8.0]:
		assert_int(_room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(a.position.x - 8.0, y)))).is_not_equal(-1)
		assert_int(_room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(a.end.x + 8.0, y)))).is_not_equal(-1)
	# lane A's brain reads its range from the room: it spans the hall
	assert_float(_room.desire.bounds.y - _room.desire.bounds.x).is_greater_equal(1000.0)
	assert_vector(_room.cam.zoom).is_equal(Vector2.ONE)


func test_both_fighters_stay_in_the_frame_at_1x() -> void:
	await _load(false)
	var fy: float = FinaleRoom.FLOOR_Y
	for gap: float in [120.0, 300.0, 480.0]:
		for hero_x: float in [200.0, 420.0, 600.0]:
			await _put(Vector2(hero_x, fy), Vector2(hero_x + gap, fy))
			var s: Rect2 = _screen()
			var body: Rect2 = _room.desire.body_rect()
			assert_bool(s.has_point(_room.hero.global_position + Vector2(0.0, -24.0))).override_failure_message("the hero is out of the frame at gap %.0f, x %.0f" % [gap, hero_x]).is_true()
			assert_bool(s.has_point(_room.desire.global_position + Vector2(0.0, -40.0))).override_failure_message("Desire is out of the frame at gap %.0f, x %.0f" % [gap, hero_x]).is_true()
			assert_bool(s.has_point(Vector2(_room.desire.global_position.x, body.position.y))).override_failure_message("Desire's head is out of the frame at gap %.0f" % gap).is_true()
	# it rises (the Feast: 60 px up) and he jumps: both still in
	await _put(Vector2(500.0, fy - 100.0), Vector2(700.0, fy - 60.0))
	assert_bool(_screen().encloses(_room.desire.body_rect())).is_true()
	assert_bool(_screen().has_point(_room.hero.global_position + Vector2(0.0, -48.0))).is_true()
	assert_vector(_room.cam.zoom).is_equal(Vector2.ONE)


func test_a_tell_keeps_desire_whole_in_the_frame() -> void:
	await _load(false)
	var fy: float = FinaleRoom.FLOOR_Y
	await _put(Vector2(300.0, fy), Vector2(780.0, fy))  # 480 px apart: inside lane A's rule (a tell starts within 500 px of him)
	Events.boss_move_started.emit(_room.desire, &"lunge")
	assert_int(_room.cam.tell_f).is_greater(0)
	var out: int = 0
	for i: int in FinaleRoom.TELL_HOLD_F:
		await _wait(1)
		if i >= 30 and not _screen().encloses(_room.desire.body_rect()):
			out += 1
		if not _screen().has_point(_room.hero.global_position + Vector2(0.0, -24.0)):
			out += 1
	assert_int(out).override_failure_message("Desire's body (or the hero) was out of the frame for %d ticks of a tell" % out).is_equal(0)


func test_the_plates_are_off_by_default_and_the_room_is_plain() -> void:
	await _load(false)
	assert_bool(bool(F2Tunables.row(ArenaStack.ROW)["default"])).is_false()
	assert_bool(ArenaStack.blockout_on()).is_false()
	assert_bool(_room.arena.showing()).is_false()
	for id: StringName in ArenaStack.LAYERS:
		assert_bool(_room.arena.layers[id].cur.visible).is_false()
		assert_bool(_room.arena.layers[id].tag.visible).is_false()


func test_blockout_shows_five_layers_behind_and_in_front_of_the_fight() -> void:
	await _load(true)
	assert_bool(_room.arena.showing()).is_true()
	var it_z: int = _room.desire.z_index
	for id: StringName in [&"far", &"mid_far", &"mid_near"]:
		var l: ArenaStack.Layer = _room.arena.layers[id]
		assert_bool(l.showing).is_true()
		assert_bool(l.painted).is_false()
		assert_int(l.z_index).override_failure_message("%s would hide Desire, its wings or its light" % id).is_less(mini(it_z, -3) - 2)
		assert_int(l.z_index).is_greater(_room.get_node(^"BackWall").get(&"z_index") as int)
	assert_int(_room.arena.layers[&"fg"].z_index).is_greater(_room.hero.z_index)
	assert_int(_room.arena.layers[&"light"].z_index).is_greater(_room.hero.z_index)
	# the label says what goes there and how big the PNG is
	assert_str(ArenaBlockout.label(&"chamber", &"far", 0, _room.arena.layers[&"far"].size)).contains("far 768x400")
	# flipping the switch in play takes them away again
	F2Tunables.set_value(ArenaStack.ROW, false)
	await _wait(2)
	assert_bool(_room.arena.showing()).is_false()


func test_each_layer_has_its_own_parallax_rate_and_spans_the_view() -> void:
	await _load(true)
	var fy: float = FinaleRoom.FLOOR_Y
	await _put(Vector2(120.0, fy), Vector2(300.0, fy))
	var x0: Dictionary[StringName, float] = {}
	var cam0: float = float(_room.cam.base_pos().x)
	for id: StringName in ArenaStack.LAYERS:
		x0[id] = _room.arena.layers[id].position.x
	await _put(Vector2(1000.0, fy), Vector2(820.0, fy))
	var moved: float = float(_room.cam.base_pos().x) - cam0
	assert_float(moved).is_greater(300.0)
	var on_screen: Array[float] = []  # how far each plate slid across the screen, as a share of the camera's move
	for id: StringName in [&"far", &"mid_far", &"mid_near", &"light", &"fg"]:
		var l: ArenaStack.Layer = _room.arena.layers[id]
		on_screen.append((moved - (l.position.x - x0[id])) / moved)
		# the plate always covers the screen: no edge of it is ever inside the frame
		var s: Rect2 = _screen()
		assert_float(l.position.x).is_less_equal(s.position.x)
		assert_float(l.position.x + float(l.size.x)).is_greater_equal(s.end.x)
		assert_float(l.position.y).is_less_equal(s.position.y)
		assert_float(l.position.y + float(l.size.y)).is_greater_equal(s.end.y)
	for i: int in on_screen.size() - 1:
		assert_float(on_screen[i]).override_failure_message("layer %d does not scroll slower than layer %d: %s" % [i, i + 1, str(on_screen)]).is_less(on_screen[i + 1] - 0.1)
	assert_float(on_screen[0]).is_between(0.2, 0.3)  # far: a quarter of the room's speed
	assert_float(on_screen[3]).is_equal_approx(1.0, 0.02)  # light: with the room
	assert_float(on_screen[4]).is_greater(1.3)  # the foreground: faster than the room


func test_a_png_in_the_folder_replaces_its_plate_without_the_switch() -> void:
	var dir: String = SCRATCH + "drop/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "chamber/s0"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "chamber/s2"))
	var img: Image = Image.create(800, 420, false, Image.FORMAT_RGBA8)
	img.fill(Color("3a2a5a"))
	img.save_png(ProjectSettings.globalize_path(dir + "chamber/s0/far.png"))
	img.fill(Color("5a2a3a"))
	img.save_png(ProjectSettings.globalize_path(dir + "chamber/s2/far.png"))
	await _load(false)
	_room.arena.queue_free()
	ArenaStack.art_dir = dir
	_room.arena = ArenaStack.make(_room, &"chamber", FinaleRoom.CHAMBER_VIEW, _room.cam)
	_room.colour.stacks[&"chamber"] = _room.arena
	await _wait(2)
	var far: ArenaStack.Layer = _room.arena.layers[&"far"]
	assert_bool(far.showing).is_true()  # blockout is OFF: the painting shows anyway
	assert_bool(far.painted).is_true()
	assert_vector(Vector2(far.size)).is_equal(Vector2(800.0, 420.0))  # its own size decides its scroll
	assert_bool(far.tag.visible).is_false()  # a painting has no label
	assert_bool(_room.arena.layers[&"mid_far"].showing).is_false()  # the layers without a PNG stay off
	var s0: Texture2D = far.cur.tex
	_room.arena.set_stage(1, true)
	assert_object(far.cur.tex).is_same(s0)  # s1 has no PNG: the nearest earlier stage's stays
	_room.arena.set_stage(2, true)
	assert_object(far.cur.tex).is_not_same(s0)
	assert_object(ArenaStack.find_art(&"chamber", 3, &"far")).is_same(far.cur.tex)
	assert_object(ArenaStack.find_art(&"chamber", 3, &"fg")).is_null()


func test_the_stage_signal_changes_the_arena_with_a_stepped_dissolve() -> void:
	await _load(true)
	var a: ArenaStack = _room.arena
	assert_int(a.stage).is_equal(0)
	Events.boss_stage_changed.emit(_room.desire, &"ledge", 2)  # another phase's stage: not this arena's
	assert_int(a.stage).is_equal(0)
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 1)
	assert_int(a.stage).is_equal(1)
	assert_int(a.transition_f).is_equal(ArenaStack.TRANSITION_F)
	assert_bool(a.layers[&"far"].old.visible).is_true()  # the old plate leaves through the dither
	assert_int(a.chunks.size()).is_equal(ArenaStack.CHUNKS)  # the crumble
	var ks: Dictionary[float, bool] = {}
	for i: int in ArenaStack.TRANSITION_F:
		await _wait(1)
		ks[a.dissolve_k()] = true
	assert_int(ks.size()).override_failure_message("the dissolve is not stepped: %d levels" % ks.size()).is_less_equal(ArenaStack.DISSOLVE_STEPS + 1)
	assert_int(a.transition_f).is_equal(0)
	assert_bool(a.layers[&"far"].old.visible).is_false()
	assert_int(a.layers[&"far"].cur.stage).is_equal(1)
	assert_int(_room.dressing.cracks).is_greater_equal(2)  # the plain room shows the stage too: the east wall cracks
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 2)
	await _wait(ArenaStack.TRANSITION_F + 2)
	assert_int(a.stage).is_equal(2)
	assert_int(_room.dressing.cracks).is_greater_equal(4)
	assert_str(ArenaBlockout.label(&"chamber", &"far", 2, Vector2i(768, 400))).is_not_equal(ArenaBlockout.label(&"chamber", &"far", 0, Vector2i(768, 400)))
	# the wall breaks (the phase is won): the last stage
	_room._break_wall()
	assert_int(a.stage).is_equal(ArenaStack.LAST_STAGE)
