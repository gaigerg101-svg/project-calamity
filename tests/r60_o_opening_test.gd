extends GdUnitTestSuite
## Run 60 O (STORY > R60 OPENING, docs/goal60/OPENING_PAPER.md): the R60 yard table (data/story/r60_tutorial.json, written by
## tools/r60o/make_table.py from Run 59's table) and the first living foe's piece (R60ThrallStep). The film (tools/r60o/film.py) is the proof
## of the beats; these pin the data and the piece's contract: Run 59's room order, entry spots left of every plate, the weapon room's ATTACK
## plate off the bag, the Thrall's step and its distance from the post, one Thrall at a time through any number of restarts, no Ichor, HP 4.

const R59: String = "res://data/story/r59_tutorial.json"
const R60: String = "res://data/story/r60_tutorial.json"
const PLATE_HALF_W: float = 36.0  ## R58Plate.W / 2
const HERO_HALF_W: float = 15.0  ## his drawn body's half width (the readers' "the hero covers the plate")

var _host: Node2D = null


func _rooms(path: String) -> Array:
	var d: Dictionary = StorySpar._load_json(path)
	return d.get("rooms", []) as Array


func _room(path: String, id: String) -> Dictionary:
	for r: Variant in _rooms(path):
		if String((r as Dictionary).get("id", "")) == id:
			return r as Dictionary
	return {}


func after_test() -> void:
	if _host != null and is_instance_valid(_host):
		_host.get_parent().remove_child(_host)
		_host.free()
	_host = null


func test_r60_table_keeps_run59_room_order() -> void:
	var a: Array[String] = []
	var b: Array[String] = []
	for r: Variant in _rooms(R59):
		a.append(String((r as Dictionary).get("id", "")))
	for r: Variant in _rooms(R60):
		b.append(String((r as Dictionary).get("id", "")))
	assert_int(b.size()).is_equal(11)
	assert_array(b).is_equal(a)


func test_entry_spot_left_of_every_plate() -> void:
	for r: Variant in _rooms(R60):
		var rd: Dictionary = r as Dictionary
		var plates: Array = (rd.get("plates", []) as Array).duplicate()
		if rd.has("plate"):
			plates.append(rd["plate"])
		var ex: float = float((rd.get("entry", [40, 320]) as Array)[0])
		var ey: float = float((rd.get("entry", [40, 320]) as Array)[1])
		for p: Variant in plates:
			var px: float = float(((p as Dictionary).get("at", [0, 0]) as Array)[0])
			if absf(float(((p as Dictionary).get("at", [0, 0]) as Array)[1]) - ey) > 8.0:
				continue  # a plate on another layer (the DROP room's lower floors) is not where he stands at entry
			assert_bool(ex + HERO_HALF_W < px - PLATE_HALF_W).override_failure_message("%s: entry x %d covers the plate at x %d" % [rd.get("id"), ex, px]).is_true()


func test_attack_room_has_the_thrall_as_lamp_three() -> void:
	var r: Dictionary = _room(R60, "attack")
	var steps: Array = r.get("steps", []) as Array
	assert_int(steps.size()).is_equal(3)
	assert_str(String((steps[2] as Array)[0])).is_equal("thrall")
	assert_str(String((steps[2] as Array)[1])).is_equal("felled")
	var post_x: float = 0.0
	var thrall_x: float = 0.0
	for t: Variant in r.get("things", []) as Array:
		var td: Dictionary = t as Dictionary
		if String(td.get("kind", "")) == "post":
			post_x = float((td["at"] as Array)[0])
		if String(td.get("kind", "")) == "thrall":
			thrall_x = float((td["at"] as Array)[0])
	assert_float(thrall_x - post_x).is_greater_equal(150.0)  # the critic's B3: the post's combo never reaches or wakes it
	assert_float(thrall_x).is_less_equal(600.0)


func test_weapon_attack_plate_clear_of_the_bag() -> void:
	var r: Dictionary = _room(R60, "weapon")
	var bag_x: float = 0.0
	for t: Variant in r.get("things", []) as Array:
		if String((t as Dictionary).get("kind", "")) == "redbag":
			bag_x = float(((t as Dictionary)["pivot"] as Array)[0])
	for p: Variant in r.get("plates", []) as Array:
		if String((p as Dictionary).get("cap", "")) == "attack":
			assert_float(absf(float(((p as Dictionary)["at"] as Array)[0]) - bag_x)).is_greater_equal(60.0)


func _count_thralls() -> int:
	var n: int = 0
	for c: Node in _host.get_children():
		if c is IchorEnemy and not (c as IchorEnemy).is_queued_for_deletion():
			n += 1
	return n


func test_thrall_step_one_foe_through_restarts_no_ichor() -> void:
	_host = Node2D.new()
	_host.name = "R60OThrallHost"
	get_tree().root.add_child(_host)
	var ts: R60ThrallStep = R60ThrallStep.new("thrall")
	ts.position = Vector2(540.0, 320.0)
	_host.add_child(ts)
	await get_tree().process_frame
	await get_tree().physics_frame
	assert_int(_count_thralls()).is_equal(1)
	assert_object(ts.enemy).is_not_null()
	assert_int(ts.enemy.health.hp).is_equal(R60ThrallStep.HP)
	assert_int(ts.enemy.ichor_drop).is_equal(0)
	assert_bool(bool(ts.enemy.data.get("ichor_burst", true))).is_false()
	assert_float(ts.enemy.wake_px).is_greater(0.0)  # asleep in its ring until its step is lit
	for k: int in 3:
		ts.reset_phase()
		await get_tree().physics_frame
		assert_int(_count_thralls()).override_failure_message("restart %d left %d Thralls" % [k, _count_thralls()]).is_equal(1)
	assert_int(ts.spawns).is_equal(4)
	ts.lit = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(ts.enemy.wake_px).is_equal(0.0)  # lit: it wakes
