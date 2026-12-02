extends Node
## Music (autoload, Night 02 S1): the one music player and the sound director of the boss rooms.
##
## It listens to what the story already announces and plays only files that are in the repo (audio/mus, three Suno tracks by GG):
##   GameState.music_cue &"golem_fight"   the Golem wakes: its track fades in (F2 SOUND > GOLEM TRACK, default 1 Celesta in the Snow)
##   GameState.music_cue &"drop"          the plea: the music falls to PLEA DROP % (default 15) and stays low
##   GameState.music_cue &"killed"        the plea ends in a kill: the bell tolls (SoundCues plea_toll) and the music comes back up
##   GameState.music_cue &"spared"        the plea ends in a spare: the music comes back up
##   GameState.music_cue &"desire_fight"  Desire starts: her track fades in (DESIRE TRACK, default 2 Tick-Tock Waltz)
##   GameState.music_cue &"desire_withdraw"  she withdraws: the track fades out
##   Events.time_stop(true / false)       the stop ducks the music to TIME STOP DUCK % (default 20) and plays the start / end stingers;
##                                        the release brings it back
##   Events.hero_hurt                     the hurt thud (SoundCues hero_hurt; nothing played when the hero was hit before)
##   leaving the scene the track was started in (a door to the lab or a light room) fades it out: rooms without a cue are quiet.
## One AudioStreamPlayer on the "Music" bus (the Esc Settings slider; Master above it). A new track waits for the old one to fade out (one player).
## A fight that restarts after the hero's death (the same scene file, reloaded) keeps the track playing and clears the ducks.
##
## Headless runs use the Dummy audio driver: no stream is loaded unless a test sets `play_in_headless`. The decisions (which track, the
## fade, the ducks) are the same either way: tests read `track_log`, `state()` and `volume_linear()`, and drive time with `step(dt)`.

const MUS_ROOT: String = "res://audio/mus/"
const TRACKS: Array[Dictionary] = [
	{"id": &"celesta", "file": "mus_celesta_in_the_snow.mp3", "name": "CELESTA IN THE SNOW"},
	{"id": &"tick_tock", "file": "mus_tick_tock_waltz.mp3", "name": "TICK-TOCK WALTZ"},
	{"id": &"untitled", "file": "mus_untitled_suno.mp3", "name": "UNTITLED"},
]
const TAB: String = "SOUND"
const STOP_DUCK_S: float = 0.25  ## the time stop ducks and releases quickly
const SILENT_DB: float = -80.0
const LOG_MAX: int = 100
const CUES_PATH: String = "res://data/music_cues.json"
const PLACEHOLDER_ROW: StringName = &"mus_placeholder"

signal track_started(track: StringName)

var play_in_headless: bool = false  ## tests: really load and play the stream (the Dummy driver mixes it to nothing)
var track_log: Array[StringName] = []  ## every track the player started, oldest first
var stream_paths: Array[String] = []  ## the file loaded for each of them
var cue_log: Array[StringName] = []  ## every music_cue seen

var _player: AudioStreamPlayer = null
var _want: StringName = &""  ## the track the story asks for (&"" = silence)
var _cur: StringName = &""  ## the track in the player (it may be fading out)
var _gain: float = 0.0  ## 0..1: the fade in / out of the track
var _duck: float = 1.0  ## 0..1: the plea and time stop ducks, smoothed
var _duck_s: float = 1.0  ## seconds a duck change takes
var _plea: bool = false
var _stop: bool = false
var _hit_left: float = 0.0  ## seconds left of the dip a special hit gave (Impact.land): the music drops at once and comes straight back
var _hit_mult: float = 1.0
var hit_ducks: int = 0  ## dips taken (tests)
var _scene_path: String = ""  ## the scene file the wanted track was started in
var _cue_book: Dictionary = {}
var _cue_player: AudioStreamPlayer = null
var _cue_want: float = 0.0
var _cue_level: float = 0.0
var _cue_fade_s: float = 1.0
var _scene_id: int = 0
var _noticed_path: String = ""  ## the scene file seen last (notice_scene)
# R60M begin
var ost: MusicOst = null  ## Run 60 M: GG's OST director, a child only while MUSIC > R60 MUSIC is ON (OFF: no node)
# R60M end


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the fades also run while F2 or the pause menu is open
	_player = AudioStreamPlayer.new()
	_player.name = "Player"
	_player.bus = &"Music"  # a missing bus falls back to Master
	_player.volume_db = SILENT_DB
	add_child(_player)
	if GameSettings.music_off_for_run():
		GameSettings.set_bus_volume("Music", GameSettings.get_bus_volume("Music"))  # GG 19 Nov: music off for Run 36 (makes the bus, mutes it)
	GameSettings.apply_mute_all()  # GG 20 Nov (Run 40): "mute game": every bus, Master included
	register_f2()
	# R60M begin
	MusicOst.register_f2()  # the OST's F2 rows at setup (Run 21 lesson 3); the director itself is made only with the row ON
	# R60M end
	SoundCues.register_f2()
	_conductor_ready()
	GameState.music_cue.connect(on_cue)
	Events.time_stop.connect(on_time_stop)
	Events.hero_hurt.connect(on_hero_hurt)


func _exit_tree() -> void:
	stop_now()


## The F2 rows of the music (tab SOUND; the cue volumes are added after them by SoundCues.register_f2).
static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"mus_level", "MUSIC LEVEL (%)", "how loud the music is before the bus (the tracks are mastered loud)", 0.0, 100.0, 5.0, 50.0)
	F2Tunables.add_number(TAB, &"mus_fade_s", "MUSIC FADE (s)", "seconds a track takes to fade out and in, and the plea drop to fall and return", 0.1, 5.0, 0.1, 1.0)
	F2Tunables.add_number(TAB, &"mus_plea_pct", "PLEA DROP (%)", "how much music is left in the Golem's plea (0 = silence)", 0.0, 100.0, 5.0, 15.0)
	F2Tunables.add_number(TAB, &"mus_stop_pct", "TIME STOP DUCK (%)", "how much music is left while Desire holds time (0 = silence)", 0.0, 100.0, 5.0, 20.0)
	F2Tunables.add_number(TAB, &"mus_golem_track", "GOLEM TRACK", "which track plays in the Golem arena (see the TRACKS row)", 1.0, 3.0, 1.0, 1.0)
	F2Tunables.add_number(TAB, &"mus_desire_track", "DESIRE TRACK", "which track plays in Desire's arena (see the TRACKS row)", 1.0, 3.0, 1.0, 2.0)
	F2Tunables.add_info(TAB, &"mus_tracks", "TRACKS", "1 CELESTA  2 TICK-TOCK  3 UNTITLED", "the three Suno tracks in audio/mus")
	F2Tunables.section_of_tab["MUSIC"] = "SOUND"
	F2Tunables.add_toggle("MUSIC", PLACEHOLDER_ROW, "PLACEHOLDER", "ON: the finale's cues play GG's placeholder track (data/music_cues.json; nothing plays until that file is in the project). OFF (default): the cues are silent", false)


# ------------------------------------------------------------------ the story's cues
func on_cue(cue: StringName) -> void:
	cue_log.append(cue)
	if cue_log.size() > LOG_MAX:
		cue_log.pop_front()
	match cue:
		&"golem_fight":
			_start(track_for_row(&"mus_golem_track", 1))
		&"desire_fight":
			_start(track_for_row(&"mus_desire_track", 2))
		&"drop":
			_plea = true
			_duck_s = fade_s()
		&"killed":
			_plea = false
			_duck_s = fade_s()
			SoundCues.play(get_tree(), &"plea_toll")
		&"spared":
			_plea = false
			_duck_s = fade_s()
		&"desire_withdraw":
			_want = &""


