extends GdUnitTestSuite
## Run 60 lane S (A6, with F's two game_settings hunks): GameSettings asks R60Mute bus by bus when SOUND > R60 SFX is ON. Pins the row on BOTH sides and
## the lead's flags (lead.mute_all / music_off in CombatConfig's loaded copy only; the file is never written); every bus's mute and volume restored after.
##   * row ON, mute_all true, music_off true (main today): set_bus_volume leaves Master and SFX audible, Music muted; apply_mute_all mutes Blips, leaves
##     SFX audible and boots the host;
##   * row ON, both flags false: everything audible, a slider at 0 still mutes;
##   * row OFF: Run 59 exactly: mute_all mutes SFX through set_bus_volume and apply_mute_all.

var _lead_backup: Dictionary = {}
var _bus_backup: Array = []


func before_test() -> void:
	R60Scope.register_f2()
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	CombatConfig.section("lead")
	_lead_backup = (CombatConfig._data.get("lead", {}) as Dictionary).duplicate(true)
	_bus_backup.clear()
	for i: int in AudioServer.bus_count:
		_bus_backup.append([AudioServer.is_bus_mute(i), AudioServer.get_bus_volume_db(i)])


func after_test() -> void:
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	CombatConfig._data["lead"] = _lead_backup
	if R60Sfx.host != null and is_instance_valid(R60Sfx.host):
		R60Sfx.host.free()
	R60Sfx.host = null
	for i: int in mini(_bus_backup.size(), AudioServer.bus_count):
		AudioServer.set_bus_mute(i, bool(_bus_backup[i][0]))
		AudioServer.set_bus_volume_db(i, float(_bus_backup[i][1]))


func _flags(mute_all: bool, music_off: bool) -> void:
	var lead: Dictionary = (CombatConfig._data.get("lead", {}) as Dictionary).duplicate(true)
	lead["mute_all"] = mute_all
	lead["music_off"] = music_off
	CombatConfig._data["lead"] = lead


func _muted(n: String) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(n))


func test_row_on_main_flags() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	_flags(true, true)
	GameSettings.set_bus_volume("Master", 1.0)
	GameSettings.set_bus_volume("SFX", 1.0)
	GameSettings.set_bus_volume("Music", 0.7)
	assert_bool(_muted("Master")).override_failure_message("Master muted with the row ON").is_false()
	assert_bool(_muted("SFX")).override_failure_message("SFX muted with the row ON").is_false()
	assert_bool(_muted("Music")).override_failure_message("Music audible while music_off / mute_all").is_true()
	Blip.bus()
	GameSettings.apply_mute_all()
	assert_bool(_muted("Blips")).override_failure_message("the dialogue blips audible while mute_all").is_true()
	assert_bool(_muted("SFX")).is_false()
	assert_bool(R60Sfx.host != null).override_failure_message("apply_mute_all did not boot the host").is_true()


func test_row_on_flags_off() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	_flags(false, false)
	GameSettings.set_bus_volume("Music", 0.7)
	GameSettings.set_bus_volume("SFX", 1.0)
	assert_bool(_muted("Music")).is_false()
	assert_bool(_muted("SFX")).is_false()
	GameSettings.set_bus_volume("SFX", 0.0)
	assert_bool(_muted("SFX")).override_failure_message("a slider at 0 must still mute").is_true()


func test_row_off_is_run59() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	_flags(true, true)
	GameSettings.set_bus_volume("SFX", 1.0)
	assert_bool(_muted("SFX")).override_failure_message("row OFF: mute_all must mute SFX as in Run 59").is_true()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	GameSettings.apply_mute_all()
	assert_bool(_muted("Master")).override_failure_message("row OFF: apply_mute_all must mute Master as in Run 59").is_true()
	assert_bool(R60Sfx.host == null).override_failure_message("row OFF: a host was made").is_true()


## The lead's flip (03:39): lead.mute_all stays true, music_off becomes false; both rows ON, through GameSettings (F's hunks).
func test_flip_flags_both_rows_through_game_settings() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	_flags(true, false)
	GameSettings.set_bus_volume("Master", 1.0)
	GameSettings.set_bus_volume("SFX", 1.0)
	GameSettings.set_bus_volume("Music", 0.7)
	Blip.bus()
	GameSettings.apply_mute_all()
	assert_bool(_muted("Master")).is_false()
	assert_bool(_muted("SFX")).is_false()
	assert_bool(_muted("Music")).override_failure_message("Music muted at the flip flags with R60 MUSIC ON").is_false()
	assert_bool(_muted("Blips")).override_failure_message("the dialogue blips audible while mute_all").is_true()
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	GameSettings.apply_mute_all()
	assert_bool(_muted("SFX")).override_failure_message("SFX audible with R60 SFX OFF and mute_all").is_true()
	assert_bool(_muted("Music")).is_false()
