extends GdUnitTestSuite
## Run 16 lane C, session 2: the finale as one stitched place (lane E's docs/design/FINALE_WORLD.md, sections 2.1, 3, 5, 6).
##   the geometry   the breach, the Lip, two rubble steps DOWN, the Cloister 1600 x 480 with its deck at y 400, the Edge tongue, the fall box
##                  under the Edge; arena_rect() and wall_face_x() true for every phase
##   the layers     stacks for the Cloister and the Fall; ONE shared far sky, three crops
##   the timeline   8 bands by progress: no landmark repeats, none is skipped, no filler variant runs twice in a row; band 1 pinned under the deck
##   the turn       turn(ticks): the strip slides out, the sky swings in, the horizon rises by progress only
##   the colours    data/colour_script.json: every name is in the palette; a stage change blends over 90 ticks and lights ONE layer

const FINALE: String = "res://rooms/finale/finale.tscn"
const SCRATCH: String = "user://r16c_world_test/"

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


func _load(checkpoint: int, blockout: bool = false) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ROW, blockout)
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(20)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED


func _solid_px(x: float, y: float) -> bool:
	return _room.solid.get_cell_source_id(_room.solid.local_to_map(Vector2(x, y))) != -1


## The y of the first standing surface under `x`, from `from_y` down: tiles, or a deck section.
func _floor_top(x: float, from_y: float = 200.0) -> float:
	for s: LedgeSection in _room.sections:
		if x >= s.global_position.x and x < s.global_position.x + float(s.size.x):
			return s.global_position.y
	var y: float = from_y
	while y < 600.0:
		if _solid_px(x, y):
			return floorf(y / 16.0) * 16.0
		y += 8.0
	return INF


# ------------------------------------------------------------------ the geometry (section 2.1)
func test_the_map_matches_the_contract_table() -> void:
	await _load(1)
	# the Hall, unchanged
	assert_that(_room.arena_rect()).is_equal(Rect2(16.0, -176.0, 1120.0, 480.0))
	assert_float(_room.wall_face_x()).is_equal(1136.0)
	assert_that(FinaleRoom.CHAMBER_VIEW).is_equal(Rect2(0.0, -204.0, 1152.0, 568.0))
	# the breach: ONE rect, in the east wall, at floor level
	assert_that(FinaleRoom.BREACH).is_equal(Rect2(1136.0, 176.0, 16.0, 128.0))
	assert_float(FinaleRoom.BREACH.position.x).is_equal(_room.wall_face_x())
	assert_float(FinaleRoom.BREACH.end.y).is_equal(FinaleRoom.FLOOR_Y)
	# the Lip and the two rubble steps down
	for x: float in [1160.0, 1200.0, 1240.0]:
		assert_float(_floor_top(x)).override_failure_message("the Lip at x %.0f: %.0f" % [x, _floor_top(x)]).is_equal(304.0)
	for x: float in [1256.0, 1288.0]:
		assert_float(_floor_top(x)).is_equal(336.0)
	for x: float in [1304.0, 1336.0]:
		assert_float(_floor_top(x)).is_equal(368.0)
	# the Cloister: 1600 x 480 at x 1344..2944, deck y 400, 32 px thick; the Edge is its last 208 px
	assert_int(FinaleRoom.LEDGE_X0).is_equal(1344)
	assert_int(FinaleRoom.LEDGE_Y).is_equal(400)
	assert_int(FinaleRoom.LEDGE_END).is_equal(2944)
	assert_int(FinaleRoom.EDGE_X0).is_equal(2736)
	assert_float(_room.sections[0].global_position.x).is_equal(1344.0)
	var edge: LedgeSection = _room.sections[_room.sections.size() - 1]
	assert_float(edge.global_position.x).is_equal(2736.0)
	assert_int(edge.size.x).is_equal(208)
	var x_now: float = 1344.0
	for s: LedgeSection in _room.sections:
		assert_float(s.global_position.x).is_equal(x_now)  # no gap and no overlap along the deck
		assert_float(s.global_position.y).is_equal(400.0)
		assert_int(s.size.y).is_equal(32)
		x_now += float(s.size.x)
	assert_float(x_now).is_equal(2944.0)
	assert_that(FinaleRoom.CLOISTER_VIEW).is_equal(Rect2(1136.0, -108.0, 1808.0, 588.0))  # Run 18 C: the right limit is the Edge's tip
	# the fall box under the Edge: its left edge is the tongue's root; the tongue is inside its x range
	assert_that(FinaleRoom.FALL_BOX).is_equal(Rect2(2736.0, 960.0, 960.0, 480.0))
	assert_float(FinaleRoom.FALL_BOX.position.x).is_equal(float(FinaleRoom.EDGE_X0))
	assert_float(float(FinaleRoom.LEDGE_END)).is_less_equal(FinaleRoom.FALL_BOX.end.x)
	assert_that(FinaleRoom.FALL_VIEW).is_equal(Rect2(2640.0, 960.0, 1056.0, 480.0))
	assert_float(FinaleRoom.GROUND_Y).is_equal(FinaleRoom.FALL_BOX.end.y - 64.0)
	# no view ever sees under the Hall or the Lip: stone down to the lowest camera limit
	for x: float in [100.0, 600.0, 1100.0, 1200.0, 1300.0]:
		assert_bool(_solid_px(x, FinaleRoom.CLOISTER_VIEW.end.y - 4.0)).is_true()
	# the spine: rock under the deck west of the Edge's root, nothing under the tongue
	assert_float(_room.cliff_face.position.x + _room.cliff_face.size.x).is_equal(2736.0)
	assert_float(_room.cliff_face.position.y).is_equal(432.0)
	assert_float(_room.cliff_face.position.y + _room.cliff_face.size.y).is_greater_equal(FinaleRoom.FALL_BOX.end.y)


