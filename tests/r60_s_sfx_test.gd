extends GdUnitTestSuite
## Run 60 lane S (A4, A5, A6): the R60 SFX layer. Pins SOUND > R60 SFX on BOTH sides in every case (Run 56 lesson 5) and the lead's two flags
## (data/config.json lead.mute_all / music_off, set in CombatConfig's loaded copy only, restored after each case; the file is never written).
##   * OFF: R60Sfx.play does nothing (false, no log, no host), R60Mute is inactive (GameSettings runs its Run 59 lines);
##   * the table: every event has 3 takes that load, or reuses an EXISTING SoundCues id; every take is a WAV under audio/r60/sfx/;
##   * the voice count per event: an event fired every tick for 10 s never has more than its cap (<= 2) sounding, never starts closer than its gap,
##     never more than 3 starts a second (the menu tick and the slider: the add-on's caps, 15 a second), and the layer never more than max_live at once;
##   * a take never repeats twice in a row; the lamps climb in pitch;
##   * A6, a case per bus and per flag pair: Master and SFX audible with the row ON (mute_all true or false), Blips muted while mute_all, Music muted while
##     music_off or mute_all; with the row OFF nothing here changes a bus.

var _lead_backup: Dictionary = {}
var _mute_backup: Dictionary = {}


func before_test() -> void:
	R60Scope.register_f2()
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	R60Sfx.reset_for_test()
	CombatConfig.section("lead")
	_lead_backup = (CombatConfig._data.get("lead", {}) as Dictionary).duplicate(true)
	_mute_backup.clear()
	for i: int in AudioServer.bus_count:
		_mute_backup[i] = AudioServer.is_bus_mute(i)


func after_test() -> void:
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	CombatConfig._data["lead"] = _lead_backup
	R60Sfx.reset_for_test()
	if R60Sfx.host != null and is_instance_valid(R60Sfx.host):
		R60Sfx.host.free()
	R60Sfx.host = null
	for i: Variant in _mute_backup:
		if int(i) < AudioServer.bus_count:
			AudioServer.set_bus_mute(int(i), bool(_mute_backup[i]))


func _flags(mute_all: bool, music_off: bool) -> void:
	var lead: Dictionary = (CombatConfig._data.get("lead", {}) as Dictionary).duplicate(true)
	lead["mute_all"] = mute_all
	lead["music_off"] = music_off
	CombatConfig._data["lead"] = lead


func _bus(n: String) -> int:
	var i: int = AudioServer.get_bus_index(n)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, n)
		AudioServer.set_bus_send(i, &"SFX" if n == "Blips" else &"Master")
	return i


func test_off_plays_nothing_and_makes_nothing() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	for id: String in (R60Sfx.data().get("events", {}) as Dictionary):
		assert_bool(R60Sfx.play(StringName(id))).override_failure_message("%s played with the row OFF" % id).is_false()
	assert_int(R60Sfx.log.size()).is_equal(0)
	var boot_host: Node = R60Sfx.host  # Run 60 flip proof: with the row ON by default the game's boot already made a host; set aside for this check
	R60Sfx.host = null
	R60Sfx.boot()
	assert_bool(R60Sfx.host == null).override_failure_message("the host was made with the row OFF").is_true()
	R60Sfx.host = boot_host
	assert_bool(R60Mute.active()).is_false()


func test_table_takes_load_or_reuse_an_existing_id() -> void:
	var ev: Dictionary = R60Sfx.data().get("events", {}) as Dictionary
	assert_int(ev.size()).is_greater_equal(30)
	for id: String in ev:
		var e: Dictionary = ev[id]
		assert_int(int(e.get("voices", 9))).override_failure_message("%s: voices over 2" % id).is_less_equal(2)
		if e.has("reuse"):
			var rid: StringName = StringName(String(e["reuse"]))
			assert_bool(not SoundCues.id_layers(rid).is_empty()).override_failure_message("%s reuses %s, which does not exist" % [id, rid]).is_true()
			continue
		var files: Array = e.get("files", []) as Array
		assert_int(files.size()).override_failure_message("%s: %d takes" % [id, files.size()]).is_equal(3)
		for f: Variant in files:
			assert_bool(String(f).begins_with("res://audio/r60/sfx/") and String(f).ends_with(".wav")).is_true()
			assert_bool(load(String(f)) is AudioStream).override_failure_message("%s does not load" % f).is_true()
		if not String(id).begins_with("ui_"):
			assert_int(int(e.get("gap_ms", 0))).override_failure_message("%s: gap under 334 ms (over 3 a second)" % id).is_greater_equal(334)


