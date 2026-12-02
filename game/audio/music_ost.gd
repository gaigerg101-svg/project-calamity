class_name MusicOst
extends Node
## Run 60 lane M (MUSIC > R60 MUSIC, `R60Scope.music()`): GG's OST in the route. A child of the Music autoload made only while the row is ON
## (OFF = no node, no bus, the game as in Run 59). The finale (the opening fall, Desire's Hall, its endings) stays the conductor's: this
## director goes quiet whenever the conductor plays or a finale scene is current. Data: data/music/ost.json (tools/r60m/prep.py wrote the
## OGGs at -16 LUFS / -1.5 dBTP, the gains per kind and the loop windows). Plan: docs/goal60/MUSIC_PLAN_R60.md.
##   * the place (read every 0.1 s from the scene file, Story.step, the yard's waking): a zone -> a bed track; the same track across rooms is
##     never touched (a door, a fade to black); another track = an equal-power crossfade (old out with cos, new in with sin, same window)
##   * resume: a track left under 60 s ago comes back where it was, else from its loop start (the intro is heard once)
##   * loops: at loop_end - 2.5 s an idle player starts the same track at loop_start and the two crossfade (equal power)
##   * the Forest: the danger track runs beside the explore track from the same start, silent; an aware enemy swells it in 0.8 s, 4 s with
##     none aware brings the explore back over 3 s
##   * the moments (M3): a boss fight, the plea, the choice, victory, death, the menus, the dialogue duck
## Tests drive `step(dt)` with `virtual = true` (no players are touched: the decisions and the logs are the same) and read `track_log`.

const DATA_PATH: String = "res://data/music/ost.json"
const WORLD_BUS: StringName = &"MusicWorld"  ## the area / danger / boss voices (its low-pass: the Deep, the plea, a death); sends to Music
const SILENT_DB: float = -80.0
const PLACE_EVERY_S: float = 0.1
const POOL: int = 5
const LOG_MAX: int = 400

static var data_path: String = DATA_PATH  ## tests may point it at a fixture

var virtual: bool = false  ## tests / headless: no AudioStreamPlayer is played; positions advance by step(dt)
var track_log: Array[Dictionary] = []  ## {"t": s, "track": id, "how": start|resume|loop|stop|cut, "from": s, "zone": id, "xfade": s}
var zone_log: Array[Dictionary] = []  ## {"t": s, "zone": id}
var place_override: StringName = &""  ## tests: force the zone (&"" = read the game)
var aware_override: int = -1  ## tests: -1 = read the enemies, 0 / 1 = forced
var menu_override: int = -1  ## tests: -1 = read the tree's pause, 0 / 1 = forced
var clock_s: float = 0.0  ## seconds this director has run (the logs' clock)
var cost_us_max: int = 0  ## the most one _process took (the frame-cost check)
var cost_us_sum: int = 0
var cost_n: int = 0

var _d: Dictionary = {}
var _num_rows: Dictionary = {}  ## "section/key" -> [the data's number, its F2 row, the row exists]
var _tracks: Dictionary = {}
var _streams: Dictionary = {}  ## track id -> AudioStream
var _voices: Array[Voice] = []
var _bed: StringName = &""  ## the bed track wanted now (&"" = silence)
var _bed_v: Voice = null
var _danger_v: Voice = null
var _zone: StringName = &""
var _zone_s: float = 0.0  ## seconds in the current zone (stretch)
var _place_t: float = 0.0
var _resume: Dictionary = {}  ## track -> [position s, clock_s when it stopped]
var _heard: Dictionary = {}  ## track -> true once its intro was played
var _danger_on: bool = false
var _calm_s: float = 0.0  ## seconds with no enemy aware
var _lp_world_hz: float = 20000.0
var _lp_world_target: float = 20000.0
var _lp_world_s: float = 2.0  ## seconds the world low-pass takes to reach its target (the plea 1.5, a death 0.6)
var _lp_music_hz: float = 20000.0
var _duck_db: float = 0.0  ## the menus / dialogue / shrine duck, smoothed
var _bus_ready: bool = false
var _music_lp_idx: int = -1
var _world_lp_idx: int = -1
var _leaving: bool = false
# M3: the moments
var _boss: Node = null
var _fight_seen: bool = false  ## a fight began in this boss zone: the bed stays the boss track through a death and its retry
var _result: StringName = &""  ## killed / spared, once per fight
var _plea: bool = false
var _after: StringName = &""  ## "" | silence (after a kill) | victory (the victory voice plays) : the boss's music is over, the area waits
var _after_t: float = 0.0
var _after_track: String = ""  ## the area tune of the zone the boss fell in (the Victory gives way to another area's tune)
var _moment_v: Voice = null  ## choice / victory / game over (on the Music bus: no world low-pass)
var _world_mult: float = 1.0  ## the area / boss voices' extra level (the plea's near-silence, a death's fall), smoothed
var _world_mult_target: float = 1.0
var _world_mult_rate: float = 1.0
var _dip_t: float = 0.0  ## seconds left of the final boss's phase dip
var _dead: bool = false
var _dead_t: float = 0.0
var _game_over_played: bool = false
var _scene_iid: int = 0
var _hero_iid: int = 0
var _shrine_near: bool = false  ## the hero stands at a shrine (group "shrines", 56 px): the area ducks -9 dB
var shrine_override: int = -1  ## tests: -1 = read the shrines, 0 / 1 = forced
var moments: Array[String] = []  ## every moment, in order (tests, the walk): "fight", "plea", "spared", "killed", "victory", "death", "retry", "game_over", "dip"


class Voice:
	extends RefCounted
	var player: AudioStreamPlayer = null
	var track: StringName = &""
	var fade: float = 0.0  ## 0..1; amplitude = sin(fade * PI / 2): two voices crossing over the same window keep the power
	var target: float = 1.0
	var rate: float = 1.0  ## fade units per second
	var mult: float = 1.0  ## extra linear gain (victory after a kill -4 dB, a carried tune -6 dB)
	var mult_target: float = -1.0  ## < 0 = hold mult; else mult moves there over CARRY_S
	var pos: float = 0.0  ## virtual position (s)
	var loop: bool = true
	var seamed: bool = false  ## this voice already handed over to its loop successor
	var free_at_zero: bool = true
	var role: StringName = &"bed"  ## bed, danger, moment


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "MusicOst"
	load_data()
	Events.hero_died.connect(_on_hero_died)
	Events.hero_respawned.connect(_on_hero_respawned)
	Events.boss_phase.connect(_on_boss_phase)
	Events.boss_defeated.connect(_on_boss_defeated)
	GameState.music_cue.connect(_on_music_cue)
	if not virtual:
		_request_streams()
		_setup_buses()
		for i: int in POOL:
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.name = "Ost%d" % i
			p.bus = &"Music"
			p.volume_db = SILENT_DB
			add_child(p)


func _exit_tree() -> void:
	_remove_buses()


static func on() -> bool:
	return R60Scope.music()


func load_data() -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path)) if FileAccess.file_exists(data_path) else null
	_d = v as Dictionary if v is Dictionary else {}
	_tracks = _d.get("tracks", {}) as Dictionary
	_num_rows.clear()
	# R61M begin
	_r61_specs.clear()
	# R61M end
	# R63S begin
	_r63_specs.clear()
	# R63S end


## A number from ost.json's sections ("xfade", "duck") or the top, overridden by its F2 row when one exists (r60m_<key>).
## (Cached: F2Tunables.has walks every row of every tab, so whether a row exists is asked once per key; the value is a dictionary read.)
func num(section: String, key: String, fallback: float) -> float:
	# R63S begin
	if _sm():
		var o: Dictionary = _r63().get(section, {}) as Dictionary
		if o.has(key):
			return float(o[key])  # MUSIC > R63 SMOOTH: ost.json "r63" wins over Run 60's number and its F2 slider
	# R63S end
	var ck: String = section + "/" + key
	var c: Array = _num_rows.get(ck, []) as Array
	if c.is_empty():
		var sec: Dictionary = _d.get(section, {}) as Dictionary
		var row: StringName = StringName("r60m_" + key)
		c = [float(sec.get(key, fallback)), row, F2Tunables.has(row)]
		_num_rows[ck] = c
	return F2Tunables.get_f(c[1] as StringName, float(c[0])) if bool(c[2]) else float(c[0])


static func register_f2() -> void:
	# R63S begin
	R63Audio.register_f2()  # lane S's rows (MUSIC > R63 SMOOTH / SONGS, SOUND > R63 SFX ...), OFF, at setup with the OST's own
	# R63S end
	var t: String = "MUSIC"
	F2Tunables.add_number(t, &"r60m_level_pct", "R60 OST LEVEL (%)", "Run 60 M: the OST's level before the Music bus (each track also has its gain: calm -9, area -7, danger -5 dB)", 0.0, 150.0, 5.0, 100.0)
	F2Tunables.add_number(t, &"r60m_area_s", "R60 AREA XFADE (s)", "Run 60 M: equal-power crossfade between two areas' tracks", 0.2, 6.0, 0.1, 2.0)
	F2Tunables.add_number(t, &"r60m_cutscene_s", "R60 CUTSCENE XFADE (s)", "Run 60 M: crossfade into and out of a cutscene's track", 0.2, 4.0, 0.1, 1.0)
	F2Tunables.add_number(t, &"r60m_loop_s", "R60 LOOP XFADE (s)", "Run 60 M: crossfade from a track's loop end back to its loop start", 0.5, 5.0, 0.1, 2.5)
	F2Tunables.add_number(t, &"r60m_danger_in_s", "R60 DANGER IN (s)", "Run 60 M: the Forest's danger track swells in when an enemy notices him", 0.1, 4.0, 0.1, 0.8)
	F2Tunables.add_number(t, &"r60m_danger_out_s", "R60 DANGER OUT (s)", "Run 60 M: the explore track comes back over this", 0.5, 8.0, 0.5, 3.0)
	F2Tunables.add_number(t, &"r60m_danger_hold_s", "R60 DANGER HOLD (s)", "Run 60 M: seconds with no enemy aware before the explore track returns", 0.5, 10.0, 0.5, 4.0)
	F2Tunables.add_number(t, &"r60m_resume_window_s", "R60 RESUME WINDOW (s)", "Run 60 M: a track left less than this ago resumes where it was (else from its loop start)", 0.0, 300.0, 10.0, 60.0)
	F2Tunables.add_number(t, &"r60m_stay_scale", "R60 MIN STAY SCALE", "Run 60 M (lead 01:50, GG's spread rule): x each stretch's min_stay_s (data/music/ost.json): a short stretch keeps the last tune at -6 dB or stays ambience", 0.0, 3.0, 0.1, 1.0)
	F2Tunables.add_number(t, &"r60m_carry_db", "R60 CARRY LEVEL (dB)", "Run 60 M: the level a carried tune drops to in a short stretch", -24.0, 0.0, 1.0, -6.0)
	F2Tunables.add_number(t, &"r60m_menu_db", "R60 MENU DUCK (dB)", "Run 60 M: pause, Tab and Settings duck the music this much (and a 1.2 kHz low-pass)", -24.0, 0.0, 1.0, -6.0)
	F2Tunables.add_number(t, &"r60m_dialog_db", "R60 DIALOGUE DUCK (dB)", "Run 60 M: a line of talk on screen ducks the music this much", -24.0, 0.0, 1.0, -5.0)


