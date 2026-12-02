extends Node
## Run 60 lane S (A2): the MIX proof while the game stays muted. Run under Godot's Movie Maker (tools/r60s/render_mix.py): the walkthrough's own
## driver walks a beat and Godot mixes every sound offline into the movie's audio. THIS PROCESS ONLY unmutes the buses named by --hear=Master,SFX
## (every frame; nothing is written to a config or a save; lead.mute_all / music_off are never touched); every other bus stays as the game set it.
## It logs every AudioStreamPlayer(2D) that STARTS (a scan of the whole tree every 2 ticks), the SoundCues ids by tick, and writes <--out>/voices.json.
##   args after "--": the walkthrough's own (--start --max --dmg --nocap) + --secs=<s> --out=<abs dir> --hear=<bus,bus>

var keeper: bool = false
var secs: float = 120.0
var out_dir: String = ""
var hear: PackedStringArray = PackedStringArray(["Master", "SFX"])
var _f: int = 0
var _was: Dictionary = {}  ## player instance id -> [playing, position]
var _starts: Array[Dictionary] = []  ## {t, stream, bus, kind}
var _live_max: int = 0
var _live_by_stream_max: Dictionary = {}
var _ids: Array[Dictionary] = []
var ship: bool = false  ## --flags=ship: lead.mute_all TRUE, music_off FALSE set IN MEMORY (data/config.json never written); the game's own rule mutes
var _rec: AudioEffectRecord = null  ## the Music bus recorded (this process only): music_stem.wav, to read "music under the effects" from one render
var _rec_bus: int = -1
var _hits: Array[Dictionary] = []  ## {t, victim, kind}: Events.hit_feedback (M8: the hit's sound within 2 ticks)
var _seen_id: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not keeper:
		_launch()
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--hear="):
			hear = a.trim_prefix("--hear=").split(",", false)
		elif a == "--flags=ship":
			ship = true
	Events.hit_feedback.connect(func(victim: Node, _p: Vector2, _d: int, _w: StringName) -> void:
		_hits.append({"t": _f, "victim": victim.get_class() if victim != null else "", "kind": String(victim.get(&"enemy_id")) if victim is IchorEnemy else ""}))


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	var k: Node = Node.new()
	k.set_script(load("res://tools/r60s/render_mix.gd"))
	k.set(&"keeper", true)
	k.name = "MixKeeper"
	get_tree().root.add_child.call_deferred(k)
	if "--flags=ship" in OS.get_cmdline_user_args():
		var lead: Dictionary = CombatConfig.section("lead")  # the loaded copy, by reference: the file is never written
		lead["mute_all"] = true
		lead["music_off"] = false
	F2Tunables.persist = false
	if "--keys" in OS.get_cmdline_user_args():  # the menu tick's proof: no walk; the title, then six real key presses (the keeper sends them)
		F2Tunables.set_value(R60Scope.ROW_SFX, true)
		F2Tunables.set_value(R60Scope.ROW_FRAME, true)
		Showcase.title.call_deferred(get_tree())
		return
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


func _hear() -> void:
	if ship:
		if _f == 2 or _f % 60 == 0:
			GameSettings.apply_all()  # the game's own rule at the shipped flags (F's hunks -> R60Mute); a bus made later is re-applied each second
			GameSettings.apply_mute_all()
		if _rec == null and AudioServer.get_bus_index(&"Music") >= 0:
			_rec_bus = AudioServer.get_bus_index(&"Music")
			_rec = AudioEffectRecord.new()
			AudioServer.add_bus_effect(_rec_bus, _rec)
			_rec.set_recording_active(true)
		return
	for i: int in AudioServer.bus_count:
		var n: String = String(AudioServer.get_bus_name(i))
		var want: bool = not hear.has(n)
		if AudioServer.is_bus_mute(i) != want:
			AudioServer.set_bus_mute(i, want)


func _process(_d: float) -> void:
	_hear()


const KEY_TICKS: Array[int] = [480, 570, 660, 750, 840, 930]  ## --keys: one press every 1.5 s from 8 s (the title's eye intro first)
const KEY_DIRS: Array[Key] = [KEY_DOWN, KEY_DOWN, KEY_UP, KEY_DOWN, KEY_UP, KEY_UP]
var presses: Array[Dictionary] = []  ## {t, key}


