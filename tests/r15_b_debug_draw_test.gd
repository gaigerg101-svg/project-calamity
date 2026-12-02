extends GdUnitTestSuite
## Run 15 Step 0 (lane B): with debug off, nothing in rooms/finale/* draws debug. No visible debug-named node or debug-group node in the Chamber, the
## Ledge, the Fall or the opening; no collision debug; the shockwave ring draws no 1 px hairline; fall debris draws no lab tiles; the painted scenery
## (GG: no backgrounds) is OFF by default and its files still load for reference.

const FINALE: String = "res://rooms/finale/finale.tscn"
const OPENING: String = "res://rooms/finale/opening.tscn"
## Node names / script paths that only debug drawing uses.
const DEBUG_WORDS: Array[String] = ["debug", "probe", "gizmo", "hitbox_view", "reach_view", "show_reach", "dbg"]

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(path: String, checkpoint: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(path) as PackedScene).instantiate()
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(30)


## Every visible node whose name, script or groups say it is debug drawing.
func _debug_nodes(n: Node, out: Array[String]) -> void:
	var visible: bool = (n as CanvasItem).is_visible_in_tree() if n is CanvasItem else true
	if visible and n is CanvasItem:
		var name_l: String = String(n.name).to_lower()
		var script_l: String = ""
		var s: Script = n.get_script() as Script
		if s != null:
			script_l = s.resource_path.to_lower()
		for w: String in DEBUG_WORDS:
			if name_l.contains(w) or script_l.get_file().contains(w):
				out.append("%s (%s)" % [n.get_path(), script_l])
				break
		for g: StringName in n.get_groups():
			if String(g).to_lower().contains("debug"):
				out.append("%s in group %s" % [n.get_path(), g])
	for c: Node in n.get_children():
		_debug_nodes(c, out)


func _check_space(path: String, cp: int) -> void:
	await _load(path, cp)
	assert_bool(get_tree().debug_collisions_hint).is_false()
	assert_bool(get_tree().debug_paths_hint).is_false()
	var found: Array[String] = []
	_debug_nodes(_room, found)
	assert_array(found).is_empty()


func test_chamber_has_no_debug_draw() -> void:
	await _check_space(FINALE, 1)


func test_ledge_has_no_debug_draw() -> void:
	await _check_space(FINALE, 2)


func test_fall_has_no_debug_draw() -> void:
	await _check_space(FINALE, 3)


func test_opening_has_no_debug_draw() -> void:
	await _check_space(OPENING, 1)


func test_painted_scenery_is_off_by_default_and_kept() -> void:
	assert_bool(FinaleBackdrop.painted()).is_false()
	for id: String in FinaleBackdrop.SCENERY:
		if id == "chamber_wall":
			assert_object(FinaleBackdrop.load_png(id)).is_same(FinaleBackdrop.plain_wall())  # a plain dark wall, never the painted hall
		else:
			assert_object(FinaleBackdrop.load_png(id)).is_null()
		assert_object(FinaleBackdrop.load_png(id, true)).is_not_null()  # the files stay
	for id: String in ["ledge_section", "ledge_rock", "walk_ground", "door_slab", "fall_land", "fall_dawn"]:  # play surfaces and light, not scenery
		assert_object(FinaleBackdrop.load_png(id)).is_not_null()


func test_painted_scenery_off_leaves_the_plain_sky_on() -> void:
	await _load(FINALE, 2)
	var fr: FinaleRoom = _room as FinaleRoom
	await _wait(5)
	assert_str(String(fr.backdrop.mode)).is_equal("off")
	assert_bool(fr.sky.bands_on).is_true()


func test_ring_draws_no_hairline() -> void:
	var code: String = (load("res://game/camera/ring.gdshader") as Shader).code
	assert_bool(code.contains("radius - 1.0")).is_false()
	assert_bool(code.contains("pow(pale")).is_false()