func test_voices_per_event_fired_every_tick() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	var ev: Dictionary = R60Sfx.data().get("events", {}) as Dictionary
	var max_live: int = int(R60Sfx.data().get("max_live", 4))
	for id: String in ev:
		R60Sfx.reset_for_test()
		var e: Dictionary = ev[id]
		var cap: int = int(e.get("voices", 2))
		var per_s: Dictionary = {}
		var last_t: int = -100000
		var gap_f: int = ceili(float(int(e.get("gap_ms", 300))) * 60.0 / 1000.0)
		for t: int in 600:
			R60Sfx.clock_override = 1000 + t
			if R60Sfx.play(StringName(id)):
				assert_int(t - last_t).override_failure_message("%s started %d ticks after the last (gap %d)" % [id, t - last_t, gap_f]).is_greater_equal(gap_f)
				last_t = t
				per_s[t / 60] = int(per_s.get(t / 60, 0)) + 1
			assert_int(R60Sfx.voices_of(StringName(id))).override_failure_message("%s: %d voices" % [id, R60Sfx.voices_of(StringName(id))]).is_less_equal(cap)
			assert_int(R60Sfx.live_count()).is_less_equal(max_live)
		var most: int = 0
		for s: Variant in per_s:
			most = maxi(most, int(per_s[s]))
		var allowed: int = 10 if id in ["ui_move", "ui_slider"] else 3  # the locked tick's own 90 ms gate: 10 a second at most
		assert_int(most).override_failure_message("%s: %d starts in one second" % [id, most]).is_less_equal(allowed)
		assert_int(most).override_failure_message("%s never played" % id).is_greater(0)


func test_layer_never_over_max_live() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	var ids: Array = (R60Sfx.data().get("events", {}) as Dictionary).keys()
	for t: int in 240:
		R60Sfx.clock_override = 5000 + t
		for id: Variant in ids:
			R60Sfx.play(StringName(String(id)))
		assert_int(R60Sfx.live_count()).is_less_equal(int(R60Sfx.data().get("max_live", 4)))
	assert_bool(R60Sfx.dropped.any(func(d: Dictionary) -> bool: return d["why"] == "max_live")).is_true()


func test_take_never_twice_in_a_row_and_lamps_climb() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	var last: String = ""
	for k: int in 30:
		R60Sfx.clock_override = 100 + k * 200
		assert_bool(R60Sfx.play(&"gate_open")).is_true()
		var f: String = String(R60Sfx.log[R60Sfx.log.size() - 1]["file"])
		assert_str(f).is_not_equal(last)
		last = f
	R60Sfx.reset_for_test()
	var pitches: Array[float] = []
	for n: int in [1, 2, 3]:
		R60Sfx.clock_override = 10000 + n * 100
		R60Sfx.play(&"lamp_lit", 2.0 * float(n - 1))
		pitches.append(float(R60Sfx.log[R60Sfx.log.size() - 1]["pitch"]))
	assert_float(pitches[1]).is_greater(pitches[0])
	assert_float(pitches[2]).is_greater(pitches[1])


func test_reuse_plays_the_locked_id_unchanged() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	SoundCues.id_log.clear()
	var n0: int = SoundCues.id_log.size()
	R60Sfx.clock_override = 777
	assert_bool(R60Sfx.play(&"ui_move")).is_true()
	assert_str(String(R60Sfx.log[R60Sfx.log.size() - 1]["reuse"])).is_equal("menu_move")
	assert_int(SoundCues.id_log.size()).is_greater(n0)
	var e: Dictionary = SoundCues.id_log[SoundCues.id_log.size() - 1]
	assert_str(String(e["id"])).is_equal("menu_move")
	assert_float(float(e["db"])).is_equal(0.0)  # GG's tick at its own level: R60 adds no gain to a locked sound


func test_mute_pair_per_bus_row_on() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	var m: int = _bus("Master")
	var s: int = _bus("SFX")
	var b: int = _bus("Blips")
	var mu: int = _bus("Music")
	for pair: Array in [[true, true], [true, false], [false, true], [false, false]]:
		_flags(bool(pair[0]), bool(pair[1]))
		R60Mute.apply()
		var tag: String = "mute_all %s music_off %s" % [pair[0], pair[1]]
		assert_bool(AudioServer.is_bus_mute(m)).override_failure_message("Master muted with the row ON (%s)" % tag).is_false()
		assert_bool(AudioServer.is_bus_mute(s)).override_failure_message("SFX muted with the row ON (%s)" % tag).is_false()
		assert_bool(AudioServer.is_bus_mute(b)).override_failure_message("Blips wrong (%s)" % tag).is_equal(bool(pair[0]))
		assert_bool(AudioServer.is_bus_mute(mu)).override_failure_message("Music wrong (%s)" % tag).is_equal(bool(pair[0]) or bool(pair[1]))


