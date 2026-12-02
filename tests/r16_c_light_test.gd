extends GdUnitTestSuite
## Run 16 lane C, session 3: light.
##   the colour script in the PLAIN game (blockout off): a stage change blends the grade of the whole picture, the Hall's shaft, the hero's rim
##   and the flat sky, with one cue on the shaft or the sky layer; what stands behind the fighters is never brighter than lavender
##   labels on their own switch, off by default
##   nothing round on Desire: its halo light is off in the finale and it throws no glow
##   glows are stepped rings with dithered borders: no smooth ramps in a light's picture, GLOW LOOK 4 by default
##   the Hall's shaft: one clean dither from the window to the floor, a quarter of the pixels at most
##   the floor's mirror: its dither is on world pixels
##   the camera: during a tell Desire stays whole in the frame even with him far above it

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false
	ArenaStack.art_dir = "user://r16c_light_test/empty/"


func after_test() -> void:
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


func _light() -> FinaleLight:
	return _room.get_node(^"FinaleLight") as FinaleLight


func _lamps_on(fl: FinaleLight) -> int:
	var n: int = 0
	for l: FinaleLight.Lamp in fl.lamps:
		if l.lit:
			n += 1
	return n


func _close(a: Color, b: Color, eps: float = 0.02) -> bool:
	return absf(a.r - b.r) < eps and absf(a.g - b.g) < eps and absf(a.b - b.b) < eps