# ------------------------------------------------------------------ the place
## The zone for the game's state now. Never names a lane's class: the scene file, Story, the conductor.
func read_zone() -> StringName:
	if place_override != &"":
		return place_override
	var tree: SceneTree = get_tree()
	if tree == null:
		return &""
	if Music.conductor_playing():
		return &"finale"
	if tree.get_first_node_in_group(&"r60_credits") != null:
		return &"credits"
	var cs: Node = tree.current_scene
	if cs == null:
		return _zone  # a scene change in flight: keep what plays
	var path: String = cs.scene_file_path
	if path.begins_with("res://rooms/finale/"):
		return &"finale"
	if path == "res://rooms/showcase/title.tscn":
		return &"title_out" if cs.get(&"card") == &"go" else &"title"
	if Story.active or path.begins_with("res://rooms/story/"):
		return _story_zone(cs, path)
	if path == "res://rooms/forest/cairnspire_card.tscn":
		return &"cairnspire"
	if path == "res://rooms/forest/deep.tscn":
		return &"deep"
	if path == "res://rooms/forest/forest.tscn":
		return &"forest"
	if path.begins_with("res://rooms/forest/join_"):
		return &"climb"
	if path == "res://rooms/boss/forest_boss.tscn":
		return &"forest_boss"
	if path.begins_with("res://rooms/snow/boss") or path.ends_with("rimefang_arena.tscn"):
		return &"snow_boss"
	# R63S begin
	if _so() and path in (_r63().get("aurora_paths", []) as Array):
		return &"snow_aurora"  # MUSIC > R63 SONGS: the ridge, where the aurora fills the sky (data/config.json r37a_aurora level.ridge): GG's aurora song
	# R63S end
	if path.begins_with("res://rooms/snow/"):
		return &"snow"
	if path.begins_with("res://rooms/boss/wasteland_r57") or path == "res://rooms/boss/wasteland_eye.tscn":
		return &"wasteland_boss"
	if path.begins_with("res://rooms/wasteland/"):
		return &"wasteland"
	if path.begins_with("res://rooms/boss/cairnspire_r59"):
		return &"final_boss"
	# R61M begin
	if R61Scope.songs() and _r61_is_trials(path):
		return &"trials"
	# R61M end
	return &""


func _story_zone(cs: Node, path: String) -> StringName:
	var st: StringName = Story.step
	if st == &"training" or path == "res://rooms/story/training.tscn":
		if cs.get(&"r57_waking") == true and cs.get(&"r57_woke") != true:
			return &"waking"
		return &"yard"
	if st in [&"home", &"street", &"town", &"stills"] or path.get_file().get_basename() in ["home", "home28", "street", "town", "stills"]:
		return &"home"
	if st == &"evening" or path.ends_with("evening.tscn"):
		return &"evening"
	if st in [&"card", &"road", &"cliff"] or path.get_file().get_basename() in ["card", "road", "cliff"]:  # (BEGIN's chapter card is not the road)
		return &"road"
	if st == &"awakening" or path.get_file().begins_with("awakening"):
		return &"waking"
	return _zone if _zone != &"" else &"home"  # a step this map does not name (BEGIN's first frames): keep what plays


## The zone's spec from ost.json "zones" (track, xfade kind, delay, low-pass, danger companion, quiet start).
func zone_spec(z: StringName) -> Dictionary:
	# R63S begin
	if _sm() or _so():
		return _r63_spec(z)
	# R63S end
	# R61M begin
	if R61Scope.songs():
		return _r61_spec(z)
	# R61M end
	return (_d.get("zones", {}) as Dictionary).get(String(z), {}) as Dictionary


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	step(delta)
	var us: int = Time.get_ticks_usec() - t0
	cost_us_max = maxi(cost_us_max, us)
	cost_us_sum += us
	cost_n += 1


func step(dt: float) -> void:
	clock_s += dt
	_place_t += dt
	if _place_t >= PLACE_EVERY_S:
		_place_t = 0.0
		_step_loads()
		_update_place()
		# R61M begin
		_r61_trim_to = float(zone_spec(_zone).get("trim_db", 0.0))  # 0 with R61 SONGS OFF (Run 60's zones name no trim)
		if _r61_over != &"" or R61Scope.songs():
			_r61_over_step()
		# R61M end
	_zone_s += dt
	# R63S begin
	_r63_room_s += dt
	# R63S end
	_step_moments(dt)
	# R61M begin
	if _r61_pend_t >= 0.0:
		_r61_pend_step(dt)  # a danger swell waiting for the explore song's next bar line
	# R61M end
	_step_voices(dt)
	_step_effects(dt)


func _update_place() -> void:
	var z: StringName = read_zone()
	if z != _zone:
		_zone = z
		_zone_s = 0.0
		_log_zone(z)
		_fight_seen = false
		_boss = null
		_result = &""
		_plea = false
		_r63_tail = false  # R63S
		# the walk 2b (x10) reached Cairnspire 10 s after the Iron Procession's Victory began: the Victory held 22 and 33 back. A new area
		# with its own tune ends the Victory (2 s); the climb out (ambience) and the same area keep it.
		var ntr: String = String(zone_spec(z).get("track", ""))
		if _after != &"" and ntr != "" and ntr != _after_track and not _sm() and not bool(zone_spec(z).get("under_victory", false)):  # R63S: with R63 SMOOTH the Victory ends when the new area may switch (below); the climb's song comes in under the Victory's tail
			_end_after(num("xfade", "area_s", 2.0))
	# R63S begin
	_r63_watch_room()
	# R63S end
	var spec: Dictionary = zone_spec(_zone)
	_watch_life()
	_shrine_near = _near_shrine() if shrine_override < 0 else shrine_override == 1
	var want: StringName = StringName(String(spec.get("track", "")))
	var boss_track: StringName = StringName(String(spec.get("boss", "")))
	if boss_track != &"":
		_watch_boss()
		if _fight_seen and _result == &"":
			want = boss_track  # the arena locked: the area went out in 1.0 s and the boss track came in on the name card (sticky through a retry)
	if _after != &"":
		var keep_after: bool = true
		# R63S begin
		if _sm() and _after == &"victory" and String(want) != "" and String(want) != _after_track and not bool(spec.get("under_victory", false)) and not _r63_hold(spec, want):
			_end_after(num("xfade", "area_s", 2.0))  # a new area's tune may come in now: the Victory crossfades out under it (4 s)
			keep_after = false
		if _r63_tail and want == _bed:
			keep_after = false  # the climb's song already came in under the Victory's tail (R63 SONGS)
		# R63S end
		if keep_after:
			want = &""  # the boss's music is over: the victory (or the kill's silence) holds the area back
	if _dead and _fight_seen and _result == &"":
		want = &""  # a death in the fight: the boss track falls; the retry brings it back from its loop start
	if want != _bed and want != &"" and want == boss_track:
		set_bed(want, num("xfade", "boss_out_s", 1.0))
		_update_danger(spec)
		_lp_world_target = float(spec.get("lp_hz", 20000.0))
		return
	var carrying: bool = false
	# R63S begin
	_r63_pending = false
	if _sm() and want != _bed and _after == &"" and not (_dead and _fight_seen) and _r63_hold(spec, want):
		_r63_pending = true  # no danger swell over a tune that is still waiting to hand over
		if _bed != &"" and _bed_v != null and _bed_v.loop:
			carrying = true  # the area's tune waits (8 s in the area, 10 s in one room, 20 s since the last switch): what plays carries at -6 dB
		want = _bed
	# R63S end
	# the lead (01:50, GG's spread rule): a stretch's tune starts only after min_stay_s in it; until then the previous tune carries on at
	# carry_db (carry_previous) or the stretch is ambience. Long stretches (the yard, an area, a boss) have no min_stay_s.
	var stay: float = float(spec.get("min_stay_s", 0.0))
	if want != &"" and want != _bed and stay > 0.0 and _zone_s < stay * num("xfade", "stay_scale", 1.0):
		if bool(spec.get("carry_previous", false)) and _bed != &"" and _bed_v != null and _bed_v.loop:
			want = _bed
			carrying = true
		else:
			want = &""
	if _bed_v != null:
		_bed_v.mult_target = db_to_linear(float(spec.get("carry_db", num("xfade", "carry_db", -6.0)))) if carrying else 1.0  # R61M: a zone's own carry_db (R61 SONGS ON only)
		# R63S begin
		if carrying and _sm():
			_bed_v.mult_target = minf(_bed_v.mult, _bed_v.mult_target)  # a carry never rises (the title carried at -15 dB through home stays there in the yard's wait)
		# R63S end
	if want != &"" and _zone_s < float(spec.get("quiet_s", 0.0)):
		want = &""  # the first Forest room: 4 s of ambience on purpose
	var kind: String = String(spec.get("xfade", "area"))
	var xs: float = num("xfade", "cutscene_s", 1.0) if kind == "cutscene" else num("xfade", "area_s", 2.0)
	if spec.has("fade_in_s") and _bed == &"" and want != &"":
		xs = float(spec["fade_in_s"])
	if _zone == &"title_out":
		xs = num("xfade", "title_out_s", 1.0)
	set_bed(want, xs, bool(spec.get("one_shot", false)))
	_update_danger(spec)
	_lp_world_target = float(spec.get("lp_hz", 20000.0))
	_lp_world_s = num("xfade", "area_s", 2.0)
	if _plea:
		_lp_world_target = minf(_lp_world_target, num("duck", "plea_lp_hz", 300.0))
		_lp_world_s = num("xfade", "plea_s", 1.5)
	if _dead:
		_lp_world_target = minf(_lp_world_target, num("duck", "death_lp_hz", 400.0))
		_lp_world_s = num("xfade", "death_s", 0.6)


