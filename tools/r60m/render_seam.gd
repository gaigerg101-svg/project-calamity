extends Node
## Run 60 lane M (M4): a seam clip with GG's OST heard. Run under Godot's Movie Maker by tools/r60m/render_seam.py (windowed: Movie Maker crashes
## headless in 4.7.2, S found). Pattern from lane S's tools/r60s/render_mix.gd: a keeper node + the walkthrough's own driver. THIS PROCESS ONLY
## unmutes the buses in --hear (default Master,SFX,Music,MusicWorld) every frame; data/config.json and every save are never written.
## The Music bus also gets an AudioEffectRecord (this process only): <out>/music_stem.wav is the music alone (pre-fader: the report adds the
## bus's dB), so the mix table reads music and the whole mix from ONE render. At --secs it writes <out>/music.json (the director's
## walk_report: every track switch and zone, its frame cost, the bus levels) and quits.
##   args after "--": the walkthrough's own (--start --max --dmg --nocap --f2.*) + --secs=<s> --out=<abs dir> --hear=<bus,bus>

var keeper: bool = false
var secs: float = 60.0
var out_dir: String = ""
var hear: PackedStringArray = PackedStringArray(["Master", "SFX", "Music", "MusicWorld"])
var _f: int = 0
var ship: bool = false  ## --flags=ship: the flags the lead ships (lead.mute_all TRUE, lead.music_off FALSE) set IN MEMORY in this process only, and no bus
## is forced: the game's own mute rule (GameSettings / R60Mute) decides what is heard, exactly as on GG's machine after the flip
var _rec: AudioEffectRecord = null
var _rec_bus: int = -1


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


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	if "--flags=ship" in OS.get_cmdline_user_args():
		var lead: Dictionary = CombatConfig.section("lead")  # the loaded config (by reference): data/config.json is never written
		lead["mute_all"] = true
		lead["music_off"] = false
	var k: Node = Node.new()
	k.set_script(load("res://tools/r60m/render_seam.gd"))
	k.set(&"keeper", true)
	k.name = "SeamKeeper"
	get_tree().root.add_child.call_deferred(k)
	F2Tunables.persist = false
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


func _hear() -> void:
	if ship:
		if _f == 2 or _f % 60 == 0:
			GameSettings.apply_all()  # the game's own rule with the shipped flags (a bus made later, MusicWorld, is re-applied each second)
			GameSettings.apply_mute_all()
			R60Mute.apply()  # lane S's pair (by bus name); nothing when its active() is false
		_ensure_rec()
		return
	for i: int in AudioServer.bus_count:
		var n: String = String(AudioServer.get_bus_name(i))
		var want: bool = not hear.has(n)
		if AudioServer.is_bus_mute(i) != want:
			AudioServer.set_bus_mute(i, want)
	_ensure_rec()


func _ensure_rec() -> void:
	if _rec == null:
		_rec_bus = AudioServer.get_bus_index(&"Music")
		if _rec_bus >= 0:
			_rec = AudioEffectRecord.new()
			_rec.resource_name = "R60MStem"
			AudioServer.add_bus_effect(_rec_bus, _rec)
			_rec.set_recording_active(true)


func _process(_d: float) -> void:
	_hear()


func _physics_process(_d: float) -> void:
	_hear()
	_f += 1
	if float(_f) >= secs * 60.0:
		_write()
		get_tree().quit()


func _exit_tree() -> void:
	if keeper and not _written:
		_write()  # the walk quit first (it stops at the Hall's gate): the clip's numbers are still written


var _written: bool = false


func _write() -> void:
	_written = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stem_db: float = 0.0
	if _rec != null:
		var w: AudioStreamWAV = _rec.get_recording()
		_rec.set_recording_active(false)
		if w != null:
			w.save_to_wav(out_dir.path_join("music_stem.wav"))
		stem_db = AudioServer.get_bus_volume_db(_rec_bus)
	var buses: Array = []
	for i: int in AudioServer.bus_count:
		buses.append({"name": String(AudioServer.get_bus_name(i)), "db": AudioServer.get_bus_volume_db(i), "mute_in_render": AudioServer.is_bus_mute(i),
			"send": String(AudioServer.get_bus_send(i))})
	var ost: Variant = Music.get(&"ost")
	var rep: Dictionary = (ost as Object).call(&"walk_report") as Dictionary if ost != null else {}
	var rec: Dictionary = {"seconds": snappedf(float(_f) / 60.0, 0.01), "hear": Array(hear), "buses": buses, "music_bus_db": stem_db,
		"music_slider": GameSettings.value(&"music"), "sfx_slider": GameSettings.value(&"sfx"), "master_slider": GameSettings.value(&"master"),
		"mute_all": GameSettings.mute_all_for_run(), "music_off": GameSettings.music_off_for_run(), "ship_flags": ship,
		"bus_mutes": buses.map(func(b: Dictionary) -> String: return "%s=%s" % [b["name"], "muted" if b["mute_in_render"] else "on"]), "r60_music": R60Scope.music(), "r60_sfx": R60Scope.sfx(),
		"ost": rep}
	var f: FileAccess = FileAccess.open(out_dir.path_join("music.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rec, " "))
		f.close()