## Run 13 contract 4: a beat's music cue (p1_calm, swell_1, fall_theme, cut, sting). Data in data/music_cues.json: each cue sets the placeholder track's level, over a fade.
## Silent unless F2 MUSIC > PLACEHOLDER is on, and until the track named in the data exists on disk (GG's "The Lullaby That Broke"): the hook is there either way.
func cue(id: StringName) -> void:
	cue_log.append(id)
	if cue_log.size() > LOG_MAX:
		cue_log.pop_front()
	# R60M begin
	if r60m_story_owned(id):
		return  # Run 60 M: with R60 MUSIC ON the story's waking is the OST's (ost_10, a cover of The Invitation): no Lullaby blip over it
	# R60M end
	if id == &"cut" and conductor_playing():
		cut_to_silence(true)  # Run 19: the finale's "cut" (the final blow in the Fall) is a conductor cut on the next downbeat
	var c: Dictionary = (cue_data().get("cues", {}) as Dictionary).get(String(id), {})
	if r19_cue(id) and c.is_empty():
		return  # a Run 19 cue only; an old beat's cue (p1_calm, swell_1, fall_theme) also keeps its old placeholder rule below
	if c.is_empty():
		return
	_cue_want = clampf(float(c.get("level", 0.0)), 0.0, 1.0)
	_cue_fade_s = maxf(0.02, float(c.get("fade_s", 1.0)))
	if not placeholder_on():
		return
	_ensure_cue_player()


static func placeholder_on() -> bool:
	return F2Tunables.get_b(PLACEHOLDER_ROW, false)


func cue_data() -> Dictionary:
	if _cue_book.is_empty() and FileAccess.file_exists(CUES_PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUES_PATH))
		if v is Dictionary:
			_cue_book = v as Dictionary
	return _cue_book


## True when the placeholder track is on disk.
func placeholder_found() -> bool:
	var path: String = String(cue_data().get("track", ""))
	return path != "" and ResourceLoader.exists(path)


func _ensure_cue_player() -> void:
	if _cue_player != null or not placeholder_found() or not (play_in_headless or DisplayServer.get_name() != "headless"):
		return
	var stream: AudioStream = load(String(cue_data()["track"])) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_cue_player = AudioStreamPlayer.new()
	_cue_player.name = "CuePlayer"
	_cue_player.bus = &"Music"
	_cue_player.volume_db = SILENT_DB
	_cue_player.stream = stream
	add_child(_cue_player)
	_cue_player.play()


func _step_cue(dt: float) -> void:
	var want: float = _cue_want if placeholder_on() else 0.0
	_cue_level = move_toward(_cue_level, want, dt / _cue_fade_s)
	if _cue_player != null:
		_cue_player.volume_db = linear_to_db(_cue_level) if _cue_level > 0.0005 else SILENT_DB


## The level the cues have set (0..1), for tests.
func cue_level() -> float:
	return _cue_level


func on_time_stop(active: bool) -> void:
	_stop = active
	_duck_s = STOP_DUCK_S
	SoundCues.play(get_tree(), &"stop_start" if active else &"stop_end")


## Run 04B B1: a special hit dips the music for `ms` to `left` (0..1) of its level, no fade (a dip is a beat of silence under the blow).
func duck_hit(ms: int, left: float = 0.4) -> void:
	if ms <= 0:
		return
	_hit_left = maxf(_hit_left, float(ms) / 1000.0)
	_hit_mult = clampf(left, 0.0, 1.0)
	hit_ducks += 1
	_apply_volume()


func on_hero_hurt(_pos: Vector2, _damage: int) -> void:
	SoundCues.play(get_tree(), &"hero_hurt")


func _start(track: StringName) -> void:
	# R60M begin
	if ost != null:
		return  # Run 60 M: the OST director plays the boss tracks; the old Golem track stays unloaded
	# R60M end
	_plea = false  # a fight (re)starting begins with no duck
	_stop = false
	_want = track
	_scene_path = _noticed_path


## The scene the game is in. A different scene file than the one the track was started in fades the track out (rooms without a cue are
## quiet); the same file again (the fight restarting) keeps the track and clears the ducks. A scene change in flight (no current scene) is ignored.
func notice_scene(path: String, id: int) -> void:
	if id == 0 or id == _scene_id:
		return
	_scene_id = id
	_noticed_path = path
	_plea = false
	_stop = false
	if _want != &"" and path != _scene_path:
		_want = &""


static func track_for_row(row: StringName, fallback: int) -> StringName:
	var i: int = clampi(roundi(F2Tunables.get_f(row, float(fallback))), 1, TRACKS.size()) - 1
	return TRACKS[i]["id"]


static func track_path(track: StringName) -> String:
	for t: Dictionary in TRACKS:
		if t["id"] == track:
			return MUS_ROOT + String(t["file"])
	return ""


static func fade_s() -> float:
	return maxf(0.05, F2Tunables.get_f(&"mus_fade_s", 1.0))


# ------------------------------------------------------------------ the fades
func _process(delta: float) -> void:
	var cs: Node = get_tree().current_scene
	if cs != null:
		notice_scene(cs.scene_file_path, cs.get_instance_id())
	step(delta)
	if not virtual_clock:
		conductor_step(delta)
	# R60M begin
	_r60m_ost_switch()
	# R60M end
	# R61S begin
	_r61s_stop_old_loops()
	# R61S end


# R60M begin
## Run 60 M: the OST director exists only while MUSIC > R60 MUSIC is ON (made the first frame it is on, freed the first frame it is off).
func _r60m_ost_switch() -> void:
	var want: bool = MusicOst.on()
	if want and ost == null:
		ost = MusicOst.new()
		ost.virtual = DisplayServer.get_name() == "headless" and not play_in_headless
		add_child(ost)
		_want = &""  # the old player hands over (silent under the OST)
		# R63S begin
		if OS.get_environment("CALAMITY_R63S_SHADOW") == "1":  # lane S's walk measure: a virtual director with R63 SMOOTH + SONGS forced ON hears the same walk
			var sh: MusicOst = MusicOst.new()
			sh.virtual = true
			sh.r63_force = 1
			sh.name = "MusicOstShadow"
			add_child(sh)
			sh.name = "MusicOstShadow"
			ost.shadow = sh
		# R63S end
	elif not want and ost != null:
		ost.queue_free()
		ost = null
# R60M end


## One step of the fades (seconds). _process calls it; tests call it with chosen steps.
func step(dt: float) -> void:
	var fade: float = fade_s()
	if _want != _cur:  # another track (or silence) is wanted: the old one fades out first
		_gain = move_toward(_gain, 0.0, dt / fade)
		if _gain <= 0.0001:
			_gain = 0.0
			_switch(_want)
	elif _cur != &"":
		_gain = move_toward(_gain, 1.0, dt / fade)
	var duck_to: float = 1.0
	if _plea:
		duck_to = minf(duck_to, clampf(F2Tunables.get_f(&"mus_plea_pct", 15.0) / 100.0, 0.0, 1.0))
	if _stop:
		duck_to = minf(duck_to, clampf(F2Tunables.get_f(&"mus_stop_pct", 20.0) / 100.0, 0.0, 1.0))
	_duck = move_toward(_duck, duck_to, dt / maxf(0.05, _duck_s))
	if _hit_left > 0.0:
		_hit_left = maxf(0.0, _hit_left - dt)
	_step_cue(dt)
	_apply_volume()