func test_the_breach_is_closed_until_the_wall_breaks_and_then_he_walks_down_to_the_deck() -> void:
	await _load(1)
	# closed: the ray from (1100, 260) to (1300, 260) is blocked by the wall
	assert_bool(_solid_px(1144.0, 260.0)).is_true()
	assert_bool(_room.breached).is_false()
	assert_float(_room.arena.cut_x).is_greater(float(FinaleRoom.OUTSIDE_VIEW.end.x))  # the Hall's plates are whole while the wall stands
	_room._break_wall()
	assert_bool(_room.breached).is_true()
	# Run 16 C s3: the Hall's plates are cut at the hole (through it you see the outside's layers); every layer's shader has the cut
	assert_float(_room.arena.cut_x).is_equal(float(BreachView.min_x()))
	for id: StringName in ArenaStack.LAYERS:
		var m: ShaderMaterial = _room.arena.layers[id].cur.material as ShaderMaterial
		assert_float(float(m.get_shader_parameter(&"cut_x"))).override_failure_message("layer %s is not cut at the breach" % id).is_equal(float(BreachView.min_x()))
	assert_float(_room.arena_ledge.cut_x).is_greater(float(FinaleRoom.OUTSIDE_VIEW.end.x))  # the Cloister's are not
	# the opening has ONE broken edge, drawn in the world (the same from the Hall and from the Lip); none of it is solid, and none of its
	# hanging stones reaches down to his head (he is 48 px tall: the opening is 128)
	assert_that(_room.stone.ragged).is_equal(FinaleRoom.BREACH)
	for t: Vector3i in ChamberDressing.StoneShell.TEETH:
		assert_int(t.z).is_less(int(FinaleRoom.BREACH.size.y) - 48 - 24)
	# Run 16 C s4: the one breach face-on, ONE outline for both sides (rooms/finale/wall_breach.gd)
	var bv: BreachView = _room.breach_view
	assert_object(bv).is_not_null()
	assert_bool(BreachView.has(Vector2i(1120, 200))).is_true()
	assert_bool(BreachView.has(Vector2i(BreachView.min_x() - 4, 300))).is_false()
	assert_int(BreachView.floor_y()).is_equal(int(FinaleRoom.FLOOR_Y))  # the hole stands on the floor ...
	assert_int(BreachView.right()).is_equal(int(FinaleRoom.BREACH.position.x))  # ... against the opening he walks through
	assert_int(BreachView.TOP).is_less(int(FinaleRoom.BREACH.position.y))  # ... and is taller than it
	var o: Vector2i = Vector2i(_room.back_wall.position)
	var in_hole: Vector2i = Vector2i(1120, 200) - o
	var on_wall: Vector2i = Vector2i(BreachView.min_x() - 20, 200) - o
	# from inside the Hall: the wall's picture is cut (the storm's sky and rain behind it show), the tower's face is not drawn
	_room.hero.global_position = Vector2(1000.0, FinaleRoom.FLOOR_Y)
	await _wait(3)
	assert_bool(bv.outside).is_false()
	assert_float(_room.back_wall.texture.get_image().get_pixelv(in_hole).a).override_failure_message("the back wall is whole where the hole should be").is_equal(0.0)
	assert_float(_room.back_wall.texture.get_image().get_pixelv(on_wall).a).is_equal(1.0)
	assert_bool(bv.get_node(^"Face").visible).is_false()
	assert_bool(bv.get_node(^"Rim").visible).is_true()
	# from the Lip: the tower's outer face covers the Hall, the same hole in it, and the Hall's wall behind the hole is whole (the dark Hall)
	_room.hero.global_position = Vector2(1200.0, FinaleRoom.FLOOR_Y)
	await _wait(3)
	assert_bool(bv.outside).is_true()
	assert_float(_room.back_wall.texture.get_image().get_pixelv(in_hole).a).is_equal(1.0)
	assert_bool(bv.get_node(^"Face").visible).is_true()
	assert_bool(_room.arena.visible).is_false()  # the Hall's plates are its inside
	_room.hero.global_position = Vector2(1100.0, FinaleRoom.FLOOR_Y)
	await _wait(3)
	assert_bool(bv.outside).is_false()
	assert_bool(_room.arena.visible).is_true()
	for y: float in [184.0, 240.0, 296.0]:  # the whole BREACH rect is open ...
		assert_bool(_solid_px(1144.0, y)).override_failure_message("the breach is not open at y %.0f" % y).is_false()
	assert_bool(_solid_px(1144.0, 168.0)).is_true()  # ... and the wall above it stands
	# the walk from x 1100 to x 1400: every step is level or down (a walk-off), never up, never a pit
	var last: float = _floor_top(1100.0)
	assert_float(last).is_equal(304.0)
	var x: float = 1100.0
	while x <= 1400.0:
		var top: float = _floor_top(x)
		assert_float(top).override_failure_message("a pit at x %.0f" % x).is_less(INF)
		assert_float(top).override_failure_message("a step UP at x %.0f: %.0f after %.0f" % [x, top, last]).is_greater_equal(last)
		assert_float(top - last).override_failure_message("a drop of %.0f px at x %.0f" % [top - last, x]).is_less_equal(32.0)
		last = top
		x += 8.0
	assert_float(last).is_equal(400.0)
	# nothing stands in the way at body height along the walk
	x = 1100.0
	while x <= 1400.0:
		assert_bool(_solid_px(x, _floor_top(x) - 24.0)).override_failure_message("stone in his way at x %.0f" % x).is_false()
		x += 8.0


