extends GdUnitTestSuite
## Run 19 lane C: the conductor on the Music autoload (GG's "The Lullaby That Broke", data/music/finale_map.json).
## The virtual clock (headless) runs the same decisions as the real players: these tests step it a frame at a time.
## (1) the map: every section starts on a bar line, the looping ones have a seam that doesn't jump in loudness;
## (2) 20 beat-timed events land within 1 frame of their beats; (3) a jump lands on the next beat, <= 1 beat late;
## (4) a loop seam carries the position back to the loop start; (5) a cut lands on a downbeat and the next section brings the music
## back; (6) MUSIC SYNC off: every query returns 0.

const FRAME: float = 1.0 / 60.0


func before_test() -> void:
	F2Tunables.clear_for_test()
	Music.reset_for_test()
	Music.virtual_clock = true
	Music.load_maps()


func after_test() -> void:
	Music.reset_for_test()


func _step(frames: int) -> void:
	for i: int in frames:
		Music.conductor_step(FRAME)


func _nearest(marks: Array, t: float) -> float:
	var best: float = 1e9
	for m: Variant in marks:
		if absf(float(m) - t) < absf(best - t):
			best = float(m)
	return best


func _map() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/music/finale_map.json")) as Dictionary


func test_map_sections_on_bars_and_seams_smooth() -> void:
	var m: Dictionary = _map()
	var bars: Array = m["bars"]
	assert_float(float(m["tempo_bpm"])).is_between(140.0, 150.0)
	for nm: String in ["intro", "rise", "a", "lift", "b", "breakdown", "rebuild", "climax", "final_hit", "outro"]:
		assert_bool(Music.has_section(StringName(nm))).override_failure_message("missing section " + nm).is_true()
	for s: Variant in (m["sections"] as Array):
		var sd: Dictionary = s
		if float(sd["start_s"]) > 0.0:
			assert_float(absf(_nearest(bars, float(sd["start_s"])) - float(sd["start_s"]))).override_failure_message(
				"%s not on a bar" % sd["name"]).is_less(0.002)
		if bool(sd["loop"]):
			var seam: Dictionary = sd["seam"]
			assert_float(float(seam["db_jump"])).override_failure_message("%s seam jumps %s dB" % [sd["name"], seam["db_jump"]]).is_less(1.5)
			assert_float(float(seam["tone_dist"])).is_less(0.15)
			assert_float(absf(_nearest(bars, float(sd["loop_end_s"])) - float(sd["loop_end_s"]))).is_less(0.002)


func test_twenty_beat_timed_events_land_within_a_frame() -> void:
	Music.play_section(&"a")
	assert_bool(Music.conductor_playing()).is_true()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 19
	var worst: float = 0.0
	var beats: Array = _map()["beats"]
	for k: int in 20:
		_step(rng.randi_range(1, 40))
		var wait: int = Music.ticks_to_next_beat()
		assert_int(wait).is_less_equal(int(ceil(0.43 / FRAME)))
		_step(wait)
		var pos: float = Music.song_pos_s()
		var err: float = absf(pos - _nearest(beats, pos))
		worst = maxf(worst, err)
	print("R19C sync: worst beat error over 20 beat-timed events %.2f ms" % (worst * 1000.0))
	assert_float(worst).override_failure_message("worst beat error %.4f s" % worst).is_less_equal(FRAME)


func _twenty_events(section: StringName, map_path: String) -> float:
	Music.play_section(section)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 23
	var worst: float = 0.0
	var beats: Array = (JSON.parse_string(FileAccess.get_file_as_string(map_path)) as Dictionary)["beats"]
	for k: int in 20:
		_step(rng.randi_range(1, 40))
		_step(Music.ticks_to_next_beat())
		var pos: float = Music.song_pos_s()
		worst = maxf(worst, absf(pos - _nearest(beats, pos)))
	return worst


func test_twenty_events_on_desires_theme_p1_and_p3() -> void:
	for sec: StringName in [&"p1_early", &"p3"]:
		Music.reset_for_test()
		Music.virtual_clock = true
		Music.load_maps()
		var w: float = _twenty_events(sec, "res://data/music/desire_map.json")
		print("R19C sync: %s worst beat error over 20 events %.2f ms" % [sec, w * 1000.0])
		assert_float(w).override_failure_message("%s worst %.4f s" % [sec, w]).is_less_equal(FRAME)