## The bed: the one track the place wants. Same track = nothing happens (a door, a fade to black). Another = an equal-power crossfade.
func set_bed(track: StringName, xfade_s: float, one_shot: bool = false) -> void:
	if track == _bed:
		return
	# R63S begin
	if _sm():
		_r63_mark("bed")
	# R63S end
	var old: Voice = _bed_v
	_bed = track
	_bed_v = null
	if old != null:
		_fade_out(old, xfade_s)
	if track == &"":
		_log_track(&"", "silence", 0.0, xfade_s)  # ambience on purpose (the zone's rule, a moment) or a gap: tools/r60m/track_check.py reads it
		return
	_bed_v = _start_voice(track, xfade_s, &"bed", not one_shot)


func _update_danger(spec: Dictionary) -> void:
	# R61M begin
	if String(spec.get("danger_mode", "")) == "near" and String(spec.get("danger", "")) != "" and _bed_v != null:
		_r61_danger(spec)
		return
	# R61M end
	var dtrack: StringName = StringName(String(spec.get("danger", "")))
	if dtrack == &"" or _bed_v == null:
		# R63S begin
		if _sm() and _danger_on and _danger_v != null and _bed_v != null:
			if not _fight_seen and not _dead and (not _r63_open() or _zone_s < _r63_num("area_stay_s", 8.0)):
				return  # a place with no danger song: the danger song in flight ends with the area's own switch (the gate), not at the door (a boss start / a death: at once)
			_r63_mark("calm")
			_log_track(_bed, "calm", _voice_pos(_bed_v), num("xfade", "area_s", 2.0))
		# R63S end
		if _danger_v != null:
			_fade_out(_danger_v, num("xfade", "area_s", 2.0))
			_danger_v = null
		if _bed_v != null and _danger_on:
			_bed_v.target = 1.0  # the place has no danger track: the explore track comes back (it was held silent under the danger)
			_bed_v.rate = 1.0 / maxf(0.05, num("xfade", "area_s", 2.0))
			_bed_v.free_at_zero = true
		_danger_on = false
		return
	if _danger_v == null or _danger_v.track != dtrack:
		_danger_v = _start_voice(dtrack, 1.0, &"danger", true, _voice_pos(_bed_v))  # same position as the explore track, silent
		_danger_v.target = 0.0
		_danger_v.fade = 0.0
		_danger_v.free_at_zero = false
	var aware: bool = _any_aware() if aware_override < 0 else aware_override == 1
	var r63_ok: bool = not _sm() or (_r63_open() and not _r63_pending)  # R63S: no danger flip within 20 s of the last switch, none over a waiting tune
	if aware:
		_calm_s = 0.0
		if not _danger_on and r63_ok:
			_danger_on = true
			# R63S begin
			if _sm():
				_r63_mark("swell")
			# R63S end
			_log_track(dtrack, "swell", _voice_pos(_danger_v), num("xfade", "danger_in_s", 0.8))
			_cross(_bed_v, _danger_v, num("xfade", "danger_in_s", 0.8))
	else:
		_calm_s += PLACE_EVERY_S
		if _danger_on and _calm_s >= num("xfade", "danger_hold_s", 4.0) and r63_ok:
			_danger_on = false
			# R63S begin
			if _sm():
				_r63_mark("calm")
			# R63S end
			_log_track(_bed, "calm", _voice_pos(_bed_v), num("xfade", "danger_out_s", 3.0))
			_cross(_danger_v, _bed_v, num("xfade", "danger_out_s", 3.0))


## Two voices that both keep playing: one goes to 0, the other to 1, over the same window (equal power).
func _cross(from: Voice, to: Voice, s: float) -> void:
	from.target = 0.0
	from.rate = 1.0 / maxf(0.05, s)
	from.free_at_zero = false
	to.target = 1.0
	to.rate = 1.0 / maxf(0.05, s)


## An enemy is aware of him: alive, awake, and in an attack state or within 220 x 110 px of him (the enemies keep no common "aware" flag).
func _any_aware() -> bool:
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	if hero == null:
		return false
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not e.is_inside_tree() or e.get(&"dead") == true:
			continue
		var wake: Variant = e.get(&"wake_px")
		if wake is float and float(wake) > 0.0:
			continue  # asleep until he comes near (Run 41 E)
		var st: Variant = e.get(&"state")
		if st is StringName and not (st in [&"idle", &"move", &"spawn", &"dead", &"hurt"]) and (not _sm() or _r63_on_screen(e)):  # R63S: on screen only
			return true
		# R63S begin
		if _sm() and not _r63_on_screen(e):
			continue  # MUSIC > R63 SMOOTH: an enemy off screen never swells the danger song
		# R63S end
		var dv: Vector2 = e.global_position - hero.global_position
		if absf(dv.x) <= 220.0 and absf(dv.y) <= 110.0:
			return true
	return false


# ------------------------------------------------------------------ voices
func _start_voice(track: StringName, xfade_s: float, role: StringName, loop: bool, at: float = -1.0) -> Voice:
	var v: Voice = Voice.new()
	v.track = track
	v.role = role
	v.loop = loop and bool((_tracks.get(String(track), {}) as Dictionary).get("loop", true))
	v.fade = 0.0
	v.target = 1.0
	v.rate = 1.0 / maxf(0.05, xfade_s)
	var from: float = at
	var how: String = "start"
	if from < 0.0:
		var r: Array = _resume.get(track, []) as Array
		if r.size() == 2 and clock_s - float(r[1]) <= num("xfade", "resume_window_s", 60.0) and not _is_boss_track(track) and role != &"moment":
			from = float(r[0])
			how = "resume"
		elif _heard.has(track):
			from = loop_start(track)
			how = "loop_start"
		else:
			from = 0.0
	_heard[track] = true
	v.pos = from
	_voices.append(v)
	_log_track(track, how, from, xfade_s)
	if not virtual:
		var p: AudioStreamPlayer = _free_player()
		if p != null:
			var stream: AudioStream = _stream(track)
			if stream != null:
				v.player = p
				p.stream = stream
				p.bus = WORLD_BUS if role != &"moment" and _bus_ready else &"Music"
				p.volume_db = SILENT_DB
				p.play(from)
	return v


func _fade_out(v: Voice, s: float) -> void:
	v.target = 0.0
	v.rate = 1.0 / maxf(0.05, s)
	v.free_at_zero = true


func _free_player() -> AudioStreamPlayer:
	for c: Node in get_children():
		var p: AudioStreamPlayer = c as AudioStreamPlayer
		if p == null:
			continue
		var used: bool = false
		for v: Voice in _voices:
			if v.player == p:
				used = true
				break
		if not used:
			return p
	return null


## Every track is loaded on a loader thread, ONE at a time in the route's order (the lead: never a load at a cut; 18 at once made a
## 1.7 s title frame: the disk and the loader's lock were shared with the title's own loads). A track asked for before its turn is
## loaded there and then (one OGG, ~10-25 ms); the walk's `stream_waits_ms` sums those waits.
var stream_waits_ms: float = 0.0
var _load_queue: Array[String] = []
var _loading: String = ""
const ROUTE_ORDER: Array[String] = ["ost_01_title", "ost_05_town", "ost_06_yard", "ost_10_awakening", "ost_09_road", "ost_15_forest_explore",
	"ost_16_forest_danger", "ost_24_sapheart", "ost_12_choice", "ost_32_victory", "ost_13_game_over", "ost_18_snow_explore", "ost_25_rimefang",
	"ost_20_wasteland_explore", "ost_26_iron_procession", "ost_22_cairnspire", "ost_33_final_boss", "ost_14_credits"]


func _request_streams() -> void:
	_load_queue.clear()
	for k: String in ROUTE_ORDER:
		if _tracks.has(k):
			_load_queue.append(k)
	for k: Variant in _tracks.keys():
		# R61M begin
		if bool((_tracks[k] as Dictionary).get("r61", false)):
			continue  # GG's five new songs: queued by _r61_queue() only once MUSIC > R61 SONGS is ON (OFF loads exactly Run 60's 18)
		# R61M end
		# R63S begin
		if bool((_tracks[k] as Dictionary).get("r63", false)):
			continue  # GG's Run 63 songs: queued by _r63_queue() only once MUSIC > R63 SONGS is ON
		# R63S end
		if not _load_queue.has(String(k)):
			_load_queue.append(String(k))


## One background load at a time (called every 0.1 s with the place).
func _step_loads() -> void:
	if virtual:
		return
	# R61M begin
	if not _r61_queued and R61Scope.songs():
		_r61_queue()
	# R61M end
	# R63S begin
	if not _r63_queued and _so():
		_r63_queue()
	# R63S end
	if _loading != "":
		var path: String = String((_tracks.get(_loading, {}) as Dictionary).get("file", ""))
		var st: int = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if st == ResourceLoader.THREAD_LOAD_LOADED and not _streams.has(StringName(_loading)):
			_keep_stream(StringName(_loading), ResourceLoader.load_threaded_get(path) as AudioStream)
		_loading = ""
	while not _load_queue.is_empty():
		var k: String = _load_queue.pop_front()
		if _streams.has(StringName(k)):
			continue
		var path2: String = String((_tracks.get(k, {}) as Dictionary).get("file", ""))
		if path2 != "" and ResourceLoader.exists(path2) and ResourceLoader.load_threaded_request(path2, "AudioStream") == OK:
			_loading = k
			return


