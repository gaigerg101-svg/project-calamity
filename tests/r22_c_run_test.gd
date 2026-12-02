extends GdUnitTestSuite
## Run 22 lane C (item 3): the whole Trials, title -> the rooms (3 with the cistern OFF, 4 with it) -> the results card -> title. The scene changes go through Trials.scene_handler
## (nothing is loaded for real); each room is built, its waves are killed, the hero walks through the way on, and the card shows the run's numbers.
## Also: the shrine opens the Grimoire only once the room is clear, and the results card's rows.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const RESULTS: String = "res://rooms/trials/results.tscn"

var _node: Node
var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(Trials.ROOM4_ROW, true)  # the tests cover all four rooms (the cistern is a switch, default OFF)
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = false
	Trials.room_index = -1
	Trials.run_no = 0
	Trials.runs_finished = 0
	_seen.clear()
	Trials.scene_handler = func(p: String) -> void: _seen.append(p)
	TrialsResults.best_path = "user://tests/r22_c_run_best.cfg"  # Run 23 lead: the card saves BEST lines; never the real file


func after_test() -> void:
	TrialsResults.best_path = TrialsResults.BEST_PATH
	get_tree().paused = false  # the Grimoire pauses the game while it is open
	if is_instance_valid(_node):
		_node.get_parent().remove_child(_node)
		_node.queue_free()
	_node = null
	Trials.active = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _put(path: String) -> void:
	_node = (load(path) as PackedScene).instantiate()
	_node.name = "World"
	get_tree().root.add_child(_node)
	await get_tree().physics_frame


func _drop() -> void:
	_node.get_parent().remove_child(_node)
	_node.queue_free()
	_node = null
	await get_tree().physics_frame


## Plays the room in the tree: every wave killed where it stands, then the hero walks into the way on. Returns the kills made.
func _play_room() -> int:
	var room: TrialsRoom = _node as TrialsRoom
	room.hero.invulnerable = true
	var made: int = 0
	var guard: int = 0
	while not room.exit_open and guard < 3000:
		if room.wave < room.waves.size():
			room.hero.global_position.x = maxf(room.hero.global_position.x, float((room.waves[room.wave] as Dictionary).get("at", 0)))
		await get_tree().physics_frame
		guard += 1
		for e: IchorEnemy in room.spawned:
			if is_instance_valid(e) and not e.dead:
				e.die()
				made += 1
	room.hero.global_position.x = float(room.rd.get("exit_x", 1000)) + 4.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	return made


func test_title_to_all_rooms_to_results_to_title() -> void:
	Trials.start(get_tree())
	assert_bool(Trials.active).is_true()
	assert_array(_seen).is_equal([ROOM])
	assert_int(Trials.room_index).is_equal(0)
	var total: int = 0
	for i: int in Trials.room_count():
		await _put(ROOM)
		var room: TrialsRoom = _node as TrialsRoom
		assert_int(room.room_i).is_equal(i)
		total += await _play_room()
		assert_bool(room.left).is_true()
		assert_int(Trials.room_index).is_equal(i + 1)
		await _drop()
	var want_scenes: Array[String] = []
	for k: int in Trials.room_count():
		want_scenes.append(ROOM)
	want_scenes.append(RESULTS)
	assert_array(_seen).is_equal(want_scenes)
	assert_int(int(Trials.stats["rooms"])).is_equal(Trials.room_count())
	assert_int(int(Trials.stats["kills"])).is_equal(total)
	assert_int(total).is_greater(20)
	assert_int(int(Trials.stats["dropped"])).is_greater(total)  # every type drops at least 1, most 2-6
	print("R22C RUN: kills %d ichor dropped %d, earned %d, level %d" % [total, int(Trials.stats["dropped"]), int(Trials.stats["ichor"]), int(Trials.stats["level"])])
	await _put(RESULTS)
	var card: TrialsResults = _node as TrialsResults
	var labels: Array[String] = []
	for row: Array in card.rows:
		labels.append(String(row[0]))
	assert_array(labels).is_equal(["ROOMS", "TIME", "KILLS", "ICHOR", "LEVEL", "DEATHS"])
	assert_str(String((card.rows[0] as Array)[1])).is_equal("%d / %d" % [Trials.room_count(), Trials.room_count()])
	assert_str(String((card.rows[2] as Array)[1])).is_equal(str(total))
	card.dismiss()
	assert_str(_seen[_seen.size() - 1]).is_equal(Trials.TITLE_SCENE)
	assert_bool(Trials.active).is_false()
	assert_int(Trials.runs_finished).is_equal(1)
	assert_int(Trials.run_no).is_equal(1)