func _switch(track: StringName) -> void:
	_cur = track
	if track == &"":
		_halt()
		return
	track_log.append(track)
	if track_log.size() > LOG_MAX:
		track_log.pop_front()
	var path: String = track_path(track)
	stream_paths.append(path)
	if stream_paths.size() > LOG_MAX:
		stream_paths.pop_front()
	track_started.emit(track)
	if _player == null or not (play_in_headless or DisplayServer.get_name() != "headless"):
		return
	var stream: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_player.stream = stream
	_player.volume_db = SILENT_DB
	_player.play()


func _halt() -> void:
	if _player != null:
		_player.stop()
		_player.stream = null


func _apply_volume() -> void:
	if _player == null:
		return
	var vol: float = volume_linear()
	_player.volume_db = linear_to_db(vol) if vol > 0.0005 else SILENT_DB


## The player's volume before the bus (0..1): level x fade x ducks; 0 when the MUSIC switch is off.
func volume_linear() -> float:
	if _c_song != &"":
		return 0.0  # Run 19: the conductor owns the finale's music (the old Desire track stays silent under it)
	# R60M begin
	if ost != null:
		return 0.0  # the OST director owns the route's music
	# R60M end

	return clampf(F2Tunables.get_f(&"mus_level", 50.0) / 100.0, 0.0, 1.0) * _gain * _duck * (_hit_mult if _hit_left > 0.0 else 1.0)


## Everything a test wants to see: the wanted and the playing track, the fade, the ducks.
func state() -> Dictionary:
	return {"want": _want, "cur": _cur, "gain": _gain, "duck": _duck, "plea": _plea, "stop": _stop, "hit_left": _hit_left,
		"playing": _player != null and _player.playing}


func player() -> AudioStreamPlayer:
	return _player


## Silence at once, no fade (leaving the game, tests).
func stop_now() -> void:
	_want = &""
	_cur = &""
	_gain = 0.0
	_duck = 1.0
	_plea = false
	_stop = false
	_hit_left = 0.0
	_hit_mult = 1.0
	_cue_want = 0.0
	_cue_level = 0.0
	if _cue_player != null:
		_cue_player.stop()
		_cue_player.queue_free()
		_cue_player = null
	_halt()
	conductor_stop()
	stop_sounds()


## Tests: forget the logs and the state.
func reset_for_test() -> void:
	_named_wait = &""
	_named_cut_ms = -100000
	stop_now()
	track_log.clear()
	stream_paths.clear()
	cue_log.clear()
	_scene_path = ""
	_noticed_path = ""
	_scene_id = 0
	play_in_headless = false
	virtual_clock = false
	sync_on = true
	cond_log.clear()
	sync_events.clear()
	_beats_emitted = 0
	# another suite may have cut every listener of these signals: hook the music back on
	if not GameState.music_cue.is_connected(on_cue):
		GameState.music_cue.connect(on_cue)
	if not Events.time_stop.is_connected(on_time_stop):
		Events.time_stop.connect(on_time_stop)
	if not Events.hero_hurt.is_connected(on_hero_hurt):
		Events.hero_hurt.connect(on_hero_hurt)


# ================================================================== Run 19 lane C: the conductor
## The finale's music follows the fight. GG's song(s) are mapped offline by tools/r19/music_map.py into data/music/*_map.json (the
## beat grid, the bars, the sections); GG's data/music/finale_sections.json wins over the analysis. The API (LANE_RULES "Contracts"):
##   play_section(name, crossfade_s)  jump to a section on the next beat (<= 1 beat late), short equal-power crossfade; nothing playing = at once
##   loop_section(name)                the same, and that section loops on its bar lines whatever its data says
##   cut_to_silence(on_downbeat)       a drop to near-silence (MUSIC CUT LEVEL %) on the next downbeat (or now); the next play_section brings it back
##   song_pos_s()                      the song's audible position: playback + time since last mix - output latency
##   ticks_to_next_beat(max_beats)     60 Hz ticks until the next beat (capped at max_beats beats); 0 when sync is off or nothing plays
##   ticks_to_next_downbeat()          the same to the next bar line
##   beat_phase()                      0..1 through the current beat (pulses)
##   signals beat(index), bar(index)   the map's beat / bar index, as the audible position crosses it
##   sync_on                           F2 MUSIC > MUSIC SYNC (off = the plain song from the top, looped; every query returns 0)
## Two players on the Music bus swap for every jump and every loop seam (a 30 ms crossfade: no click). Headless runs (the Dummy driver)
## run a virtual clock instead of the players (the same decisions; `virtual_clock` forces it for tests).

signal beat(index: int)
signal bar(index: int)
signal section_started(name: StringName)

const MAP_PATHS: Array[String] = ["res://data/music/finale_map.json", "res://data/music/desire_map.json"]
const SECTIONS_OVERRIDE: String = "res://data/music/finale_sections.json"
const SONG2_GLOB: Array[String] = ["res://audio/mus/mus_finale_desire.mp3", "res://audio/mus/mus_finale_desire.ogg", "res://audio/mus/mus_finale_desire.wav"]
const TICK_S: float = 1.0 / 60.0
const SEAM_XFADE_S: float = 0.03
const OWNER_GROUP: StringName = &"music_owner"  ## a node in this group (BeginRun) keeps the conductor playing; with none for OWNER_GRACE_F frames it fades out
const OWNER_GRACE_F: int = 90  ## a scene change (the finale's retry reload) takes a few frames: no fade for that

var sync_on: bool = true
var virtual_clock: bool = false  ## tests: force the virtual clock, stepped only by conductor_step (never by _process)
var cond_log: Array[String] = []  ## every conductor decision, oldest first (tests, the timing log)
var cond_log_total: int = 0  ## lines ever logged (cond_log keeps the last 400)

var _songs: Dictionary = {}  ## song id -> {"res": String, "beats": PackedFloat64Array, "bars": PackedFloat64Array, "bar_beat0": int, "dur": float}
var _sections: Dictionary = {}  ## section name -> {"song": StringName, "start": float, "end": float, "loop": bool, "loop_start": float, "loop_end": float}
var _section_order: Array[StringName] = []
var _streams: Dictionary = {}  ## song id -> AudioStream (preloaded)
var _cp: Array[AudioStreamPlayer] = []  ## the two conductor players
var _cp_gain: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])
var _cp_target: PackedFloat64Array = PackedFloat64Array([0.0, 0.0])
var _cp_rate: PackedFloat64Array = PackedFloat64Array([1.0, 1.0])  ## gain change per second
var _act: int = 0  ## the active conductor player
var _c_song: StringName = &""  ## the song playing (&"" = conductor idle)
var _c_section: StringName = &""
var _c_loop: bool = false
var _c_loop_start: float = 0.0
var _c_loop_end: float = 0.0
var _vpos: float = 0.0  ## the virtual clock's song position
var _pending: Dictionary = {}  ## a scheduled jump: {"at_ticks": int (frames left), "section": StringName, "xfade": float, "force_loop": bool, "cut": bool}
var _cut_level: float = 1.0  ## 1 = full, MUSIC CUT LEVEL while cut (it moves toward _cut_target in 30 ms: no click)
var _cut_target: float = 1.0
var _last_beat_idx: int = -1
var _last_bar_idx: int = -1
var _beats_emitted: int = 0
var _song2_checked: bool = false
var _ownerless_f: int = 0
var _fading_out: bool = false


func _conductor_ready() -> void:
	for i: int in 2:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Conductor%d" % i
		p.bus = &"Music"
		p.volume_db = SILENT_DB
		add_child(p)
		_cp.append(p)
	register_conductor_f2()
	load_maps()
	_preload_streams()