func _keep_stream(track: StringName, s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false  # the loop is this director's crossfade, never the stream's own jump
	_streams[track] = s


func _stream(track: StringName) -> AudioStream:
	if _streams.has(track):
		return _streams[track] as AudioStream
	var path: String = String((_tracks.get(String(track), {}) as Dictionary).get("file", ""))
	var s: AudioStream = null
	if path != "" and ResourceLoader.exists(path):
		var t0: int = Time.get_ticks_usec()
		if _loading == String(track):
			s = ResourceLoader.load_threaded_get(path) as AudioStream  # its thread is on it: wait for that one
			_loading = ""
		if s == null:
			s = load(path) as AudioStream
		stream_waits_ms += float(Time.get_ticks_usec() - t0) / 1000.0
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false  # the loop is this director's crossfade, never the stream's own jump
	_streams[track] = s
	return s


func _is_boss_track(track: StringName) -> bool:
	for z: Variant in (_d.get("zones", {}) as Dictionary).values():
		if String((z as Dictionary).get("boss", "")) == String(track):
			return true
	return false


func loop_start(track: StringName) -> float:
	return float((_tracks.get(String(track), {}) as Dictionary).get("loop_start", 0.0))


func loop_end(track: StringName) -> float:
	var t: Dictionary = _tracks.get(String(track), {}) as Dictionary
	return float(t.get("loop_end", t.get("duration_s", 9999.0)))


func gain_lin(track: StringName) -> float:
	return db_to_linear(float((_tracks.get(String(track), {}) as Dictionary).get("gain_db", -7.0)))


func _voice_pos(v: Voice) -> float:
	if v == null:
		return 0.0
	if v.player != null and v.player.playing:
		return v.player.get_playback_position() + AudioServer.get_time_since_last_mix()
	return v.pos


func _step_voices(dt: float) -> void:
	var level: float = clampf(F2Tunables.get_f(&"r60m_level_pct", float(_d.get("level_pct", 100.0))) / 100.0, 0.0, 1.5)
	var duck: float = db_to_linear(_duck_db)
	# R61M begin
	duck *= _r61_duck_lin(dt) * _r61_trim_lin(dt)  # 1.0 exactly unless Music.r61_duck was called (S's boss intros) / a zone's trim_db (R61 SONGS ON)
	# R61M end
	var gone: Array[Voice] = []
	var born: Array[Voice] = []
	for v: Voice in _voices:
		v.fade = move_toward(v.fade, v.target, dt * v.rate)
		if v.mult_target >= 0.0:
			v.mult = move_toward(v.mult, v.mult_target, dt / 2.0)  # a carried tune settles 6 dB down over 2 s
		v.pos += dt
		var pos: float = _voice_pos(v)
		# the loop seam: hand over to a new voice at loop_start, crossfading over loop_s (equal power), before the outro's fade
		var xs: float = num("xfade", "loop_s", 2.5)
		if v.loop and not v.seamed and (v.target > 0.0 or not v.free_at_zero) and pos >= loop_end(v.track) - xs:
			v.seamed = true
			var n: Voice = _seam(v, xs)
			if n != null:
				born.append(n)
		var ended: bool = pos >= float((_tracks.get(String(v.track), {}) as Dictionary).get("duration_s", 9999.0)) - 0.02
		if v.player != null and not v.player.playing and v.fade > 0.0 and v.pos > 0.5:
			ended = true
		if (v.fade <= 0.0 and v.target <= 0.0 and v.free_at_zero) or ended:
			gone.append(v)
			continue
		if v.player != null:
			var a: float = sin(v.fade * PI * 0.5) * gain_lin(v.track) * level * v.mult * duck * (1.0 if v.role == &"moment" else world_mult())
			v.player.volume_db = linear_to_db(a) if a > 0.00001 else SILENT_DB
	for v: Voice in gone:
		_end_voice(v)
	_voices.append_array(born)


func _seam(v: Voice, xs: float) -> Voice:
	var n: Voice = Voice.new()
	n.track = v.track
	n.role = v.role
	n.loop = true
	n.fade = 0.0
	n.target = v.target
	n.rate = 1.0 / xs
	n.pos = loop_start(v.track)
	n.free_at_zero = v.free_at_zero
	n.mult = v.mult
	n.mult_target = v.mult_target
	v.target = 0.0
	v.rate = 1.0 / xs
	v.free_at_zero = true
	if _bed_v == v:
		_bed_v = n
	if _danger_v == v:
		_danger_v = n
		n.free_at_zero = false
	# R61M begin
	if _r61_over_v == v:
		_r61_over_v = n
	# R61M end
	_log_track(v.track, "loop", n.pos, xs)
	if not virtual:
		var p: AudioStreamPlayer = _free_player()
		if p != null and v.player != null:
			n.player = p
			p.stream = v.player.stream
			p.bus = v.player.bus
			p.volume_db = SILENT_DB
			p.play(n.pos)
	return n


func _end_voice(v: Voice) -> void:
	_voices.erase(v)
	if v.role != &"moment":
		_resume[v.track] = [_voice_pos(v), clock_s]
	if v.player != null:
		v.player.stop()
		v.player.stream = null
		v.player = null
	if _bed_v == v:
		_bed_v = null
		if v.role == &"bed" and not v.loop:
			_log_track(v.track, "end", v.pos, 0.0)
	if _danger_v == v:
		_danger_v = null
	# R61M begin
	if _r61_over_v == v:
		_r61_over_v = null
	# R61M end
	if _moment_v == v:
		_moment_v = null


# ------------------------------------------------------------------ effects (buses made only while ON)
func _setup_buses() -> void:
	if AudioServer.get_bus_index(WORLD_BUS) == -1:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, WORLD_BUS)
		AudioServer.set_bus_send(i, &"Music")
		var lp: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(i, lp)
		AudioServer.set_bus_effect_enabled(i, 0, false)
	_world_lp_idx = 0
	var m: int = AudioServer.get_bus_index(&"Music")
	if m >= 0:
		var mlp: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		mlp.resource_name = "R60MenuLowPass"
		mlp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(m, mlp)
		_music_lp_idx = AudioServer.get_bus_effect_count(m) - 1
		AudioServer.set_bus_effect_enabled(m, _music_lp_idx, false)
	_bus_ready = true


func _remove_buses() -> void:
	if not _bus_ready:
		return
	var m: int = AudioServer.get_bus_index(&"Music")
	if m >= 0 and _music_lp_idx >= 0 and _music_lp_idx < AudioServer.get_bus_effect_count(m):
		AudioServer.remove_bus_effect(m, _music_lp_idx)
	var w: int = AudioServer.get_bus_index(WORLD_BUS)
	if w >= 0:
		AudioServer.remove_bus(w)
	_bus_ready = false


func menu_open() -> bool:
	if menu_override >= 0:
		return menu_override == 1
	# R61S begin
	if r61s_death_open:
		return false  # the death screen pauses the tree: its game-over track is not a menu (no -6 dB, no 1.2 kHz low-pass)
	# R61S end
	var tree: SceneTree = get_tree()
	return tree != null and tree.paused and not Music.conductor_playing()


func _step_effects(dt: float) -> void:
	var duck_to: float = 0.0
	if menu_open():
		duck_to = num("duck", "menu_db", -6.0)
	elif StoryLines.busy():
		duck_to = num("duck", "dialog_db", -5.0)
	elif _shrine_near and _r61_over != &"shrine":  # R61M: with R61 SONGS ON the shrine rest has its own song (11) over the faded area
		duck_to = num("duck", "shrine_db", -9.0)
	var s: float = num("duck", "menu_s", 0.3)
	_duck_db = move_toward(_duck_db, duck_to, dt * 24.0 / maxf(0.05, s))
	var lp_to: float = num("duck", "menu_lp_hz", 1200.0) if menu_open() else 20000.0
	_lp_music_hz = _toward_hz(_lp_music_hz, lp_to, dt / maxf(0.05, s))
	_lp_world_hz = _toward_hz(_lp_world_hz, _lp_world_target, dt / maxf(0.05, _lp_world_s))
	if not _bus_ready:
		return
	_set_lp(AudioServer.get_bus_index(&"Music"), _music_lp_idx, _lp_music_hz)
	_set_lp(AudioServer.get_bus_index(WORLD_BUS), _world_lp_idx, _lp_world_hz)


## Moves a cutoff on a log scale (an octave a step feels the same anywhere): `k` = the share of the 20 kHz -> 300 Hz span per call.
static func _toward_hz(cur: float, to: float, k: float) -> float:
	var lc: float = log(maxf(20.0, cur))
	var lt: float = log(maxf(20.0, to))
	var span: float = log(20000.0 / 300.0)  # the deepest musical move (the plea's 300 Hz) takes the full time; smaller ones less
	return exp(move_toward(lc, lt, span * clampf(k, 0.0, 1.0)))


static func _set_lp(bus: int, idx: int, hz: float) -> void:
	if bus < 0 or idx < 0 or idx >= AudioServer.get_bus_effect_count(bus):
		return
	var on_: bool = hz < 19000.0
	if AudioServer.is_bus_effect_enabled(bus, idx) != on_:
		AudioServer.set_bus_effect_enabled(bus, idx, on_)
	var e: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, idx) as AudioEffectLowPassFilter
	if e != null and on_:
		e.cutoff_hz = hz


# ------------------------------------------------------------------ logs and state
func _log_track(track: StringName, how: String, from: float, xs: float) -> void:
	track_log.append({"t": snappedf(clock_s, 0.01), "track": String(track), "how": how, "from": snappedf(from, 0.01), "zone": String(_zone), "xfade": xs})
	if track_log.size() > LOG_MAX:
		track_log.pop_front()


func _log_zone(z: StringName) -> void:
	zone_log.append({"t": snappedf(clock_s, 0.01), "zone": String(z)})
	if zone_log.size() > LOG_MAX:
		zone_log.pop_front()