# ------------------------------------------------------------------ the colour script in the plain game
func test_the_plain_hall_changes_with_the_stage() -> void:
	await _load(1, false)
	var fl: FinaleLight = _light()
	var s0: Array[Color] = ColourScript.colours_of(ColourScript.row(&"chamber", 0))
	var s1: Array[Color] = ColourScript.colours_of(ColourScript.row(&"chamber", 1))
	assert_bool(_room.arena.showing()).is_false()  # no plates, no paintings: the plain game
	await _wait(120)
	assert_bool(_close(fl.shaft.color, s0[1])).override_failure_message("the shaft is %s, the key %s" % [fl.shaft.color, s0[1]]).is_true()
	assert_bool(_close(_room.colour.screen_grade, s0[0])).is_true()  # the grade of the whole picture
	assert_bool(_close(_room.dressing.shaft_col, s0[1])).is_true()
	# Run 16 C s3: the Hall's lamps (light only, an ordered dither like the shaft's): five warm fans at the first stage, no wine light
	assert_int(fl.lamps.size()).is_equal(5)
	assert_int(_lamps_on(fl)).is_equal(5)
	assert_bool(_close(fl.lamps[0].col, ColourScript.named("ichor_1"))).is_true()
	assert_int(fl.lamps[0].pool(false)).is_greater(120)  # a pool of light under the lamp ...
	assert_int(fl.lamps[0].pool(false)).is_less(fl.lamps[0].drop * fl.lamps[0].bottom_half / 2)  # ... short and thin: under a quarter of its fan's pixels
	assert_int(fl.lamps[0].drop).is_less(80)  # a pool, not a fan down the wall (session 3's was 210 px)
	assert_bool(fl.wine.visible).is_false()
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 1)
	# the ONE cue: the window's shaft goes white for 2 ticks; the picture's grade has not jumped
	assert_int(fl.cue_f).is_greater(0)
	await _wait(2)
	assert_bool(_close(fl.shaft.color, ColourScript.named("white"))).is_true()
	assert_bool(_close(_room.colour.screen_grade, s0[0], 0.03)).is_true()
	await _wait(200)
	assert_int(fl.cue_f).is_equal(0)
	assert_bool(_close(fl.shaft.color, s1[1])).is_true()  # the key light is the new stage's
	assert_bool(_close(_room.colour.screen_grade, s1[0])).override_failure_message("grade %s, wanted %s" % [_room.colour.screen_grade, s1[0]]).is_true()
	assert_that(s1[0]).is_not_equal(s0[0])
	# the hero's rim follows the key and never falls under steel at 60%
	var rim: Color = fl.rig.hero_outline_color
	assert_bool(_close(rim, ColourScript.rim_for(s1[1]))).is_true()
	assert_float(ColourScript.luma(rim)).is_greater_equal(ColourScript.luma(ColourScript.named("steel")) * 0.6 - 0.001)
	# Run 20 triage: the all-round outline was removed on purpose in Run 19 (GG: no body aura; F2 LIGHT > NO HERO OUTLINE, RETIRE_LIST R20-1)
	assert_float(fl.rig.hero_outline).is_equal(0.0)  # Run 22 (R22-L12): NO HERO OUTLINE retired (always)
	# ... and a rim the plates cannot match: every stage's rim is clearly lighter than lavender, the brightest the band behind him may be
	for ph0: String in ["chamber", "ledge", "fall"]:
		for s: int in 4:
			var k: Color = ColourScript.colours_of(ColourScript.row(StringName(ph0), s))[1]
			assert_float(ColourScript.luma(ColourScript.rim_for(k))).override_failure_message("%s s%d: his rim is no lighter than the plates may be" % [ph0, s]).is_greater_equal(ColourScript.luma(ColourScript.named("lavender")) * ColourScript.RIM_OVER - 0.001)
	# session 4: the wall itself is lit cold at this stage (blue lifted, red held back): a tint the black stone can show
	assert_float(_room.back_wall.modulate.b).is_greater(1.15)
	assert_float(_room.back_wall.modulate.r).is_less(0.95)
	assert_float(_room.back_wall.modulate.b).override_failure_message("the wall is a blue room, not a cold cast").is_less(1.4)
	# "the lamps dying to cold": they went out one by one until two are left, and those took the cold key
	assert_int(fl.lamps_lit).is_equal(2)
	assert_int(_lamps_on(fl)).is_equal(2)
	assert_bool(_close(fl.lamps[FinaleLight.LAMP_ORDER[0]].col, s1[1], 0.04)).is_true()
	assert_bool(fl.wine.visible).is_false()
	# the window breaks: one lamp left, and the wine-red light comes through the window
	Events.boss_stage_changed.emit(_room.desire, &"chamber", 2)
	await _wait(10)
	assert_int(_lamps_on(fl)).override_failure_message("a lamp went out at once: they die one every %d ticks" % FinaleLight.LAMP_OUT_F).is_equal(2)
	await _wait(120)
	assert_int(_lamps_on(fl)).is_equal(1)
	assert_bool(fl.wine.visible).is_true()
	assert_float(_room.back_wall.modulate.r).override_failure_message("the wall is not wine at the Hall's third stage").is_greater(1.2)  # wine on the wall
	assert_float(_room.back_wall.modulate.r).override_failure_message("the wall is a crimson room, not a wine cast").is_less(1.45)
	assert_float(_room.back_wall.modulate.g).is_less(0.95)
	assert_float(fl.wine_k).is_greater(0.5)
	assert_bool(_close(fl.wine.modulate, ColourScript.named("desire_wine"))).is_true()  # the palette's wine ...
	assert_float(ColourScript.luma(fl.wine.modulate)).is_less(ColourScript.luma(ColourScript.named("ferrum_3")) * 0.6)  # ... far under the danger crimson
	assert_float(FinaleLight.WINE_E[3]).is_greater(FinaleLight.WINE_E[2])
	assert_int(FinaleLight.LAMPS_LIT[3]).is_equal(1)  # the last lamp stays: it is what shows through the breach from the Lip
	assert_int(fl.wine.bottom_half).is_less_equal(80)  # session 4: the wedge is half as wide (it covered a third of the screen)
	# the grade is a mild tint, never a dark filter (he always reads), and it only multiplies: light over 1.0 passes untouched in the shader
	for ph: String in ["chamber", "ledge", "fall"]:
		for s: int in 4:
			var g: Color = ColourScript.colours_of(ColourScript.row(StringName(ph), s))[0]
			assert_float(minf(g.r, minf(g.g, g.b))).override_failure_message("%s s%d grade %s is too dark" % [ph, s, g]).is_greater_equal(0.75)
	# off: back to the room's own look
	F2Tunables.set_value(ColourScript.ROW, false)
	await _wait(120)
	assert_bool(_close(_room.colour.screen_grade, Color.WHITE)).is_true()
	assert_bool(_close(fl.shaft.color, FinaleLight.SHAFT_IVORY)).is_true()


