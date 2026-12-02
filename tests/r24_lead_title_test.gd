extends GdUnitTestSuite
## Run 24 lead: the title's entries. BEGIN = the whole game (lane B's chain), THE HALL = the old BEGIN (straight to the Hall's door), and
## CONTINUE above BEGIN (lit first) only when the chain left a checkpoint. Every file here is a temp file (Chain.chain_path in user://tests/).

const TEMP: String = "user://tests/r24_lead_title_chain.cfg"

var _t: ShowcaseTitle
var _path0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins UI > R59 TITLE OFF (Run 58's title entries and dev keys F1 / F2 / F3 / F9 / H)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)
	_path0 = Chain.chain_path
	Chain.chain_path = TEMP
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func after_test() -> void:
	if is_instance_valid(_t):
		_t.queue_free()
	_t = null
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	Chain.chain_path = _path0
	F2Tunables.end_test()


func _title() -> ShowcaseTitle:
	_t = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle
	_t.start_handler = func() -> void: pass
	add_child(_t)
	return _t


func test_no_checkpoint_begin_first_then_the_hall() -> void:
	var t: ShowcaseTitle = _title()
	await get_tree().physics_frame
	assert_array(t.shown).is_equal(["BEGIN", "THE HALL", "OPENING", "TRIALS", "WASTELAND"])  # Run 31 W: WASTELAND under TRIALS (F2 R31 WASTELAND ON TITLE)
	assert_int(t.entry).is_equal(0)
	assert_str(t.shown[t.entry]).is_equal("BEGIN")


func test_a_checkpoint_shows_continue_above_begin_and_lit() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("chain", "step", "room")
	cf.set_value("chain", "room", 1)
	assert_int(cf.save(TEMP)).is_equal(OK)
	assert_bool(Chain.has_checkpoint()).is_true()
	var t: ShowcaseTitle = _title()
	await get_tree().physics_frame
	assert_array(t.shown).is_equal(["CONTINUE", "BEGIN", "THE HALL", "OPENING", "TRIALS"])
	assert_str(t.shown[t.entry]).is_equal("CONTINUE")
	# five entries: the last one clear of PRESS ANY KEY (y 300), each one under the mouse at its own row
	assert_int(ShowcaseTitle.ENTRY_Y + 4 * ShowcaseTitle.ENTRY_GAP).is_less(290)
	for i: int in 5:
		assert_int(t.entry_at(Vector2(320.0, float(ShowcaseTitle.ENTRY_Y + i * ShowcaseTitle.ENTRY_GAP)))).is_equal(i)


func _take(name_: String) -> void:
	_t = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle  # no start_handler: the real entry calls run
	add_child(_t)
	await get_tree().physics_frame
	_t.card_f = ShowcaseTitle.INTRO_F
	_t.entry = _t.shown.find(name_)
	assert_bool(_t.advance()).is_true()  # the title card -> the controls card
	_t.card_f = ShowcaseTitle.GUARD_F
	assert_bool(_t.advance()).is_true()  # the controls card -> the entry
	assert_str(_t.chosen).is_equal(name_)
	_t.queue_free()
	_t = null


func test_the_hall_is_the_old_begin_and_begin_is_the_chain() -> void:
	var persist0: bool = Loadout.persist
	Loadout.persist = false
	var went: Array[String] = []
	Showcase.scene_handler = func(path: String) -> void: went.append(path)
	Chain.scene_handler = func(path: String) -> void: went.append(path)
	await _take("THE HALL")
	assert_array(went).is_equal([Showcase.SCENES[&"finale"]])  # straight to the Hall's door
	assert_bool(Chain.active).is_false()
	went.clear()
	await _take("BEGIN")
	assert_array(went).is_equal([Showcase.SCENES[&"opening"]])  # the whole game starts with the opening fall
	assert_bool(Chain.active).is_true()
	Chain.leave()
	Showcase.scene_handler = Callable()
	Chain.scene_handler = Callable()
	Showcase.stop()
	Showcase.begin_run = false
	Loadout.persist = persist0
