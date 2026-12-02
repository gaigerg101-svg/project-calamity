extends GdUnitTestSuite
## Run 18 lane C: the original Hall (composed from the kit, tools/r18/hall.py) and the world touches (game/world/lighting/world_touches.gd).
##   - the Hall's layers exist at the stack's sizes, alpha 0/255, `far` fully opaque; every one is listed in art/kit/provenance.json;
##   - the finale room carries the touches; each touch is an F2 switch on tab WORLD and switching it off stops it at once;
##   - the candles are lights (PointLight2D) and flicker; the shafts' picture is cached (one per light level).

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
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
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(3)


func test_the_hall_layers_are_original_and_sized() -> void:
	var prov: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/kit/provenance.json")) as Dictionary
	for id: String in ["far", "mid_far", "mid_near"]:
		var path: String = "res://art/arenas/chamber/s0/%s.png" % id
		assert_bool(ResourceLoader.exists(path)).override_failure_message("missing " + path).is_true()
		var img: Image = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		# mid_near is the nave wall at the room's speed (its windows stand over lane A's Glass Rain columns): the size of the Hall's view
		var want: Vector2i = Vector2i(FinaleRoom.CHAMBER_VIEW.size) if id == "mid_near" else ArenaStack.SIZES[&"chamber"][StringName(id)]
		assert_object(img.get_size()).is_equal(want)
		var opaque_far: bool = true
		for y: int in range(0, img.get_height(), 3):
			for x: int in range(0, img.get_width(), 3):
				var a: float = img.get_pixel(x, y).a
				assert_bool(a == 0.0 or a == 1.0).is_true()
				if a == 0.0:
					opaque_far = false
		if id == "far":
			assert_bool(opaque_far).is_true()
		assert_bool(prov.has("art/arenas/chamber/s0/%s.png" % id)).is_true()
		assert_that((prov["art/arenas/chamber/s0/%s.png" % id] as Dictionary)["mockup"]).is_null()


func test_the_tall_windows_stand_at_fixed_world_x() -> void:
	await _load(1)
	var l: ArenaStack.Layer = _room.arena.layers[&"mid_near"]
	await _wait(2)
	assert_float(l.rate.x).is_equal_approx(1.0, 0.001)  # it moves with the room: a window's world x never changes
	var lj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldTouches.LIGHTS_JSON)) as Dictionary
	assert_int((lj["windows_world_x"] as Array).size()).is_greater_equal(3)


func test_the_touches_are_in_the_finale_and_switch_off() -> void:
	await _load(1)
	var w: WorldTouches = _room.get_node_or_null(^"WorldTouches") as WorldTouches
	assert_object(w).is_not_null()
	for id: StringName in WorldTouches.TOUCHES:
		assert_bool(F2Tunables.has(StringName("r18c_" + String(id)))).is_true()
	await _wait(4)
	assert_int(w.shafts_drawn).is_greater(0)
	assert_int(w.pools_drawn).is_greater(0)
	F2Tunables.set_value(&"r18c_hall_shafts", false)
	F2Tunables.set_value(&"r18c_hall_pools", false)
	await _wait(3)
	assert_int(w.shafts_drawn).is_equal(0)
	assert_int(w.pools_drawn).is_equal(0)


func test_the_candles_are_lights_that_flicker() -> void:
	await _load(1)
	var w: WorldTouches = _room.get_node_or_null(^"WorldTouches") as WorldTouches
	var lights: Array[Node] = w.find_children("*", "PointLight2D", true, false)
	lights.append_array(_room.arena.find_children("Candle*", "PointLight2D", true, false))
	lights.append_array(_room.hall_set.find_children("Candle*", "PointLight2D", true, false))
	assert_int(lights.size()).is_greater_equal(2)
	var l: PointLight2D = lights[0] as PointLight2D
	var seen: Dictionary[float, bool] = {}
	for i: int in 40:
		await _wait(1)
		seen[snappedf(l.energy, 0.001)] = true
	assert_int(seen.size()).is_greater(1)
	F2Tunables.set_value(&"r18c_hall_candles", false)
	await _wait(2)
	assert_bool(l.visible).is_false()