## Run 16 C s4 (the second join): while C3's view tilts down the cliff the Cloister's sky and the Fall's are one picture.
func test_the_sky_is_one_picture_across_the_cloister_and_the_fall_during_the_tilt() -> void:
	await _load(2, true)
	var sc: FinaleScenes = FinaleScenes.of(_room)
	assert_float(_room.colour.pan_k).is_equal(0.0)
	assert_bool(_room.arena_ledge.free_far).is_false()
	# half way down the tilt (the scene's own clock)
	sc.c3_live = true
	sc.c3_t = FinaleScenes.C3_TIP_F + FinaleScenes.C3_TILT_F / 2
	await _wait(2)
	assert_float(_room.sky_join_k).is_between(0.45, 0.6)
	assert_float(_room.colour.pan_k).is_equal(_room.sky_join_k)  # the plain bands: the script's sky, part Cloister, part Fall
	assert_bool(_room.arena_ledge.free_far).is_true()  # both far layers stay on the screen outside their own rects ...
	assert_bool(_room.arena_fall.free_far).is_true()
	var k: float = float((_room.arena_fall.layers[&"far"].cur.material as ShaderMaterial).get_shader_parameter(&"k"))
	assert_float(k).override_failure_message("the Fall's far sky is not coming in over the Cloister's: k %.2f" % k).is_between(0.4, 0.7)  # ... the Fall's coming in by the dither
	# a far layer held free sits on the screen wherever the view is (here: the view far outside the Fall's rect)
	var far: ArenaStack.Layer = _room.arena_fall.layers[&"far"]
	var tl: Vector2 = Vector2(_room.cam.base_pos()) - ArenaStack.SCREEN * 0.5
	assert_float(far.position.x).is_less_equal(tl.x)
	assert_float(far.position.y).is_less_equal(tl.y)
	assert_float(far.position.x + float(far.size.x)).is_greater_equal(tl.x + 640.0)
	assert_float(far.position.y + float(far.size.y)).is_greater_equal(tl.y + 360.0)
	# the scene over: the Fall's own sky stands whole, nothing is held
	sc.c3_t = -1
	sc.c3_live = false
	await _wait(2)
	assert_float(_room.colour.pan_k).is_equal(0.0)
	assert_bool(_room.arena_ledge.free_far).is_false()
	assert_float(float((_room.arena_fall.layers[&"far"].cur.material as ShaderMaterial).get_shader_parameter(&"k"))).is_equal(1.0)


