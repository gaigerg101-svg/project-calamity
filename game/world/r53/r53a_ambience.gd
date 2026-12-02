class_name R53Ambience
extends Node
## Run 53 lane A (F2 MUSIC > R53 AUDIO; R53Scope.audio(): a Snow room or a Wasteland place): the place's SOUND that outlives a join. One node on the
## tree root (it must outlive every scene change, like the Music autoload), made by the first room that asks (R53Audio.apply -> ensure) and told
## by each room what it wants (enter). From docs/goal53/research/AUDIO.md (starting values, tuned by the render):
##   BED    one quiet looping bed per room (data/audio_r53/bank.json "beds"); a join to a room with another bed CROSSFADES over 2 s (1.5-3 s);
##          the same bed keeps playing through the join's ink (no restart);
##   GUST   the Cairn Trail's whiteout layer: its level follows SnowRoom.gust (0..1), so the wind howls when the screen goes white;
##   SPOTS  ambience one-shots (a creak, a whistle, snow sliding off, a far rumble): the first 5-10 s after a room starts, then 8-20 s apart, on ONE
##          player (never two at once), pitch 0..+1 semitone, +/-3 dB;
##   MUSIC  "Celesta in the Snow" (GG's own track, audio/mus) only in the rooms / sub-areas the data lists (the rest is the bed alone: the
##          20-30 % silence), fading in over 4 s and out over 2 s, carried through a join without a restart; it yields to the Music autoload
##          (a boss track, the finale's conductor) and is never played while one of those plays; one duck (-4 dB, 1-tick attack, 600 ms release)
##          on a heavy blow (R53Sound.on_hit);
##   LEAVE  out of the Snow / the Wasteland (the den, the title, the Hall): everything fades in 0.4 s and the node frees itself; while a join is
##          between scenes (no current scene) it waits up to 90 ticks.
## Beds and spots are on the SFX bus, the music on the Music bus: the game's mute (lead.mute_all / music_off) mutes them like any other sound.

static var current: R53Ambience = null
static var log: Array[String] = []  ## tests: "enter:<area>/<id>" and "leave"
static var stats: Array[Dictionary] = []  ## the render's per-second log: {s, live_max, players_max, sfx_pool_max, bed_db, gust_db, music_db}
const SILENT_DB: float = -80.0
const LOG_MAX: int = 100

var area: String = ""
var room_id: String = ""
var cfg: Dictionary = {}
var room_ref: WeakRef = null
var bed_a: AudioStreamPlayer = null
var bed_b: AudioStreamPlayer = null
var gust_p: AudioStreamPlayer = null
var spot_p: AudioStreamPlayer = null
var music_p: AudioStreamPlayer = null
var bed_id: String = ""  ## the bed wanted now
var _a_id: String = ""
var _b_id: String = ""
var _a_lvl: float = 0.0
var _b_lvl: float = 0.0
var _gust_lvl: float = 0.0
var music_file: String = ""
var music_lvl: float = 0.0  ## 0..1 (the fade)
var music_want: bool = false
var music_busy: bool = false  ## the Music autoload or the conductor plays (the render's log)
var music_sub: String = ""
var duck_db: float = 0.0  ## <= 0, the duck applied now
var _duck_t: float = 0.0  ## seconds since the duck
var spot_wait: float = 7.0
var spots_played: Array[String] = []  ## tests
var leaving: bool = false
var _leave_lvl: float = 1.0
var _out_f: int = 0
var _sec_t: float = 0.0
var _sec: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func ensure(tree: SceneTree) -> R53Ambience:
	if current != null and is_instance_valid(current) and not current.is_queued_for_deletion():
		if current.leaving:  # back in the Snow while it faded out: it stays
			current.leaving = false
		return current
	var n: R53Ambience = R53Ambience.new()
	n.name = "R53Ambience"
	current = n
	if tree != null:
		tree.root.add_child.call_deferred(n)  # a room's _ready runs while the root is busy adding it
	return n


static func reset_for_test() -> void:
	if current != null and is_instance_valid(current):
		current.free()
	current = null
	log.clear()
	stats.clear()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the bed keeps breathing under the pause menu, as the Music does
	_rng.seed = 5300
	bed_a = _player("BedA", &"SFX")
	bed_b = _player("BedB", &"SFX")
	gust_p = _player("Gust", &"SFX")
	spot_p = _player("Spot", &"SFX")
	music_p = _player("Music", &"Music")


