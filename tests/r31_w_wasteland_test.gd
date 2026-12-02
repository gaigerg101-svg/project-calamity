extends GdUnitTestSuite
## Run 31 W: the Wasteland (rooms W1-W3, docs/goal31/WASTELAND.md). He lands on the walk line; the first screen is in on the first frame;
## the place is one strip of 6 chunks (3840 px) with its painted bands; a hot vent lifts him while he holds Jump in its column and never
## while he stands; the vent beside the pipe's embankment is the way up (the bank is 170 px over the ditch: out of a jump's reach); the
## Trooper and the Grenadier are the Trials' verbs in their own data and art; the far edge leaves (scene_handler); the F2 row exists and
## the place is not on BEGIN (no chain hook). Scene changes go through WastelandRoom.scene_handler: nothing loads for real.

const SCENE: String = "res://rooms/wasteland/wasteland.tscn"

var _room: WastelandRoom = null
var _seen: Array[String] = []
var _live0_at_ready: bool = false


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins UI > R59 TITLE OFF (Run 58's title entries and dev keys F1 / F2 / F3 / F9 / H)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)
	# Run 43 A (gate case): this suite pins Run 31's Wasteland (8 chunks, 5120 px). The R41 REBUILT row is ON now, so pin it OFF here;
	# the OFF side is a whole system and stays tested. end_test() in after_test() forgets the pin.
	F2Tunables.set_value(WastelandRoom.REBUILT_ROW, false)
	HeroHud.enabled = false
	GameState.reset()
	WastelandRoom.data_override = {}
	WastelandRoom.killed.clear()
	_seen.clear()
	WastelandRoom.scene_handler = func(p: String) -> void: _seen.append(p)
	for n: Node in get_tree().root.get_children():
		if n is WastelandRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	WastelandRoom.scene_handler = Callable()
	WastelandRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(start_x: float = -1.0) -> void:
	if start_x >= 0.0:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rooms/wasteland/wasteland.json")) as Dictionary
		d["start_x"] = start_x
		WastelandRoom.data_override = d
	_room = (load(SCENE) as PackedScene).instantiate() as WastelandRoom
	_room.name = "WastelandTest"
	get_tree().root.add_child(_room)
	# Run 45 lead (P0.2): the room warms its stream synchronously in _ready (wasteland_room.gd: stream.warm(land.x)), so the first
	# screen is read here, before any physics tick: under gate load two physics ticks can run before the camera settles and the
	# window's step() may legitimately trade chunks, which made the old read after _wait(2) load-sensitive (red in shards, green alone).
	_live0_at_ready = _room.stream.live.has(0)
	await _wait(2)


func _vent_near(x: float) -> HotVent:
	for c: Node in _room.chunks_host.get_children():
		var ch: WastelandChunk = c as WastelandChunk
		if ch == null:
			continue
		for v: HotVent in ch.vent_nodes:
			if absf(v.global_position.x + v.column.size.x * 0.5 - x) < 80.0:
				return v
	return null


func test_he_lands_and_the_place_is_one_strip() -> void:
	await _load()
	assert_bool(_live0_at_ready).override_failure_message("the first screen is in on the first frame (read right after _ready)").is_true()
	assert_float(_room.room_w).override_failure_message("room_w %s" % _room.room_w).is_equal(5120.0)
	assert_int((_room.rd.get("chunks", []) as Array).size()).override_failure_message("chunk count").is_equal(8)
	assert_int((_room.rd.get("layers", []) as Array).size()).override_failure_message("the painted bands are listed").is_greater_equal(4)
	await _wait(90)
	var h: Hero = _room.hero
	assert_bool(h.is_on_floor()).override_failure_message("he stands after the landing").is_true()
	assert_float(absf(h.global_position.y - 320.0)).override_failure_message("on the walk line: y %s" % h.global_position.y).is_less_equal(1.0)


func test_every_band_is_a_whole_pixel_picture_and_exists() -> void:
	await _load()
	for lv: Variant in (_room.rd.get("layers", []) as Array):
		var path: String = String((lv as Dictionary).get("path", ""))
		assert_bool(ResourceLoader.exists(path)).override_failure_message("missing band " + path).is_true()
	await _wait(3)
	for n: Node2D in _room.far_layers:
		assert_float(n.position.x).is_equal(roundf(n.position.x))
		assert_float(n.position.y).is_equal(roundf(n.position.y))


func test_a_vent_lifts_him_only_in_the_air_with_jump_held() -> void:
	await _load(2700.0)  # the ditch's lip in W3 (c4: the ditch 2700-2900, the vent 2810-2900 against the embankment)
	var v: HotVent = _vent_near(2855.0)
	assert_object(v).override_failure_message("the first vent is under the pipe's embankment").is_not_null()
	var h: Hero = _room.hero
	h.global_position = Vector2(v.global_position.x + v.column.size.x * 0.5, v.global_position.y + v.column.size.y)
	h.velocity = Vector2.ZERO
	await _wait(30)
	assert_bool(h.is_on_floor()).is_true()
	var before: int = v.lift_ticks
	Input.action_press(&"jump")
	await _wait(3)
	await _wait(60)
	Input.action_release(&"jump")
	assert_int(v.lift_ticks - before).override_failure_message("the heat carried him").is_greater(20)
	assert_float(h.global_position.y).override_failure_message("he rose above the embankment's top (y 150): y %s" % h.global_position.y).is_less(150.0)


func test_without_the_vent_the_embankment_is_out_of_reach() -> void:
	await _load(2700.0)
	var h: Hero = _room.hero
	var v: HotVent = _vent_near(2855.0)
	# a full jump from the ditch floor, just left of the vent's column: never reaches the bank's top (170 px over the floor)
	h.global_position = Vector2(v.global_position.x - 40.0, v.global_position.y + v.column.size.y)
	h.velocity = Vector2.ZERO
	await _wait(30)
	var lowest: float = h.global_position.y
	Input.action_press(&"jump")
	for i: int in 50:
		await get_tree().physics_frame
		lowest = minf(lowest, h.global_position.y)
	Input.action_release(&"jump")
	assert_float(lowest).override_failure_message("a jump alone peaks at y %s (the bank's top is 150)" % lowest).is_greater(150.0)


func test_the_soldiers_are_their_own_data_and_art() -> void:
	for id: String in ["wl_trooper", "wl_grenadier"]:
		assert_bool(FileAccess.file_exists("res://data/enemies/%s.json" % id)).is_true()
		assert_bool(ResourceLoader.exists("res://assets/enemies/%s/%s.png" % [id, id])).is_true()
	# read from the scene files (no instance: an enemy built off the tree leaves orphans behind)
	var ts: SceneState = (load("res://game/enemies/wasteland/trooper.tscn") as PackedScene).get_state()
	var gs: SceneState = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).get_state()
	assert_str(_prop(ts, &"enemy_id")).is_equal("wl_trooper")
	assert_str(_prop(gs, &"enemy_id")).is_equal("wl_grenadier")
	var ms: SceneState = (load("res://game/enemies/wasteland/mule.tscn") as PackedScene).get_state()
	assert_str(_prop(ms, &"enemy_id")).is_equal("wl_mule")
	var tsc: Script = load("res://game/enemies/wasteland/trooper.gd") as Script
	var gsc: Script = load("res://game/enemies/wasteland/grenadier.gd") as Script
	assert_str(tsc.get_base_script().resource_path).override_failure_message("the Trooper keeps the Lancer's verb").is_equal("res://game/enemies/thrall_lancer/thrall_lancer.gd")
	assert_str(gsc.get_base_script().resource_path).is_equal("res://game/enemies/gullet_miner/gullet_miner.gd")