static func register_conductor_f2() -> void:
	F2Tunables.add_toggle("MUSIC", &"mus_sync", "MUSIC SYNC", "ON (default): the finale's music follows the fight (sections, loops on bars, jumps on beats, cuts). OFF: GG's song plays plain from the top, looped; attacks don't wait for beats", true)
	F2Tunables.add_toggle("MUSIC", &"r19c_cond_ogg", "CONDUCTOR PLAYS OGG", "ON (Run 19): the conductor plays an OGG copy of each song (a section start seeks in well under a millisecond). OFF: the MP3 (a seek decodes from the start: a 130-160 ms frame at each section start)", true)
	F2Tunables.add_toggle("MUSIC", &"r19_game_sounds", "GAME-MADE MUSIC SOUNDS", "ON (Run 19, GG's music plan): the kill's broken music-box fragment of the motif, the low drone and the rain after it (synthesized stand-ins in audio/mus/cue_*.wav: drop a file of the same name to replace one). OFF: silence", true)
	F2Tunables.add_number("MUSIC", &"mus_cut_pct", "MUSIC CUT LEVEL (%)", "how much music is left in a cut (the window breaking, the hand closing, the final blow, the choice)", 0.0, 50.0, 1.0, 4.0)
	F2Tunables.add_number("MUSIC", &"mus_xfade_ms", "MUSIC JUMP XFADE (ms)", "the crossfade when the music jumps to a cutscene's section (on the next beat)", 10.0, 1000.0, 10.0, 150.0)
	F2Tunables.add_number("MUSIC", &"mus_finale_level", "FINALE MUSIC LEVEL (%)", "how loud GG's finale song plays before the bus", 0.0, 100.0, 5.0, 60.0)
	F2Tunables.add_toggle("MUSIC", R21_ROW, "R21 MUSIC UNDER EVERY CUTSCENE", "ON (Run 21, GG 20:46: even the cutscenes in the boss fight need music): a cut (the final blows, the window breaking, the beats' cuts) and a beat's dip only duck the theme to R21 CUTSCENE FLOOR; an unnamed cut comes back after R21 CUT HOLD; a section that reaches the song's end loops instead of stopping (the spare's Lullaby outro under the end card; the kill's fade still ends in the music box). OFF: Run 20 (near-silence cuts, the freeze's -60 dB dip)", true)
	F2Tunables.add_number("MUSIC", &"r21c_floor_pct", "R21 CUTSCENE FLOOR (%)", "how much music is left at the deepest cutscene duck (25 % = -12 dB)", 5.0, 100.0, 5.0, R21_FLOOR_PCT)
	F2Tunables.add_number("MUSIC", &"r21c_cut_hold_s", "R21 CUT HOLD (s)", "an unnamed cut (a phase's final blow, a beat's cut) comes back to full after this many seconds; a named cut (the window breaking) holds until its slam", 0.5, 8.0, 0.5, R21_CUT_HOLD_S)


## Run 21 lane C (GG, 20:46): music under every cutscene of the final fight.
const R21_ROW: StringName = &"r21c_music_under_cutscenes"
const R21_FLOOR_PCT: float = 25.0  ## the deepest a cutscene ducks the theme: -12 dB
const R21_CUT_HOLD_S: float = 2.0
var _cut_release_s: float = 0.0  ## an unnamed cut's time left before the theme comes back (Run 21)


static func r21_on() -> bool:
	return F2Tunables.get_b(R21_ROW, true)


## The lowest a cut or a dip may take the music (0..1) with Run 21 ON; 0 = Run 20 (no floor).
static func r21_floor() -> float:
	return clampf(F2Tunables.get_f(&"r21c_floor_pct", R21_FLOOR_PCT) / 100.0, 0.0, 1.0) if r21_on() else 0.0


## The conductor's level in dB relative to its full level (cuts and fades), -80 when idle (the probe and the test). Both players count
## (an equal-power crossfade keeps the power: the gains add).
func conductor_rel_db() -> float:
	if _c_song == &"":
		return SILENT_DB
	var g: float = 0.0
	for x: float in _cp_gain:
		g += x
	var v: float = minf(1.0, g) * _cut_level
	return linear_to_db(v) if v > 0.0005 else SILENT_DB


func sync_enabled() -> bool:
	return sync_on and F2Tunables.get_b(&"mus_sync", true)


## Reads the maps (song 1, song 2 when its file exists) and GG's override. Safe to call again (tests, a new song dropped in).
func load_maps() -> void:
	_songs.clear()
	_sections.clear()
	_section_order.clear()
	for path: String in MAP_PATHS:
		if not FileAccess.file_exists(path):
			continue
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (v is Dictionary):
			continue
		var m: Dictionary = v
		var res: String = String(m.get("res_path", ""))
		if res == "" or not ResourceLoader.exists(res):
			continue
		var sid: StringName = StringName(path.get_file().get_basename())
		var beats: PackedFloat64Array = PackedFloat64Array()
		for b: Variant in (m.get("beats", []) as Array):
			beats.append(float(b))
		var bars: PackedFloat64Array = PackedFloat64Array()
		for b: Variant in (m.get("bars", []) as Array):
			bars.append(float(b))
		_songs[sid] = {"res": res, "beats": beats, "bars": bars, "dur": float(m.get("duration_s", 0.0)),
			"bar_beat0": int(m.get("downbeat_offset_beats", 0))}
		for s: Variant in (m.get("sections", []) as Array):
			_add_section(sid, s as Dictionary)
	if FileAccess.file_exists(SECTIONS_OVERRIDE):
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(SECTIONS_OVERRIDE))
		if o is Dictionary:
			# Run 19 (GG's MUSIC_PLAN.md: two songs): {"songs": [{"song": <file>, "sections": [...]}, ...]}; the one-song form still reads
			var blocks: Array = ((o as Dictionary).get("songs", []) as Array).duplicate()
			if (o as Dictionary).has("sections"):
				blocks.append(o)
			for blk: Variant in blocks:
				var song_file: String = String((blk as Dictionary).get("song", ""))
				var sid2: StringName = &""
				for k: Variant in _songs.keys():
					if String((_songs[k] as Dictionary)["res"]).get_file() == song_file:
						sid2 = k
				if _songs.has(sid2):
					for s: Variant in ((blk as Dictionary).get("sections", []) as Array):
						_add_section(sid2, s as Dictionary)


func _add_section(sid: StringName, s: Dictionary) -> void:
	var nm: StringName = StringName(String(s.get("name", "")))
	if nm == &"":
		return
	var start: float = float(s.get("start_s", 0.0))
	var end: float = float(s.get("end_s", start))
	var row: Dictionary = {"song": sid, "start": start, "end": end, "loop": bool(s.get("loop", false)),
		"loop_start": float(s.get("loop_start_s", start)), "loop_end": float(s.get("loop_end_s", end)), "hit": float(s.get("hit_s", -1.0))}
	if not _sections.has(nm):
		_section_order.append(nm)
	_sections[nm] = row


## Run 19 C (lane B's shot_perf: a 127-162 ms frame at every section start): an MP3 seek decodes from the song's start on the main thread.
## The conductor plays an OGG copy of each song (audio/mus/conductor/<name>.ogg, made by tools/r19/conductor_ogg.py from the MP3 with
## ffmpeg: the same samples, 0 lag against the MP3 the maps were built from), whose seek is a page bisection. F2 MUSIC > CONDUCTOR OGG.
func _cond_res(res: String) -> String:
	if not F2Tunables.get_b(&"r19c_cond_ogg", true):
		return res
	var o: String = res.get_base_dir().path_join("conductor").path_join(res.get_file().get_basename() + ".ogg")
	return o if ResourceLoader.exists(o) else res


func _preload_streams() -> void:
	for sid: Variant in _songs.keys():
		var res: String = _cond_res(String((_songs[sid] as Dictionary)["res"]))
		if not _streams.has(sid) and _audible():
			ResourceLoader.load_threaded_request(res, "AudioStream")


