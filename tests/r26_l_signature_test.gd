extends GdUnitTestSuite
## Run 26 lane L (L3 + leftover 3): the rooms' signature lights behind their F2 rows. With R26 LOFT BELL LIGHT on, each of the Loft's bells
## gets one light shaped as its own silhouette (on its own layer, over its rect) and the lanterns lose their halo and deck pool; with
## R26 GALLERY DESK LIGHT on, each reading desk gets its silhouette light and no candle keeps a round or oval light. Off = Run 25.
## (R26 LOFT BELL LIGHT and R26 GALLERY DESK LIGHT kept by the blind judge 19:28-19:30: ON by default.)

const ROOM: String = "res://rooms/trials/trials_room.tscn"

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
	Chain.chain_path = "user://tests/r26l_sig_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0
	RoomLights.override = {}
	RoomLights.manifest_dir = "res://art/arenas/trials/"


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


func _load(id: String) -> RoomLights:
	_free_room()
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	_room.set(&"wave", 99)
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame
	return _room.get_node_or_null(^"RoomLights") as RoomLights


func _kinds(rl: RoomLights) -> Dictionary:
	var out: Dictionary = {}
	for a: Dictionary in rl.anchors:
		var k: String = String(a["kind"])
		out[k] = int(out.get(k, 0)) + 1
	return out


func test_loft_bells_lit_by_their_own_silhouette_only_with_the_row() -> void:
	F2Tunables.set_value(RoomLights.LOFT_ROW, false)  # the row is ON by default (kept by the judge): its OFF side is Run 25's lanterns
	var off: Dictionary = _kinds(await _load("loft"))
	assert_int(int(off.get("silhouette", 0))).is_equal(0)
	assert_int(int(off.get("lantern", 0))).is_greater(0)  # Run 25: the lanterns' halo + deck pool
	F2Tunables.set_value(RoomLights.LOFT_ROW, true)
	var rl: RoomLights = await _load("loft")
	var on: Dictionary = _kinds(rl)
	assert_int(int(on.get("silhouette", 0))).is_equal(5)  # 3 bells + the 2 lanterns' own housings (the Build 1 critic: "dead orange squares")
	assert_int(int(on.get("lantern", 0))).override_failure_message("a lantern keeps a halo or a deck oval").is_equal(0)
	for a: Dictionary in rl.anchors:
		if String(a["kind"]) == "silhouette":
			var l: BandedLight = a["light"] as BandedLight
			assert_str(String(l.get_parent().name)).is_not_equal("")
			assert_vector(l.position).is_equal(l.position.round())  # whole px


func test_the_kept_rows_are_on_by_default() -> void:
	assert_bool(F2Tunables.get_b(RoomLights.LOFT_ROW, false)).is_true()
	assert_bool(F2Tunables.get_b(RoomLights.GALLERY_ROW, false)).is_true()
	assert_bool(F2Tunables.get_b(RoomLights.CHAPEL_ROW, true)).is_false()  # two failed takes: OFF


func test_gallery_desks_lit_from_above_with_no_candle_halo() -> void:
	F2Tunables.set_value(RoomLights.GALLERY_ROW, true)
	var on: Dictionary = _kinds(await _load("gallery"))
	assert_int(int(on.get("silhouette", 0))).is_equal(2)
	assert_int(int(on.get("candle", 0))).override_failure_message("a candle keeps a round or oval light").is_equal(0)


func test_the_lip_row_swaps_the_bells_for_their_lip_take() -> void:
	F2Tunables.set_value(RoomLights.LOFT_ROW, true)
	F2Tunables.set_value(RoomLights.LOFT_LIP_ROW, true)
	var rl: RoomLights = await _load("loft")
	var n: int = 0
	for a: Dictionary in rl.anchors:
		if String(a["kind"]) == "silhouette" and String((a["light"] as BandedLight).name).contains("bell"):
			n += 1
			assert_str((a["light"] as BandedLight).texture.resource_path).contains("bell_light_lip_")
	assert_int(n).is_equal(3)
	assert_int(int(_kinds(rl).get("lantern", 0))).is_equal(0)  # the kept look's lanterns stay without halos