func _prop(st: SceneState, name: StringName) -> String:
	for i: int in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == name:
			return String(st.get_node_property_value(0, i))
	return ""


func test_the_far_edge_leaves_to_the_title() -> void:
	await _load(5070.0)
	var h: Hero = _room.hero
	h.global_position = Vector2(5110.0, 190.0)
	await _wait(260)  # his last line (wl_rail) may hold the exit up to 4 s
	assert_bool(_room.left).is_true()
	assert_array(_seen).contains([WastelandRoom.TITLE_SCENE])


func test_reachable_from_f2_not_from_begin() -> void:
	var found: bool = false
	for r: Array in PlaytestMenu.ROOMS:
		if String(r[2]) == SCENE:
			found = true
	assert_bool(found).override_failure_message("F2 WORLD > R31 WASTELAND row").is_true()
	assert_bool(FileAccess.get_file_as_string("res://rooms/showcase/begin_run.gd").contains("wasteland")).override_failure_message("not on BEGIN").is_false()
	assert_bool(FileAccess.get_file_as_string("res://rooms/showcase/chain.gd").contains("wasteland")).is_false()


func test_the_title_lists_it_under_trials_and_off_is_run_30() -> void:
	WastelandRoom.register_f2()
	if not Chain.has_checkpoint():
		assert_array(ShowcaseTitle.entries()).is_equal(["BEGIN", "THE HALL", "OPENING", "TRIALS", "WASTELAND"])
	F2Tunables.set_value(WastelandRoom.TITLE_ROW, false)
	assert_bool(ShowcaseTitle.entries().has("WASTELAND")).override_failure_message("OFF = the Run 30 title").is_false()


func test_the_snow_join_stub_loads_and_he_stands() -> void:
	_room = (load("res://rooms/wasteland/join_snow.tscn") as PackedScene).instantiate() as WastelandRoom
	_room.name = "WastelandJoinTest"
	get_tree().root.add_child(_room)
	await _wait(90)
	assert_float(_room.room_w).is_equal(1280.0)
	assert_object(_room.beats).override_failure_message("the stub has no beats").is_null()
	assert_bool(_room.hero.is_on_floor()).is_true()