func test_arena_rect_and_the_view_are_true_in_the_cloister_and_the_fall() -> void:
	await _load(2)
	assert_that(_room.arena_rect()).is_equal(Rect2(1344.0, -80.0, 1600.0, 480.0))
	assert_that(_room.cam.room_rect).is_equal(FinaleRoom.CLOISTER_VIEW)
	assert_float(_room.desire.bounds.x).is_equal(1384.0)  # the west end of the arena (section 3, "Lip to deck")
	assert_float(_room.desire.bounds.y).is_equal(2904.0)
	assert_float(_room.hero.global_position.y).is_equal_approx(FinaleRoom.FLOOR_Y, 2.0)  # Run 16 E (Build 3): checkpoint 2 is the Lip (it was the deck, y 400): he stands on the Hall's floor carried outside
	assert_float(_room.hero.kill_y).is_greater(float(FinaleRoom.LEDGE_Y))
	await _load(3)
	assert_that(_room.arena_rect()).is_equal(FinaleRoom.FALL_BOX)
	assert_that(_room.cam.room_rect).is_equal(FinaleRoom.FALL_VIEW_TURNED)  # Run 18 C: the fight's view starts at the cliff's plane
	assert_bool(FinaleRoom.FALL_BOX.has_point(_room.hero.global_position)).is_true()
	# the box is bigger than the screen: the view goes with him and he stays in it, with more room below him than above
	_room.hero.set_physics_process(false)
	for at: Vector2 in [Vector2(2800.0, 1100.0), Vector2(3600.0, 1380.0), Vector2(3200.0, 1060.0)]:
		_room.hero.global_position = at
		await _wait(90)
		var view: Rect2 = Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
		assert_bool(view.has_point(at + Vector2(0.0, -24.0))).override_failure_message("he is out of the view at %s" % at).is_true()
		assert_bool(FinaleRoom.FALL_VIEW.encloses(view)).is_true()
	assert_float(float(_room.cam.base_pos().y)).is_greater(1060.0)  # the view's middle is below him


