extends GdUnitTestSuite
## Run 59 F (N17; GG 30 Nov 18:20: "it shouws what path youir going on or if you are sparing killing and what ending you may end up at"):
## UI > R59 PATH (`r59_path`, R59Scope.path(), the STORY tab), pinned ON and OFF in every case.
## Every route boss's Kill / Spare end is recorded in GameState (always: a plain record); with the row ON it is saved in the chain's
## checkpoint ([path]), comes back with CONTINUE, a new game clears it; Tab's PATH page shows each boss, the lean and the ending's hook words
## ("?" while empty). OFF: no [path] is written (Run 58's file).

var _was: Dictionary = {}
var _chain_was: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	_was = GameState.boss_results.duplicate()
	GameState.boss_results = {}
	_chain_was = Chain.chain_path
	Chain.chain_path = "user://tests/r59_f_path_chain.cfg"
	if FileAccess.file_exists(Chain.chain_path):
		DirAccess.remove_absolute(Chain.chain_path)


func after_test() -> void:
	GameState.boss_results = _was
	if FileAccess.file_exists(Chain.chain_path):
		DirAccess.remove_absolute(Chain.chain_path)
	Chain.chain_path = _chain_was
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R59Scope.ROW_PATH, on)
	assert_bool(R59Scope.path()).is_equal(on)


func test_the_lean_follows_the_kills_and_spares() -> void:
	_row(true)
	assert_str(GameState.path_lean()).is_equal("")
	GameState.record_boss(&"forest", &"killed")
	assert_str(GameState.path_lean()).is_equal("killing")
	GameState.record_boss(&"rimefang", &"spared")
	assert_str(GameState.path_lean()).is_equal("mixed")
	GameState.record_boss(&"forest", &"spared")  # last write wins
	assert_str(GameState.path_lean()).is_equal("sparing")
	GameState.record_boss(&"machine", &"defeated")  # not a Kill / Spare end: ignored
	assert_bool(GameState.boss_results.has(&"machine")).is_false()


func test_with_the_row_on_the_path_is_saved_with_the_checkpoint_and_a_new_game_clears_it() -> void:
	_row(true)
	GameState.record_boss(&"forest", &"killed")
	GameState.record_boss(&"rimefang", &"spared")
	Chain.save_checkpoint({"room": 0})
	assert_dict(Chain.r59_load_path()).is_equal({&"forest": &"killed", &"rimefang": &"spared"})
	Chain.clear_checkpoint()
	assert_dict(Chain.r59_load_path()).is_empty()


func test_with_the_row_off_no_path_is_written() -> void:
	_row(false)
	GameState.record_boss(&"forest", &"killed")
	Chain.save_checkpoint({"room": 0})
	var cf: ConfigFile = ConfigFile.new()
	assert_int(cf.load(Chain.chain_path)).is_equal(OK)
	assert_bool(cf.has_section(Chain.R59_PATH_SECTION)).is_false()


func test_the_tab_page_shows_each_boss_the_lean_and_an_empty_ending() -> void:
	_row(true)
	assert_str(PathPanel.ending()).is_equal("-")
	var rows: Array[Array] = PathPanel.rows()
	assert_int(rows.size()).is_greater_equal(3)
	for r: Array in rows:
		assert_str(String(r[1])).is_equal("-")
	GameState.record_boss(&"forest", &"spared")
	rows = PathPanel.rows()
	assert_str(String(rows[0][1])).is_equal("SPARED")
	assert_str(PathPanel.ending()).is_equal("?")  # the partner's hook is empty: no words written
	assert_str(StoryLines.text("hook_r59_ending_sparing")).is_empty()
	assert_bool(StoryHook.keys().has("hook_r59_ending_mixed")).is_true()