func test_beat_signal_lands_on_the_beat() -> void:
	var got: Array[float] = []
	var cb: Callable = func(i: int) -> void: got.append(Music.song_pos_s() - Music.beat_time(i))
	Music.beat.connect(cb)
	Music.play_section(&"climax")
	_step(600)
	Music.beat.disconnect(cb)
	assert_int(got.size()).is_greater(20)
	for e: float in got:
		assert_float(absf(e)).is_less_equal(FRAME)


func test_jump_lands_on_the_next_beat() -> void:
	Music.play_section(&"a")
	_step(97)
	var started: Array[StringName] = []
	var cb: Callable = func(n: StringName) -> void: started.append(n)
	Music.section_started.connect(cb)
	Music.play_section(&"breakdown")
	var frames: int = 0
	while started.is_empty() and frames < 120:
		_step(1)
		frames += 1
	Music.section_started.disconnect(cb)
	assert_array(started).contains([&"breakdown"])
	assert_int(frames).is_less_equal(int(ceil(0.43 / FRAME)) + 1)
	assert_float(Music.song_pos_s()).is_between(144.3, 144.45)
	assert_str(String(Music.current_section())).is_equal("breakdown")


func test_loop_seam_returns_to_the_loop_start() -> void:
	Music.play_section(&"climax")
	var info: Dictionary = Music.section_info(&"climax")
	var ls: float = float(info["loop_start"])
	var le: float = float(info["loop_end"])
	var frames: int = int((le - float(info["start"])) / FRAME) + 3
	var lowest_after: float = 1e9
	var max_before: float = 0.0
	for i: int in frames:
		var before: float = Music.song_pos_s()
		_step(1)
		max_before = maxf(max_before, before)
		if Music.song_pos_s() < before:
			lowest_after = Music.song_pos_s()
	assert_float(max_before).is_less_equal(le + FRAME)
	assert_float(lowest_after).is_between(ls, ls + 2.0 * FRAME)
	assert_bool(Music.conductor_playing()).is_true()
	assert_str(String(Music.current_section())).is_equal("climax")


func test_cut_lands_on_a_downbeat_and_comes_back() -> void:
	F2Tunables.set_value(Music.R21_ROW, false)  # Run 21 C: pins Run 20's near-silent cut (R21 MUSIC UNDER EVERY CUTSCENE OFF); RETIRE_LIST
	Music.play_section(&"b")
	_step(50)
	var bars: Array = _map()["bars"]
	Music.cut_to_silence(true)
	var wait: int = 0
	while Music.conductor_level() > 0.5 and wait < 200:
		_step(1)
		wait += 1
	var pos: float = Music.song_pos_s()
	assert_float(absf(pos - _nearest(bars, pos))).is_less_equal(3.0 * FRAME)
	_step(3)
	assert_float(Music.conductor_level()).is_less_equal(0.05)
	Music.play_section(&"rebuild")
	_step(int(ceil(0.43 / FRAME)) + 15)
	assert_float(Music.conductor_level()).is_greater(0.9)


func test_sync_off_is_the_plain_track() -> void:
	F2Tunables.set_value(&"mus_sync", false)
	Music.play_section(&"climax")
	assert_bool(Music.conductor_playing()).is_true()
	assert_float(Music.song_pos_s()).is_less(0.01)
	_step(30)
	assert_int(Music.ticks_to_next_beat()).is_equal(0)
	assert_int(Music.ticks_to_next_downbeat()).is_equal(0)
	assert_float(Music.beat_phase()).is_equal(0.0)
	F2Tunables.set_value(&"mus_sync", true)


func test_role_sections_follow_gg_music_plan() -> void:
	# GG's MUSIC_PLAN.md: Desire's theme scores the fight; the Lullaby only for the spare (and OPENING)
	for pair: Array in [[&"entrance", "entrance"], [&"reveal", "reveal"], [&"hall", "p1_early"], [&"hall_late", "p1_late"], [&"transform", "transform"],
			[&"cloister", "p2"], [&"edge", "edge"], [&"fall", "p3"], [&"ride", "ride"], [&"choice", "choice"], [&"impact", "impact"], [&"spare", "outro"]]:
		assert_str(String(Music.section_for_role(pair[0]))).is_equal(pair[1])
	assert_str(String(Music.section_info(&"p3")["song"])).is_equal("desire_map")
	assert_float(float(Music.section_info(&"impact")["hit"])).is_between(229.5, 230.5)


