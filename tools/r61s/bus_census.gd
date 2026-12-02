extends Node
## Run 61 lane S (N19: "old snow track in playing in area instead of just the new one"): WHO SOUNDS ON THE MUSIC BUSES, per place.
## Run under Godot's Movie Maker (windowed; Movie Maker crashes headless in 4.7.2) by tools/r61s/bus_census.py. It JUMPS TO each beat of
## --beats (or the title), holds there --each seconds with god mode (the hero stands: no bot), and every 0.5 s writes a census line:
##   * every AudioStreamPlayer / 2D / 3D in the tree that is playing: its node path, bus, stream file, volume_db (a tune or a bed is named
##     by its file: that is how the old player is found), and
##   * each bus's peak meter (Master, Music, MusicWorld, SFX: AudioServer.get_bus_peak_volume_*_db).
## Two AudioEffectRecord stems in this process only: the Music bus (everything that reaches it, MusicWorld included) and the MusicWorld
## bus (the OST director's area / boss voices). The driver subtracts them: what is left on Music is music that is NOT the director's bed.
## Flags: --flags=ship sets lead.mute_all TRUE, lead.music_off FALSE in memory (this process only) and the game's own mute rule decides
## what is heard (as render_seam does). data/config.json and every save are never written.
##   args after "--": --beats=a,b,c --each=<s> --out=<abs dir> [--flags=ship] [--f2.<row>=on|off ...]

var keeper: bool = false
var beats: PackedStringArray = PackedStringArray()
var each_s: float = 25.0
var out_dir: String = ""
var ship: bool = false
var _f: int = 0
var _beat_i: int = -1
var _beat_f: int = 0
var _rec_m: AudioEffectRecord = null
var _rec_w: AudioEffectRecord = null
var _census: Array[Dictionary] = []
var _marks: Array[Dictionary] = []  ## {beat, t}: where each beat began in the stems (seconds)
var _written: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beats="):
			beats = a.trim_prefix("--beats=").split(",", false)
		elif a.begins_with("--each="):
			each_s = float(a.trim_prefix("--each="))
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a == "--flags=ship":
			ship = true
	if not keeper:
		_launch()
		return


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	if ship:
		var lead: Dictionary = CombatConfig.section("lead")  # the loaded config (by reference): data/config.json is never written
		lead["mute_all"] = true
		lead["music_off"] = false
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():  # --f2.<row>=on|off (a row as the lead would set it)
		if a.begins_with("--f2.") and "=" in a:
			var kv: PackedStringArray = a.trim_prefix("--f2.").split("=", true, 1)
			F2Tunables.set_value(StringName(kv[0]), kv[1] in ["on", "true", "1"])
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	Story.headless_on = true
	for act: StringName in InputMap.get_actions():  # a real pad's drift must not walk the hero (Run 59): drop the in-memory pad bindings
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	var k: Node = Node.new()
	k.set_script(load("res://tools/r61s/bus_census.gd"))
	k.set(&"keeper", true)
	k.name = "R61SCensus"
	get_tree().root.add_child.call_deferred(k)


func _next_beat() -> void:
	_beat_i += 1
	_beat_f = 0
	if _beat_i >= beats.size():
		_write()
		get_tree().quit()
		return
	var b: String = beats[_beat_i]
	_marks.append({"beat": b, "t": snappedf(float(_f) / 60.0, 0.01)})
	if b == "title":
		Showcase.title(get_tree())
	else:
		JumpTo.go(get_tree(), b)


func _hear() -> void:
	if ship and (_f == 2 or _f % 60 == 0):
		GameSettings.apply_all()  # the game's own rule with the shipped flags (MusicWorld is made later: re-applied each second)
		GameSettings.apply_mute_all()
		R60Mute.apply()
	if _rec_m == null:
		var m: int = AudioServer.get_bus_index(&"Music")
		if m >= 0:
			_rec_m = AudioEffectRecord.new()
			_rec_m.resource_name = "R61SMusicStem"
			AudioServer.add_bus_effect(m, _rec_m)
			_rec_m.set_recording_active(true)
	if _rec_w == null:
		var w: int = AudioServer.get_bus_index(&"MusicWorld")
		if w >= 0 and _f > 0:
			_rec_w = AudioEffectRecord.new()
			_rec_w.resource_name = "R61SWorldStem"
			AudioServer.add_bus_effect(w, _rec_w)
			_rec_w.set_recording_active(true)
			_marks.append({"beat": "_world_rec_start", "t": snappedf(float(_f) / 60.0, 0.01)})