func _stream_for(sid: StringName) -> AudioStream:
	if _streams.has(sid):
		return _streams[sid]
	var res: String = _cond_res(String((_songs[sid] as Dictionary)["res"]))
	var st: AudioStream = null
	if ResourceLoader.load_threaded_get_status(res) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		st = ResourceLoader.load_threaded_get(res) as AudioStream
	if st == null:
		st = load(res) as AudioStream
	if st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = false  # the conductor loops sections itself
	elif st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	_streams[sid] = st
	return st


func _audible() -> bool:
	return not virtual_clock and (play_in_headless or DisplayServer.get_name() != "headless")


## Song 2 (GG's Desire theme) dropped in: true once its map exists (run tools/r19/music_map.py on it).
func song2_present() -> bool:
	for p: String in SONG2_GLOB:
		if ResourceLoader.exists(p):
			return true
	return false


func has_section(name: StringName) -> bool:
	return _sections.has(name)


func section_names() -> Array[StringName]:
	return _section_order.duplicate()


func section_info(name: StringName) -> Dictionary:
	return (_sections.get(name, {}) as Dictionary).duplicate()


func current_section() -> StringName:
	return _c_section


func conductor_playing() -> bool:
	return _c_song != &""


## The section a moment of the fight plays (GG's MUSIC_PLAN.md: Desire's theme scores the whole final fight; the Lullaby only when its
## song is missing). Roles: entrance, reveal, hall, hall_late, transform, cloister, edge, fall, ride, choice, impact, spare.
const ROLES: Dictionary[StringName, Array] = {
	&"entrance": [&"entrance", &"intro"], &"reveal": [&"reveal", &"rise"], &"hall": [&"p1_early", &"a"], &"hall_late": [&"p1_late", &"b"],
	&"transform": [&"transform", &"breakdown"], &"cloister": [&"p2", &"climax"], &"edge": [&"edge", &"final_hit"], &"fall": [&"p3", &"climax"],
	&"ride_fight": [&"p3", &"climax"], &"ride": [&"ride", &"final_hit"], &"choice": [&"choice", &"outro"], &"impact": [&"impact", &"final_hit"],
	&"spare": [&"outro"],
}


func section_for_role(role: StringName) -> StringName:
	for nm: Variant in (ROLES.get(role, []) as Array):
		if _sections.has(nm):
			return nm
	return role


## Seconds from now until the current section's marked hit (the impact's blow: data/music/desire_map.json "hit_s"), -1 when none.
func seconds_to_hit() -> float:
	if _c_song == &"" or not _sections.has(_c_section):
		return -1.0
	var h: float = float((_sections[_c_section] as Dictionary).get("hit", -1.0))
	return h - song_pos_s() if h >= 0.0 else -1.0


## A jump that waits for the next DOWNBEAT instead of the next beat (the slam back after the window's cut).
func play_section_on_downbeat(name: StringName, crossfade_s: float = 0.05) -> void:
	if not sync_enabled() or _c_song == &"" or not _sections.has(name):
		play_section(name, crossfade_s)
		return
	_log("request %s on the downbeat" % name)
	_pending = {"at_ticks": ticks_to_next_downbeat(), "at_s": _next_mark(_bars_of(_c_song), song_pos_s()), "section": name, "xfade": crossfade_s, "force_loop": false, "cut": false}
	if int(_pending["at_ticks"]) <= 0:
		_fire_pending()


# ------------------------------------------------------------------ the API
func play_section(name: StringName, crossfade_s: float = 0.15) -> void:
	_request(name, crossfade_s, false)


func loop_section(name: StringName) -> void:
	_request(name, maxf(0.05, F2Tunables.get_f(&"mus_xfade_ms", 150.0) / 1000.0), true)


# R60M begin
## Run 60 M: with MUSIC > R60 MUSIC ON, the STORY's conductor calls (the Lullaby's intro at BEGIN, the waking's hush / ignite cues) give way to
## the OST director: in today's game they sound ~2.5 s each and fade (no music owner in the story). The finale, OPENING and the endings
## (Story inactive) keep the conductor exactly. OFF: nothing changes.
var r60m_skipped: Array[String] = []


func r60m_story_owned(what: StringName) -> bool:
	if ost == null or not Story.active:
		return false
	if not (what in [&"intro", &"awaken_hush", &"awaken_ignite"]):
		return false
	r60m_skipped.append(String(what))
	return true
# R60M end


func _request(name: StringName, crossfade_s: float, force_loop: bool) -> void:
	# R60M begin
	if r60m_story_owned(name):
		return
	# R60M end
	_log("request %s xfade %.2f loop %s" % [name, crossfade_s, force_loop])
	if not _sections.has(name):
		_log("unknown section %s" % name)
		return
	if not sync_enabled():
		if _c_song == &"":
			var sid: StringName = (_sections[name] as Dictionary)["song"]
			_start_at(sid, 0.0, 0.0, &"plain")
			_c_loop = true
			_c_loop_start = 0.0
			_c_loop_end = float((_songs[sid] as Dictionary)["dur"])
		return
	if _c_song == &"":
		_jump(name, 0.0, force_loop)
		return
	var wait: int = _ticks_to_next_beat_raw()
	_pending = {"at_ticks": wait, "at_s": _next_mark(_beats_of(_c_song), song_pos_s()), "section": name, "xfade": crossfade_s, "force_loop": force_loop, "cut": false}
	if wait <= 0:
		_fire_pending()


func cut_to_silence(on_downbeat: bool = true) -> void:
	_log("cut downbeat %s" % on_downbeat)
	if not sync_enabled() or _c_song == &"":
		return
	var wait: int = ticks_to_next_downbeat() if on_downbeat else 0
	_pending = {"at_ticks": wait, "at_s": _next_mark(_bars_of(_c_song), song_pos_s()) if on_downbeat else song_pos_s(), "section": &"", "xfade": 0.03, "force_loop": false, "cut": true}
	if wait <= 0:
		_fire_pending()


## Fades the conductor out over `s` seconds, then stops it.
func conductor_fade_out(s: float) -> void:
	if _c_song == &"":
		return
	_log("fade out %.2f" % s)
	_pending = {}
	_fading_out = true
	for i: int in _cp.size():
		_cp_target[i] = 0.0
		_cp_rate[i] = 1.0 / maxf(0.05, s)


## Stops the conductor at once (back to the title, tests).
func conductor_stop() -> void:
	_pending = {}
	_fading_out = false
	_ownerless_f = 0
	_c_song = &""
	_c_section = &""
	_c_loop = false
	_cut_level = 1.0
	_cut_target = 1.0
	_cut_release_s = 0.0
	for i: int in _cp.size():
		_cp_gain[i] = 0.0
		_cp_target[i] = 0.0
		_cp[i].stop()
		_cp[i].volume_db = SILENT_DB
	_last_beat_idx = -1
	_last_bar_idx = -1


func song_pos_s() -> float:
	if _c_song == &"":
		return 0.0
	if _use_virtual():
		return _vpos
	var p: AudioStreamPlayer = _cp[_act]
	if not p.playing:
		return _vpos
	return maxf(0.0, p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())


func _use_virtual() -> bool:
	return not _audible() or _cp.is_empty()


func ticks_to_next_beat(max_beats: int = 1) -> int:
	if not sync_enabled() or _c_song == &"":
		return 0
	var t: int = _ticks_to_next_beat_raw()
	var cap: int = int(ceil(float(maxi(1, max_beats)) * _beat_period() / TICK_S))
	return clampi(t, 0, cap)


func ticks_to_next_downbeat() -> int:
	if not sync_enabled() or _c_song == &"":
		return 0
	var nb: float = _next_mark(_bars_of(_c_song), song_pos_s())
	return maxi(0, roundi((nb - song_pos_s()) / TICK_S))