func test_desire_map_sections_on_bars_and_seams_smooth() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/music/desire_map.json")) as Dictionary
	var bars: Array = m["bars"]
	assert_float(float(m["tempo_bpm"])).is_between(140.0, 152.0)
	for s: Variant in (m["sections"] as Array):
		var sd: Dictionary = s
		if float(sd["start_s"]) > 0.0:
			assert_float(absf(_nearest(bars, float(sd["start_s"])) - float(sd["start_s"]))).override_failure_message("%s not on a bar" % sd["name"]).is_less(0.002)
		if bool(sd["loop"]) and sd.get("seam") != null:
			assert_float(float((sd["seam"] as Dictionary)["db_jump"])).override_failure_message("%s seam" % sd["name"]).is_less(1.5)


func test_world_sound_hooks_named_and_silent_until_gg_picks() -> void:
	# the lead's polish item 3: the window break, the slam, the edge crack, the storm breaking, the shore impact: named hooks, silent for now
	var before: int = Music.world_sound_log.size()
	for id: StringName in [&"sfx_window_break", &"sfx_transform_slam", &"sfx_edge_crack", &"sfx_storm_break", &"sfx_shore_impact"]:
		assert_bool(Music.cue_names().has(String(id))).override_failure_message("%s missing" % id).is_true()
		Music.cue(id)
		assert_str(String(Music.world_sound_log.back())).is_equal(String(id))
	assert_int(Music.world_sound_log.size() - before).is_equal(5)


func test_conductor_plays_the_ogg_copies() -> void:
	# lane B's shot_perf: a 127-162 ms frame at every section start was the MP3 seek; the conductor plays the OGG copies (seek ~3 ms)
	for sid: StringName in [&"desire_map", &"finale_map"]:
		assert_bool(Music._stream_for(sid) is AudioStreamOggVorbis).override_failure_message("%s is not the OGG copy" % sid).is_true()


func test_named_cues_land_on_their_beat_never_early() -> void:
	# the B2 numbers critic: window_break / transform_slam / final_impact are logged where they LAND, within a frame and never early;
	# the impact's hit is logged against its own time (3:50.09)
	Music.play_section(&"transform")
	_step(40)
	for id: StringName in [&"window_break", &"transform_slam", &"final_impact"]:
		Music.cue(id)
		var named: Dictionary = {}
		for i: int in 240:
			_step(1)
			for e: Dictionary in Music.sync_events:
				if e["kind"] == "named" and e["what"] == String(id):
					named = e
			if not named.is_empty():
				break
		assert_bool(named.is_empty()).override_failure_message("%s never landed" % id).is_false()
		assert_float(float(named["err_ms"])).override_failure_message("%s err %s ms" % [id, named["err_ms"]]).is_between(0.0, 1000.0 / 60.0)
	_step(120)
	var hit: Dictionary = {}
	for e: Dictionary in Music.sync_events:
		if e["kind"] == "hit":
			hit = e
	assert_float(float(hit["beat_s"])).is_between(230.0, 230.2)
	assert_float(float(hit["err_ms"])).is_between(0.0, 1000.0 / 60.0)


func test_a_jump_never_flows_back_into_the_section_before() -> void:
	# the real-audio BEGIN log: right after a jump the position sat a hair before the new start, inside the section before it, and the
	# conductor "flowed" back (transform -> p1_late, impact -> the choice's loop)
	for pair: Array in [[&"p1_late", &"transform"], [&"choice", &"impact"], [&"p2", &"edge"]]:
		Music.play_section(pair[0])
		_step(30)
		Music.play_section(pair[1])
		_step(60)
		assert_str(String(Music.current_section())).override_failure_message("%s flowed back" % pair[1]).is_not_equal(String(pair[0]))


func test_an_old_beats_restore_never_cancels_the_window_break() -> void:
	F2Tunables.set_value(Music.R21_ROW, false)  # Run 21 C: pins Run 20's near-silent cut (R21 MUSIC UNDER EVERY CUTSCENE OFF); RETIRE_LIST
	# the real-audio BEGIN log: swell_1 (an old beat's restore) 0.5 s after window_break cancelled the near-silence
	Music.play_section(&"transform")
	_step(30)
	Music.cue(&"window_break")
	_step(2)
	Music.cue(&"swell_1")
	for i: int in 240:
		_step(1)
	assert_float(Music.conductor_level()).is_less(0.1)
