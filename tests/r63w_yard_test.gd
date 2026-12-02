extends GdUnitTestSuite
## Run 63 W (W1, WORLD > R63 YARD; GG 1 Dec: "remove 2 unessisary tutorial rooms that take too long" + "they all need to look differnt"):
##   nine rooms in order (TOUCH out, HOLD JUMP folded into JUMP as its third lamp: a pale terrace that stands on the floor), DROP re-laid to
##   start at the terrace's height, three backdrops (one per three rooms), and no room sharing BOTH its backdrop and its kit with a neighbour
##   (docs/goal63/W1_YARD_TABLE.md). Every case pins R63 YARD on its own side, and the older yard rows it builds on (R58 / R59 / R60 / R61) ON.

const SCENE: String = "res://rooms/story/tutorial58/tutorial58.tscn"
const T58: GDScript = preload("res://rooms/story/tutorial58/tutorial58.gd")
const NINE: Array[String] = ["move", "jump", "drop", "attack", "air_attack", "dash", "parry", "spar", "weapon"]

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.persist = false
	R58Scope.register_f2()
	R59Scope.register_f2()
	R60Scope.register_f2()
	R61Scope.register_f2()
	R63Scope.register_f2()
	for row: StringName in [R58Scope.ROW_TUTORIAL, R59Scope.ROW_TUTORIAL, R60Scope.ROW_OPENING, R61Scope.ROW_YARD]:
		F2Tunables.set_value(row, true)
	F2Tunables.set_value(R63Scope.ROW_YARD, false)
	R63Yard.on_override = -1
	R63Yard.place_path = R63Yard.PLACE63


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	R63Yard.on_override = -1
	R63Yard.three_override = -1
	F2Tunables.end_test()


func _table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(T58.LAYOUT_PATH_R60)) as Dictionary