## The lead's flip (03:39): lead.mute_all stays true, lead.music_off becomes false. Each of the four row pairs, a case per bus.
func test_mute_pair_at_the_flip_flags_every_row_pair() -> void:
	var m: int = _bus("Master")
	var s: int = _bus("SFX")
	var b: int = _bus("Blips")
	var mu: int = _bus("Music")
	_flags(true, false)
	# [sfx, music] -> expected muted [Master, SFX, Blips, Music]
	var cases: Array = [[true, true, [false, false, true, false]], [true, false, [false, false, true, true]],
		[false, true, [false, true, true, false]]]
	for c: Array in cases:
		F2Tunables.set_value(R60Scope.ROW_SFX, bool(c[0]))
		F2Tunables.set_value(R60Scope.ROW_MUSIC, bool(c[1]))
		R60Mute.apply()
		var want: Array = c[2]
		var tag: String = "sfx %s music %s" % [c[0], c[1]]
		assert_bool(AudioServer.is_bus_mute(m)).override_failure_message("Master wrong (%s)" % tag).is_equal(bool(want[0]))
		assert_bool(AudioServer.is_bus_mute(s)).override_failure_message("SFX wrong (%s)" % tag).is_equal(bool(want[1]))
		assert_bool(AudioServer.is_bus_mute(b)).override_failure_message("Blips wrong (%s)" % tag).is_equal(bool(want[2]))
		assert_bool(AudioServer.is_bus_mute(mu)).override_failure_message("Music wrong (%s)" % tag).is_equal(bool(want[3]))
	# both rows OFF: R60Mute is not asked (GameSettings' Run 59 lines: all muted)
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)
	assert_bool(R60Mute.active()).is_false()
	# music ON with music_off true: Music muted, mute_all ignored for Music only when music_off is false
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	_flags(true, true)
	R60Mute.apply()
	assert_bool(AudioServer.is_bus_mute(mu)).override_failure_message("Music audible while music_off").is_true()
	_flags(false, false)
	R60Mute.apply()
	assert_bool(AudioServer.is_bus_mute(mu)).is_false()
	assert_bool(AudioServer.is_bus_mute(b)).override_failure_message("Blips muted with mute_all false").is_false()


func test_mute_pair_slider_zero_still_mutes() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	_flags(true, true)
	assert_bool(R60Mute.muted("SFX", 0.0)).is_true()
	assert_bool(R60Mute.muted("SFX", 1.0)).is_false()
	assert_bool(R60Mute.muted("Master", 0.5)).is_false()


func test_mute_pair_row_off_changes_nothing() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	_flags(true, true)
	var s: int = _bus("SFX")
	AudioServer.set_bus_mute(s, true)
	R60Mute.apply()
	assert_bool(AudioServer.is_bus_mute(s)).override_failure_message("R60Mute acted with the row OFF").is_true()


func test_enemy_families_have_their_events() -> void:
	var fam: Dictionary = R60Sfx.data().get("enemy_family", {}) as Dictionary
	assert_bool(fam.has("forest_root_thrall")).override_failure_message("the yard's first living enemy has no family").is_true()
	for kind: String in fam:
		var f: Array = fam[kind] as Array
		if String(f[0]) != "":
			assert_bool(R60Sfx.has_event(StringName("enemy_tell_" + String(f[0])))).override_failure_message("%s: no tell event" % kind).is_true()
		assert_bool(R60Sfx.has_event(StringName("enemy_hurt_" + String(f[1])))).override_failure_message("%s: no hurt event" % kind).is_true()
	assert_bool(R60Sfx.has_event(&"enemy_hurt_flesh")).is_true()
	assert_bool(R60Sfx.has_event(&"enemy_die_missing")).is_true()


func test_host_made_only_with_the_row_on() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	R60Sfx.boot()
	assert_bool(R60Sfx.host == null).is_true()
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	R60Sfx.boot()
	assert_bool(R60Sfx.host != null).is_true()
	await get_tree().process_frame
	assert_bool(R60Sfx.host.is_inside_tree()).is_true()
	assert_str(String(R60Sfx.host.name)).is_equal("R60SfxHost")
