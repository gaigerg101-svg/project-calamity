extends GdUnitTestSuite
## Run 26 lane L (L1): the Yard's gate braziers. A "brazier" light is lit from the start (an open fire, not gated on the clear room), shaped
## on a surface: ONE flat pool on the floor before it, nothing round the flame (its top never above the flame: a light round a flame that
## stands over the wall's top lays a disc on the sky, an orb; even a low wide wall pool read as a ringed oval: proofs/r26/l/yard1_zoom.png);
## its colour ember, never the parry's gold.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const MDIR: String = "user://tests/r26l_brazier_manifests/"

var _room: TrialsRoom
var _keep: Dictionary = {}


func before_test() -> void:
	for n: Node in get_tree().root.get_children():
		if n is TrialsRoom:
			get_tree().root.remove_child(n)
			n.free()
	F2Tunables.clear_for_test()
	RoomLights.register_f2()
	F2Tunables.set_value(RoomLights.ROW, true)
	HeroHud.enabled = false
	GameState.reset()
	_keep = {"path": Chain.chain_path, "dir": RoomLights.manifest_dir}
	Chain.chain_path = "user://tests/r26l_brazier_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0
	RoomLights.override = {}
	RoomLights.manifest_dir = MDIR


func after_test() -> void:
	_free_room()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	Chain.chain_path = String(_keep["path"])
	RoomLights.manifest_dir = String(_keep["dir"])
	HeroHud.enabled = true
	F2Tunables.end_test()


func _free_room() -> void:
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.free()
	_room = null


func _load(id: String, items: Array) -> void:
	_free_room()
	DirAccess.make_dir_recursive_absolute(MDIR + id)
	var f: FileAccess = FileAccess.open(MDIR + id + "/props.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"items": items}))
	f.close()
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	_room.set(&"wave", 0)
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_brazier_pools_on_the_floor_never_round_its_flame() -> void:
	var flame: Vector2 = Vector2(1318, 268)
	await _load("yard", [
		{"id": "brazier_1", "piece": "brazier_a", "layer": "play", "rect": [1302, 253, 32, 67], "surface": {"kind": "floor", "y": 320},
			"light": {"kind": "brazier", "at": [flame.x, flame.y], "colour": "#f09868", "box": [1307, 253, 19, 25]}}])
	var rl: RoomLights = _room.get_node_or_null(^"RoomLights") as RoomLights
	assert_object(rl).is_not_null()
	var mine: Array[Dictionary] = []
	for a: Dictionary in rl.anchors:
		if String(a["kind"]) == "brazier":
			mine.append(a)
	assert_int(mine.size()).is_equal(1)  # one floor pool, nothing round the flame
	var tex: Texture2D = (mine[0]["light"] as BandedLight).texture
	var img: Image = tex.get_image()
	var top_row: int = BandedLight.PAD
	var last_row: int = img.get_height() - BandedLight.PAD - 1
	var mid_x: int = floori(float(img.get_width()) * 0.5)
	assert_float(img.get_pixel(mid_x, top_row).r).override_failure_message("the strip is brightest on its top row (the walk line)").is_greater(img.get_pixel(mid_x, last_row).r)
	# straight sides: the first lit column is the same on its top and bottom rows (an oval's would move in)
	var first_top: int = -1
	var first_bot: int = -1
	for x: int in img.get_width():
		if first_top < 0 and img.get_pixel(x, top_row).r > 0.0:
			first_top = x
		if first_bot < 0 and img.get_pixel(x, last_row).r > 0.0:
			first_bot = x
	assert_int(first_bot).override_failure_message("an oval's ends curve in: top %d, bottom %d" % [first_top, first_bot]).is_equal(first_top)
	var shapes: Array[String] = []
	for a: Dictionary in mine:
		var l: BandedLight = a["light"] as BandedLight
		shapes.append(String(a.get("shape", "")))
		assert_bool(l.enabled).override_failure_message("a brazier burns from the start (not gated)").is_true()
		assert_vector(l.position).is_equal(flame)  # on its anchor, whole px
		var h: float = float(l.texture.get_height() - BandedLight.PAD * 2)
		var top: float = l.position.y + l.offset.y - h * 0.5
		assert_float(top).override_failure_message("%s pool's top %.0f is above the flame (y %.0f): a halo on the sky" % [a.get("shape", ""), top, flame.y]).is_greater_equal(flame.y)
		var c: Color = l.color
		assert_bool(c.h * 360.0 >= 38.0 and c.h * 360.0 <= 62.0 and c.s >= 0.45).override_failure_message("brazier light is gold").is_false()
	shapes.sort()
	assert_array(shapes).is_equal(["strip"])  # the judge: a "floor" pool is an ellipse (flat oval); a strip has straight sides
	_room.exit_open = false
	await get_tree().physics_frame
	for a: Dictionary in mine:
		assert_bool((a["light"] as BandedLight).enabled).is_true()


func test_surface_row_lays_every_floor_pool_as_a_strip_and_drops_the_shrine_halo() -> void:
	var a_set: Dictionary = (RoomLights.load_data().get("_shape_sets", {}) as Dictionary).get("A", {}) as Dictionary
	var judged: Dictionary = {"surface_pools": true}
	F2Tunables.set_value(RoomLights.SURFACE_ROW, false)
	var off_small: Array = RoomLights.parts_for("shrine", judged)
	assert_bool(off_small.any(func(p: Dictionary) -> bool: return String(p.get("shape", "")) == "ellipse")).is_true()  # Run 25: the halo
	F2Tunables.set_value(RoomLights.SURFACE_ROW, true)
	for kind: String in ["shrine", "candle", "lantern", "lamp", "door", "reward"]:
		for p: Variant in RoomLights.parts_for(kind, judged):
			assert_str(String((p as Dictionary).get("shape", ""))).override_failure_message("%s keeps a flat oval floor pool" % kind).is_not_equal("floor")
	for kind: String in ["shrine", "candle", "lamp", "lantern"]:
		for p: Variant in RoomLights.parts_for(kind, judged):
			assert_str(String((p as Dictionary).get("shape", ""))).override_failure_message("the %s keeps its wall halo" % kind).is_not_equal("ellipse")
	assert_int(((a_set.get("small", []) as Array)[0] as Dictionary).size()).is_greater(0)  # the data itself is untouched (OFF = Run 25)


func test_surface_pools_only_in_the_judged_rooms() -> void:
	assert_bool(F2Tunables.get_b(RoomLights.SURFACE_ROW, false)).is_true()  # kept by the judge: ON by default
	var d: Dictionary = RoomLights.load_data()
	for id: String in ["yard", "gallery", "loft"]:
		assert_bool(RoomLights.surface_on(d.get(id, {}) as Dictionary)).override_failure_message(id).is_true()
	for id: String in ["chapel", "cistern", "processional"]:
		assert_bool(RoomLights.surface_on(d.get(id, {}) as Dictionary)).override_failure_message(id).is_false()
	F2Tunables.set_value(RoomLights.PROC_POOLS_ROW, true)  # the Processional's take 2 behind its own row
	assert_bool(RoomLights.surface_on(d.get("processional", {}) as Dictionary)).is_true()
	assert_bool(RoomLights.surface_on({"surface_pools": true})).is_true()
	F2Tunables.set_value(RoomLights.SURFACE_ROW, false)
	assert_bool(RoomLights.surface_on({"surface_pools": true})).is_false()
