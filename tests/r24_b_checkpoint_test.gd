extends GdUnitTestSuite
## Run 24 lane B (item 3): the chain's checkpoint. Entering a room saves the chain's place (the room, the Ichor earned = the level, the purse,
## the weapons) to Chain.chain_path; CONTINUE resumes at that room's door (or the finale, which keeps its own checkpoint); a death in a room
## restarts that room; TRIALS, OPENING and THE HALL never write the file; the player's own xp and purse come back when the chain is left.
## The file is a temp path (user://tests/), never the real user://chain.cfg.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const FINALE: String = "res://rooms/finale/finale.tscn"
const TEMP: String = "user://tests/r24_b_checkpoint_test.cfg"

var _seen: Array[String] = []
var _xp0: int = 0
var _ichor0: int = 0
var _real0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	_xp0 = Loadout.xp
	_ichor0 = Inventory.ichor()
	_real0 = FileAccess.get_file_as_string("user://chain.cfg")
	Chain.chain_path = TEMP
	DirAccess.remove_absolute(TEMP)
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
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.opening_run = false
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	DirAccess.remove_absolute(TEMP)
	Chain.chain_path = "user://chain.cfg"
	Loadout.xp = _xp0
	Inventory.add_ichor(_ichor0 - Inventory.ichor())
	F2Tunables.end_test()


func _enter_room() -> void:
	Trials.on_room_entered(null)  # TrialsRoom._ready's call


func _to_room(i: int) -> void:
	while Trials.chain_mode() and Trials.room_index < i:
		Trials.room_done(get_tree())
	_enter_room()


func test_entering_a_room_saves_the_chain() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Chain.has_checkpoint()).is_false()  # BEGIN starts fresh: nothing to continue until a room
	Chain.after_opening(get_tree())
	_enter_room()
	var cp: Dictionary = Chain.load_checkpoint()
	assert_str(String(cp.get("step", ""))).is_equal("room")
	assert_str(String(cp.get("room_id", ""))).is_equal("yard")
	assert_int(int(cp.get("room", -1))).is_equal(0)
	assert_int(int(cp.get("xp", -1))).is_equal(0)
	assert_bool(Chain.has_checkpoint()).is_true()
	assert_str(FileAccess.get_file_as_string("user://chain.cfg")).is_equal(_real0)  # only the temp file is written, never the real one


func test_continue_resumes_at_the_saved_room() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	_enter_room()
	Trials.on_shrine_used(null)  # the Yard's shrine: the grapple
	Loadout.xp = 56  # level 5 earned in the Yard
	Inventory.add_ichor(23 - Inventory.ichor())
	_to_room(1)  # the Gallery's door: saved there
	Chain.leave()  # back at the title (a quit)
	assert_bool(Chain.active).is_false()
	assert_int(Loadout.xp).is_equal(_xp0)  # the player's own xp back outside the chain
	_seen.clear()
	assert_bool(Chain.continue_run(get_tree())).is_true()
	assert_str(_seen.back()).is_equal(ROOM)
	assert_int(Trials.room_index).is_equal(1)
	assert_str(Chain.room_id(Trials.room_index)).is_equal("gallery")
	assert_bool(Trials.chain_mode()).is_true()
	assert_int(Loadout.xp).is_equal(56)
	assert_int(Inventory.ichor()).is_equal(23)
	assert_bool(Chain.owns(&"grapple")).is_true()
	assert_bool(Chain.owns(&"arcanum")).is_false()


func test_continue_in_the_finale_hands_off_to_its_checkpoint() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	while Trials.chain_mode():
		_enter_room()
		Trials.room_done(get_tree())
	assert_str(_seen.back()).is_equal(FINALE)
	assert_str(String(Chain.load_checkpoint().get("step", ""))).is_equal("finale")
	Chain.leave()
	FinaleRoom.start_checkpoint = 2  # the finale reached its Cloister checkpoint in this session
	_seen.clear()
	assert_bool(Chain.continue_run(get_tree())).is_true()
	assert_array(_seen).is_equal([FINALE])
	assert_int(FinaleRoom.start_checkpoint).is_equal(2)  # its own checkpoint, untouched: no second finale checkpoint
	assert_bool(FinaleRoom.skip_beats).is_true()
	assert_bool(Showcase.begin_run).is_true()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false


func test_a_death_restarts_the_room() -> void:
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	Loadout.xp = 30  # earned in the Yard
	_to_room(1)  # the Gallery's checkpoint: xp 30
	Loadout.xp = 40  # 10 more in the Gallery, then he dies
	_seen.clear()
	Trials.on_death()
	Trials.on_death()  # a second death in the window does not stack
	assert_array(_seen).is_empty()  # not at once: lane A's fall and fade first
	await get_tree().create_timer(Chain.restart_after_s() + 0.3).timeout
	assert_array(_seen).is_equal([ROOM])
	assert_int(Trials.room_index).is_equal(1)
	assert_int(Chain.restarts).is_equal(1)
	assert_int(Loadout.xp).is_equal(30)  # the room's own Ichor comes back with its enemies; the Yard's is kept (RETIRE_LIST R24-B1)
	assert_bool(Trials.chain_mode()).is_true()


