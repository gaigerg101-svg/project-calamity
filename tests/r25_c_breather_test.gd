extends GdUnitTestSuite
## Run 25 lane C (C4): the breather. Two of the three longest rooms (the Cistern, the Chapel; the Loft's raised its deaths) carry data "breather": {after, x, heal,
## gap_f}: once the wave `after` is down, the next wave waits gap_f ticks (not WAVE_GAP_F) and a mend mote rests at x; walking over it gives back
## `heal` HP (never over max). F2 WORLD > R25 BREATHER OFF = Run 24 (no mote, the usual gap).

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	TrialsRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	Trials.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load_chain(id: String) -> void:
	Trials.active = true
	Trials.chain = true
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			Trials.room_index = k
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame


func test_only_the_cistern_and_the_chapel_breathe() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trials.json"))
	var ids: Array[String] = []
	for rv: Variant in (d["rooms"] as Array):
		var r: Dictionary = rv
		if r.has("breather"):
			ids.append(String(r["id"]))
			var b: Dictionary = r["breather"]
			assert_int(int(b["after"])).is_less(((r["waves"] as Array).size()) - 1)
			assert_int(int(b["gap_f"])).is_greater(45)
	assert_array(ids).contains_exactly(["cistern", "chapel"])  # the Loft's was cut: its deaths rose in the bot batch (ITER_C 12:00)
	assert_bool(TrialsRoom.breather_on()).is_true()


## The chapel: its 5th wave down -> the mote at x 830, the 6th wave holds for gap_f ticks even with him past its trigger; the mote heals 2.
func test_the_chapel_breathes_after_its_fifth_wave() -> void:
	await _load_chain("chapel")
	var b: Dictionary = _room.rd["breather"]
	_room.wave = int(b["after"]) + 1  # the wave `after` was the last spawned, and none of it is alive
	_room.clear_f = 0
	_room.hero.global_position.x = 1000.0  # past the next wave's trigger
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_object(_room.mend).override_failure_message("no mend mote after the breather's wave").is_not_null()
	assert_float(_room.mend.position.x).is_equal(float(b["x"]))
	for i: int in 100:
		await get_tree().physics_frame
	assert_int(_room.wave).override_failure_message("the next wave came inside the breather").is_equal(int(b["after"]) + 1)
	for i: int in int(b["gap_f"]):
		await get_tree().physics_frame
	assert_int(_room.wave).override_failure_message("the next wave never came").is_equal(int(b["after"]) + 2)
	_room.hero.hp = 1
	_room.hero.global_position = Vector2(float(b["x"]), float(_room.floor_y))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(_room.hero.hp).is_equal(mini(1 + int(b["heal"]), _room.hero.max_hp))
	assert_object(_room.mend).is_null()


func test_breather_off_is_run_24() -> void:
	F2Tunables.set_value(TrialsRoom.BREATHER_ROW, false)
	await _load_chain("chapel")
	var b: Dictionary = _room.rd["breather"]
	_room.wave = int(b["after"]) + 1
	_room.clear_f = 0
	_room.hero.global_position.x = 1000.0
	for i: int in 60:
		await get_tree().physics_frame
	assert_object(_room.mend).is_null()
	assert_int(_room.wave).override_failure_message("OFF: the next wave did not come after the usual gap").is_equal(int(b["after"]) + 2)