## Tests and the walk: what plays now. voices: [track, fade, target, role].
func state() -> Dictionary:
	var vs: Array = []
	for v: Voice in _voices:
		vs.append([String(v.track), snappedf(v.fade, 0.001), v.target, String(v.role)])
	return {"zone": String(_zone), "bed": String(_bed), "danger_on": _danger_on, "voices": vs, "duck_db": _duck_db, "lp_world": _lp_world_hz, "lp_music": _lp_music_hz}


## The summed power of every voice now (1 = one voice at full): a crossfade never goes above the louder side.
func power() -> float:
	var p: float = 0.0
	for v: Voice in _voices:
		var a: float = sin(v.fade * PI * 0.5) * gain_lin(v.track) * v.mult
		p += a * a
	return p


# ------------------------------------------------------------------ M3: the moments
func _near_shrine() -> bool:
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D if get_tree() != null else null
	if hero == null:
		return false
	for n: Node in get_tree().get_nodes_in_group(&"shrines"):
		var sh: Node2D = n as Node2D
		if sh != null and sh.is_inside_tree() and sh.global_position.distance_to(hero.global_position) <= 56.0:
			return true
	return false


## The fight, read from the boss itself (group "bosses": `started`, `state`), the same way its bar decides to show.
func _watch_boss() -> void:
	if _boss == null or not is_instance_valid(_boss) or not _boss.is_inside_tree():
		_boss = null
		for n: Node in get_tree().get_nodes_in_group(&"bosses"):
			if n.is_inside_tree():
				_boss = n
				break
		if _boss == null:
			return
		for sig: StringName in [&"fight_over", &"fight_ended"]:
			if _boss.has_signal(sig) and not _boss.is_connected(sig, _on_boss_result):
				_boss.connect(sig, _on_boss_result)
	var st: StringName = StringName(String(_boss.get(&"state")))
	var started: bool = _boss.get(&"started") == true
	if started and not _fight_seen and _result == &"":
		_fight_seen = true
		if _after != &"":
			_end_after(num("xfade", "boss_out_s", 1.0))  # a new fight ends the last one's Victory
		_moment("fight")
	if started and st == &"plea" and not _plea and _result == &"":
		_start_plea()


func _start_plea() -> void:
	# R61M begin
	if R61Scope.no_choice():
		return  # B's R61 NO CHOICE: no Kill / Spare anywhere, so no choice track: the boss track runs to the death, then the kill's hand-over
	# R61M end
	_plea = true
	_moment("plea")
	var s: float = num("xfade", "plea_s", 1.5)
	_world_mult_target = 0.06  # near silence under the choice
	_world_mult_rate = 1.0 / maxf(0.05, s)
	_set_moment(&"ost_12_choice", s, true)


func _on_music_cue(cue: StringName) -> void:
	if cue == &"drop" and not _plea and _result == &"" and _fight_seen:
		_start_plea()
	elif cue == &"killed" or cue == &"spared":
		_on_boss_result(cue)


func _on_boss_defeated(_b: Node, result: StringName) -> void:
	if _zone in [&"finale", &""]:
		return
	_on_boss_result(result)


## The choice is made (or the boss fell without a plea). Spare: the choice resolves into the Victory. Kill: the choice cuts off hard, 2 s of
## silence, the Victory at -4 dB. Either way the area comes back over 3 s when the Victory ends.
func _on_boss_result(result: Variant) -> void:
	var r: StringName = StringName(String(result))
	if _result != &"" or not (r in [&"killed", &"spared", &"defeated"]) or not _fight_seen:
		return
	_result = r
	_plea = false
	_after_track = String(zone_spec(_zone).get("track", ""))
	_moment(String(r))
	_world_mult_target = 0.0
	if r == &"spared":
		_world_mult_rate = 1.0 / maxf(0.05, num("xfade", "area_s", 2.0))
		_set_moment(&"ost_32_victory", num("xfade", "area_s", 2.0), false)
		_after = &"victory"
	else:
		_world_mult_rate = 1.0 / 0.03  # the motif breaks: a cut, not a fade
		if _moment_v != null:
			_fade_out(_moment_v, 0.03)
			_moment_v = null
		_after = &"silence"
		_after_t = 0.0
	var cut_s: float = 0.03
	# R63S begin
	if _sm():
		cut_s = num("xfade", "kill_fade_s", 1.5)  # MUSIC > R63 SMOOTH: the boss track falls over 1.5 s at a kill, never a 30 ms cut
		if r != &"spared":
			_world_mult_rate = 1.0 / maxf(0.05, cut_s)
		_r63_mark("boss_end")
		_log_track(&"", "silence", 0.0, cut_s if r != &"spared" else num("xfade", "area_s", 2.0))
	# R63S end
	if _bed_v != null:
		_fade_out(_bed_v, cut_s if r != &"spared" else num("xfade", "area_s", 2.0))
		_bed_v = null
	_bed = &""


func _step_moments(dt: float) -> void:
	_world_mult = move_toward(_world_mult, _world_mult_target, dt * _world_mult_rate)
	_dip_t = maxf(0.0, _dip_t - dt)
	if _after == &"silence":
		_after_t += dt
		if _after_t >= num("xfade", "kill_silence_s", 2.0):
			_set_moment(&"ost_32_victory", num("xfade", "victory_in_s", 0.05) if _sm() else 0.05, false)  # R63S: 1.5 s in with R63 SMOOTH
			if _moment_v != null:
				_moment_v.mult = db_to_linear(num("xfade", "victory_kill_db", -4.0))
			_after = &"victory"
	# R63S begin
	elif _after == &"victory" and _moment_v != null and not _r63_tail and bool(zone_spec(_zone).get("under_victory", false)):
		var tr63: StringName = StringName(String(zone_spec(_zone).get("track", "")))
		var left: float = float((_tracks.get(String(_moment_v.track), {}) as Dictionary).get("duration_s", 0.0)) - _voice_pos(_moment_v)
		if tr63 != &"" and left <= num("xfade", "victory_return_s", 3.0):
			_r63_tail = true
			set_bed(tr63, num("xfade", "victory_return_s", 3.0))  # the climb's song in under the Victory's last seconds
	# R63S end
	elif _after == &"victory" and _moment_v == null:
		_r63_tail = false  # R63S
		_after = &""
		_world_mult_target = 1.0
		_world_mult = 1.0
		_moment("victory_end")
		var spec: Dictionary = zone_spec(_zone)
		var tr: StringName = StringName(String(spec.get("track", "")))
		set_bed(tr, num("xfade", "victory_return_s", 3.0))
	if _dead:
		_dead_t += dt
		if _dead_t >= 2.5 and not _game_over_played:
			_game_over_played = true
			_moment("game_over")
			_set_moment(&"ost_13_game_over", 1.0, false)
			_world_mult_target = 0.0
			_world_mult_rate = 1.0


func _end_after(xs: float) -> void:
	_after = &""
	_world_mult_target = 1.0
	_world_mult = 1.0
	if _moment_v != null:
		_fade_out(_moment_v, xs)
		_moment_v = null
	_moment("victory_cut")


## The level of the area / boss voices: the plea's near-silence, a death's fall, the phase dip.
func world_mult() -> float:
	var m: float = _world_mult
	if _dip_t > 0.0:
		var dip: float = db_to_linear(num("xfade", "phase_dip_db", -12.0))
		var full: float = num("xfade", "phase_dip_s", 0.5)
		var into: float = full - _dip_t
		var k: float = clampf(minf(into, _dip_t) / 0.08, 0.0, 1.0)  # 80 ms in and out: no click
		m *= lerpf(1.0, dip, k)
	return m


## A moment's track on the Music bus (no world low-pass). One at a time: a new one crossfades the old one out.
func _set_moment(track: StringName, xs: float, loop: bool) -> void:
	if _moment_v != null:
		_fade_out(_moment_v, xs)
	_moment_v = _start_voice(track, xs, &"moment", loop, 0.0)  # a moment always from its top (the choice is a new choice each time)


func _on_boss_phase(_b: Node, phase: int) -> void:
	if phase == 2 and bool(zone_spec(_zone).get("phase_dip", false)) and _fight_seen:
		_dip_t = num("xfade", "phase_dip_s", 0.5)
		_moment("dip")


func _on_hero_died(_pos: Vector2) -> void:
	if _zone in [&"finale", &""]:
		return
	_dead = true
	_dead_t = 0.0
	_game_over_played = false
	_moment("death")
	_world_mult_target = 0.35
	_world_mult_rate = 1.0 / maxf(0.05, num("xfade", "death_s", 0.6))


func _on_hero_respawned(_pos: Vector2) -> void:
	# R61S begin
	if r61s_death_open:
		return  # the death screen holds the game-over track until CONTINUE / MAIN MENU
	# R61S end
	_end_death()


## A retry: a new scene instance or a new hero (the room restarted) or Events.hero_respawned.
func _watch_life() -> void:
	var cs: Node = get_tree().current_scene if get_tree() != null else null
	var hero: Node = get_tree().get_first_node_in_group(&"hero") if get_tree() != null else null
	var sid: int = cs.get_instance_id() if cs != null else 0
	var hid: int = hero.get_instance_id() if hero != null else 0
	if _dead and not r61s_death_open and ((sid != 0 and sid != _scene_iid) or (hid != 0 and hid != _hero_iid)):  # R61S: not under the death screen
		_end_death()
	if sid != 0:
		_scene_iid = sid
	if hid != 0:
		_hero_iid = hid


func _end_death() -> void:
	if not _dead:
		return
	_dead = false
	_moment("retry")
	if _moment_v != null and _moment_v.track == &"ost_13_game_over":
		_fade_out(_moment_v, 1.0)
		_moment_v = null
	if _after == &"":
		_world_mult_target = 1.0
		_world_mult_rate = 1.0 / maxf(0.05, num("xfade", "death_s", 0.6))
		if _bed == &"" and _fight_seen:
			_world_mult = 1.0