func test_debris_draws_no_lab_tiles() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/fall/fall_debris.gd")
	var body: String = src.substr(src.find("func _draw() -> void:"))
	assert_bool(body.contains("_draw_tiles(")).is_false()


# ------------------------------------------------------------------ critic B1: dotted lines, dotted triangles, 1 px rings, flashes
## Headless runs draw nothing, so these pin the SOURCES the critic found (each one was a debug-looking line on screen).
func _src(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_no_dotted_breach_wedge_in_the_plain_room() -> void:
	var src: String = _src("res://rooms/finale/chamber_dressing.gd")
	var body: String = src.substr(src.find("func _draw_beam() -> void:"), 260)
	assert_bool(body.contains("not FinaleBackdrop.painted()")).is_true()


func test_wall_cracks_have_a_solid_lit_edge_not_dots() -> void:
	var src: String = _src("res://rooms/finale/chamber_dressing.gd")
	assert_bool(src.contains("posmod(t + s, 2) == 0")).is_false()


func test_sweep_tell_has_no_dashed_border() -> void:
	var src: String = _src("res://game/bosses/desire_finale_hazards.gd")
	assert_bool(src.contains("draw_rect(Rect2(x + 6, top + h - 1, 3, 1)")).is_false()


func test_no_ring_or_cloud_card_in_the_finale_transitions() -> void:
	for id: String in ["finale_t1", "finale_t2"]:
		var d: Dictionary = JSON.parse_string(_src("res://data/beats/%s.json" % id)) as Dictionary
		for v: Variant in d["steps"] as Array:
			var op: String = String((v as Dictionary)["op"])
			assert_str(op).override_failure_message("%s has a %s step (a gold ring / a full-screen cloud card)" % [id, op]).is_not_equal("cloud")
			if id == "finale_t2":
				assert_str(op).override_failure_message("finale_t2 has a rings step (the gold ring under her)").is_not_equal("rings")


func test_no_full_screen_flash_from_the_sky() -> void:
	for f: float in FinaleLight.FLASH_STEPS:
		assert_float(f).is_less_equal(0.15)
	var src: String = _src("res://game/world/lighting/finale_light.gd")
	assert_bool(src.contains("and not falling and mood != other")).is_true()  # never in the fall or the opening, whose sky fills the screen


func test_the_cloud_cover_is_never_pale() -> void:
	for c: Color in [FinaleCloudCover.MID, FinaleCloudCover.HI, FinaleCloudCover.RIM, FinaleCloudCover.LO]:
		assert_float(c.get_luminance()).is_less(0.4)


## Critic B2: the gold ring on the floor under her before the T2 throw (the rings step), and the hollow white ring with spokes at the kill.
func test_no_floor_ring_in_t2_and_no_spoked_ring_at_the_kill() -> void:
	var d: Dictionary = JSON.parse_string(_src("res://data/beats/finale_t1.json")) as Dictionary
	for v: Variant in d["steps"] as Array:
		assert_str(String((v as Dictionary)["op"])).override_failure_message("finale_t1 has a rings step (the gold floor ring)").is_not_equal("rings")
	var room: String = _src("res://rooms/finale/finale.gd")
	assert_bool(room.contains("spawn_in(get_tree(), &\"finale_final_blow\"")).is_false()


## Lane D (critic b2): land_hard's dust sheet is a 1 px dotted ellipse; in a fall (the opening, the finale's fall) it is cut.
func test_no_land_hard_ring_in_a_fall() -> void:
	var src: String = _src("res://game/fx/accessory_fx.gd")
	var at: int = src.find("&\"land_hard\", pos)")  # Run 17 A: the finale lands on the ringless dust_land; the fall rule still comes first
	assert_int(at).is_greater(0)
	var before: String = src.substr(maxi(at - 1400, 0), 1400)  # Run 17 A: a comment about the finale's ringless dust sits between them
	assert_bool(before.contains("if hero.fall_frame != null:")).is_true()
