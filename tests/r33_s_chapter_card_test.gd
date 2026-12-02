extends GdUnitTestSuite
## Run 33 S, class note 21: "CHAPTER 1" after the name, before the home; "END OF CHAPTER 1" after either ending, before the title.

var _went: Array[String] = []
var _card: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	ChapterCard.reset_for_test()
	Story.reset_for_test()
	_went.clear()
	ChapterCard.in_tests = true
	ChapterCard.scene_handler = func(path: String) -> void: _went.append(path)
	Story.scene_handler = func(path: String) -> void: _went.append(path)
	Showcase.scene_handler = func(path: String) -> void: _went.append(path)
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	if is_instance_valid(_card):
		_card.free()
	ChapterCard.reset_for_test()
	Story.scene_handler = Callable()
	Story.reset_for_test()
	Showcase.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.stop()
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _show_card() -> Node:
	_card = (load(ChapterCard.SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_card)
	return _card


func test_the_name_leads_to_chapter_1_then_the_home() -> void:
	Story.chapter_then(null, &"home")
	assert_array(ChapterCard.shown).is_equal(["CHAPTER 1"])
	assert_array(_went).is_equal([ChapterCard.SCENE])
	var c: ChapterCard = _show_card() as ChapterCard
	assert_bool(c.done).is_false()
	await _ticks(ChapterCard.HOLD_F + 2)
	assert_bool(c.done).override_failure_message("the card did not move on after 2 s").is_true()
	assert_str(_went[_went.size() - 1]).override_failure_message("not the home after the card: %s" % [_went]).contains("home")


func test_any_key_moves_on_after_the_guard() -> void:
	ChapterCard.open(null, ChapterCard.START_TEXT, Callable())
	var c: ChapterCard = _show_card() as ChapterCard
	await _ticks(ChapterCard.GUARD_F + 2)
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")
	assert_bool(c.done).is_true()
	assert_int(c.f).is_less(ChapterCard.HOLD_F)


func test_either_ending_shows_end_of_chapter_1_then_the_title() -> void:
	for r: StringName in [&"killed", &"spared"]:
		ChapterCard.shown.clear()
		_went.clear()
		Showcase.begin_run = true
		Showcase.ending_done(get_tree(), r)
		assert_array(ChapterCard.shown).is_equal(["END OF CHAPTER 1"])
		assert_array(_went).is_equal([ChapterCard.SCENE])
		var c: ChapterCard = _show_card() as ChapterCard
		c.finish()
		assert_str(_went[_went.size() - 1]).is_equal(Showcase.TITLE_SCENE)
		_card.free()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_frame"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false