func _ids(t: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for r: Variant in t.get("rooms", []) as Array:
		out.append(String((r as Dictionary).get("id", "")))
	return out


func _room_of(t: Dictionary, id: String) -> Dictionary:
	for r: Variant in t.get("rooms", []) as Array:
		if String((r as Dictionary).get("id", "")) == id:
			return r as Dictionary
	return {}


func test_row_both_sides() -> void:
	F2Tunables.set_value(R63Scope.ROW_YARD, true)
	assert_bool(R63Yard.on()).is_true()
	F2Tunables.set_value(R63Scope.ROW_YARD, false)
	assert_bool(R63Yard.on()).is_false()


func test_nine_rooms_in_order() -> void:
	var src: Dictionary = _table()
	var t: Dictionary = R63Yard.shape(src)
	assert_array(_ids(t)).is_equal(NINE)
	assert_int((src.get("rooms", []) as Array).size()).is_equal(11)  # the shipped table is never edited
	var k: int = 1
	for r: Variant in t.get("rooms", []) as Array:
		assert_int(int((r as Dictionary).get("lesson", 0))).is_equal(k)
		k += 1


func test_jump_third_lamp_is_the_held_jump() -> void:
	var j: Dictionary = _room_of(R63Yard.shape(_table()), "jump")
	var steps: Array = j.get("steps", []) as Array
	assert_int(steps.size()).is_equal(3)
	assert_array(steps[2] as Array).is_equal(["HJ", "rise"])
	for t: Variant in j.get("things", []) as Array:
		assert_str(String((t as Dictionary).get("kind", ""))).is_not_equal("log")
	var g: Dictionary = j.get("gate", {}) as Dictionary
	assert_float(float(g.get("bottom", 0))).is_equal(R63Yard.T2_TOP)
	assert_bool(bool(g.get("wall_below", false))).is_true()
	# both rises are the old HOLD JUMP room's own height (95 px: a held jump), and the terrace stands on the floor (no floating slab)
	var fl: float = float(j.get("floor", 320))
	assert_float(fl - float(R63Yard.T1[1])).is_equal(95.0)
	assert_float(float(R63Yard.T1[1]) - float(R63Yard.T2[1])).is_equal(95.0)
	assert_float(float(R63Yard.T1[1]) + float(R63Yard.T1[3])).is_equal(fl)
	assert_float(float(R63Yard.T2[1]) + float(R63Yard.T2[3])).is_equal(float(R63Yard.T1[1]))


func test_drop_starts_at_the_terrace() -> void:
	var t: Dictionary = R63Yard.shape(_table())
	var d: Dictionary = _room_of(t, "drop")
	var layers: Array = d.get("layers", []) as Array
	assert_int(layers.size()).is_equal(3)
	assert_float(float((layers[0] as Dictionary).get("y", 0))).is_equal(R63Yard.T2_TOP)  # he walks in from JUMP's gate onto the top layer
	assert_float(float((d.get("entry", [0, 0]) as Array)[1])).is_equal(R63Yard.T2_TOP)
	var ys: Array[float] = []
	for l: Variant in layers:
		ys.append(float((l as Dictionary).get("y", 0)))
	ys.append(float(d.get("floor", 344)))
	for k: int in range(1, ys.size()):
		assert_float(ys[k] - ys[k - 1]).is_greater_equal(56.0)  # his 48 px body + the 8 px layer fit between two levels


func test_no_neighbour_shares_backdrop_and_kit() -> void:
	var place: Dictionary = R63Yard.read_place()
	assert_bool(place.is_empty()).is_false()
	var prev: Dictionary = {}
	for id: String in NINE:
		var rc: Dictionary = R63Yard.room_cfg(place, id)
		assert_bool(rc.is_empty()).override_failure_message("place63.json has no room %s" % id).is_false()
		if not prev.is_empty():
			var same_set: bool = String(prev.get("set", "")) == String(rc.get("set", ""))
			var same_kit: bool = String(prev.get("kit", "")) == String(rc.get("kit", ""))
			assert_bool(same_set and same_kit).override_failure_message("%s shares both its backdrop and its kit with the room before it" % id).is_false()
		prev = rc
	var sets: Dictionary = place.get("sets", {}) as Dictionary
	assert_int(sets.size()).is_equal(3)
	for sk: Variant in sets.keys():
		for b: Variant in (sets[sk] as Dictionary).get("bands", []) as Array:
			var p: String = String((b as Dictionary).get("png", ""))
			assert_bool(ResourceLoader.exists(p)).override_failure_message("missing band %s" % p).is_true()


func test_every_kit_file_exists() -> void:
	var place: Dictionary = R63Yard.read_place()
	for id: String in NINE:
		var rc: Dictionary = R63Yard.room_cfg(place, id)
		for p: Variant in rc.get("pieces", []) as Array:
			var f: String = String((p as Dictionary).get("png", ""))
			assert_bool(ResourceLoader.exists(f if f.begins_with("res://") else R58TutorialArt.KIT_DIR + f)).override_failure_message("missing piece %s" % f).is_true()
		for g: String in [String(rc.get("ground", "")), String(rc.get("raise", ""))]:
			if g == "":
				continue
			for n: int in 6:
				assert_bool(ResourceLoader.exists("res://assets/world/yard63/pave_%s_%d.png" % [g, n])).is_true()
			for n: int in 4:
				assert_bool(ResourceLoader.exists("res://assets/world/yard63/face_%s_%d.png" % [g, n])).is_true()
		for v: Variant in (rc.get("swap", {}) as Dictionary).values():
			assert_bool(ResourceLoader.exists(String(v))).override_failure_message("missing swap %s" % v).is_true()


func test_weapon_room_one_weapon_keeps_its_lamps_with_the_cap() -> void:
	R63Yard.three_override = 0
	var w: Dictionary = _room_of(R63Yard.shape(_table()), "weapon")
	R63Yard.three_override = -1
	assert_bool(bool(w.get("r63_rmb", false))).is_true()
	var pids: Array[String] = []
	for s: Variant in w.get("steps", []) as Array:
		pids.append(String((s as Array)[0]))
	assert_array(pids).is_equal(["T1", "iron", "iron"])  # today's lamps (Run 61's Tab lamp is laid on by the scene)


func test_weapon_room_three_weapons_one_iron_each() -> void:
	R63Yard.three_override = 1
	var src: Dictionary = _table()
	var w0: Dictionary = _room_of(src, "weapon")
	(w0["steps"] as Array).append(["tab", "tab"])  # as the scene's Run 61 step lays it on before this shape
	var w: Dictionary = _room_of(R63Yard.shape(src), "weapon")
	R63Yard.three_override = -1
	var steps: Array = w.get("steps", []) as Array
	assert_array(steps).is_equal([["iron_ferrum", "special"], ["iron_arcanum", "special"], ["iron_sagitta", "special"], ["tab", "tab"]])
	assert_int(int((w.get("gate", {}) as Dictionary).get("lamps", 0))).is_equal(4)
	var keys: Array[String] = []
	for t: Variant in w.get("things", []) as Array:
		var td: Dictionary = t as Dictionary
		assert_str(String(td.get("kind", ""))).is_equal("iron")
		assert_int(int(td.get("bands", 0))).is_equal(1)
		keys.append(String(td.get("key", "")))
	assert_array(keys).is_equal(["1", "2", "3"])
	for pl: Variant in w.get("plates", []) as Array:
		assert_str(String((pl as Dictionary).get("cap", ""))).is_not_equal("attack")


func test_three_weapons_needs_lane_k_code() -> void:
	R63Yard.three_override = -1
	F2Tunables.set_value(R63Scope.ROW_THREE_WEAPONS, false)
	assert_bool(R63Yard.three_weapons()).is_false()


func _build() -> Node2D:
	Kit.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()
	T58.set_jump_lesson(0)
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	add_child(_room)
	return _room


func test_scene_off_eleven_on_nine() -> void:
	F2Tunables.set_value(R63Scope.ROW_YARD, false)
	var r: Node2D = _build()
	assert_int((r.get(&"rooms") as Array).size()).is_equal(11)
	_room.free()
	_room = null
	F2Tunables.set_value(R63Scope.ROW_YARD, true)
	r = _build()
	var ids: Array[String] = []
	for k: int in (r.get(&"rooms") as Array).size():
		ids.append(String(r.call(&"room_id", k)))
	assert_array(ids).is_equal(NINE)