func test_the_cloister_is_original_and_its_touches_switch_off() -> void:
	var prov: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/kit/provenance.json")) as Dictionary
	for p: String in ["art/arenas/ledge/s0/mid_far.png", "art/arenas/ledge/s0/mid_near.png", "art/arenas/shared/s0/far.png", "art/arenas/shared/s1/far.png"]:
		assert_bool(FileAccess.file_exists("res://" + p)).override_failure_message("missing " + p).is_true()
		assert_bool(prov.has(p)).is_true()
	assert_bool(ResourceLoader.exists("res://art/arenas/ledge/pieces/edge_under.png")).is_true()  # the Edge rests on ribs, never on air
	await _load(2)
	var w: WorldTouches = _room.get_node_or_null(^"WorldTouches") as WorldTouches
	await _wait(30)
	var lanterns: Array[Node] = _room.find_children("Lantern*", "PointLight2D", true, false)
	assert_int(lanterns.size()).is_greater(0)
	assert_int(w.splashes_drawn).is_greater(0)
	F2Tunables.set_value(&"r18c_clo_splashes", false)
	await _wait(10)
	assert_int(w.splashes_drawn).is_equal(0)
	F2Tunables.set_value(&"r18c_clo_lanterns", false)
	await _wait(2)
	assert_bool((lanterns[0] as PointLight2D).visible).is_false()


func test_the_outside_mask_never_covers_the_cloister_sky() -> void:
	await _load(2)
	await _wait(10)
	if is_instance_valid(_room.mask):
		assert_bool(_room.mask.visible).is_false()


func test_the_fall_the_bottom_and_the_intros_are_original() -> void:
	var prov: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/kit/provenance.json")) as Dictionary
	var want: Array[String] = ["art/arenas/fall/strip/b1_landmark.png", "art/arenas/fall/strip/b4_filler_a.png", "art/arenas/fall/clouds/c0_0.png",
		"art/arenas/fall/clouds/c2_2.png", "art/arenas/fall/ground/bottom.png", "art/arenas/opening/sky.png", "art/arenas/landing/far.png",
		"art/arenas/ledge/s1/mid_near.png", "art/arenas/ledge/s2/mid_near.png", "art/arenas/shared/s3/far.png"]
	for p: String in want:
		assert_bool(FileAccess.file_exists("res://" + p)).override_failure_message("missing " + p).is_true()
		assert_bool(prov.has(p)).override_failure_message("no maker for " + p).is_true()
	var b: Image = (load("res://art/arenas/fall/ground/bottom.png") as Texture2D).get_image()
	# Run 20 triage: Run 19 repainted the Bottom taller on purpose (RETIRE_LIST R20-2); the frame keeps its width and reaches past the ground line
	assert_int(b.get_width()).is_equal(1184)
	assert_int(b.get_height()).is_greater_equal(662)
	assert_int(int(FinaleRoom.GROUND_Y - FinaleRoom.BOTTOM_AT.y)).is_equal(561)


func test_the_cloister_view_ends_at_the_edge_tip() -> void:
	assert_float(FinaleRoom.CLOISTER_VIEW.end.x).is_equal(float(FinaleRoom.LEDGE_END))  # the walkway never ends inside the fight's view


class FakeVis:
	extends RefCounted
	var _tell: StringName = &""


class FakeBoss:
	extends Node
	var visual: FakeVis = FakeVis.new()


func test_the_parry_gold_is_not_dulled_by_the_grade() -> void:
	var b: FakeBoss = FakeBoss.new()
	assert_bool(PostGrade.gold_tell(b)).is_false()
	b.visual._tell = &"gold"
	assert_bool(PostGrade.gold_tell(b)).is_true()  # the grade lifts Desire's cap to 1.0 while it shows the parry tell
	b.visual._tell = &"red"
	assert_bool(PostGrade.gold_tell(b)).is_false()
	b.free()


## The lead, walk m8: "the cliff column at the left edge during the fight". In the fight no frame shows the cliff: the fight camera's view
## never reaches west of the cliff's plane, and neither the strip nor the receded band draws a pixel inside it.
func test_the_fall_fight_view_never_shows_the_cliff() -> void:
	await _load(3)
	await _wait(30)
	assert_that(_room.cam.room_rect).is_equal(FinaleRoom.FALL_VIEW_TURNED)
	_room.hero.set_physics_process(false)
	for at: Vector2 in [Vector2(2750.0, 1000.0), Vector2(2760.0, 1380.0), Vector2(3200.0, 1100.0), Vector2(3680.0, 1300.0)]:
		_room.hero.global_position = at
		await _wait(60)
		var view: Rect2 = Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
		assert_float(view.position.x).override_failure_message("the view's left %s is west of the cliff's plane" % view.position.x).is_greater_equal(_room.timeline.cliff_x)
		assert_int(_room.timeline.cliff_px_in_view(view)).override_failure_message("cliff px in the fight view at %s" % at).is_equal(0)
	# also once the fall has scrolled (the room sets `scrolled` from the debris field): the receded band stays off
	_room.timeline.scrolled = 400
	var left_view: Rect2 = Rect2(Vector2(_room.timeline.cliff_x + 40.0, 1000.0), Vector2(640.0, 360.0))
	assert_int(_room.timeline.cliff_px_in_view(left_view)).is_equal(0)