func test_the_plain_sky_takes_the_stage_and_stays_under_lavender() -> void:
	await _load(2, false)
	var fl: FinaleLight = _light()
	await _wait(150)
	var s0: Array[Color] = ColourScript.colours_of(ColourScript.row(&"ledge", 0))
	var top: Vector3 = fl.sky_mat.get_shader_parameter(&"top") as Vector3
	assert_bool(_close(Color(top.x, top.y, top.z), s0[2], 0.03)).override_failure_message("sky top %s, the script's %s" % [top, s0[2]]).is_true()
	Events.boss_stage_changed.emit(_room.desire, &"ledge", 2)
	assert_int(fl._flash_f).is_greater(0)  # the cue outside: the sky layer alone
	# Run 16 C s4: the Cloister's cue is a stroke of lightning: it lights ONE layer of the stack, the far sky, for a few ticks
	assert_int(fl.strikes).is_equal(1)
	assert_int(_room.arena_ledge.layers[&"far"].cue_f).is_equal(FinaleLight.STRIKE_F)
	assert_float(_room.arena_ledge.layers[&"far"].cue_color.b).is_greater(1.0)  # a lift (light), not a tint
	for id: StringName in [&"mid_far", &"mid_near", &"fg", &"light"]:
		assert_int(_room.arena_ledge.layers[id].cue_f).override_failure_message("lightning lit the %s layer too" % id).is_equal(0)
	# with the colour script OFF the sunset's cloud is violet too (it was the danger crimson's ramp)
	assert_str(String(FinaleLight.MOODS[&"sunset"][2])).is_equal("5b3d6e")
	await _wait(260)
	var s2: Array[Color] = ColourScript.colours_of(ColourScript.row(&"ledge", 2))
	top = fl.sky_mat.get_shader_parameter(&"top") as Vector3
	assert_bool(_close(Color(top.x, top.y, top.z), s2[2], 0.03)).is_true()
	# never brighter than lavender behind the fighters: every stage's horizon and fog, as the plain sky and the plates show them
	var cap: float = ColourScript.luma(ColourScript.named("lavender"))
	for ph: String in ["chamber", "ledge", "fall"]:
		for s: int in 4:
			var c: Array[Color] = ColourScript.colours_of(ColourScript.row(StringName(ph), s))
			assert_float(ColourScript.luma(ColourScript.capped(c[3]))).is_less_equal(cap + 0.001)
			assert_float(ColourScript.luma(ColourScript.capped(c[4]))).is_less_equal(cap + 0.001)
	var dawn: Color = ColourScript.colours_of(ColourScript.row(&"fall", 3))[3]
	assert_float(ColourScript.luma(dawn)).is_greater(cap)  # the dawn's own colour IS brighter: the cap is what keeps it behind them
	var capped: Color = ColourScript.capped(dawn)
	assert_float(capped.r).is_greater(capped.b)  # ... and it keeps its hue: still warm


# ------------------------------------------------------------------ labels
func test_labels_are_their_own_switch_and_off_by_default() -> void:
	await _load(1, true)
	assert_bool(bool(F2Tunables.row(ArenaStack.LABEL_ROW)["default"])).is_false()
	for id: StringName in ArenaStack.LAYERS:
		assert_bool(_room.arena.layers[id].cur.visible).is_true()  # the plates are there ...
		assert_bool(_room.arena.layers[id].tag.visible).override_failure_message("%s shows its label" % id).is_false()  # ... clean
	F2Tunables.set_value(ArenaStack.LABEL_ROW, true)
	await _wait(2)
	for id: StringName in ArenaStack.LAYERS:
		assert_bool(_room.arena.layers[id].tag.visible).is_true()
	F2Tunables.set_value(ArenaStack.ROW, false)  # labels never show without the plates
	await _wait(2)
	for id: StringName in ArenaStack.LAYERS:
		assert_bool(_room.arena.layers[id].tag.visible).is_false()


# ------------------------------------------------------------------ nothing round on Desire
func test_desire_carries_no_round_light_and_throws_no_glow() -> void:
	await _load(1, false)
	await _wait(10)
	assert_bool(_room.desire.halo_light.enabled).override_failure_message("Desire's round halo light is on in the finale").is_false()
	var pg: PostGrade = get_tree().get_first_node_in_group(&"post_grade") as PostGrade
	assert_object(pg).is_not_null()
	pg._sync()
	assert_float(float(pg.mat.get_shader_parameter(&"boss_keep"))).is_equal(0.0)
	# its glow box is its real body, not a fixed box over its feet
	var box: Vector4 = pg.mat.get_shader_parameter(&"boss_box") as Vector4
	var body: Rect2 = _room.desire.body_rect()
	var t: Transform2D = get_viewport().get_canvas_transform()
	assert_float(box.x).is_less_equal((t * body.position).x)
	assert_float(box.z).is_greater_equal((t * body.end).x)
	assert_float(box.y).is_less_equal((t * body.position).y)