func _moment(what: String) -> void:
	moments.append("%s@%.2f" % [what, clock_s])
	if moments.size() > LOG_MAX:
		moments.pop_front()


## The walk's record (tools/bots/walkthrough.gd writes it into walk_log.json "r60m_music"; tools/r60m/track_check.py reads it).
func walk_report() -> Dictionary:
	var rep: Dictionary = _walk_report0()
	# R63S begin
	if shadow != null and is_instance_valid(shadow):
		rep["r63s_shadow"] = shadow._walk_report0()  # the same walk heard by a director with R63 SMOOTH (+ SONGS) forced ON
		(rep["r63s_shadow"] as Dictionary)["r63s"] = shadow.r63_state()
	# R63S end
	return rep


func _walk_report0() -> Dictionary:
	# R61M begin
	if R61Scope.songs():
		var r: Dictionary = {"track_log": track_log, "zone_log": zone_log, "moments": moments, "clock_s": snappedf(clock_s, 0.01), "stream_waits_ms": snappedf(stream_waits_ms, 0.1),
			"cost_us_max": cost_us_max, "cost_us_avg": snappedf(float(cost_us_sum) / float(maxi(1, cost_n)), 0.1), "frames": cost_n, "virtual": virtual}
		r["r61m"] = r61_state()
		# R63S begin
		if _sm() or _so():
			r["r63s"] = r63_state()
		# R63S end
		return r
	# R61M end
	return {"track_log": track_log, "zone_log": zone_log, "moments": moments, "clock_s": snappedf(clock_s, 0.01), "stream_waits_ms": snappedf(stream_waits_ms, 0.1), "cost_us_max": cost_us_max,
		"cost_us_avg": snappedf(float(cost_us_sum) / float(maxi(1, cost_n)), 0.1), "frames": cost_n, "virtual": virtual}


# R61S begin
## Run 61 S: the zone read last (every 0.1 s); Music asks it each frame (a cheap read, no tree walk).
func zone() -> StringName:
	return _zone


## Run 61 S (N12, GG: "detah animation needs to be slower and stop game ... black fade different msuic track"): lane F's death screen calls
## Music.r61s_death_screen(true) when the card opens: the place's music falls to silence in 0.6 s and ost_13_game_over plays ONCE from its top
## (today it waits 2.5 s dead and every respawn came sooner, so it was never heard); r61s_death_screen(false) on CONTINUE / MAIN MENU: the
## game-over track fades in 1 s and the place's tune comes back over 0.6 s from where it was (never restarted: its voice kept running silent).
## Twice in a row is a no-op. Only F's row calls it (FEEL > R61 DEATH); without it the Run 60 death moments are unchanged.
var r61s_death_open: bool = false


func r61s_death_screen(open: bool) -> void:
	if open:
		if r61s_death_open:
			return
		r61s_death_open = true
		if not _dead:
			_dead = true
			_dead_t = 0.0
			_moment("death")
		_game_over_played = true
		_moment("game_over")
		_set_moment(&"ost_13_game_over", num("xfade", "death_s", 0.6), false)
		_world_mult_target = 0.0
		_world_mult_rate = 1.0 / maxf(0.05, num("xfade", "death_s", 0.6))
	else:
		if not r61s_death_open:
			return
		r61s_death_open = false
		_end_death()


## Tests and F: the game-over voice now (its fade 0..1; -1 when none).
func r61s_game_over_fade() -> float:
	return _moment_v.fade if _moment_v != null and _moment_v.track == &"ost_13_game_over" else -1.0
# R61S end


func bed_voice_fade() -> float:
	return _bed_v.fade if _bed_v != null else 0.0


# R61M begin
## Run 61 lane M (MUSIC > R61 SONGS, `R61Scope.songs()`; GG, 1 Dec 10:35: "5 new songs"): ost.json "r61" is laid over Run 60's map.
##   * Snow and Wasteland: a danger song (19, 21) beside the explore song. "Near" = a living, awake enemy within 260 x 150 px of him for 0.5 s:
##     the danger song comes in over 1.0 s; it leaves only after 4 s on AND 3 s with none near, over 3 s. Both keep playing (the one not heard
##     at 0): the explore song never restarts, the danger song runs on from where it was. Boss zones name no danger (their tracks stay).
##   * the Deep: 17 (no 1.4 kHz low-pass); the Forest's 16 still swells there (near rule, its own place)
##   * the Trials (rooms/trials/): 23. The Snow's exam yard (SnowExam, from its first wave to cleared, only while that room exists): 23 over the Snow.
##   * a shrine rest (he stands at a shrine 1.5 s): 11; the area's song falls to 0 under it, keeps playing, and comes back where it was.
## OFF: zone_spec / read_zone answer Run 60's map, no overlay voice is made, the 10 new OGGs are never queued (tests/r61_m_songs_test.gd).
var r61_over_override: StringName = &"x"  ## tests: &"x" = read the game; &"" = none; &"shrine" / &"exam" = forced
var _r61_specs: Dictionary = {}  ## zone -> Run 60's spec with the R61 overlay laid over it (cache; load_data clears it)
var _r61_over_v: Voice = null  ## the overlay song (11 at a shrine, 23 in the exam yard)
var _r61_over: StringName = &""  ## shrine / exam / &""
var _r61_shrine_s: float = 0.0  ## seconds near a shrine
var _r61_away_s: float = 0.0  ## seconds away from the shrine while its song plays
var _r61_arm_s: float = 0.0  ## seconds an enemy has been near (danger_mode near)
var _r61_on_s: float = 0.0  ## seconds the danger song has been on
var _r61_queued: bool = false
var _r61_over_s: float = 0.0  ## seconds the overlay song has played
var _r61_hero_last: Vector2 = Vector2.ZERO
var _r61_hero_seen: bool = false
var r61_swells: int = 0  ## danger swells (tests, the walk)
var r61_trace: Array = []  ## every 0.5 s in a "near" zone: [t, an enemy near 0/1, the danger song's fade, the explore song's fade, zone] (the flap check)
var _r61_tick: int = 0


func _r61() -> Dictionary:
	return _d.get("r61", {}) as Dictionary


func _r61_num(key: String, fallback: float) -> float:
	# R63S begin
	if _sm():
		var o: Dictionary = _r63().get("danger", {}) as Dictionary
		if o.has(key):
			return float(o[key])  # MUSIC > R63 SMOOTH: in 1.5 s, out 5 s, calm 8 s (ost.json r63.danger)
	# R63S end
	return float((_r61().get("danger", {}) as Dictionary).get(key, fallback))


func _r61_spec(z: StringName) -> Dictionary:
	if _r61_specs.has(z):
		return _r61_specs[z] as Dictionary
	var base: Dictionary = ((_d.get("zones", {}) as Dictionary).get(String(z), {}) as Dictionary).duplicate()
	var over: Dictionary = (_r61().get("zones", {}) as Dictionary).get(String(z), {}) as Dictionary
	for k: Variant in over.keys():
		base[k] = over[k]
	_r61_specs[z] = base
	return base


func _r61_is_trials(path: String) -> bool:
	for pre: Variant in (_r61().get("trials_paths", []) as Array):
		if path.begins_with(String(pre)):
			return true
	return false


## The songs the R61 block names (the default takes), queued for the loader the first time the row is ON.
func r61_used() -> Array[String]:
	var out: Array[String] = []
	for z: Variant in (_r61().get("zones", {}) as Dictionary).values():
		for key: String in ["track", "danger"]:
			var t: String = String((z as Dictionary).get(key, ""))
			if t != "" and not out.has(t):
				out.append(t)
	for o: Variant in (_r61().get("over", {}) as Dictionary).values():
		var t2: String = String((o as Dictionary).get("track", ""))
		if t2 != "" and not out.has(t2):
			out.append(t2)
	return out


func _r61_queue() -> void:
	_r61_queued = true
	for k: String in r61_used():
		if not _streams.has(StringName(k)) and not _load_queue.has(k) and _loading != k:
			_load_queue.append(k)
	for i: int in range(POOL, POOL + 2):  # bed + danger + overlay, each with a loop successor for 2.5 s: two more players than Run 60's five
		if get_node_or_null("Ost%d" % i) == null:
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.name = "Ost%d" % i
			p.bus = &"Music"
			p.volume_db = SILENT_DB
			add_child(p)


## A target for a voice, changed only when it differs (a crossfade in flight keeps its rate).
func _r61_aim(v: Voice, target: float, s: float, free_at_zero: bool) -> void:
	if v == null or is_equal_approx(v.target, target):
		return
	v.target = target
	v.rate = 1.0 / maxf(0.05, s)
	if target <= 0.0:
		v.free_at_zero = free_at_zero


## danger_mode "near": a living, awake enemy near him (not Run 60's "aware": its attack-state branch reads a patrol anywhere in the room).
func r61_near() -> bool:
	if aware_override >= 0:
		return aware_override == 1
	var tree: SceneTree = get_tree()
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D if tree != null else null
	if hero == null:
		return false
	var px: float = _r61_num("near_px", 260.0)
	var py: float = _r61_num("near_dy", 150.0)
	for n: Node in tree.get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not e.is_inside_tree() or not e.is_visible_in_tree() or e.get(&"dead") == true:
			continue
		var wake: Variant = e.get(&"wake_px")
		if wake is float and float(wake) > 0.0:
			continue  # asleep (a waiting exam member, a sleeper)
		var dv: Vector2 = e.global_position - hero.global_position
		if absf(dv.x) <= px and absf(dv.y) <= py and (not _sm() or _r63_on_screen(e)):  # R63S: on screen only
			return true
	return false