func _physics_process(_d: float) -> void:
	if not keeper:
		return
	_hear()
	_f += 1
	_beat_f += 1
	if _beat_i < 0 and _f >= 30:
		_next_beat()
		return
	if _beat_i >= 0 and float(_beat_f) >= each_s * 60.0:
		_next_beat()
		return
	if _f % 30 == 0:
		_take_census()


func _take_census() -> void:
	var players: Array = []
	for n: Node in get_tree().root.find_children("*", "", true, false):
		var bus: String = ""
		var st: AudioStream = null
		var vol: float = 0.0
		var playing: bool = false
		if n is AudioStreamPlayer:
			var p: AudioStreamPlayer = n as AudioStreamPlayer
			bus = String(p.bus)
			st = p.stream
			vol = p.volume_db
			playing = p.playing and not p.stream_paused
		elif n is AudioStreamPlayer2D:
			var p2: AudioStreamPlayer2D = n as AudioStreamPlayer2D
			bus = String(p2.bus)
			st = p2.stream
			vol = p2.volume_db
			playing = p2.playing and not p2.stream_paused
		else:
			continue
		if not playing or st == null:
			continue
		var path: String = st.resource_path
		if path == "" and st.has_meta(&"src"):
			path = String(st.get_meta(&"src"))
		var length: float = st.get_length()
		if bus in ["Music", "MusicWorld"] or length > 8.0 or vol > -60.0 and length > 3.0:
			players.append({"node": String(n.get_path()), "bus": bus, "file": path.get_file() if path != "" else "(%s %.1fs)" % [st.get_class(), length],
				"db": snappedf(vol, 0.1), "len": snappedf(length, 0.1)})
	var meters: Dictionary = {}
	for bn: String in ["Master", "Music", "MusicWorld", "SFX"]:
		var i: int = AudioServer.get_bus_index(StringName(bn))
		if i >= 0:
			meters[bn] = snappedf(maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)), 0.1)
	var cs: Node = get_tree().current_scene
	var ost: Variant = Music.get(&"ost")
	var zone: String = String((ost as Object).call(&"state").get("zone", "")) if ost != null else "(no director)"
	var amb: String = ""
	if R53Ambience.current != null and is_instance_valid(R53Ambience.current):
		var a: R53Ambience = R53Ambience.current
		amb = "%s/%s music_want=%s busy=%s lvl=%.2f file=%s" % [a.area, a.room_id, a.music_want, a.music_busy, a.music_lvl, a.music_file.get_file()]
	var silenced: Variant = Music.get(&"r61s_silenced")  # Run 61 S: the old game-made music sounds the route skipped (absent before the fix)
	_census.append({"t": snappedf(float(_f) / 60.0, 0.01), "beat": beats[_beat_i] if _beat_i >= 0 and _beat_i < beats.size() else "", "scene": cs.scene_file_path if cs != null else "",
		"zone": zone, "r53": amb, "meters": meters, "players": players, "silenced": (silenced as Array).duplicate() if silenced is Array else []})


func _exit_tree() -> void:
	if keeper and not _written:
		_write()


func _write() -> void:
	_written = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	if _rec_m != null:
		var w: AudioStreamWAV = _rec_m.get_recording()
		_rec_m.set_recording_active(false)
		if w != null:
			w.save_to_wav(out_dir.path_join("music_stem.wav"))
	if _rec_w != null:
		var w2: AudioStreamWAV = _rec_w.get_recording()
		_rec_w.set_recording_active(false)
		if w2 != null:
			w2.save_to_wav(out_dir.path_join("world_stem.wav"))
	var buses: Array = []
	for i: int in AudioServer.bus_count:
		buses.append({"name": String(AudioServer.get_bus_name(i)), "db": AudioServer.get_bus_volume_db(i), "mute": AudioServer.is_bus_mute(i),
			"send": String(AudioServer.get_bus_send(i))})
	var rec: Dictionary = {"seconds": snappedf(float(_f) / 60.0, 0.01), "ship_flags": ship, "mute_all": GameSettings.mute_all_for_run(),
		"music_off": GameSettings.music_off_for_run(), "r60_music": R60Scope.music(), "r60_sfx": R60Scope.sfx(), "buses": buses, "marks": _marks,
		"census": _census}
	var f: FileAccess = FileAccess.open(out_dir.path_join("census.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rec, " "))
		f.close()