# ------------------------------------------------------------------ the layers (sections 3, 3.1)
func test_the_cloister_and_the_fall_have_their_stacks_and_one_shared_sky() -> void:
	var dir: String = SCRATCH + "sky/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "shared/s0"))
	var img: Image = Image.create(ArenaStack.SHARED_SIZE.x, ArenaStack.SHARED_SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color("3a2a5a"))
	img.save_png(ProjectSettings.globalize_path(dir + "shared/s0/far.png"))
	ArenaStack.art_dir = dir
	await _load(2, true)
	assert_object(_room.arena_ledge).is_not_null()
	assert_object(_room.arena_fall).is_not_null()
	for id: StringName in ArenaStack.LAYERS:
		assert_bool(_room.arena_ledge.layers[id].showing).override_failure_message("the Cloister's %s is missing" % id).is_true()
	assert_bool(_room.arena_fall.layers[&"far"].showing).is_true()
	assert_bool(_room.arena_fall.layers[&"light"].showing).is_true()
	assert_bool(_room.arena_fall.layers[&"mid_far"].showing).is_false()  # the Fall's middle is the depth timeline's
	# ONE source picture, three crops: every phase's far layer shows the same texture, each its own part of it
	var src: Texture2D = ArenaStack.find_art(&"shared", 0, &"far")
	assert_object(src).is_not_null()
	for st: ArenaStack in [_room.arena, _room.arena_ledge, _room.arena_fall]:
		var far: ArenaStack.Layer = st.layers[&"far"]
		assert_bool(far.shared).override_failure_message("%s does not show the shared sky" % st.phase).is_true()
		assert_object(far.cur.tex).is_same(src)
		assert_that(far.cur.region.position).is_equal(Vector2(ArenaStack.SHARED_CROP[st.phase]))
		assert_bool(Rect2(Vector2.ZERO, Vector2(ArenaStack.SHARED_SIZE)).encloses(far.cur.region)).is_true()
		assert_int(far.z_index).is_less(-4)  # behind Desire, its wings and its light
	assert_that(_room.arena_fall.layers[&"far"].cur.region.position).is_not_equal(_room.arena_ledge.layers[&"far"].cur.region.position)
	# the sky's own four pictures: the Hall only ever sees the storm (the god is hidden until the Cloister's 66% stage), the Fall ends on the dawn
	assert_array([0, 1, 2, 3].map(func(s: int) -> int: return ArenaStack.sky_state(&"chamber", s))).is_equal([0, 0, 0, 0])
	assert_array([0, 1, 2, 3].map(func(s: int) -> int: return ArenaStack.sky_state(&"ledge", s))).is_equal([0, 1, 2, 2])
	assert_array([0, 1, 2, 3].map(func(s: int) -> int: return ArenaStack.sky_state(&"fall", s))).is_equal([0, 1, 3, 3])
	# the stage signal reaches the right stack only
	Events.boss_stage_changed.emit(_room.desire, &"ledge", 2)
	assert_int(_room.arena_ledge.stage).is_equal(2)
	assert_int(_room.arena_fall.stage).is_equal(0)
	Events.boss_stage_changed.emit(_room.desire, &"fall", 1)
	assert_int(_room.arena_fall.stage).is_equal(1)
	for ph: StringName in [&"ledge", &"fall"]:
		for layer: StringName in (ArenaStack.SIZES[ph] as Dictionary).keys():
			for s: int in 4:
				assert_str(ArenaBlockout.what(ph, layer, s)).override_failure_message("%s %s s%d has no label" % [ph, layer, s]).is_not_equal(String(layer))


# ------------------------------------------------------------------ the depth timeline (section 6.1)
func _timeline() -> FallTimeline:
	var t: FallTimeline = auto_free(FallTimeline.new()) as FallTimeline
	add_child(t)
	return t


## Scrolls `px` further in steps of `step`, at progress `p`.
func _run(t: FallTimeline, px: int, p: float, step: int = 8) -> void:
	var done: int = 0
	while done < px:
		done += step
		t.scrolled += step
		t.p = p
		t._fill()


func _landmarks(t: FallTimeline) -> Array[int]:
	var out: Array[int] = []
	for seg: Dictionary in t.history:
		if seg["kind"] == &"landmark":
			out.append(int(seg["band"]))
	return out


