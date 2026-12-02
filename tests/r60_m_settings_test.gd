extends GdUnitTestSuite
## Run 60 lane M: the Settings' Music default (70 % with MUSIC > R60 MUSIC ON, for a player with no saved value). Pins the row on both
## sides. The store is an in-memory ConfigStore at user://tests/ (GameSettings.store, the static path for tests): GG's settings.cfg is
## never read or written. (1) ON + nothing saved = 0.7; (2) ON + a saved 1.0 = 1.0 and reading writes nothing; (3) OFF = 1.0 exactly
## (Run 59); (4) Effects (sfx) and Master stay 1.0 either way.

var _old: ConfigStore = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	_old = GameSettings.store
	GameSettings.reset_store(ConfigStore.new("user://tests/r60m_settings.cfg", false))


func after_test() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	GameSettings.reset_store(_old)


func test_on_default_is_70_percent() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	assert_float(float(GameSettings.value(&"music"))).is_equal_approx(0.7, 0.0001)
	assert_float(float(GameSettings.default_value(&"music"))).is_equal_approx(0.7, 0.0001)
	assert_float(float(GameSettings.value(&"sfx"))).is_equal(1.0)
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.63, 0.0001)  # the whole-mix trim (agreed with S)


func test_master_trim_with_either_row_and_saved_wins() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	assert_float(float(GameSettings.value(&"master"))).is_equal_approx(0.63, 0.0001)
	assert_float(float(GameSettings.value(&"music"))).is_equal(1.0)  # the music default moves only with the music row
	GameSettings.store.set_config(GameSettings.AUDIO_SECTION, "master", 0.9)
	assert_float(float(GameSettings.value(&"master"))).is_equal(0.9)
	F2Tunables.set_value(R60Scope.ROW_SFX, false)


func test_saved_value_wins_and_reading_writes_nothing() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	assert_bool(GameSettings.store.has_section_key(GameSettings.AUDIO_SECTION, "music")).is_false()
	GameSettings.value(&"music")
	assert_bool(GameSettings.store.has_section_key(GameSettings.AUDIO_SECTION, "music")).is_false()
	GameSettings.store.set_config(GameSettings.AUDIO_SECTION, "music", 1.0)
	assert_float(float(GameSettings.value(&"music"))).is_equal(1.0)


func test_off_is_run59() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	assert_float(float(GameSettings.value(&"music"))).is_equal(1.0)
	assert_float(float(GameSettings.default_value(&"music"))).is_equal(1.0)
	assert_float(float(GameSettings.value(&"sfx"))).is_equal(1.0)
	assert_float(float(GameSettings.value(&"master"))).is_equal(1.0)


## The flags the lead ships (03:39): lead.mute_all TRUE, lead.music_off FALSE (in memory; data/config.json untouched). The Music bus must be
## audible with R60 MUSIC ON (even with R60 SFX OFF) and muted with it OFF; music_off TRUE always mutes it.
func test_music_bus_at_the_ship_flags() -> void:
	var lead: Dictionary = CombatConfig.section("lead")
	var was: Dictionary = lead.duplicate()
	lead["mute_all"] = true
	lead["music_off"] = false
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	assert_bool(R60Mute.active()).is_true()
	assert_bool(R60Mute.muted("Music", 0.7)).override_failure_message("Music muted at the ship flags with R60 MUSIC ON").is_false()
	assert_bool(R60Mute.muted("Master", 0.63)).is_false()
	assert_bool(R60Mute.muted("Music", 0.0)).is_true()  # the slider at 0 still mutes
	lead["music_off"] = true
	assert_bool(R60Mute.muted("Music", 0.7)).is_true()  # music_off always wins
	lead["music_off"] = false
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	assert_bool(R60Mute.active()).is_false()  # both rows OFF: GameSettings' Run 59 rule (mute_all mutes every bus)
	for k: Variant in was.keys():
		lead[k] = was[k]
	for k: Variant in lead.keys():
		if not was.has(k):
			lead.erase(k)