func _press(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _physics_process(_d: float) -> void:
	if keeper and "--keys" in OS.get_cmdline_user_args():
		var i: int = KEY_TICKS.find(_f)
		if i >= 0:
			_press(KEY_DIRS[i], true)
			presses.append({"t": _f, "key": "down" if KEY_DIRS[i] == KEY_DOWN else "up"})
		elif KEY_TICKS.find(_f - 4) >= 0:
			_press(KEY_DIRS[KEY_TICKS.find(_f - 4)], false)
	_hear()
	if R60Scope.sfx() and (R60Sfx.host == null or not is_instance_valid(R60Sfx.host)):
		R60Sfx.boot()  # what F's apply_mute_all hunk does at startup (the render sets the row after the autoloads ran)
	_f += 1
	_scan()
	_read_ids()
	if float(_f) >= secs * 60.0:
		_write()
		get_tree().quit()


func _scan() -> void:
	var live: int = 0
	var by_stream: Dictionary = {}
	var seen: Dictionary = {}
	for p: Node in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer2D", true, false):
		var playing: bool = bool(p.get(&"playing"))
		var stream: AudioStream = p.get(&"stream") as AudioStream
		var key: int = p.get_instance_id()
		seen[key] = true
		var pos: float = float(p.call(&"get_playback_position")) if playing else 0.0
		var prev: Array = _was.get(key, [false, 0.0]) as Array
		var path: String = stream.resource_path if stream != null else ""
		var bus: String = String(p.get(&"bus"))
		if playing and (not bool(prev[0]) or pos + 0.001 < float(prev[1])):
			_starts.append({"t": _f, "stream": path, "bus": bus, "kind": p.get_class()})
		_was[key] = [playing, pos]
		if playing:
			live += 1
			by_stream[path] = int(by_stream.get(path, 0)) + 1
	for k: Variant in _was.keys():
		if not seen.has(k):
			_was.erase(k)
	_live_max = maxi(_live_max, live)
	for s: Variant in by_stream:
		_live_by_stream_max[s] = maxi(int(_live_by_stream_max.get(s, 0)), int(by_stream[s]))


func _read_ids() -> void:
	for e: Dictionary in SoundCues.id_log:
		var k: String = "%s@%d" % [String(e.get("id", "")), int(e.get("tick", 0))]
		if not _seen_id.has(k):
			_seen_id[k] = true
			_ids.append({"id": String(e.get("id", "")), "tick": int(e.get("tick", 0)), "files": e.get("files", [])})


var _written: bool = false


## A walk that ends first (a boss fight won, the walk's own quit) still leaves its log.
func _exit_tree() -> void:
	if keeper and not _written:
		_write()


func _write() -> void:
	if out_dir == "" or _written:
		return
	_written = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stem_db: float = 0.0
	if _rec != null:
		var w: AudioStreamWAV = _rec.get_recording()
		_rec.set_recording_active(false)
		if w != null:
			w.save_to_wav(out_dir.path_join("music_stem.wav"))
		stem_db = AudioServer.get_bus_volume_db(_rec_bus) + AudioServer.get_bus_volume_db(0)
	var buses: Array[Dictionary] = []
	for i: int in AudioServer.bus_count:
		buses.append({"name": String(AudioServer.get_bus_name(i)), "db": AudioServer.get_bus_volume_db(i), "mute_in_render": AudioServer.is_bus_mute(i),
			"send": String(AudioServer.get_bus_send(i))})
	var rec: Dictionary = {
		"seconds": snappedf(float(_f) / 60.0, 0.01), "hear": Array(hear), "buses": buses, "starts": _starts, "live_max": _live_max,
		"live_by_stream_max": _live_by_stream_max, "ids": _ids, "dropped": SoundCues.dropped.size(),
		"mute_all": GameSettings.mute_all_for_run(), "music_off": GameSettings.music_off_for_run(), "r60_sfx": R60Scope.sfx(),
		"ship_flags": ship, "presses": presses, "music_gain_db": stem_db, "r60_music": R60Scope.music(), "r60_opening": R60Scope.opening(), "r60_frame": R60Scope.frame(),
		"r60_log": R60Sfx.log, "r60_dropped": R60Sfx.dropped, "hits": _hits,
	}
	var f: FileAccess = FileAccess.open(out_dir.path_join("voices.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rec, " "))
		f.close()