func test_no_landmark_repeats_and_no_filler_runs_twice_in_a_row() -> void:
	var t: FallTimeline = _timeline()
	# band 1 is pinned under the deck: at scroll 0 it is the still art at world y 432..1440, under the whole Cloister
	assert_that(t.seg_rect(t.history[0])).is_equal(Rect2(1344.0, 432.0, 1392.0, 1008.0))
	assert_int(int(t.history[0]["band"])).is_equal(1)
	# a whole fall: the progress goes 0 to 1 over the nominal 6000 px
	for i: int in 750:
		_run(t, 8, float(i) / 749.0)
	_run(t, 1200, 1.0)
	assert_array(_landmarks(t)).override_failure_message("landmarks entered: %s" % str(_landmarks(t))).is_equal([1, 2, 3, 4, 5, 6, 7, 8])
	var last_mark_end: int = -100000
	var last_filler: Vector2i = Vector2i(-1, -1)
	var variants: Dictionary[int, Dictionary] = {}
	var y_next: int = 0
	for seg: Dictionary in t.history:
		assert_int(int(seg["y0"])).is_equal(y_next)  # the strip has no hole and no overlap
		y_next += int(seg["h"])
		if seg["kind"] == &"landmark":
			if int(seg["band"]) > 1:
				assert_int(int(seg["y0"]) - last_mark_end).override_failure_message("band %d's landmark is %d px after the last one" % [int(seg["band"]), int(seg["y0"]) - last_mark_end]).is_greater_equal(FallTimeline.MIN_GAP_PX)
			last_mark_end = int(seg["y0"]) + int(seg["h"])
			last_filler = Vector2i(-1, -1)
		else:
			var f: Vector2i = Vector2i(int(seg["band"]), int(seg["variant"]))
			assert_that(f).override_failure_message("filler %s ran twice in a row" % f).is_not_equal(last_filler)
			last_filler = f
			assert_int(absi(int(seg["dx"]))).is_less_equal(FallTimeline.JITTER_PX)
			if not variants.has(f.x):
				variants[f.x] = {}
			variants[f.x][f.y] = true
	# a long stay in one band shows all three variants of its filler
	var t2: FallTimeline = _timeline()
	_run(t2, 6000, 0.05)
	var seen: Dictionary[int, bool] = {}
	for seg: Dictionary in t2.history:
		if seg["kind"] == &"filler":
			seen[int(seg["variant"])] = true
	assert_int(seen.size()).is_equal(FallTimeline.VARIANTS)
	assert_array(_landmarks(t2)).is_equal([1])  # ... and its landmark never comes back


func test_a_landmark_is_never_skipped_when_the_progress_runs_ahead() -> void:
	var t: FallTimeline = _timeline()
	_run(t, 7000, 1.0)  # Desire is burst down at once: p is at the ground from the first tick
	assert_array(_landmarks(t)).is_equal([1, 2, 3, 4, 5, 6, 7, 8])  # every landmark still enters, in order ...
	var fillers: int = 0
	for seg: Dictionary in t.history:
		if seg["kind"] == &"filler":
			fillers += 1
	assert_int(fillers).override_failure_message("%d fillers: filler was not skipped" % fillers).is_less(20)  # ... and only the filler is skipped
	assert_str(String(FallTimeline.BANDS[3]["landmark"])).contains("DRILL")
	assert_int(FallTimeline.band_at(0.0)).is_equal(1)
	assert_int(FallTimeline.band_at(0.34)).is_equal(4)
	assert_int(FallTimeline.band_at(0.5)).is_equal(5)
	assert_int(FallTimeline.band_at(1.0)).is_equal(8)