func _r61_danger(spec: Dictionary) -> void:
	var dtrack: StringName = StringName(String(spec.get("danger", "")))
	var in_s: float = _r61_num("in_s", 1.0)
	var out_s: float = _r61_num("out_s", 3.0)
	if _danger_v != null and _danger_v.track != dtrack:
		_fade_out(_danger_v, num("xfade", "area_s", 2.0))  # another stretch's danger song
		_danger_v = null
		_danger_on = false
	var near: bool = r61_near()
	_r61_arm_s = _r61_arm_s + PLACE_EVERY_S if near else 0.0
	_r61_tick += 1
	if _r61_tick % 5 == 0:
		r61_trace.append([snappedf(clock_s, 0.1), 1 if near else 0, snappedf(_danger_v.fade if _danger_v != null else 0.0, 0.01),
			snappedf(_bed_v.fade if _bed_v != null else 0.0, 0.01), String(_zone)])
		if r61_trace.size() > 900:
			r61_trace.pop_front()
	var r63_ok: bool = not _sm() or (_r63_open() and not _r63_pending)  # R63S: no danger flip within 20 s of the last switch, none over a waiting tune
	if not _danger_on:
		if _r61_pend_t < 0.0 and _r61_arm_s >= _r61_num("arm_s", 0.5) - 0.001 and _r61_over == &"" and _zone_s >= _r61_num("first_s", 4.0) and r63_ok:
			var wait: float = _r61_wait_bar(_bed_v, dtrack)
			if wait < 0.0:
				_r61_swell(dtrack, in_s, false)  # no sure grid (the Deep): the 1.0 s crossfade at once
			else:
				_r61_pend_t = wait
				_r61_pend_track = dtrack
				_r61_pend_zone = _zone
	else:
		_r61_on_s += PLACE_EVERY_S
		_calm_s = 0.0 if near else _calm_s + PLACE_EVERY_S
		if _r61_on_s >= _r61_num("min_on_s", 4.0) - 0.001 and _calm_s >= _r61_num("calm_s", 3.0) - 0.001 and r63_ok:
			_danger_on = false
			# R63S begin
			if _sm():
				_r63_mark("calm")
			# R63S end
			_log_track(_bed, "calm", _voice_pos(_bed_v), out_s)
	if _r61_over != &"" or _r61_pend_t >= 0.0:
		return  # the overlay holds both under it; a pending swell keeps the explore song up to its bar line
	if _danger_on:
		_r61_aim(_bed_v, 0.0, in_s, false)
		_r61_aim(_danger_v, 1.0, in_s, false)
	else:
		_r61_aim(_bed_v, 1.0, out_s, false)
		_r61_aim(_danger_v, 0.0, out_s, false)  # runs on silent: the next swell comes in where it is (never a restart)


## The overlay now: the exam yard first (a fight), then a shrine rest.
func _r61_over_read() -> StringName:
	if r61_over_override != &"x":
		return r61_over_override
	var tree: SceneTree = get_tree()
	if tree == null:
		return &""
	var ov: Dictionary = _r61().get("over", {}) as Dictionary
	var ex: Dictionary = ov.get("exam", {}) as Dictionary
	if not ex.is_empty() and String(ex.get("track", "")) != "":
		for n: Node in tree.get_nodes_in_group(StringName(String(ex.get("group", "snow_exam")))):
			var wi: Variant = n.get(&"wave_i")
			if n.is_inside_tree() and wi is int and int(wi) >= 0 and n.get(&"cleared") != true:
				return &"exam"
	var sh: Dictionary = ov.get("shrine", {}) as Dictionary
	if sh.is_empty() or String(sh.get("track", "")) == "":
		return &""
	var near: bool = _r61_shrine_near(sh)
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	var still: bool = false
	if hero != null:
		var hp: Vector2 = hero.global_position
		still = _r61_hero_seen and hp.distance_to(_r61_hero_last) <= float(sh.get("still_px_s", 12.0)) * PLACE_EVERY_S
		_r61_hero_last = hp
		_r61_hero_seen = true
	_r61_shrine_s = _r61_shrine_s + PLACE_EVERY_S if near and still else 0.0
	_r61_away_s = 0.0 if near else _r61_away_s + PLACE_EVERY_S
	if _r61_over == &"shrine":
		var stay: bool = _r61_away_s < float(sh.get("leave_s", 1.0)) - 0.001 or _r61_over_s < float(sh.get("min_play_s", 5.0)) - 0.001
		return &"shrine" if stay else &""
	return &"shrine" if _r61_shrine_s >= float(sh.get("min_stay_s", 2.0)) - 0.001 else &""


func _r61_shrine_near(sh: Dictionary) -> bool:
	var tree: SceneTree = get_tree()
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D if tree != null else null
	if hero == null:
		return false
	var rad: float = float(sh.get("radius_px", 72.0))
	var cs: Node = tree.current_scene
	for pt: Variant in (sh.get("points", []) as Array):
		var d: Dictionary = pt as Dictionary
		if cs != null and cs.scene_file_path == String(d.get("scene", "")):
			var host: Node2D = cs.get_node_or_null(NodePath(String(d.get("node", ".")))) as Node2D
			if host != null and host.to_global(Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))).distance_to(hero.global_position) <= rad:
				return true
	for g: Variant in (sh.get("groups", []) as Array):
		for n: Node in tree.get_nodes_in_group(StringName(String(g))):
			var s2: Node2D = n as Node2D
			if s2 != null and s2.is_inside_tree() and s2.global_position.distance_to(hero.global_position) <= rad:
				return true
	return false


func _r61_over_step() -> void:
	var ok: bool = R61Scope.songs() and not (_zone in [&"", &"finale", &"title", &"title_out", &"credits"]) and not _fight_seen and _after == &""
	var want: StringName = _r61_over_read() if ok else &""
	var ov: Dictionary = _r61().get("over", {}) as Dictionary
	# R63S begin
	if _sm() and ok and want != _r61_over:
		if not _r63_open():
			want = _r61_over  # a shrine rest / the exam yard waits for the 20 s since the last switch (the song in flight keeps playing)
		else:
			_r63_mark("over")
	# R63S end
	if want != _r61_over:
		var old: Dictionary = ov.get(String(_r61_over), {}) as Dictionary
		var nw: Dictionary = ov.get(String(want), {}) as Dictionary
		if _r61_over_v != null:
			_fade_out(_r61_over_v, float(old.get("out_s", 2.5)))  # freed at 0; its place kept for a resume
			_r61_over_v = null
		var was: StringName = _r61_over
		_r61_over = want
		_r61_over_s = 0.0
		if want != &"":
			_r61_over_v = _start_voice(StringName(String(nw.get("track", ""))), float(nw.get("in_s", 2.0)), &"over", true)
			_moment("over_" + String(want))
		else:
			_moment("over_end_" + String(was))
			var out_s: float = float(old.get("out_s", 2.5))
			if _danger_on and _danger_v != null:
				_r61_aim(_danger_v, 1.0, out_s, false)
			else:
				_r61_aim(_bed_v, 1.0, out_s, false)
	if _r61_over != &"":
		_r61_over_s += PLACE_EVERY_S
		var in_s: float = float((ov.get(String(_r61_over), {}) as Dictionary).get("in_s", 2.0))
		_r61_aim(_bed_v, 0.0, in_s, false)  # the area under it keeps playing at 0: it comes back where it is
		_r61_aim(_danger_v, 0.0, in_s, false)


## The bar hand-over (the lead 13:36: "a player should not hear two tempos fight"): ost.json r61.grid holds each song's bar lines
## (tools/r61m/grid.py). Seconds to the explore song's next bar line, or -1 when either song has no sure grid (then the 1.0 s crossfade at once).
var _r61_pend_t: float = -1.0
var _r61_pend_track: StringName = &""
var _r61_pend_zone: StringName = &""
var r61_grid_swells: int = 0  ## swells handed over on a bar line (tests, the walk)


func _r61_grid(track: StringName) -> Dictionary:
	var g: Dictionary = (_r61().get("grid", {}) as Dictionary).get(String(track), {}) as Dictionary
	return g if bool(g.get("sure", false)) else {}


## The first bar line at or after `pos` + `ahead` (inside the loop window), else the first bar after the loop start; -1 with no grid.
func r61_next_bar(track: StringName, pos: float, ahead: float = 0.0) -> float:
	var bars: Array = _r61_grid(track).get("bars", []) as Array
	if bars.is_empty():
		return -1.0
	var lim: float = loop_end(track) - num("xfade", "loop_s", 2.5) - 0.5
	for b: Variant in bars:
		var t: float = float(b)
		if t >= pos + ahead - 0.001 and t < lim:
			return t
	for b2: Variant in bars:
		if float(b2) >= loop_start(track):
			return float(b2)
	return -1.0


func _r61_wait_bar(bed: Voice, dtrack: StringName) -> float:
	if bed == null or _r61_grid(bed.track).is_empty() or _r61_grid(dtrack).is_empty():
		return -1.0
	var p: float = _voice_pos(bed)
	var nb: float = r61_next_bar(bed.track, p, 0.03)
	return nb - p if nb > p else -1.0


func _r61_pend_step(dt: float) -> void:
	if _zone != _r61_pend_zone or _r61_over != &"" or not R61Scope.songs() or _bed_v == null:
		_r61_pend_t = -1.0
		return
	_r61_pend_t -= dt
	if _r61_pend_t <= 0.0:
		_r61_pend_t = -1.0
		r61_grid_swells += 1
		_r61_swell(_r61_pend_track, _r61_num("in_grid_s", 0.4), true)


## The swell itself: the danger song comes in (from where it was left, else its loop start; on its own bar line when `on_bar`), the
## explore song goes to 0 under it and keeps playing.
func _r61_swell(dtrack: StringName, xs: float, on_bar: bool) -> void:
	# R63S begin
	if _sm():
		_r63_mark("swell")
	# R63S end
	_danger_on = true
	_r61_on_s = 0.0
	_calm_s = 0.0
	r61_swells += 1
	if _danger_v == null:
		var r: Array = _resume.get(dtrack, []) as Array
		var back: bool = r.size() == 2 and clock_s - float(r[1]) <= num("xfade", "resume_window_s", 60.0)
		var at: float = float(r[0]) if back else loop_start(dtrack)
		if on_bar:
			var nb: float = r61_next_bar(dtrack, at)
			at = nb if nb >= 0.0 else at
		_danger_v = _start_voice(dtrack, xs, &"danger", true, at)
		_danger_v.free_at_zero = false
		if back and not track_log.is_empty():
			track_log[track_log.size() - 1]["how"] = "resume"
	elif on_bar and _danger_v.fade <= 0.001:
		var nb2: float = r61_next_bar(dtrack, _voice_pos(_danger_v))  # silent: a jump of under one bar to its own bar line is not heard
		if nb2 >= 0.0:
			_danger_v.pos = nb2
			_danger_v.seamed = false
			if _danger_v.player != null and _danger_v.player.playing:
				_danger_v.player.seek(nb2)
	_log_track(dtrack, "swell", _voice_pos(_danger_v), xs)
	_r61_aim(_bed_v, 0.0, xs, false)
	_r61_aim(_danger_v, 1.0, xs, false)