func beat_phase() -> float:
	if not sync_enabled() or _c_song == &"":
		return 0.0
	var beats: PackedFloat64Array = _beats_of(_c_song)
	var pos: float = song_pos_s()
	var i: int = beats.bsearch(pos, false) - 1  # last beat <= pos
	if i < 0 or i + 1 >= beats.size():
		return 0.0
	return clampf((pos - beats[i]) / maxf(0.001, beats[i + 1] - beats[i]), 0.0, 1.0)


## The map's beat index at the audible position (-1 before the first beat).
func beat_index() -> int:
	if _c_song == &"":
		return -1
	return _beats_of(_c_song).bsearch(song_pos_s() + 0.0005, false) - 1


func beat_time(index: int) -> float:
	var beats: PackedFloat64Array = _beats_of(_c_song)
	return beats[index] if index >= 0 and index < beats.size() else -1.0


func _beat_period() -> float:
	var beats: PackedFloat64Array = _beats_of(_c_song)
	var i: int = clampi(beats.bsearch(song_pos_s(), false) - 1, 0, maxi(0, beats.size() - 2))
	return (beats[i + 1] - beats[i]) if beats.size() >= 2 else 0.4167


func _beats_of(sid: StringName) -> PackedFloat64Array:
	return (_songs.get(sid, {}) as Dictionary).get("beats", PackedFloat64Array())


func _bars_of(sid: StringName) -> PackedFloat64Array:
	return (_songs.get(sid, {}) as Dictionary).get("bars", PackedFloat64Array())


## The next mark (beat or bar) after pos, folded by the loop: a mark past the loop end is the loop end itself (a bar line).
func _next_mark(marks: PackedFloat64Array, pos: float) -> float:
	var i: int = marks.bsearch(pos + 0.0005, false)
	var nxt: float = marks[i] if i < marks.size() else float((_songs.get(_c_song, {}) as Dictionary).get("dur", pos))
	if _c_loop and nxt >= _c_loop_end - 0.002:
		return _c_loop_end
	return nxt


func _ticks_to_next_beat_raw() -> int:
	var pos: float = song_pos_s()
	var nb: float = _next_mark(_beats_of(_c_song), pos)
	return maxi(0, roundi((nb - pos) / TICK_S))


# ------------------------------------------------------------------ the jumps, the loops, the fades
func _fire_pending() -> void:
	var p: Dictionary = _pending
	_pending = {}
	if bool(p.get("cut", false)):
		_cut_target = maxf(clampf(F2Tunables.get_f(&"mus_cut_pct", 4.0) / 100.0, 0.0, 1.0), r21_floor())
		# Run 21 C: an unnamed cut (a final blow, a beat's "cut") is a short duck that comes back by itself; a named one holds for its slam
		_cut_release_s = F2Tunables.get_f(&"r21c_cut_hold_s", R21_CUT_HOLD_S) if r21_on() and _named_wait == &"" else 0.0
		_log("cut fired at %.3f" % song_pos_s())
		_sync_note("cut", "downbeat")
		if _named_wait != &"":
			_named_cut_ms = Time.get_ticks_msec()
		_note_named()
		return
	_note_named()  # the moment it lands: the old song's beat, before the jump
	_jump(p["section"], float(p["xfade"]), bool(p["force_loop"]))


## Run 19 C (the B2 numbers critic read the cue REQUESTS as early hits): a named cue (window_break, transform_slam, final_impact, ...)
## is logged again as "named" on the frame its cut or jump actually lands, on its beat.
func _note_named() -> void:
	if _named_wait != &"":
		_sync_note("named", String(_named_wait))
		_named_wait = &""


var _named_wait: StringName = &""
var _named_cut_ms: int = -100000
var _hit_noted: float = -1.0


func _jump(name: StringName, xfade: float, force_loop: bool) -> void:
	_sync_note("jump_from", String(_c_section))
	_hit_noted = -1.0
	var s: Dictionary = _sections[name]
	_fading_out = false
	_ownerless_f = 0
	_cut_target = 1.0
	_cut_release_s = 0.0
	_start_at(s["song"], float(s["start"]), xfade, name)
	_c_loop = force_loop or bool(s["loop"])
	_c_loop_start = float(s["loop_start"]) if bool(s["loop"]) else float(s["start"])
	_c_loop_end = float(s["loop_end"]) if bool(s["loop"]) else float(s["end"])
	section_started.emit(name)


func _start_at(sid: StringName, at_s: float, xfade: float, label: StringName) -> void:
	var from_pos: float = song_pos_s()
	var was_playing: bool = _c_song != &""
	var nxt: int = 1 - _act if was_playing else _act
	_c_song = sid
	_c_section = label
	_vpos = at_s
	var rate: float = 1.0 / maxf(0.01, xfade) if xfade > 0.0 else 1000.0
	if was_playing:
		_cp_target[_act] = 0.0
		_cp_rate[_act] = rate
	_cp_target[nxt] = 1.0
	_cp_rate[nxt] = rate
	_cp_gain[nxt] = 0.0 if xfade > 0.0 else 1.0
	_act = nxt
	_last_beat_idx = _beats_of(sid).bsearch(at_s + 0.0005, false) - 1
	_last_bar_idx = _bars_of(sid).bsearch(at_s + 0.0005, false) - 1
	_log("start %s at %.3f (from %.3f) xfade %.3f" % [label, at_s, from_pos, xfade])
	if not _use_virtual():
		var st: AudioStream = _stream_for(sid)
		var p: AudioStreamPlayer = _cp[nxt]
		if p.stream != st:
			p.stream = st
		p.volume_db = SILENT_DB if xfade > 0.0 else _cond_db(1.0)
		p.play(at_s)


func _cond_db(g: float) -> float:
	var v: float = g * _cut_level * clampf(F2Tunables.get_f(&"mus_finale_level", 60.0) / 100.0, 0.0, 1.0)
	return linear_to_db(v) if v > 0.0005 else SILENT_DB


## The conductor's level now (0..1, the active player's gain x the cut): tests.
func conductor_level() -> float:
	return _cp_gain[_act] * _cut_level if _c_song != &"" else 0.0