func _player(n: String, bus: StringName) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = n
	p.bus = bus
	p.volume_db = SILENT_DB
	add_child(p)
	return p


## The first room made this node while the root was busy: the beds it was told about start now.
func _ready() -> void:
	for p: AudioStreamPlayer in [bed_a, bed_b, gust_p]:
		if p.stream != null and not p.playing:
			p.play()


func _exit_tree() -> void:
	if music_file != "" and ResourceLoader.load_threaded_get_status(music_file) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(music_file)  # a tune read for a room that never asked for it: taken here, so the loader lets it go at exit
	for p: AudioStreamPlayer in [bed_a, bed_b, gust_p, spot_p, music_p]:
		if p != null:
			p.stop()
			p.stream = null
	if current == self:
		current = null


## A room of the area starts (R53Audio.apply): its bed, its spots, its music sub-areas. The same bed as now keeps playing.
func enter(room: Node2D, a: String, id: String, c: Dictionary) -> void:
	area = a
	room_id = id
	cfg = c
	room_ref = weakref(room)
	leaving = false
	_out_f = 0
	bed_id = String(c.get("bed", ""))
	var mk: String = String(c.get("music", ""))
	var m: Dictionary = (R53Sound.bank().get("music", {}) as Dictionary).get(mk, {}) as Dictionary
	music_file = String(m.get("file", ""))
	var first: Array = (R53Sound.bank().get("timing", {}) as Dictionary).get("spot_first_s", [5.0, 10.0]) as Array
	spot_wait = _rng.randf_range(float(first[0]), float(first[1]))
	# R61S: the read below is skipped while the OST director exists (no 3 MB read for a tune that never plays)
	if music_file != "" and not (c.get("music_subs", []) as Array).is_empty() and not r61s_director() and ResourceLoader.exists(music_file) and not ResourceLoader.has_cached(music_file) 			and ResourceLoader.load_threaded_get_status(music_file) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(music_file)
	log.append("enter:%s/%s" % [a, id])
	if log.size() > LOG_MAX:
		log.pop_front()
	_assign_bed()


## The tune is ~3 MB: read on a worker thread from the room's start (enter), taken when it is in (no main-thread read at the moment it is wanted).
func _music_ready() -> AudioStream:
	if music_file == "" or not ResourceLoader.exists(music_file):
		return null
	var stt: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(music_file)
	if stt == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		if ResourceLoader.has_cached(music_file):
			return _loop_stream(music_file)
		ResourceLoader.load_threaded_request(music_file)
		return null
	if stt != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	ResourceLoader.load_threaded_get(music_file)
	return _loop_stream(music_file)


