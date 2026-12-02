extends GdUnitTestSuite
## Run 21 lane C (GG, 20:46: "even the cutscenes in bossfight need to have music"). Every cutscene of the Desire finale is replayed on the
## conductor's virtual clock with the music calls the game makes in it (BeginRun's sections, the final blows' "cut", the beats' cue and dip
## steps, the named cues), and the music's level is read every 10 ticks: the conductor's level (cuts, fades) plus the Music bus dip a beat
## applies, in dB relative to the theme's full level. With F2 MUSIC > R21 MUSIC UNDER EVERY CUTSCENE on, no cutscene goes below the floor
## (-12 dB, R21 CUTSCENE FLOOR 25 %) and the conductor never stops; OFF (Run 20) the same cutscenes went to -28 dB (cuts) and -60 dB (the
## freeze's dip), and the spare's outro stopped at the song's end.

const FRAME: float = 1.0 / 60.0
const FLOOR_DB: float = -12.5  ## the floor (-12.04 dB) with a hair for the 30 ms ramps between samples
var _dip_db: float = 0.0  ## the beat dip on the Music bus now (Beats.dip_db_for), 0 when none
var _dip_left: int = 0
var table: Array[String] = []


func before_test() -> void:
	table.clear()
	F2Tunables.clear_for_test()
	Music.reset_for_test()
	Music.virtual_clock = true
	Music.load_maps()


func after_test() -> void:
	Music.reset_for_test()


## Steps `frames` ticks; every 10 ticks samples the music (dB re full: conductor + the beat dip). Returns the lowest sample.
func _run(frames: int) -> float:
	var low: float = 0.0
	for i: int in frames:
		Music.conductor_step(FRAME)
		if _dip_left > 0:
			_dip_left -= 1
			if _dip_left == 0:
				_dip_db = 0.0
		if i % 10 == 9:
			var db: float = Music.conductor_rel_db() + _dip_db if Music.conductor_playing() else -80.0
			low = minf(low, db)
	return low


func _dip(db: float, f: int) -> void:
	_dip_db = Beats.dip_db_for(&"Music", db)
	_dip_left = f


func _row(name: String, low: float) -> float:
	table.append("%-34s min %6.1f dB  section %s  playing %s" % [name, low, Music.current_section(), Music.conductor_playing()])
	return low


## Every finale cutscene, with the music calls it makes, in order. Returns {cutscene: lowest dB}.
func _finale() -> Dictionary:
	_dip_db = 0.0
	_dip_left = 0
	var out: Dictionary = {}
	# the entrance + the reveal (finale_intro: the doors' closeup waits a beat, then its "cut"; p1_calm 1300 ticks later)
	Music.play_section(Music.section_for_role(&"entrance"))
	var low: float = _run(300)
	Music.cue(&"cut")
	low = minf(low, _run(24 + 90))
	_dip(-12.0, 110)
	low = minf(low, _run(1100))
	Music.cue(&"p1_calm")
	out["entrance + reveal"] = _row("entrance + reveal", minf(low, _run(60)))
	# the transformation: the Hall's final blow ("cut"), the t1 stage's section, the window breaking (named cut), the convulsing, the slam
	Music.play_section(&"p1_late")
	_run(120)
	Music.cue(&"cut")
	low = _run(30)
	Music.play_section(Music.section_for_role(&"transform"))
	low = minf(low, _run(120))
	Music.cue(&"window_break")
	low = minf(low, _run(300))
	Music.cue(&"transform_slam")
	out["transformation + walk-out"] = _row("transformation + walk-out", minf(low, _run(150)))
	# the chase phase 2 -> 3: the Cloister's final blow ("cut"), finale_t2's "cut"; the chase rides p2 (no jump) until the leap
	_run(300)
	Music.cue(&"cut")
	low = _run(40)
	Music.cue(&"cut")
	out["chase (phase 2 -> 3)"] = _row("chase (phase 2 -> 3)", minf(low, _run(600)))
	# the drop into the Fall: the edge section (out of order), finale_t2's fall_theme, the Fall's section
	Music.play_section(Music.section_for_role(&"edge"))
	low = _run(400)
	Music.cue(&"fall_theme")
	Music.play_section(Music.section_for_role(&"fall"))
	out["drop into the Fall"] = _row("drop into the Fall", minf(low, _run(120)))
	# the freeze: the Fall's final blow ("cut"), spent ("cut"), the ride requested; finale_freeze's "cut" and its dip (-60 dB, 240 ticks)
	_run(600)
	Music.cue(&"cut")
	low = _run(20)
	Music.cue(&"cut")
	Music.play_section(Music.section_for_role(&"ride"))
	low = minf(low, _run(30))
	Music.cue(&"cut")
	_dip(-60.0, 240)
	out["freeze"] = _row("freeze", minf(low, _run(300)))
	# the ride, then the choice (the ride flows into the choice's loop; BeginRun asks no jump)
	out["ride + choice"] = _row("ride + choice", _run(900))
	return out