## One step of the conductor (seconds): the virtual clock, the pending jump, the loop seam, the beat and bar signals, the fades.
func conductor_step(dt: float) -> void:
	if _c_song == &"":
		return
	# nobody owns the song any more (the finale was left for the lab, the opening, a test room): it fades out over a second
	if not virtual_clock and is_inside_tree():
		if get_tree().get_nodes_in_group(OWNER_GROUP).is_empty():
			_ownerless_f += 1
			if _ownerless_f == OWNER_GRACE_F:
				conductor_fade_out(1.0)
		else:
			_ownerless_f = 0
	if _fading_out and _cp_gain[_act] <= 0.0001:
		conductor_stop()
		return
	if _use_virtual():
		_vpos += dt
	# a pending jump or cut: it fires on the frame whose middle is nearest its beat on the AUDIBLE clock (the real sync log: counting frames
	# alone landed 20-30 ms late); the frame count stays a safety net (two frames over), and a loop seam that passed the mark fires it
	if not _pending.is_empty():
		_pending["at_ticks"] = int(_pending["at_ticks"]) - 1
		var now_s: float = song_pos_s()
		var at_s: float = float(_pending.get("at_s", now_s))
		if now_s >= at_s or now_s < at_s - 2.0 or int(_pending["at_ticks"]) <= -2:  # Run 19 C (the B2 numbers critic): on the first frame AT or after the beat, never early
			_fire_pending()
	var pos: float = song_pos_s()
	# the loop seam: half a frame early at most, the overshoot carried into the loop start
	if _c_loop and pos + dt * 0.5 >= _c_loop_end:
		var over: float = maxf(0.0, pos - _c_loop_end)
		_log("seam %s at %.3f -> %.3f" % [_c_section, pos, _c_loop_start + over])
		var keep_section: StringName = _c_section
		var ls: float = _c_loop_start
		var le: float = _c_loop_end
		_start_at(_c_song, _c_loop_start + over, SEAM_XFADE_S, keep_section)
		_c_loop = true
		_c_loop_start = ls
		_c_loop_end = le
		pos = song_pos_s()
	elif not _c_loop and pos >= float((_songs[_c_song] as Dictionary)["dur"]) - 0.01:
		if r21_on() and _c_section != &"fade" and _sections.has(_c_section):
			# Run 21 C: the song's last section (the spare's Lullaby outro) loops under the end card instead of stopping; the kill's fade
			# still plays out into silence and the broken music box (GG's plan)
			var ls2: float = float((_sections[_c_section] as Dictionary)["start"])
			var le2: float = float((_songs[_c_song] as Dictionary)["dur"]) - 0.02
			_log("song end: %s loops (r21)" % _c_section)
			var keep2: StringName = _c_section
			_start_at(_c_song, ls2, SEAM_XFADE_S, keep2)
			_c_loop = true
			_c_loop_start = ls2
			_c_loop_end = le2
			pos = song_pos_s()
		else:
			_log("song end")
			conductor_stop()
			return
	# the beat and bar signals
	var bi: int = _beats_of(_c_song).bsearch(pos + dt * 0.5, false) - 1  # the frame whose middle is nearest the beat (the real sync log)
	if bi > _last_beat_idx:
		_last_beat_idx = bi
		_beats_emitted += 1
		_sync_note("beat", str(bi))
		beat.emit(bi)
	elif bi < _last_beat_idx - 1:
		_last_beat_idx = bi
	var bri: int = _bars_of(_c_song).bsearch(pos + dt * 0.5, false) - 1
	if bri > _last_bar_idx:
		_last_bar_idx = bri
		bar.emit(bri)
	elif bri < _last_bar_idx - 1:
		_last_bar_idx = bri
	# Run 19 C (the B2 numbers critic): the section's named hit (the impact's 3:50.09) logged on the frame nearest it
	if _sections.has(_c_section):
		var hs: float = float((_sections[_c_section] as Dictionary).get("hit", -1.0))
		if hs > 0.0 and pos >= hs and _hit_noted != hs:
			_hit_noted = hs
			_sync_note("hit", String(_c_section), hs)
	# the name of the section the song has flowed into (a non-looping section plays on into the next one)
	if not _c_loop:
		for nm: StringName in _section_order:
			var s: Dictionary = _sections[nm]
			# Run 19 C (the real-audio BEGIN log): only FORWARD, into a section that starts after the current one; right after a jump the
			# audible position can sit a few ms before the new section's start, inside the one before it (it used to "flow" back into
			# p1_late from the transformation, and into the choice's loop from the impact)
			var cur_start: float = float((_sections[_c_section] as Dictionary)["start"]) if _sections.has(_c_section) else -1.0
			if s["song"] == _c_song and pos >= float(s["start"]) and pos < float(s["end"]) and nm != _c_section and _c_section != &"plain" 					and float(s["start"]) > cur_start:
				_c_section = nm
				if bool(s["loop"]):
					_c_loop = true
					_c_loop_start = float(s["loop_start"])
					_c_loop_end = float(s["loop_end"])
				_log("flowed into %s at %.3f" % [nm, pos])
				_sync_note("flow", String(nm), float(s["start"]))
				section_started.emit(nm)
				break
	# the fades
	if _cut_release_s > 0.0:
		_cut_release_s -= dt
		if _cut_release_s <= 0.0:
			_cut_release_s = 0.0
			if not bool(_pending.get("cut", false)):
				_cut_target = 1.0
				_log("cut released (r21)")
	_cut_level = move_toward(_cut_level, _cut_target, dt / 0.03)
	for i: int in _cp.size():
		_cp_gain[i] = move_toward(_cp_gain[i], _cp_target[i], _cp_rate[i] * dt)
		if i != _act and _cp_gain[i] <= 0.0001 and _cp[i].playing:
			_cp[i].stop()
		if not _use_virtual():
			var g: float = sqrt(clampf(_cp_gain[i], 0.0, 1.0))  # equal power
			_cp[i].volume_db = _cond_db(g) if (i == _act or _cp_gain[i] > 0.0001) else SILENT_DB


func _log(line: String) -> void:
	cond_log.append(line)
	cond_log_total += 1
	if cond_log.size() > 400:
		cond_log.pop_front()



# ================================================================== Run 19: the named cues (GG's MUSIC_PLAN.md; reusable by later areas)
## data/music/cues.json names every music moment so any scene can ask for it by name (Music.cue(&"motif_fragment") ...):
##   {"play": <section>} a jump on the next beat | {"play_downbeat": <section>} on the next downbeat | {"role": <role>} the role's section |
##   {"cut": true} near-silence on the next downbeat | {"sound": <file>, "loop": bool} one of the game-made sounds (the music box, the drone,
##   the rain) on its own player | {"stop_sounds": true} | "xfade": seconds | "then": [another cue, ...] fired at once after it.
const CUES_R19: String = "res://data/music/cues.json"
var _r19_cues: Dictionary = {}
var _fx_players: Dictionary = {}  ## file -> AudioStreamPlayer (the music box, the drone, the rain)
var sound_log: Array[String] = []  ## every game-made sound started (tests)


func r19_cue(id: StringName) -> bool:
	if _r19_cues.is_empty() and FileAccess.file_exists(CUES_R19):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUES_R19))
		if v is Dictionary:
			_r19_cues = (v as Dictionary).get("cues", {}) as Dictionary
	if not _r19_cues.has(String(id)):
		return false
	var c: Dictionary = _r19_cues[String(id)]
	var xf: float = float(c.get("xfade", F2Tunables.get_f(&"mus_xfade_ms", 150.0) / 1000.0))
	_log("cue %s" % id)
	_sync_note("cue_request", String(id))
	if c.has("role") or c.has("play") or c.has("play_downbeat") or bool(c.get("cut", false)):
		_named_wait = id
	if c.has("role"):
		play_section(section_for_role(StringName(String(c["role"]))), xf)
	if c.has("play"):
		play_section(StringName(String(c["play"])), xf)
	if c.has("play_downbeat"):
		play_section_on_downbeat(StringName(String(c["play_downbeat"])), xf)
	if bool(c.get("cut", false)):
		cut_to_silence(true)
	if bool(c.get("restore", false)):
		restore_level()
	if bool(c.get("stop_sounds", false)):
		stop_sounds()
	if c.has("sound"):
		play_sound(String(c["sound"]), bool(c.get("loop", false)), float(c.get("level", 0.6)))
	if c.has("sfx"):
		world_sound(id, String(c["sfx"]), float(c.get("level", 0.8)))
	for nxt: Variant in (c.get("then", []) as Array):
		r19_cue(StringName(String(nxt)))
	return true


## A game-made sound on its own player on the Music bus (audio/mus/<file>); `loop` repeats the whole file.
func play_sound(file: String, loop: bool, level: float) -> void:
	sound_log.append(file)
	if not F2Tunables.get_b(&"r19_game_sounds", true) or not _audible():
		return
	# R61S begin
	if r61s_route_owned():
		r61s_silenced.append(file)
		return  # Run 61 S (N19): on the route the OST director owns the Music bus (Rimefang's entrance and the Iron Procession's start cued the kill's drone loop)
	# R61S end
	var path: String = MUS_ROOT + file
	if not ResourceLoader.exists(path):
		return
	var st: AudioStream = load(path) as AudioStream
	if st is AudioStreamWAV:
		var w: AudioStreamWAV = (st as AudioStreamWAV).duplicate() as AudioStreamWAV
		if loop:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * float(w.mix_rate))
		st = w
	var p: AudioStreamPlayer = _fx_players.get(file, null) as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = "Fx_" + file.get_basename()
		p.bus = &"Music"
		add_child(p)
		_fx_players[file] = p
	p.stream = st
	p.volume_db = linear_to_db(clampf(level, 0.0, 1.0) * clampf(F2Tunables.get_f(&"mus_finale_level", 60.0) / 100.0, 0.0, 1.0))
	p.play()