func test_a_death_outside_the_chain_restarts_nothing() -> void:
	Trials.start(get_tree())
	_seen.clear()
	Trials.on_death()
	await get_tree().create_timer(Chain.restart_after_s() + 0.3).timeout
	assert_array(_seen).is_empty()


func test_trials_opening_and_the_hall_never_write_it() -> void:
	Trials.start(get_tree())  # TRIALS: every room entered, the card
	while Trials.active and Trials.stage == &"room":
		_enter_room()
		Trials.room_done(get_tree())
	Trials.abandon()
	Showcase.start_hall(get_tree())  # THE HALL
	Showcase.abandon_begin()
	Showcase.opening_run = true  # OPENING: its end card, then the title
	var room: _FakeOpening = _FakeOpening.new()
	add_child(room)
	var om: OpeningMusic = OpeningMusic.new()
	om.room = room
	add_child(om)
	for i: int in OpeningMusic.BACK_TO_TITLE_F + 2:
		om._physics_process(1.0 / 60.0)
	om.free()
	room.free()
	assert_bool(FileAccess.file_exists(TEMP)).is_false()
	assert_bool(Chain.has_checkpoint()).is_false()


func test_the_ending_clears_it_and_gives_the_outside_back() -> void:
	Loadout.xp = 33
	Inventory.add_ichor(17 - Inventory.ichor())
	Showcase.start_chain(get_tree())
	assert_int(Loadout.xp).is_equal(0)  # the chain's own bar starts at level 1
	Chain.after_opening(get_tree())
	_enter_room()
	Loadout.xp = 150
	while Trials.chain_mode():
		Trials.room_done(get_tree())
	Showcase.ending_done(get_tree(), &"killed")
	assert_bool(Chain.has_checkpoint()).is_false()
	assert_bool(Chain.active).is_false()
	assert_int(Loadout.xp).is_equal(33)
	assert_int(Inventory.ichor()).is_equal(17)


class _FakeOpening extends Node:
	var stage: StringName = &"over"


## GG's own game after a BEGIN (the lead, after Build 1): his saved xp and purse come back exactly, (a) when he leaves the chain for the
## title (Esc > the title, or the ending), (b) when he closed the game mid-chain and starts it again (Inventory._ready restores at startup,
## whatever scene starts). Temp paths: the loadout file and chain.cfg live under user://tests/.
const TEMP_LOADOUT: String = "user://tests/r24_b_outside_loadout.cfg"


func _with_temp_loadout() -> Array:
	var keep: Array = [Loadout.persist, Loadout.save_path]
	DirAccess.make_dir_recursive_absolute("user://tests")
	DirAccess.remove_absolute(TEMP_LOADOUT)
	Loadout.save_path = TEMP_LOADOUT
	Loadout.persist = true
	return keep


func _saved_xp_purse() -> Array[int]:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(TEMP_LOADOUT)
	return [int(cf.get_value(Loadout.SECTION, "xp", -1)), int(cf.get_value(Loadout.SECTION, "ichor", -1))]


func test_his_own_xp_and_purse_come_back_at_the_title() -> void:
	var keep: Array = _with_temp_loadout()
	Loadout.xp = 33
	Inventory.add_ichor(17 - Inventory.ichor())
	Loadout.save()
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	_enter_room()
	Loadout.xp = 150
	Inventory.add_ichor(60 - Inventory.ichor())
	Loadout.save()  # the chain's numbers reach his file while it runs
	Showcase.title(get_tree())  # Esc > the title
	assert_int(Loadout.xp).is_equal(33)
	assert_int(Inventory.ichor()).is_equal(17)
	assert_array(_saved_xp_purse()).is_equal([33, 17])  # his file, exactly
	assert_bool(Chain.has_checkpoint()).is_true()  # CONTINUE still there
	Loadout.persist = keep[0]
	Loadout.save_path = keep[1]


func test_his_own_xp_and_purse_come_back_after_a_closed_game() -> void:
	var keep: Array = _with_temp_loadout()
	Loadout.xp = 41
	Inventory.add_ichor(9 - Inventory.ichor())
	Loadout.save()
	Showcase.start_chain(get_tree())
	Chain.after_opening(get_tree())
	_enter_room()
	Loadout.xp = 120
	Inventory.add_ichor(55 - Inventory.ichor())
	Loadout.save()
	Chain.active = false  # the game is closed mid-chain: nothing ran leave()
	Trials.active = false
	Trials.chain = false
	Loadout.load_saved()  # the next start reads his file (the chain's numbers)
	assert_int(Loadout.xp).is_equal(120)
	Chain.restore_outside()  # Inventory._ready's deferred call at the next start
	assert_int(Loadout.xp).is_equal(41)
	assert_int(Inventory.ichor()).is_equal(9)
	assert_array(_saved_xp_purse()).is_equal([41, 9])
	Loadout.xp = 44
	Chain.restore_outside()  # once only: a later start changes nothing
	assert_int(Loadout.xp).is_equal(44)
	assert_bool(Chain.continue_run(get_tree())).is_true()  # CONTINUE still resumes with the chain's own numbers
	assert_int(Loadout.xp).is_equal(int(Chain.load_checkpoint().get("xp", -1)))
	Chain.leave()
	assert_int(Loadout.xp).is_equal(44)  # and gives his own back again
	Loadout.persist = keep[0]
	Loadout.save_path = keep[1]