## Tests: the summed power of every voice as heard (fade law x gain x mult x the world's level for the area voices), 1 = one voice at 0 dB.
func r61_power() -> float:
	var p: float = 0.0
	for v: Voice in _voices:
		var a: float = sin(v.fade * PI * 0.5) * gain_lin(v.track) * v.mult * (1.0 if v.role == &"moment" else world_mult())
		p += a * a
	return p


## Tests and the walk: the R61 state now.
func r61_state() -> Dictionary:
	return {"over": String(_r61_over), "over_track": String(_r61_over_v.track) if _r61_over_v != null else "", "danger_on": _danger_on,
		"danger_track": String(_danger_v.track) if _danger_v != null else "", "swells": r61_swells, "grid_swells": r61_grid_swells, "queued": _r61_queued, "trace": r61_trace}


## S's boss intros (the add-on's B3: "the music ducks -4 dB for its length"): the director's level goes to `db` with a 50 ms attack, holds
## `secs`, releases over 0.4 s; a call while one holds keeps the deeper level and the later end. Called through Music.r61_duck.
var _r61_duck_db: float = 0.0
var _r61_trim_db: float = 0.0  ## the zone's trim now (dB), moving 2 dB a second toward _r61_trim_to
var _r61_trim_to: float = 0.0


func _r61_trim_lin(dt: float) -> float:
	_r61_trim_db = move_toward(_r61_trim_db, _r61_trim_to, dt * 2.0)
	return 1.0 if _r61_trim_db == 0.0 else db_to_linear(_r61_trim_db)


func r61_trim_db() -> float:
	return _r61_trim_db
var _r61_duck_to: float = 0.0
var _r61_duck_until: float = -1.0


func r61_duck(db: float, secs: float) -> void:
	var d: float = minf(0.0, db)
	if clock_s < _r61_duck_until:
		_r61_duck_to = minf(_r61_duck_to, d)
		_r61_duck_until = maxf(_r61_duck_until, clock_s + secs)
	else:
		_r61_duck_to = d
		_r61_duck_until = clock_s + secs
	_moment("duck%.0f" % d)


func _r61_duck_lin(dt: float) -> float:
	if _r61_duck_until < 0.0:
		return 1.0
	var to: float = _r61_duck_to if clock_s < _r61_duck_until else 0.0
	var span: float = maxf(0.5, absf(_r61_duck_to))
	var rate: float = span / 0.05 if to < _r61_duck_db else span / 0.4  # dB per second: 50 ms down, 0.4 s back
	_r61_duck_db = move_toward(_r61_duck_db, to, dt * rate)
	if _r61_duck_db >= 0.0 and clock_s >= _r61_duck_until:
		_r61_duck_db = 0.0
		_r61_duck_until = -1.0
		return 1.0
	return db_to_linear(_r61_duck_db)
# R61M end


# R63S begin
## Run 63 lane S (GG 1 Dec night: "sometimes the music transition happens a lot very fast and harsh ... more seamless"; MUSIC > R63 SMOOTH,
## _sm(); MUSIC > R63 SONGS, _so()). ost.json "r63" is laid over Run 60's map and Run 61's overlay (a key here wins):
##   * "xfade" / "danger": the numbers (area crossfade 4 s, cutscene 1.5 s, danger in 1.5 s / out 5 s / hold 8 s, a kill's fall 1.5 s, the
##     Victory's entry 1.5 s, a tune always resumed where it was)
##   * an area's tune starts only after area_stay_s in the area AND room_stay_s in one room AND gap_s since the last switch; until then what
##     plays carries at -6 dB (a carry never rises). Exempt: a boss start, a death, a cutscene zone (the title, the waking, the credits), the finale.
##   * the danger song and the overlays (a shrine rest, the exam yard) flip only gap_s after the last switch; the danger song only for an enemy
##     on screen
##   * "zones" (smooth) and "songs" (R63 SONGS): zone overlays (the Forest's danger by the near rule, no 4 s quiet start; the new songs)
var r63_room_key: int = -1  ## tests: a room id instead of the current scene's instance
var r63_held: int = 0  ## area switches held back by the wait (tests, the walk)
var r63_marks: Array[String] = []  ## every switch the gate saw: "<what>@<t>" (tests, the walk)
var _r63_specs: Dictionary = {}  ## "<flags>/<zone>" -> the spec with the R63 overlays (load_data clears it)
var _r63_room_s: float = 0.0
var _r63_room_id: int = 0
var _r63_last_sw: float = -1000.0
var _r63_pending: bool = false  ## an area's tune is waiting (the old tune carried): no danger flip meanwhile
var _r63_tail: bool = false  ## the climb's song came in under the Victory's tail (R63 SONGS)
var _r63_queued: bool = false


## R63 SONGS: GG's new takes (ost.json tracks with "r63": true) are queued for the loader only once the row is ON (OFF loads exactly as before).
func _r63_queue() -> void:
	_r63_queued = true
	for k: Variant in _tracks.keys():
		if bool((_tracks[k] as Dictionary).get("r63", false)) and not _streams.has(StringName(String(k))) and not _load_queue.has(String(k)) and _loading != String(k):
			_load_queue.append(String(k))


func _r63() -> Dictionary:
	return _d.get("r63", {}) as Dictionary


func _r63_spec(z: StringName) -> Dictionary:
	var sm: bool = _sm()
	var so: bool = _so()
	var r61: bool = R61Scope.songs()
	var key: String = "%d%d%d/%s" % [int(sm), int(so), int(r61), String(z)]
	if _r63_specs.has(key):
		return _r63_specs[key] as Dictionary
	var base: Dictionary = (_r61_spec(z) if r61 else ((_d.get("zones", {}) as Dictionary).get(String(z), {}) as Dictionary)).duplicate()
	if sm:
		var over: Dictionary = (_r63().get("zones", {}) as Dictionary).get(String(z), {}) as Dictionary
		for k: Variant in over.keys():
			base[k] = over[k]
	if so:
		var over2: Dictionary = (_r63().get("songs", {}) as Dictionary).get(String(z), {}) as Dictionary
		for k2: Variant in over2.keys():
			base[k2] = over2[k2]
	_r63_specs[key] = base
	return base


func _r63_num(key: String, fallback: float) -> float:
	return float(_r63().get(key, fallback))


## The room he is in (the current scene's instance; a retry is a new room): its seconds restart at a change.
func _r63_watch_room() -> void:
	var rid: int = r63_room_key
	if rid < 0:
		var tree: SceneTree = get_tree()
		var cs: Node = tree.current_scene if tree != null else null
		rid = cs.get_instance_id() if cs != null else 0
	if rid != _r63_room_id:
		_r63_room_id = rid
		_r63_room_s = 0.0


## The gate: true when the last switch is gap_s (20 s) behind.
func _r63_open() -> bool:
	return clock_s - _r63_last_sw >= _r63_num("gap_s", 20.0) - 0.001


func _r63_mark(what: String) -> void:
	_r63_last_sw = clock_s
	r63_marks.append("%s@%.2f" % [what, clock_s])
	if r63_marks.size() > LOG_MAX:
		r63_marks.pop_front()


## True when the area's switch to `want` must wait: not a cutscene zone / the finale / the title, and under area_stay_s in the area, under
## room_stay_s in this room, or the gate shut.
func _r63_hold(spec: Dictionary, want: StringName) -> bool:
	if want == _bed:
		return false
	if _zone in [&"", &"finale", &"title", &"title_out", &"credits", &"waking"] or String(spec.get("xfade", "area")) == "cutscene":
		return false
	if _bed == &"" and _bed_v == null and _moment_v == null and want != &"" and _r63_last_sw < -999.0:
		return false  # nothing has played yet (a JUMP TO's first room): the first tune fades in at once
	if _bed != &"" and (_bed_v == null or not _bed_v.loop):
		return false  # a cutscene's one-shot (the waking) plays or has ended: the place's tune comes back as the cutscene's own end
	var hold: bool = _zone_s < _r63_num("area_stay_s", 8.0) or _r63_room_s < _r63_num("room_stay_s", 10.0) or not _r63_open()
	if hold:
		r63_held += 1
	return hold


## On screen: the enemy's position inside the viewport's visible rectangle (8 px margin) through the canvas transform (the camera).
func _r63_on_screen(e: Node2D) -> bool:
	var vp: Viewport = e.get_viewport()
	if vp == null:
		return true
	var p: Vector2 = vp.get_canvas_transform() * e.global_position
	return Rect2(Vector2.ZERO, vp.get_visible_rect().size).grow(8.0).has_point(p)


## Tests and the walk: the R63 state now.
func r63_state() -> Dictionary:
	return {"smooth": _sm(), "songs": _so(), "held": r63_held, "marks": r63_marks, "room_s": snappedf(_r63_room_s, 0.1),
		"last_switch": snappedf(_r63_last_sw, 0.01), "gate_open": _r63_open()}
# R63S end

# R63S begin
var r63_force: int = -1  ## -1 = the rows; 0 / 1 = MUSIC > R63 SMOOTH and R63 SONGS forced (the walk's shadow director, tests)
var shadow: MusicOst = null  ## the walk's shadow (CALAMITY_R63S_SHADOW=1): a virtual director with the rows forced ON beside the real one


func _sm() -> bool:
	return R63Audio.smooth() if r63_force < 0 else r63_force == 1


func _so() -> bool:
	return R63Audio.songs() if r63_force < 0 else r63_force == 1
# R63S end