# ------------------------------------------------------------------ the turn and the parallax (sections 6.2, 6.3)
func test_the_turn_slides_the_cliff_out_and_swings_the_sky_in_once() -> void:
	var t: FallTimeline = _timeline()
	var started: Array[int] = []
	t.turn_started.connect(func(n: int) -> void: started.append(n))
	assert_float(t.strip_dx()).is_equal(0.0)
	assert_float(t.sky_dx()).is_equal(FallTimeline.TURN_SKY_PX)  # before the turn the far sky sits 160 px east
	assert_float(t.left_limit()).is_equal(2640.0)
	assert_float(t.receded_k()).is_equal(0.0)
	t.turn(90)
	t.turn(30)  # a second call is ignored
	assert_array(started).is_equal([90])
	var last_dx: float = 0.0
	for i: int in 96:
		await _wait(1)
		assert_float(t.strip_dx()).is_less_equal(last_dx)  # it only ever slides out
		last_dx = t.strip_dx()
		if i == 24:
			assert_float(t.receded_k()).is_equal(0.0)  # the receded cliff waits for the first third
			assert_float(t.strip_dx()).is_between(-FallTimeline.TURN_STRIP_PX + 1.0, -1.0)  # ... while the strip is on its way out
		if i == 66:
			assert_float(t.strip_dx()).is_equal(-FallTimeline.TURN_STRIP_PX)  # the strip is out after two thirds ...
			assert_float(t.left_limit()).is_equal(2736.0)  # ... and the camera's left limit went with it
			assert_float(t.sky_dx()).is_greater(0.0)  # the sky is still coming in
	assert_float(t.turn_u).is_equal(1.0)
	assert_float(t.sky_dx()).is_equal(0.0)
	assert_float(t.receded_k()).is_equal(1.0)
	# the strip's pieces are out of the fall's view: their right edge is 200 px west of the cliff's plane
	assert_float(t.seg_rect(t.segments[0]).end.x).is_less_equal(2736.0 - 200.0 + float(FallTimeline.JITTER_PX))


func test_the_horizon_rises_by_progress_only_and_the_far_sky_follows_the_timeline() -> void:
	F2Tunables.set_value(&"sky_r18", false)  # Run 18 lead: it reads the debris field's scroll, which Run 18's winged Fall pauses (open sky)
	await _load(3, true)
	var t: FallTimeline = _room.timeline
	var far: ArenaStack.Layer = _room.arena_fall.layers[&"far"]
	assert_object(t.far_layer).is_same(far)
	assert_float(far.shift.x).is_equal(FallTimeline.TURN_SKY_PX)
	_room.hero.set_physics_process(false)  # he hangs where he is: the camera, and so the parallax, stay still
	await _wait(90)
	var y0: float = far.position.y
	# scrolling alone never moves the horizon
	await _wait(120)
	assert_int(_room.field.scrolled).is_greater(100)
	assert_int(t.scrolled).is_equal(_room.field.scrolled)  # the strip steps on the debris field's own counter
	assert_int(t.horizon_px).is_equal(0)
	# progress does: 96 px between p 0.50 and 1.00, never more
	_room.desire.health.hp = maxi(1, int(float(_room.desire.health.max_hp) * 0.25))
	await _wait(260)
	assert_float(t.p).is_equal_approx(0.75, 0.02)
	assert_int(t.horizon_px).is_between(44, 52)
	assert_bool(t.turned).is_true()  # past half way it has turned (lane E calls it at 0.50; the room's fallback is 0.55)
	assert_float(far.shift.x).is_equal(0.0)
	assert_float(far.shift.y).is_equal(-float(t.horizon_px))
	assert_float(far.position.y).is_less(y0)
	assert_that(_room.cam.room_rect.position.x).is_equal(2736.0)  # the camera's left limit is the box's edge after the turn
	assert_int(t.sun_px).is_less_equal(int(FallTimeline.SUN_RISE_PX))
	# the far plate still covers the view after its swing and its rise
	var view: Rect2 = Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	assert_bool(Rect2(far.position, Vector2(far.size)).encloses(view)).is_true()