## Lane B: "a 0 M depth label just before the freeze" and "thin dark bars in the storm sky" at the freeze: once Desire is spent the depth
## counter is gone, and at the freeze the footholds go too.
func test_the_depth_and_the_footholds_go_when_the_fall_fight_is_over() -> void:
	await _load(3)
	await _wait(20)
	assert_bool(_room.hud._depth.visible).is_true()
	_room.desire.begin_spent()
	await _wait(4)
	assert_bool(_room.hud._depth.visible).override_failure_message("the depth counter shows after the fight").is_false()
	_room._begin_freeze()
	await _wait(2)
	assert_bool(_room.hud._depth.visible).is_false()
	for fp: FallDebris in _room.field.pieces:
		if is_instance_valid(fp):
			assert_bool(fp.visible).override_failure_message("a foothold shows in the freeze").is_false()


## The lead (Run 18, B3): the Cloister's fight camera keeps BOTH fighters on screen: Desire up the tower face (the Hall's outer east wall over
## the Lip) or far along the deck: the view aims between them, its whole body inside the view and clear of the HUD (top 40 px), him too.
func test_the_cloister_camera_keeps_both_when_it_climbs_the_tower_or_goes_far() -> void:
	await _load(2)
	await _wait(10)
	assert_float(_room.cam.mid_bias_dx).is_equal(FinaleRoom.CLOISTER_MID_DX)
	_room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	_room.hero.set_physics_process(false)
	var cases: Array = [[Vector2(1600.0, 400.0), Vector2(1190.0, 216.0), "on the tower face"],
			[Vector2(1520.0, 400.0), Vector2(1990.0, 300.0), "far along the deck"], [Vector2(2300.0, 400.0), Vector2(1800.0, 280.0), "far behind him"]]
	for cs: Array in cases:
		_room.hero.global_position = cs[0]
		_room.desire.global_position = cs[1]
		_room.desire.set(&"_fx", (cs[1] as Vector2).x)
		_room.desire.set(&"_fy", (cs[1] as Vector2).y)
		await _wait(150)
		var view: Rect2 = Rect2(Vector2(_room.cam.base_pos()) - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
		var body: Rect2 = _room.desire.body_rect()
		var safe: Rect2 = Rect2(view.position + Vector2(0.0, PixelCamera.HUD_TOP_PX), view.size - Vector2(0.0, PixelCamera.HUD_TOP_PX))
		assert_bool(safe.encloses(body)).override_failure_message("%s: its body %s not whole under the HUD in %s" % [cs[2], body, view]).is_true()
		assert_bool(view.has_point(cs[0] + Vector2(0.0, -24.0))).override_failure_message("%s: he is out of %s" % [cs[2], view]).is_true()
		assert_bool(FinaleRoom.CLOISTER_VIEW.encloses(view)).override_failure_message("%s: the view %s leaves the art" % [cs[2], view]).is_true()
	_room.desire.process_mode = Node.PROCESS_MODE_INHERIT


## Lane B: the rose window's picture stayed whole under the shards when it bursts. On fin_window_burst its glass goes (the night through a
## ragged hole), the outer tracery ring stays.
func test_the_rose_window_breaks_on_the_burst_hook() -> void:
	await _load(1)
	await _wait(5)
	var w: WorldTouches = _room.get_node_or_null(^"WorldTouches") as WorldTouches
	assert_object(w).is_not_null()
	assert_object(w.rose_broken).is_null()
	Beats.sound_hook.emit(&"finale_t1", &"fin_window_burst")
	await _wait(2)
	assert_object(w.rose_broken).is_not_null()
	var img: Image = w.rose_broken.texture.get_image()
	var r: int = WorldTouches.ROSE_R
	assert_bool(img.get_pixel(r, r).to_html(false) in ["0d1024", "131833"]).override_failure_message("the rose's middle is still glass").is_true()
	assert_float(img.get_pixel(r + 60, r).a).is_greater(0.5)  # the outer ring stays
