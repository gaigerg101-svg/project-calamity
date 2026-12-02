extends GdUnitTestSuite
## Run 25 P0 (the lead; GG, 15 Nov: "a button on the cheats menu ... that will just automatically open the door that leads to the next level"):
## Esc > CHEATS > OPEN DOORS. ON: a Trials room's door is open at tick 1, no wave ever spawns, nothing drops Ichor; flipped ON inside a room,
## the living enemies die and drop nothing. OFF: the room plays as before. The row is last on the page and transient (never saved).
## Named r25_x (not r25_l): lane l's glob must not pick it up.

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom
var _keep: Dictionary = {}


func before_test() -> void:
	F2Tunables.clear_for_test()  # a temp settings state: nothing is written to a settings file
	CheatsPage.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	_keep = {"path": Chain.chain_path}
	Chain.chain_path = "user://tests/r25x_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0
	Trials.stats = {}  # Run 30 (the sharded gate): another suite's kills left "dropped" at 71 in this shared static; a test that reads it clears it
	EnemyIchor.paid_total = 0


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
	Chain.active = false
	Chain.where = &""
	Chain.chain_path = String(_keep["path"])
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load_chain(id: String) -> void:
	Trials.active = true
	Trials.chain = true
	var i: int = -1
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			i = k
	assert_int(i).is_greater_equal(0)
	Trials.room_index = i
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	_room.hero.hp = 999
	_room.hero.max_hp = 999
	await get_tree().physics_frame


func _shards() -> int:
	return get_tree().root.find_children("*EnemyIchor*", "", true, false).size()


func test_on_the_door_is_open_at_tick_1_and_nothing_spawns() -> void:
	CheatsPage.set_value(&"open_doors", true)
	await _load_chain("yard")
	assert_bool(_room.exit_open).override_failure_message("OPEN DOORS: the door is open at tick 1").is_true()
	assert_bool(_room.shrine != null and _room.shrine.lit()).override_failure_message("the shrine is lit on entry").is_true()
	_room.hero.global_position.x = 900.0  # past every early wave's `at`
	for i: int in 120:
		await get_tree().physics_frame
	print("R25X OPEN wave %d/%d spawned %d exit %s" % [_room.wave, _room.waves.size(), _room.spawned.size(), str(_room.exit_open)])
	assert_int(_room.spawned.size()).override_failure_message("no wave spawns with OPEN DOORS on").is_equal(0)
	assert_int(_shards()).is_equal(0)
	assert_int(EnemyIchor.paid_total).is_equal(0)


func test_off_the_room_plays_as_before() -> void:
	await _load_chain("yard")
	assert_bool(CheatsPage.open_doors_on()).is_false()
	assert_bool(_room.exit_open).override_failure_message("OFF: the door is shut until the room is clear").is_false()
	_room.hero.global_position.x = 300.0
	for i: int in 60:
		await get_tree().physics_frame
	assert_int(_room.spawned.size()).override_failure_message("OFF: the first wave spawns").is_greater(0)
	assert_bool(_room.exit_open).is_false()


func test_flipped_on_inside_a_room_the_living_die_with_no_ichor() -> void:
	await _load_chain("yard")
	_room.spawn(&"ichor_thrall", 400.0)
	_room.spawn(&"bloat_hound", 500.0)
	await get_tree().physics_frame
	assert_int(_room.alive()).is_equal(2)
	CheatsPage.set_value(&"open_doors", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("R25X FLIP alive %d exit %s shards %d dropped %s" % [_room.alive(), str(_room.exit_open), _shards(), str(Trials.stats.get("dropped", 0))])
	assert_int(_room.alive()).is_equal(0)
	assert_bool(_room.exit_open).is_true()
	assert_int(_shards()).override_failure_message("a cleared room drops no Ichor shards").is_equal(0)
	assert_int(int(Trials.stats.get("dropped", 0))).is_equal(0)


func test_the_row_is_last_and_transient() -> void:
	# Run 34 T: the two test-mode tools with no F2 row (TALK, RECORD) come after it: it is the last row but for those
	var at: int = -1
	for i: int in CheatsPage.ROWS.size():
		if String(CheatsPage.ROWS[i]["id"]) == "open_doors":
			at = i
	assert_int(at).is_greater(0)
	for i: int in range(at + 1, CheatsPage.ROWS.size()):
		assert_bool(String(CheatsPage.ROWS[i]["id"]) in ["talk", "record"]).override_failure_message("a row after OPEN DOORS: %s" % CheatsPage.ROWS[i]["id"]).is_true()
	assert_str(String(CheatsPage.ROWS[at]["label"])).is_equal("OPEN DOORS")
	assert_bool(bool(CheatsPage.default_of(&"open_doors"))).is_false()
	assert_bool(F2Tunables.transient.has(CheatsPage.OPEN_DOORS)).override_failure_message("never saved, like GOD MODE").is_true()
