class_name R60Sfx
extends RefCounted
## Run 60 lane S (SOUND > R60 SFX, R60Scope.sfx()): the NEW effect events (data/audio/r60_sfx.json, docs/goal60/SFX_LIST.md). A thin player:
##   * R60Sfx.play(&"<event>") is the one call other lanes put in their files (one line, marked # R60S). With the row OFF it returns false at once:
##     no node is made, nothing is logged, nothing plays (OFF = Run 59 exactly).
##   * an event with `files` plays one of its 3 takes (round robin, never the same twice in a row), pitch in its range, volume +/- vary_db, on the SFX bus
##     (GG's Effects slider), from this file's own small pool; an event with `reuse` plays an EXISTING SoundCues id through SoundCues.play_id unchanged
##     (its own files, pitch and voice gate: a locked sound is never louder or more frequent than where GG approved it).
##   * the gate (CLAUDE.md sound rule): at most `voices` (<= 2) of one event sounding, `gap_ms` between two starts, at most `max_live` of this layer at once.
##   * the events that hang on EXISTING signals are wired by R60SfxHost (game/audio/r60/r60_sfx_host.gd), which boot() adds to the root while the row is ON.

const DATA_PATH: String = "res://data/audio/r60_sfx.json"
const BUS: StringName = &"SFX"
const VOICE_CAP: int = 2
const LOG_MAX: int = 300

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _voices: Dictionary = {}  ## event -> Array of end ticks of its voices sounding
static var _last: Dictionary = {}  ## event -> tick of its last start
static var _cursor: Dictionary = {}  ## event -> index of the take played last
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# R63S begin
## Run 63 S (the lead 05:00: an object static read as null mid-run in a no-god walk): the RNG through this getter, made again if ever null.
static func _rngx() -> RandomNumberGenerator:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
	return _rng
# R63S end
static var _pool: Array = []  ## AudioStreamPlayer (untyped: a freed root leaves freed players here)
static var _streams: Dictionary = {}  ## path -> AudioStream
static var clock_override: int = -1  ## tests: the tick instead of the physics frame count
static var data_override: Dictionary = {}  ## tests: a table instead of the file
static var log: Array[Dictionary] = []  ## {id, file, reuse, db, pitch, tick} every play that went out (tests, the renders' voice log)
static var dropped: Array[Dictionary] = []  ## {id, tick, why} plays the gate refused
static var host: Node = null  ## the R60SfxHost on the root (boot)


static func on() -> bool:
	return R60Scope.sfx()


static func data() -> Dictionary:
	if not data_override.is_empty():
		return data_override
	if not _loaded:
		_loaded = true
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func event(id: StringName) -> Dictionary:
	return ((data().get("events", {}) as Dictionary).get(String(id), {})) as Dictionary


static func has_event(id: StringName) -> bool:
	return not event(id).is_empty()


static func now() -> int:
	return clock_override if clock_override >= 0 else Engine.get_physics_frames()


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Plays `id` when the row is ON and the gate lets it. `semitones` shifts the pitch (the lamps climb), `extra_db` adds gain. True when it went out.
static func play(id: StringName, semitones: float = 0.0, extra_db: float = 0.0) -> bool:
	if not on():
		return false
	var e: Dictionary = event(id)
	if e.is_empty():
		return false
	# R63S begin
	if R63Sfx.replaces(id):
		return false  # Run 63 S (SOUND > R63 SFX): GG's el63 take answers this moment (the Headmaster's kneel = his stagger): never two
	# R63S end
	# R61S begin
	extra_db += R61Sfx.r60_gain(id)  # Run 61 S (GG 13:36 "polish"; SOUND > R61 SFX): the yard's own events lifted so the opening is not the quietest part
	# R61S end
	return play_e(id, e, semitones, extra_db)


## Run 61 S: one event's dictionary played through this layer's pool and gate (R61Sfx's table uses it; the caller asks its own row first).
static func play_e(id: StringName, e: Dictionary, semitones: float = 0.0, extra_db: float = 0.0) -> bool:
	boot()
	if not _gate(id, e):
		return false
	var t: int = now()
	var db: float = float(e.get("db", 0.0)) + extra_db
	if e.has("reuse"):
		var rid: StringName = StringName(String(e["reuse"]))
		var tree: SceneTree = _tree()
		SoundCues.play_id(tree, rid, db)
		_book(id, float(e.get("len_s", 0.15)))
		_log({"id": String(id), "file": "", "reuse": String(rid), "db": db, "pitch": 1.0, "tick": t})
		return true
	var files: Array = e.get("files", []) as Array
	if files.is_empty():
		return false
	var i: int = _next_take(id, files.size())
	var path: String = String(files[i])
	var stream: AudioStream = _stream(path)
	var pr: Array = e.get("pitch", [1.0, 1.0]) as Array
	var pitch: float = _rngx().randf_range(float(pr[0]), float(pr[1])) * pow(2.0, semitones / 12.0)
	var vary: float = float(e.get("vary_db", 0.0))
	db += _rngx().randf_range(-vary, vary)
	var fdb: Array = e.get("files_db", []) as Array  # Run 61 S: a gain per take (GG's ElevenLabs takes are levelled in the table, never re-written)
	if i < fdb.size():
		db += float(fdb[i])
	var length_s: float = stream.get_length() / maxf(pitch, 0.01) if stream != null else 0.5
	_book(id, length_s)
	_log({"id": String(id), "file": path, "reuse": "", "db": db, "pitch": pitch, "tick": t})
	var p: AudioStreamPlayer = _player()
	if p != null and stream != null:
		p.stream = stream
		p.volume_db = db
		p.pitch_scale = pitch
		# R61S begin
		if p.is_inside_tree():
			p.play()
		elif not p.tree_entered.is_connected(p.play):
			p.tree_entered.connect(p.play, CONNECT_ONE_SHOT)  # Run 61 S (lead, from O): the host is still being added (a JUMP TO's first frame): play when it is in, never an ERROR line
		# R61S end
	return true