# R61S begin
## Run 61 S (N19, GG: "old snow track in playing in area instead of just the new one"): while the OST director exists (MUSIC > R60 MUSIC
## ON) and the place is not the finale (the conductor's: Desire's Hall, its endings), no game-made music sound of Run 19 (the drone, the
## rain, the music box: two of them loops) plays on the Music bus, and one already sounding stops when the route takes over. A plain
## defect fix, no row: with R60 MUSIC OFF there is no director and everything plays as before. The finale is untouched.
var r61s_silenced: Array[String] = []  ## every game-made sound skipped or stopped on the route (tests, the census)


## Run 61 S (N12): lane F's death screen. open = true when the card opens (the world's music falls away, ost_13_game_over plays once),
## false on CONTINUE / MAIN MENU (the place's tune comes back from where it was). Nothing without the OST director (R60 MUSIC OFF).
func r61s_death_screen(open: bool) -> void:
	if ost != null:
		ost.r61s_death_screen(open)
		# R63S begin
		if ost.shadow != null and is_instance_valid(ost.shadow):
			ost.shadow.r61s_death_screen(open)
		# R63S end


func r61s_route_owned() -> bool:
	return ost != null and ost.read_zone() != &"finale"


func _r61s_stop_old_loops() -> void:
	if ost == null or _fx_players.is_empty() or ost.zone() == &"finale":
		return
	for f: Variant in _fx_players.keys():
		var p: AudioStreamPlayer = _fx_players[f] as AudioStreamPlayer
		if p != null and is_instance_valid(p) and p.playing:
			p.stop()
			r61s_silenced.append("stopped:" + String(f))
# R61S end


const WORLD_SFX_ROOT: String = "res://audio/sfx/world/"
var world_sound_log: Array[StringName] = []  ## every world sound hook fired, silent or not (tests)
var _world_player: AudioStreamPlayer = null


## Run 19 lane C: a world sound hook (the window breaking, the slam, the edge, the storm, the shore). Silent until GG names a file in the
## cue's "sfx" (audio/sfx/world/<file>); then it plays on the SFX bus.
func world_sound(id: StringName, file: String, level: float) -> void:
	world_sound_log.append(id)
	if world_sound_log.size() > LOG_MAX:
		world_sound_log.pop_front()
	if file == "" or not ResourceLoader.exists(WORLD_SFX_ROOT + file):
		return
	if _world_player == null:
		_world_player = AudioStreamPlayer.new()
		_world_player.name = "WorldSfx"
		_world_player.bus = &"SFX"
		_world_player.max_polyphony = 2
		add_child(_world_player)
	_world_player.stream = load(WORLD_SFX_ROOT + file) as AudioStream
	_world_player.volume_db = linear_to_db(clampf(level, 0.0, 1.0))
	_world_player.play()


## Back from a cut at once (the old beats' "p1_calm" after their "cut": the music comes back without a jump).
func restore_level() -> void:
	# Run 19 C (the real-audio BEGIN log): the old beats' swell_1 came 0.5 s after window_break and cancelled its near-silence. A named
	# cut (pending, or landed in the last 2.5 s) is kept: the transformation's silence holds until the slam brings the theme back.
	if (bool(_pending.get("cut", false)) and _named_wait != &"") or Time.get_ticks_msec() - _named_cut_ms < 2500:
		_log("restore ignored: a named cut holds")
		return
	_pending = {} if bool(_pending.get("cut", false)) else _pending
	_cut_target = 1.0
	_cut_release_s = 0.0


func stop_sounds() -> void:
	for p: Variant in _fx_players.values():
		(p as AudioStreamPlayer).stop()


## Tests: the cue book's names.
func cue_names() -> Array:
	if _r19_cues.is_empty():
		r19_cue(&"__load__")
	return _r19_cues.keys()



# ================================================================== Run 19: the real sync log (the B1 numbers critic)
## Every conductor event with the song's AUDIBLE position at the moment it happens (playback + time since the last mix - output latency):
## the beat signals (what beat-held releases wait for), each section jump, each cut, each cue. For each: the nearest beat of the playing
## song's map and the error. `sync_report()` sums it up; `write_sync_log(path)` saves it (tools/r19/sync_real.gd, a BEGIN run's end).
var sync_events: Array[Dictionary] = []
const SYNC_MAX: int = 4000


## Anyone (a beat-held release, a cutscene's cut): note this moment in the sync log with the audible song position.
func sync_note(kind: String, what: String) -> void:
	_sync_note(kind, what)


func _sync_note(kind: String, what: String, ref_s: float = -1.0) -> void:
	if _c_song == &"" or sync_events.size() >= SYNC_MAX:
		return
	var pos: float = song_pos_s()
	var beats: PackedFloat64Array = _beats_of(_c_song)
	var i: int = beats.bsearch(pos, false)
	var near: float = pos
	var best: float = 1e9
	for j: int in [i - 1, i]:
		if j >= 0 and j < beats.size() and absf(beats[j] - pos) < best:
			best = absf(beats[j] - pos)
			near = beats[j]
	if ref_s >= 0.0:
		near = ref_s  # a named hit: measured against its own time, not the nearest beat
	sync_events.append({"kind": kind, "what": what, "song": String(_c_song), "pos_s": snappedf(pos, 0.0001), "beat_s": snappedf(near, 0.0001),
		"err_ms": snappedf((pos - near) * 1000.0, 0.01), "virtual": _use_virtual(), "t_ms": Time.get_ticks_msec()})


func sync_report() -> Dictionary:
	var errs: Array[float] = []
	var by: Dictionary = {}
	for e: Dictionary in sync_events:
		by[e["kind"]] = int(by.get(e["kind"], 0)) + 1
		if e["kind"] == "cue" or e["kind"] == "cue_request":
			continue  # a cue is a REQUEST (it lands on a later beat as a jump or a cut): logged, not an error
		errs.append(absf(float(e["err_ms"])))
	errs.sort()
	var n: int = errs.size()
	var within: int = 0
	for x: float in errs:
		if x <= 1000.0 / 60.0:
			within += 1
	return {"events": n, "by_kind": by, "median_abs_ms": errs[n / 2] if n > 0 else 0.0, "max_abs_ms": errs[n - 1] if n > 0 else 0.0,
		"p95_abs_ms": errs[mini(n - 1, int(float(n) * 0.95))] if n > 0 else 0.0, "within_1_frame_pct": 100.0 * float(within) / float(maxi(1, n))}


func write_sync_log(path: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"_about": "Run 19 lane C: the conductor's events with the audible song position (playback + since last mix - output latency), the nearest beat and the error", "summary": sync_report(), "events": sync_events}, " "))
	f.close()


# R61M begin
## Run 61 M (for S's boss intros, the add-on's B3): the route's music ducks `db` with a 50 ms attack, holds `secs`, releases over 0.4 s;
## overlapping calls keep the deeper / longer one. Without the OST director (MUSIC > R60 MUSIC OFF): nothing.
func r61_duck(db: float, secs: float) -> void:
	if ost != null:
		ost.r61_duck(db, secs)
# R61M end