# ------------------------------------------------------------------ the colour script (section 5)
func test_the_colour_script_is_whole_and_every_colour_is_in_the_palette() -> void:
	var d: Dictionary = ColourScript.data()
	assert_int(int(d["blend_f"])).is_equal(90)
	for ph: String in ["chamber", "ledge", "fall"]:
		var rows: Array = (d["phases"] as Dictionary)[ph] as Array
		assert_int(rows.size()).is_equal(4)
		for s: int in 4:
			var r: Dictionary = ColourScript.row(StringName(ph), s)
			assert_bool(r.is_empty()).override_failure_message("%s s%d has no row" % [ph, s]).is_false()
			var names: Array[String] = [String((r["grade"] as Array)[0]), String(r["key"]), String(r["fog"])]
			for v: Variant in (r["sky"] as Array):
				names.append(String(v))
			for v: Variant in (r["accents"] as Array):
				names.append(String(v))
			var cue: Dictionary = r["cue"] as Dictionary
			if int(cue["f"]) > 0:
				names.append(String(cue["colour"]))
				assert_bool(String(cue["layer"]) in ["far", "mid_far", "mid_near", "light"]).override_failure_message("%s s%d: a cue must light one layer" % [ph, s]).is_true()
				assert_int(int(cue["f"])).is_less_equal(10)  # a few ticks: never a held flash
			for n: String in names:
				assert_bool(ColourScript.has_name(n)).override_failure_message("%s s%d: '%s' is not in art/palette.json" % [ph, s, n]).is_true()
			assert_float(float((r["grade"] as Array)[1])).is_between(0.0, 50.0)
			# gold means parry only: never in a background's script
			for n: String in names:
				assert_bool(n in ["ichor_3", "ichor_4"]).override_failure_message("%s s%d uses parry gold" % [ph, s]).is_false()
			if s > 0:
				assert_bool(int(cue["f"]) > 0).override_failure_message("%s s%d has no cue" % [ph, s]).is_true()


func test_a_stage_change_blends_over_90_ticks_and_lights_one_layer() -> void:
	await _load(1, true)
	var cs: ColourScript = _room.colour
	assert_str(String(cs.phase)).is_equal("chamber")
	var s0: Array[Color] = ColourScript.colours_of(ColourScript.row(&"chamber", 0))
	var s1: Array[Color] = ColourScript.colours_of(ColourScript.row(&"chamber", 1))
	assert_that(cs.grade).is_equal(s0[0])
	assert_that(cs.grade).is_not_equal(Color.WHITE)  # a tint, not nothing
	assert_that(_room.arena.layers[&"mid_far"].cur.modulate).is_equal(s0[0])  # the plates take the grade ...
	assert_that(_room.arena.layers[&"light"].cur.modulate).is_equal(s0[1])  # ... and the light layer the key
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 1)
	assert_int(cs.blend_left).is_equal(90)
	assert_int(cs.cues).is_equal(1)
	# the cue lights ONE layer (the rose window's shaft), for 2 ticks, and no other
	var lit: Array[StringName] = []
	for id: StringName in ArenaStack.LAYERS:
		if _room.arena.layers[id].cue_f > 0:
			lit.append(id)
	assert_array(lit).is_equal([&"light"])
	assert_that(_room.arena.layers[&"light"].cur.modulate).is_equal(ColourScript.named("white"))
	await _wait(45)
	assert_int(_room.arena.layers[&"light"].cue_f).is_equal(0)
	assert_that(cs.grade).is_not_equal(s0[0])  # half way: between the two rows
	assert_that(cs.grade).is_not_equal(s1[0])
	await _wait(50)
	assert_int(cs.blend_left).is_equal(0)
	assert_that(cs.grade).is_equal(s1[0])
	assert_that(cs.key).is_equal(s1[1])
	var sky1: Array[Color] = [s1[2], s1[3], s1[4]]
	assert_array(_room.arena.layers[&"far"].sky).is_equal(sky1)  # the blockout sky is in the stage's colours
	# another phase's stage is not this one's
	Events.boss_stage_changed.emit(_room.desire, &"fall", 2)
	assert_int(cs.blend_left).is_equal(0)
	# the dawn blends slower
	assert_int(int(ColourScript.row(&"fall", 3)["blend_f"])).is_equal(120)
	# off: the layers keep their own colours
	F2Tunables.set_value(ColourScript.ROW, false)
	await _wait(2)
	assert_that(_room.arena.layers[&"mid_far"].cur.modulate).is_equal(Color.WHITE)


func test_the_tell_hold_is_the_moves_own_tell() -> void:
	assert_int(FinaleRoom.tell_ticks_of(&"lunge")).is_equal(44 + 6)  # the contract's tell_ticks for the Snatch, plus the blow's first ticks
	assert_int(FinaleRoom.tell_ticks_of(&"no_such_move")).is_equal(FinaleRoom.TELL_HOLD_F)
	await _load(1)
	Events.boss_move_started.emit(_room.desire, &"lunge")
	assert_int(_room.cam.tell_f).is_equal(50)