## The gate: gap since the event's last start, voices of the event sounding, the layer's live sounds. Books nothing (see _book).
static func _gate(id: StringName, e: Dictionary) -> bool:
	var t: int = now()
	var gap_f: int = ceili(float(int(e.get("gap_ms", 300))) * 60.0 / 1000.0)
	var live: Array = []
	for end_v: Variant in (_voices.get(id, []) as Array):
		if int(end_v) > t:
			live.append(end_v)
	_voices[id] = live
	var why: String = ""
	if _last.has(id) and t - int(_last[id]) < gap_f:
		why = "gap"
	elif live.size() >= mini(int(e.get("voices", VOICE_CAP)), VOICE_CAP):
		why = "voices"
	elif live_count() >= int(data().get("max_live", 4)):
		why = "max_live"
	if why != "":
		dropped.append({"id": String(id), "tick": t, "why": why})
		if dropped.size() > LOG_MAX:
			dropped.pop_front()
		return false
	return true


static func _book(id: StringName, length_s: float) -> void:
	var t: int = now()
	var live: Array = _voices.get(id, []) as Array
	live.append(t + maxi(1, ceili(length_s * 60.0)))
	_voices[id] = live
	_last[id] = t


## How many of this layer's sounds are sounding now (by the gate's books; a headless test plays nothing, the books still count).
static func live_count() -> int:
	var t: int = now()
	var n: int = 0
	for k: Variant in _voices:
		for end_v: Variant in (_voices[k] as Array):
			if int(end_v) > t:
				n += 1
	return n


## Voices of `id` sounding now (the test reads it).
static func voices_of(id: StringName) -> int:
	var t: int = now()
	var n: int = 0
	for end_v: Variant in (_voices.get(id, []) as Array):
		if int(end_v) > t:
			n += 1
	return n


static func _next_take(id: StringName, n: int) -> int:
	if n <= 1:
		return 0
	var last: int = int(_cursor.get(id, -1))
	var i: int = _rngx().randi_range(0, n - 1)
	if i == last:
		i = (i + 1 + _rngx().randi_range(0, n - 2)) % n
	_cursor[id] = i
	return i


static func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[path] as AudioStream


static func _player() -> AudioStreamPlayer:
	for p_v: Variant in _pool:
		if is_instance_valid(p_v) and not (p_v as AudioStreamPlayer).playing:
			return p_v as AudioStreamPlayer
	_pool = _pool.filter(func(p_v: Variant) -> bool: return is_instance_valid(p_v))
	if _pool.size() >= 6 or host == null or not is_instance_valid(host):
		return null
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = "R60Sfx%d" % _pool.size()
	p.bus = BUS
	p.process_mode = Node.PROCESS_MODE_ALWAYS  # the menus' sounds play while the tree is paused
	host.add_child(p)
	_pool.append(p)
	return p


static func _log(rec: Dictionary) -> void:
	log.append(rec)
	if log.size() > LOG_MAX:
		log.pop_front()


## Adds the host (signals, the hero's health, the mute pair's watch on new buses) to the root once, only while R60 SFX or R60 MUSIC is ON (with
## only the music row ON the host plays nothing: every play asks on(); it re-applies the mute pair when a bus is made, so a late Blips bus is muted).
## Safe to call often.
static func boot() -> void:
	if not (on() or R60Mute.active()):
		return
	if host != null and is_instance_valid(host):
		return
	var tree: SceneTree = _tree()
	if tree == null or tree.root == null:
		return
	var h: Node = (load("res://game/audio/r60/r60_sfx_host.gd") as GDScript).new() as Node
	h.name = "R60SfxHost"
	host = h
	tree.root.add_child.call_deferred(h)


static func reset_for_test() -> void:
	_voices.clear()
	_last.clear()
	_cursor.clear()
	log.clear()
	dropped.clear()
	clock_override = -1
	data_override = {}
