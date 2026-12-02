extends GdUnitTestSuite
## Run 34 lead, Desire fix 1 (class playtest 18 Nov: "the game freezes after spare"; docs/goal33/DESIRE_BUGS.md bug 1):
##   * the cheat route (Esc > CHEATS > FINALE clears Showcase.begin_run): after the drawn ending is over (kill or spare) the room asks for the
##     title, so the frozen Fall is never left on screen;
##   * a BEGIN run (begin_run true) is unchanged: Showcase.ending_done owns its way out (the chapter card, then the title).
##   * the "END OF CHAPTER 1" card moves on even when the tree was left paused (PROCESS_MODE_ALWAYS, un-paused on open).

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null
var _asked: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	Projectile.clear_pool()
	HeroHud.enabled = false
	_asked.clear()
	Showcase.begin_run = false
	Showcase.scene_handler = func(p: String) -> void: _asked.append(p)
	ChapterCard.reset_for_test()


func after_test() -> void:
	get_tree().paused = false
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	Showcase.begin_run = false
	Showcase.scene_handler = Callable()
	ChapterCard.reset_for_test()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(10)


func test_cheat_route_spare_goes_back_to_the_title() -> void:
	await _load()
	Showcase.begin_run = false  # the cheat route: FinaleRoom.cheat -> Showcase.abandon_begin()
	_room.cinema_ending_done(&"spared")
	await _wait(2)
	assert_array(_asked).override_failure_message("after the spare on the cheat route nothing left the frozen room: %s" % [_asked]).contains([Showcase.TITLE_SCENE])


func test_cheat_route_kill_goes_back_to_the_title() -> void:
	await _load()
	Showcase.begin_run = false
	_room.cinema_ending_done(&"killed")
	await _wait(2)
	assert_array(_asked).contains([Showcase.TITLE_SCENE])


func test_begin_run_leaves_the_way_out_to_showcase() -> void:
	await _load()
	Showcase.begin_run = true  # a BEGIN run: Showcase.ending_done (called next by EndingShot) shows the card, then the title
	_room.cinema_ending_done(&"spared")
	await _wait(2)
	assert_array(_asked).is_empty()


func test_end_card_opens_unpaused_and_runs_while_paused() -> void:
	var then_ran: Array[bool] = [false]
	ChapterCard.scene_handler = func(_p: String) -> void: pass
	get_tree().paused = true
	ChapterCard.open(get_tree(), ChapterCard.END_TEXT, func() -> void: then_ran[0] = true, ChapterCard.END_HOLD_F)
	assert_bool(get_tree().paused).override_failure_message("the end card opened with the tree still paused").is_false()
	var card: ChapterCard = (load(ChapterCard.SCENE) as PackedScene).instantiate() as ChapterCard
	get_tree().paused = true  # left paused by something else: the card must still run
	get_tree().root.add_child(card)
	for i: int in ChapterCard.END_HOLD_F + 4:
		await get_tree().physics_frame
	var done: bool = card.done
	get_tree().paused = false
	card.free()
	assert_bool(done).override_failure_message("the end card never moved on under a paused tree").is_true()
	assert_bool(then_ran[0]).is_true()
