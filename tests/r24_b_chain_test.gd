extends GdUnitTestSuite
## Run 24 lane B (item 1): BEGIN is one chain: the title -> the opening fall -> every Trials room in file order (the Cistern whatever its F2
## row, then the chain_only rooms) -> the Hall's door -> the finale. Each door leads to the next; no results card; the rooms show names only.
## TRIALS (3 rooms with the Cistern OFF, never a chain_only room, the results card) and THE HALL (straight to the finale) are unchanged.
## Scene changes go through the scene handlers: nothing is loaded for real.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const RESULTS: String = "res://rooms/trials/results.tscn"
const OPENING: String = "res://rooms/finale/opening.tscn"
const FINALE: String = "res://rooms/finale/finale.tscn"

var _seen: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(Trials.ROOM4_ROW, false)  # the Cistern's row OFF: the chain plays it anyway, TRIALS does not
	GameState.reset()
	Chain.chain_path = "user://tests/r24_b_chain_test.cfg"
	DirAccess.remove_absolute(Chain.chain_path)
	Chain.log.clear()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.run_no = 0
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h


func after_test() -> void:
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Showcase.begin_run = false
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	F2Tunables.end_test()


## The room ids in data/trials.json file order: every room the chain plays.
func _file_rooms() -> Array[String]:
	var out: Array[String] = []
	for r: Variant in Trials.data().get("rooms", []) as Array:
		out.append(String((r as Dictionary).get("id", "")))
	return out


func test_begin_plays_the_whole_chain_in_order() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Chain.active).is_true()
	assert_bool(Showcase.begin_run).is_true()
	assert_array(_seen).is_equal([OPENING])
	Chain.after_opening(get_tree())
	var played: Array[String] = []
	var guard: int = 0
	while Trials.chain_mode() and guard < 20:
		guard += 1
		assert_str(_seen.back()).is_equal(ROOM)
		played.append(Chain.room_id(Trials.room_index))
		Trials.room_done(get_tree())  # through the room's door: the next one
	var want: Array[String] = _file_rooms()
	assert_array(played).is_equal(want)
	assert_array(played).contains(["yard", "gallery", "cistern", "loft"])
	assert_int(played.find("yard")).is_less(played.find("gallery"))
	assert_int(played.find("gallery")).is_less(played.find("cistern"))
	assert_int(played.find("cistern")).is_less(played.find("loft"))
	assert_str(_seen.back()).is_equal(FINALE)  # the last room's door: the Hall's entrance
	assert_array(_seen).not_contains([RESULTS])  # no results card in the chain
	assert_str(String(Chain.where)).is_equal("finale")
	assert_int(FinaleRoom.start_checkpoint).is_equal(1)
	assert_bool(FinaleRoom.skip_beats).is_false()  # the entrance cutscene plays (Desire's theme starts there)
	assert_bool(Showcase.begin_run).is_true()  # the ending goes back to the title


func test_chain_rooms_show_names_only() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	assert_str(Trials.hint_text("THE YARD", 2, 4, false)).is_equal("THE YARD")
	assert_str(Trials.hint_text("THE YARD", 4, 4, true)).contains("THE WAY ON IS OPEN")
	Chain.leave()
	assert_str(Trials.hint_text("THE YARD", 2, 4, false)).is_equal("THE YARD   WAVE 2 / 4")


func test_trials_unchanged() -> void:
	Trials.start(get_tree())
	assert_bool(Trials.chain_mode()).is_false()
	var played: Array[String] = []
	var guard: int = 0
	while Trials.active and Trials.stage == &"room" and guard < 20:
		guard += 1
		played.append(String(Trials.room(Trials.room_index).get("id", "")))
		Trials.room_done(get_tree())
	assert_array(played).is_equal(["yard", "gallery", "loft"])  # the Cistern's row is OFF; no chain_only room
	assert_str(_seen.back()).is_equal(RESULTS)
	for r: Variant in Trials.data().get("rooms", []) as Array:
		if bool((r as Dictionary).get("chain_only", false)):
			assert_array(played).not_contains([String((r as Dictionary).get("id", ""))])
	assert_bool(Chain.active).is_false()