# ------------------------------------------------------------------ stepped rings, no smooth ramps
func _levels(img: Image) -> int:
	var seen: Dictionary[int, bool] = {}
	for y: int in img.get_height():
		for x: int in img.get_width():
			seen[img.get_pixel(x, y).r8] = true
	return seen.size()


func test_light_pictures_are_a_few_flat_steps() -> void:
	assert_int(_levels(BandedLight.soft_texture(38).get_image())).is_between(3, BandedLight.SOFT_STEPS + 1)  # black + 4 rings (it was 32 greys)
	assert_int(_levels(SkyShaft.shaft_texture(198, 10, 34, 16).get_image())).is_between(3, 4)
	assert_int(_levels(BandedLight.band_texture(60, 3).get_image())).is_less_equal(4)
	# the step function: flat, monotone, and it only dithers in the last part before a step
	var last: float = 0.0
	for i: int in 101:
		var v: float = BandedLight.stepped(float(i) / 100.0, 0, 0)
		assert_float(v).is_greater_equal(last)
		last = v
	assert_float(BandedLight.stepped(0.30, 1, 1)).is_equal(BandedLight.stepped(0.30, 2, 3))  # inside a step: the same everywhere
	var both: Dictionary[float, bool] = {}
	for y: int in 4:
		for x: int in 4:
			both[BandedLight.stepped(0.48, x, y)] = true
	assert_int(both.size()).is_equal(2)  # at a border: the two neighbouring steps, by the Bayer mask
	assert_float(PostGrade.LOOK_DEFAULT).is_equal(4.0)
	var src: String = FileAccess.get_file_as_string("res://game/shaders/post_grade.gdshader")
	assert_str(src).contains("glow_mode == 4")


func test_the_halls_shaft_is_one_clean_dither() -> void:
	await _load(1, false)
	await _wait(8)
	var d: ChamberDressing = _room.dressing
	d.draw_shaft_band(null)  # counts the band's lit pixels (nothing is drawn without a canvas)
	assert_int(d.shaft_pixels).is_greater(600)
	var area: float = 0.0
	for y: int in range(ChamberDressing.SHAFT_TOP, ChamberDressing.AREA.y):
		area += 2.0 * d._shaft_half(float(y - ChamberDressing.SHAFT_TOP) / float(ChamberDressing.AREA.y - ChamberDressing.SHAFT_TOP))
	assert_float(float(d.shaft_pixels) / area).override_failure_message("%.0f%% of the band is lit" % (100.0 * float(d.shaft_pixels) / area)).is_between(0.06, 0.2)  # it was about 30%
	for zone: Array in ChamberDressing.SHAFT_DENSITY:
		for third: int in 2:
			assert_int(int(zone[third])).is_greater_equal(int(zone[third + 1]))  # never denser lower down, and no step bigger than one level
			assert_int(int(zone[third]) - int(zone[third + 1])).is_less_equal(1)
	assert_int(FinaleLight.SHAFT_DROP).is_greater_equal(ChamberDressing.AREA.y - ChamberDressing.SHAFT_TOP - 40)  # the light covers the whole shaft


func test_the_floors_mirror_dithers_on_world_pixels() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/shaders/wet_floor.gdshader")
	assert_str(src).contains("ivec2 wp = ivec2(int(floor(wx)), int(row));")
	assert_bool(src.contains("bayer4(p)") or src.contains("bayer4(p +")).override_failure_message("a dither on screen pixels is left in the mirror").is_false()


# ------------------------------------------------------------------ the camera during a tell
func test_a_tell_keeps_desire_in_the_frame_with_him_far_above() -> void:
	await _load(1, false)
	var fy: float = FinaleRoom.FLOOR_Y
	_room.desire.set(&"_fx", 760.0)
	_room.desire.set(&"_fy", fy)
	_room.desire.global_position = Vector2(760.0, fy)
	_room.hero.set_physics_process(false)
	_room.hero.global_position = Vector2(600.0, fy - 330.0)
	await _wait(120)
	var view: Rect2 = Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	assert_bool(view.encloses(_room.desire.body_rect())).is_false()  # no tell: he wins, as before
	assert_bool(view.has_point(_room.hero.global_position + Vector2(0.0, -24.0))).is_true()
	_room.cam.tell_hold(200)
	await _wait(120)
	view = Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	assert_bool(view.encloses(_room.desire.body_rect())).override_failure_message("Desire is not whole in the frame during a tell: view %s, body %s" % [view, _room.desire.body_rect()]).is_true()
	assert_bool(view.has_point(_room.hero.global_position)).is_true()  # his feet are still in: he shows as far as he fits
