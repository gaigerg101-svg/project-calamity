extends Node
## Run 61 lane S (N6, GG: "when you open game it should take you to start screen and everyything and have music playing"): how long after the title is
## drawn its tune is heard. Run under Godot's Movie Maker (windowed) by tools/r61s/title_probe.py: frame 1 opens the title exactly as init.ps1 /
## the exe do (res://rooms/showcase/title.tscn); the flags and the sliders are the profile's own (fresh, or a COPY of GG's settings placed in this
## run's own user folder by the driver): nothing is forced. The Master bus (what a player hears) and the Music bus are recorded in the same mix;
## the frame the title's first frame was drawn is logged (RenderingServer.frame_post_draw after the title is the current scene).
##   args after "--": --secs=<s> --out=<abs dir>

var keeper: bool = false
var secs: float = 8.0
var out_dir: String = ""
var _f: int = 0
var _title_f: int = -1
var _rec_master: AudioEffectRecord = null
var _rec_music: AudioEffectRecord = null
var _rec_f: int = -1
var _written: bool = false
var _frames: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	if not keeper:
		var k: Node = Node.new()
		k.set_script(load("res://tools/r61s/title_probe.gd"))
		k.set(&"keeper", true)
		k.name = "R61STitleProbe"
		get_tree().root.add_child.call_deferred(k)
		set_physics_process(false)
		return
	_arm()
	RenderingServer.frame_post_draw.connect(_on_drawn)
	get_tree().change_scene_to_file.call_deferred("res://rooms/showcase/title.tscn")


func _arm() -> void:
	for pair: Array in [[&"Master", "master"], [&"Music", "music"]]:
		var i: int = AudioServer.get_bus_index(pair[0])
		if i < 0:
			continue
		var r: AudioEffectRecord = AudioEffectRecord.new()
		AudioServer.add_bus_effect(i, r)
		r.set_recording_active(true)
		if pair[1] == "master":
			_rec_master = r
		else:
			_rec_music = r
	_rec_f = _f


func _on_drawn() -> void:
	if _title_f < 0:
		var cs: Node = get_tree().current_scene
		if cs != null and cs.scene_file_path == "res://rooms/showcase/title.tscn":
			_title_f = _f


func _physics_process(_d: float) -> void:
	if not keeper:
		return
	_f += 1
	if _f % 6 == 0:
		var row: Dictionary = {"f": _f}
		for bn: String in ["Master", "Music", "MusicWorld"]:
			var i: int = AudioServer.get_bus_index(StringName(bn))
			if i >= 0:
				row[bn] = {"peak": snappedf(maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)), 0.1),
					"mute": AudioServer.is_bus_mute(i), "db": snappedf(AudioServer.get_bus_volume_db(i), 0.1)}
		var ost: Variant = Music.get(&"ost")
		row["ost"] = (ost as Object).call(&"state") if ost != null else {}
		_frames.append(row)
	if float(_f) >= secs * 60.0:
		_write()
		get_tree().quit()


func _exit_tree() -> void:
	if keeper and not _written:
		_write()


func _write() -> void:
	_written = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	if _rec_master != null:
		var w: AudioStreamWAV = _rec_master.get_recording()
		if w != null:
			w.save_to_wav(out_dir.path_join("master.wav"))
	if _rec_music != null:
		var w2: AudioStreamWAV = _rec_music.get_recording()
		if w2 != null:
			w2.save_to_wav(out_dir.path_join("music.wav"))
	var rec: Dictionary = {"title_f": _title_f, "rec_f": _rec_f, "frames": _f, "mute_all": GameSettings.mute_all_for_run(), "music_off": GameSettings.music_off_for_run(),
		"master_slider": GameSettings.value(&"master"), "music_slider": GameSettings.value(&"music"), "sfx_slider": GameSettings.value(&"sfx"),
		"r60_music": R60Scope.music(), "meters": _frames}
	var f: FileAccess = FileAccess.open(out_dir.path_join("title.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rec, " "))
		f.close()