static func _loop_stream(path: String) -> AudioStream:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path) as AudioStream
	if s is AudioStreamOggVorbis:
		var o: AudioStreamOggVorbis = (s as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		o.loop = true
		return o
	if s is AudioStreamMP3:
		var m: AudioStreamMP3 = (s as AudioStreamMP3).duplicate() as AudioStreamMP3
		m.loop = true
		return m
	return s


func _bed_def(id: String) -> Dictionary:
	return ((R53Sound.bank().get("beds", {}) as Dictionary).get(id, {})) as Dictionary


## The wanted bed goes on the player that is not sounding the old one (or keeps its player when it is already there).
func _assign_bed() -> void:
	if bed_id == _a_id or bed_id == _b_id:
		return
	var use_a: bool = _a_lvl <= _b_lvl
	var p: AudioStreamPlayer = bed_a if use_a else bed_b
	var st: AudioStream = _loop_stream(String(_bed_def(bed_id).get("file", "")))
	p.stop()
	p.stream = st
	p.volume_db = SILENT_DB
	if st != null and p.is_inside_tree():
		p.play()
	if use_a:
		_a_id = bed_id
		_a_lvl = 0.0
	else:
		_b_id = bed_id
		_b_lvl = 0.0
	var gid: String = String(cfg.get("gust", ""))
	if gid != "" and gust_p.stream == null:
		gust_p.stream = _loop_stream(String(_bed_def(gid).get("file", "")))
		if gust_p.stream != null and gust_p.is_inside_tree():
			gust_p.play()


## The one music duck: a heavy blow dips the Snow's music (AUDIO.md: -3..-6 dB, 15-20 ms attack, 500-700 ms release).
func duck() -> void:
	var m: Dictionary = _music_def()
	duck_db = float(m.get("duck_db", -4.0))
	_duck_t = 0.0


func _music_def() -> Dictionary:
	return ((R53Sound.bank().get("music", {}) as Dictionary).get(String(cfg.get("music", "")), {})) as Dictionary


func _room() -> Node2D:
	return room_ref.get_ref() as Node2D if room_ref != null else null


func _process(delta: float) -> void:
	step(delta)


## One step of every fade (seconds); _process calls it, tests call it with chosen steps.
func step(dt: float) -> void:
	var timing: Dictionary = R53Sound.bank().get("timing", {}) as Dictionary
	if not R53Scope.audio():
		var cs: Node = get_tree().current_scene if is_inside_tree() else null
		_out_f += 1
		if cs != null or _out_f > int(timing.get("scene_grace_f", 90)):
			if not leaving:
				leaving = true
				log.append("leave")
	else:
		_out_f = 0
		if leaving:
			leaving = false
	var leave_s: float = maxf(0.05, float(timing.get("leave_s", 0.4)))
	_leave_lvl = move_toward(_leave_lvl, 0.0 if leaving else 1.0, dt / leave_s)
	if leaving and _leave_lvl <= 0.0:
		queue_free()
		return
	var xf: float = maxf(0.1, float(timing.get("bed_xfade_s", 2.0)))
	_a_lvl = move_toward(_a_lvl, 1.0 if _a_id == bed_id and bed_id != "" else 0.0, dt / xf)
	_b_lvl = move_toward(_b_lvl, 1.0 if _b_id == bed_id and bed_id != "" else 0.0, dt / xf)
	bed_a.volume_db = _db(float(_bed_def(_a_id).get("db", -16.0)), _a_lvl * _leave_lvl)
	bed_b.volume_db = _db(float(_bed_def(_b_id).get("db", -16.0)), _b_lvl * _leave_lvl)
	if _a_lvl <= 0.0 and _a_id != bed_id and bed_a.playing:
		bed_a.stop()
		bed_a.stream = null  # the old bed lets go of its stream at once (the ambience holds at most the beds it plays)
		_a_id = ""
	if _b_lvl <= 0.0 and _b_id != bed_id and bed_b.playing:
		bed_b.stop()
		bed_b.stream = null
		_b_id = ""
	var r: Node2D = _room()
	var g: float = 0.0
	if r != null and "gust" in r:
		g = clampf(float(r.get("gust")), 0.0, 1.0)
	_gust_lvl = move_toward(_gust_lvl, g, dt / 0.5)
	gust_p.volume_db = _db(float(_bed_def(String(cfg.get("gust", ""))).get("db", -9.0)), _gust_lvl * _leave_lvl)
	_step_music(dt, r)
	_step_spots(dt)
	_step_stats(dt)


func _db(base: float, lvl: float) -> float:
	return base + linear_to_db(lvl) if lvl > 0.001 else SILENT_DB


func _step_music(dt: float, r: Node2D) -> void:
	var m: Dictionary = _music_def()
	var subs: Array = cfg.get("music_subs", []) as Array
	var sub: String = String(r.get("sub")) if r != null and "sub" in r else ""
	music_busy = _music_busy()
	music_sub = sub
	music_want = music_file != "" and not leaving and (subs.has(sub) or subs.has("*")) and not music_busy
	var fin: float = maxf(0.1, float(m.get("fade_in_s", 4.0)))
	var fout: float = maxf(0.1, float(m.get("fade_out_s", 2.0)))
	music_lvl = move_toward(music_lvl, 1.0 if music_want else 0.0, dt / (fin if music_want else fout))
	if music_want and music_p.stream == null and music_p.is_inside_tree():
		var st: AudioStream = _music_ready()
		if st != null:
			music_p.stream = st
			music_p.play()
	if music_p.stream != null:
		music_p.stream_paused = music_lvl <= 0.0  # back later from where it stopped (the next music room goes on with the tune)
	_duck_t += dt
	var rel: float = maxf(0.05, float(m.get("duck_release_s", 0.6)))
	var att: float = maxf(0.001, float(m.get("duck_attack_s", 0.017)))
	if duck_db < 0.0 and _duck_t > att:
		duck_db = minf(0.0, duck_db + dt * absf(float(m.get("duck_db", -4.0))) / rel)
	var gd: float = clampf(float(m.get("gust_duck", 0.0)), 0.0, 1.0)  # the whiteout swallows the tune: the music gives way as the gust layer swells
	music_p.volume_db = _db(float(m.get("db", -12.0)) + duck_db, music_lvl * _leave_lvl * (1.0 - gd * _gust_lvl))


## The Music autoload has a track of its own (a boss fight) or the conductor plays: the Snow's music stays out of its way.
func _music_busy() -> bool:
	var mus: Node = get_tree().root.get_node_or_null(^"Music") if is_inside_tree() else null
	if mus == null:
		return false
	# R61S begin
	if r61s_director():
		return true  # Run 61 S (N19, GG: "old snow track in playing"): GG's OST director (R60 MUSIC) owns the route's music; Celesta never plays beside ost_18
	# R61S end
	if mus.has_method(&"conductor_playing") and bool(mus.call(&"conductor_playing")):
		return true
	if mus.has_method(&"state"):
		return StringName((mus.call(&"state") as Dictionary).get("cur", &"")) != &""
	return false


# R61S begin
## Run 61 S (N19): the OST director (a child of the Music autoload, made while MUSIC > R60 MUSIC is ON) exists: the route's music is its own.
## A plain defect fix (no row): with R60 MUSIC OFF there is no director and the Snow's music plays exactly as before.
static func r61s_director() -> bool:
	var ml: MainLoop = Engine.get_main_loop()
	var mus: Node = (ml as SceneTree).root.get_node_or_null(^"Music") if ml is SceneTree else null
	return mus != null and mus.get(&"ost") != null
# R61S end


func _step_spots(dt: float) -> void:
	var spots: Array = cfg.get("spots", []) as Array
	if spots.is_empty() or leaving:
		return
	spot_wait -= dt
	if spot_wait > 0.0:
		return
	var id: String = String(spots[_rng.randi() % spots.size()])
	var s: Dictionary = R53Sound.sound(StringName(id))
	var files: Array = s.get("files", []) as Array
	var every: Array = (R53Sound.bank().get("timing", {}) as Dictionary).get("spot_every_s", [8.0, 20.0]) as Array
	spot_wait = _rng.randf_range(float(every[0]), float(every[1]))
	if files.is_empty():
		return
	var f: String = String(files[_rng.randi() % files.size()])
	var st: AudioStream = load(f) as AudioStream if ResourceLoader.exists(f) else null
	spots_played.append(id)
	if spots_played.size() > 100:
		spots_played.pop_front()
	if st == null:
		return
	spot_wait = maxf(spot_wait, st.get_length() + 1.0)  # never two at once
	spot_p.stream = st
	spot_p.pitch_scale = pow(2.0, _rng.randf_range(0.0, float(s.get("pitch_st", 1.0))) / 12.0)
	var vr: float = float(s.get("vol_db", 3.0))
	spot_p.volume_db = float(s.get("db", -22.0)) + _rng.randf_range(-vr, vr) + (linear_to_db(_leave_lvl) if _leave_lvl > 0.001 else SILENT_DB)
	spot_p.play()


## The render's voice log: per game second the most R53 one-shots live, players sounding, pooled SFX players sounding, and the levels set.
func _step_stats(dt: float) -> void:
	var live: int = R53Sound.live_count()
	var pl: int = R53Sound.players_playing()
	var pool: int = 0
	for q: Variant in MoveRunner._sfx_pool:
		if is_instance_valid(q) and (q as AudioStreamPlayer).playing:
			pool += 1
	_sec["live_max"] = maxi(int(_sec.get("live_max", 0)), live)
	_sec["players_max"] = maxi(int(_sec.get("players_max", 0)), pl)
	_sec["sfx_pool_max"] = maxi(int(_sec.get("sfx_pool_max", 0)), pool)
	_sec_t += dt
	if _sec_t >= 1.0:
		_sec_t -= 1.0
		_sec["s"] = stats.size()
		_sec["bed_db"] = snappedf(maxf(bed_a.volume_db, bed_b.volume_db), 0.1)
		_sec["gust_db"] = snappedf(gust_p.volume_db, 0.1)
		_sec["music_db"] = snappedf(music_p.volume_db, 0.1)
		_sec["room"] = room_id
		_sec["sub"] = music_sub
		_sec["busy"] = music_busy
		stats.append(_sec)
		_sec = {}
		if stats.size() > 900:
			stats.pop_front()