func test_the_hall_unchanged() -> void:
	Showcase.start_hall(get_tree())
	assert_array(_seen).is_equal([FINALE])
	assert_bool(Chain.active).is_false()
	assert_bool(Showcase.begin_run).is_true()
	assert_int(FinaleRoom.start_checkpoint).is_equal(1)


func test_opening_end_card_leads_to_the_yard() -> void:
	Showcase.start_chain(get_tree())
	var room: _FakeOpening = _FakeOpening.new()
	add_child(room)
	var om: OpeningMusic = OpeningMusic.new()
	om.room = room
	add_child(om)
	var hold: int = int(Chain.num("opening_hold_s", 4.0) * 60.0)
	for i: int in hold + 2:
		om._physics_process(1.0 / 60.0)
	assert_str(_seen.back()).is_equal(ROOM)
	assert_str(Chain.room_id(Trials.room_index)).is_equal("yard")
	om.free()
	room.free()


class _FakeOpening extends Node:
	var stage: StringName = &"over"


## The flow critic (Build 1): the Yard's LEVEL 2 card popped over the room's name card. A level card waits until the room card is gone.
func test_the_level_card_waits_for_the_room_card() -> void:
	var host: Node = Node.new()
	add_child(host)
	var rc: ChainRoomCard = ChainRoomCard.show_on(host, "THE YARD")
	var lc: LevelUpMoment.LevelCard = LevelUpMoment.LevelCard.new()
	host.add_child(lc)
	lc.say("LEVEL 2: +1 HEALTH", 120)
	assert_bool(ChainRoomCard.up()).is_true()
	assert_str(lc.text).is_empty()  # not over the room's name
	for i: int in rc.total_f() + 2:
		rc._physics_process(1.0 / 60.0)
		lc._physics_process(1.0 / 60.0)
	assert_bool(ChainRoomCard.up()).is_false()
	lc._physics_process(1.0 / 60.0)
	assert_str(lc.text).is_equal("LEVEL 2: +1 HEALTH")  # then the level card
	host.queue_free()


## The flow critic (Build 1): the opening's end, then he was simply standing in the Yard. He drops in from the top now.
func test_the_yard_after_the_opening_is_a_drop() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	var room: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	add_child(room)  # its _ready calls Trials.on_room_entered (lane C's seam)
	await get_tree().physics_frame
	assert_float(room.hero.global_position.y).is_less(0.0)  # above the top of the screen, falling
	assert_bool(room.has_node(^"ChainDrop")).is_true()
	room.queue_free()


## The threshold doors (Gallery -> Cistern, Processional -> the Hall): the ink follows him to the door, lightens if he walks back, and opens
## in four whole steps on the next room (full ink only across the load).
func test_the_veil_follows_and_opens_on_the_next_room() -> void:
	assert_bool(Chain.veils("gallery")).is_true()
	assert_bool(Chain.veils("processional")).is_true()
	assert_bool(Chain.veils("yard")).is_false()
	if ChainVeil.current != null and is_instance_valid(ChainVeil.current):
		ChainVeil.current.free()
	var was: Node = get_tree().current_scene
	var here: Node = Node.new()  # this room
	get_tree().root.add_child(here)
	get_tree().current_scene = here
	var v: ChainVeil = ChainVeil.ensure(get_tree())
	v.set_level(9)
	v._physics_process(1.0 / 60.0)
	assert_int(v.level).is_equal(9)
	v.set_level(16)
	var next_room: Node = Node.new()
	get_tree().root.add_child(next_room)
	get_tree().current_scene = next_room  # the next room is current
	var opened_after: int = -1
	for i: int in 30:
		v._physics_process(1.0 / 60.0)
		if v.level <= 0 or v.is_queued_for_deletion():
			opened_after = i + 1
			break
	assert_int(opened_after).is_between(1, 14)  # ~0.2 s from the new room to clear
	await get_tree().process_frame
	assert_bool(ChainVeil.up()).is_false()
	get_tree().current_scene = was
	here.queue_free()
	next_room.queue_free()