func test_a_key_on_the_card_leaves_only_after_the_guard() -> void:
	Trials.active = true
	Trials.stats = {"kills": 3, "ichor": 9, "deaths": 0, "time_s": 75.2, "rooms": 3, "level": 2}
	await _put(RESULTS)
	var card: TrialsResults = _node as TrialsResults
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	card._input(key)  # at once: the press that ended the last blow
	assert_bool(card.left).is_false()
	for i: int in TrialsResults.GUARD_F + 2:
		await get_tree().physics_frame
	card._input(key)
	assert_bool(card.left).is_true()
	assert_str(String((card.rows[1] as Array)[1])).is_equal("1:15")


func test_the_shrine_opens_the_grimoire_only_when_the_room_is_clear() -> void:
	Trials.room_index = 0
	await _put(ROOM)
	var room: TrialsRoom = _node as TrialsRoom
	room.wave = 99
	assert_object(room.shrine).is_not_null()
	room.hero.global_position = room.shrine.global_position
	room.exit_open = false  # a room still being fought: dark, and no prompt
	room.shrine.call(&"_physics_process", 0.0)
	assert_bool(room.shrine.lit()).is_false()
	assert_bool(room.shrine.near).is_false()
	room.exit_open = true  # the last enemy is down: the flame is lit and Q at it opens the Grimoire
	room.shrine.call(&"_physics_process", 0.0)
	assert_bool(room.shrine.lit()).is_true()
	assert_bool(room.shrine.near).is_true()
	var arrival: SkillTreeScreen = room.shrine.open_grimoire()
	assert_int(room.shrine.opened).is_equal(1)
	assert_object(arrival).is_not_null()
	assert_bool(arrival.is_open).is_true()
	assert_bool(get_tree().paused).is_true()  # the Grimoire holds the game while it is open
	arrival.call(&"close")
	assert_bool(get_tree().paused).is_false()


func test_the_last_room_has_no_shrine_and_the_first_two_do() -> void:
	for i: int in Trials.room_count():
		assert_bool(Trials.room(i).has("shrine_x")).is_equal(i < Trials.room_count() - 1)  # the last room goes to the card: no shrine


func test_each_room_has_its_air_and_the_switch_turns_it_off() -> void:
	for i: int in Trials.room_count():
		Trials.room_index = i
		await _put(ROOM)
		var air: Node = _node.get_node_or_null(^"Weather")
		assert_object(air).override_failure_message("room %d has no air" % i).is_not_null()
		assert_str(String((air as AmbientMotes).kind)).is_equal(String(Trials.room(i)["air"]))
		await _drop()
	F2Tunables.set_value(Trials.AIR_ROW, false)
	Trials.room_index = 0
	await _put(ROOM)
	assert_object(_node.get_node_or_null(^"Weather")).is_null()


## The fourth room is optional: with its F2 row OFF the run is the first build's three rooms; ON the cistern sits between the gallery and the loft.
func test_the_cistern_is_the_optional_third_room() -> void:
	F2Tunables.clear_for_test()
	assert_bool(Trials.room4_on()).is_false()  # the default: the first build's three rooms
	assert_int(Trials.room_count()).is_equal(3)
	F2Tunables.set_value(Trials.ROOM4_ROW, true)
	assert_int(Trials.room_count()).is_equal(4)
	assert_str(String(Trials.room(2)["id"])).is_equal("cistern")
	assert_str(String(Trials.room(3)["id"])).is_equal("loft")
	F2Tunables.set_value(Trials.ROOM4_ROW, false)
	assert_int(Trials.room_count()).is_equal(3)
	assert_str(String(Trials.room(2)["id"])).is_equal("loft")
	F2Tunables.set_value(Trials.ROOM4_ROW, true)
	Trials.room_index = 2
	await _put(ROOM)
	var room: TrialsRoom = _node as TrialsRoom
	# the floor is in two pieces round the gap, and a body standing in the gap falls past the floor line
	var floors: int = 0
	for r: Rect2 in room.block_rects:
		if int(r.position.y) == room.floor_y:
			floors += 1
	assert_int(floors).is_equal(2)
