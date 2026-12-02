extends GdUnitTestSuite
## Run 61 lane S (N19, GG: "old snow track in playing in area instead of just the new one"): while GG's OST director exists (MUSIC > R60 MUSIC ON)
## no OLD player sounds on the Music bus on the route. A plain defect fix (no R61 row): R60 MUSIC is pinned on BOTH sides in every case.
##   (a) R53Ambience (Run 53's Snow sound): with the director its music ("Celesta in the Snow") is always busy (never wanted, never read from disk);
##       without the director the Run 53 rule as before (busy only while the old Music track or the conductor plays).
##   (b) Music.play_sound (Run 19's game-made sounds: the drone, the rain, the music box): with the director in a route zone a request is skipped
##       and logged, and one already sounding stops; in the finale zone (the conductor's) it plays as before; without the director it plays as before.
## The one-command repro (a render, red before / green after): python tools/r61s/bus_census.py --beats=snow_s1,snow_boss49 --each=26 --flags=ship

var _amb: R53Ambience = null


func before_test() -> void:
	R60Scope.register_f2()
	Music.r61s_silenced.clear()
	Music.play_in_headless = false


func after_test() -> void:
	if _amb != null and is_instance_valid(_amb):
		_amb.free()
	_amb = null
	R53Ambience.current = null
	Music.play_in_headless = false
	for f: Variant in Music._fx_players.keys():
		var p: AudioStreamPlayer = Music._fx_players[f] as AudioStreamPlayer
		if p != null and is_instance_valid(p):
			p.stop()
	if Music.ost != null:
		Music.ost.place_override = &""
	Music.r61s_silenced.clear()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, F2Tunables.R60_MUSIC_DEFAULT)
	Music._r60m_ost_switch()


func _director(on: bool) -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, on)
	Music._r60m_ost_switch()


func _ambience() -> R53Ambience:
	_amb = R53Ambience.new()
	get_tree().root.add_child(_amb)
	return _amb


func test_r53_music_busy_while_the_director_exists() -> void:
	_director(true)
	assert_object(Music.ost).is_not_null()
	assert_bool(R53Ambience.r61s_director()).is_true()
	assert_bool(_ambience()._music_busy()).is_true()


func test_r53_music_old_rule_without_the_director() -> void:
	_director(false)
	assert_object(Music.ost).is_null()
	assert_bool(R53Ambience.r61s_director()).is_false()
	Music.stop_now()
	assert_bool(_ambience()._music_busy()).is_false()  # no old track, no conductor: the Snow's music may play (Run 53 exactly)


func test_r53_never_reads_the_old_tune_with_the_director() -> void:
	_director(true)
	var a: R53Ambience = _ambience()
	var room: Node2D = Node2D.new()
	get_tree().root.add_child(room)
	a.enter(room, "snow", "trail", {"bed": "snow_wind", "music": "snow", "music_subs": ["*"]})
	assert_str(a.music_file.get_file()).is_equal("mus_celesta_in_the_snow.mp3")
	if not ResourceLoader.has_cached(a.music_file):
		assert_int(ResourceLoader.load_threaded_get_status(a.music_file)).is_equal(ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)  # no 3 MB read
	assert_object(a.music_p.stream).is_null()
	room.free()


func test_drone_skipped_on_the_route() -> void:
	_director(true)
	Music.ost.place_override = &"snow_boss"
	Music.play_in_headless = true
	Music.play_sound("cue_drone_low.wav", true, 0.45)
	assert_array(Music.r61s_silenced).contains(["cue_drone_low.wav"])
	var p: AudioStreamPlayer = Music._fx_players.get("cue_drone_low.wav", null) as AudioStreamPlayer
	assert_bool(p != null and p.playing).is_false()


func test_drone_plays_in_the_finale_zone() -> void:
	_director(true)
	Music.ost.place_override = &"finale"
	Music.play_in_headless = true
	Music.play_sound("cue_drone_low.wav", true, 0.45)
	assert_array(Music.r61s_silenced).not_contains(["cue_drone_low.wav"])
	var p: AudioStreamPlayer = Music._fx_players.get("cue_drone_low.wav", null) as AudioStreamPlayer
	assert_bool(p != null and p.playing).is_true()


func test_a_sounding_loop_stops_when_the_route_takes_over() -> void:
	_director(true)
	Music.ost.place_override = &"finale"
	Music.play_in_headless = true
	Music.play_sound("cue_rain_loop.wav", true, 0.5)
	var p: AudioStreamPlayer = Music._fx_players.get("cue_rain_loop.wav", null) as AudioStreamPlayer
	assert_bool(p != null and p.playing).is_true()
	Music.ost.place_override = &"title"
	Music.ost.step(0.2)  # the director reads the place (every 0.1 s)
	Music._r61s_stop_old_loops()
	assert_bool(p.playing).is_false()
	assert_array(Music.r61s_silenced).contains(["stopped:cue_rain_loop.wav"])


func test_drone_plays_without_the_director() -> void:
	_director(false)
	Music.play_in_headless = true
	Music.play_sound("cue_drone_low.wav", true, 0.45)
	assert_array(Music.r61s_silenced).is_empty()
	var p: AudioStreamPlayer = Music._fx_players.get("cue_drone_low.wav", null) as AudioStreamPlayer
	assert_bool(p != null and p.playing).is_true()