func _kill() -> float:
	Music.play_section(&"choice")
	_run(120)
	Music.cue(&"final_impact")
	var low: float = _run(90)  # the impact lands on its hit; the fade after it is the designed end (then the music box)
	return _row("kill impact", low)


func _spare() -> float:
	Music.play_section(&"choice")
	_run(120)
	Music.cue(&"motif_resolve")
	return _row("spare + ending card", _run(60 * 40))  # the Lullaby's outro is 27 s; the ending and its 9 s card run past it


func test_every_finale_cutscene_has_music_above_the_floor() -> void:
	var r: Dictionary = _finale()
	var k: float = _kill()
	Music.reset_for_test()
	Music.virtual_clock = true
	Music.load_maps()
	var s: float = _spare()
	print("R21C cutscene music (ON):\n  " + "\n  ".join(table))
	for nm: Variant in r.keys():
		assert_float(float(r[nm])).override_failure_message("%s goes to %.1f dB" % [nm, float(r[nm])]).is_greater_equal(FLOOR_DB)
	assert_float(k).is_greater_equal(FLOOR_DB)
	assert_float(s).override_failure_message("spare/end card goes to %.1f dB" % s).is_greater_equal(FLOOR_DB)
	assert_bool(Music.conductor_playing()).is_true()


func test_run20_off_was_silent_in_the_cutscenes() -> void:
	# the numbers the fix answers: OFF = Run 20 (the cuts at MUSIC CUT LEVEL 4 % = -28 dB, the freeze's -60 dB dip, the outro's stop)
	F2Tunables.set_value(Music.R21_ROW, false)
	var r: Dictionary = _finale()
	Music.reset_for_test()
	Music.virtual_clock = true
	Music.load_maps()
	F2Tunables.set_value(Music.R21_ROW, false)
	var s: float = _spare()
	print("R21C cutscene music (OFF, Run 20):\n  " + "\n  ".join(table))
	assert_float(float(r["chase (phase 2 -> 3)"])).is_less(-25.0)
	assert_float(float(r["freeze"])).is_less(-25.0)
	assert_float(float(r["transformation + walk-out"])).is_less(-25.0)
	assert_float(s).is_less(-60.0)


func test_a_named_cut_holds_at_the_floor_until_its_slam_and_an_unnamed_one_comes_back() -> void:
	Music.play_section(&"transform")
	_run(30)
	Music.cue(&"window_break")
	_run(240)
	assert_float(Music.conductor_rel_db()).is_between(-12.5, -11.5)  # held (the hush), never silent
	Music.play_section(&"p2")
	_run(60)
	Music.cue(&"cut")
	_run(60)
	assert_float(Music.conductor_rel_db()).is_between(-12.5, -11.5)
	_run(int(Music.R21_CUT_HOLD_S * 60.0) + 10)
	assert_float(Music.conductor_rel_db()).is_greater(-1.0)  # back by itself
