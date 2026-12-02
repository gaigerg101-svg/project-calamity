extends Node
## Run 53 lane A: the SOUND proof while the game stays muted (the forge spike, 26 Nov). Run under Godot's Movie Maker (tools/r53a/render_walk.py:
## --write-movie <dir>/out.avi --fixed-fps 60): the walkthrough's own driver walks a beat (--start=snow_s1 ...) and Godot mixes every sound
## offline into the movie's audio. The project's buses are muted (data/config.json lead.mute_all / music_off): THIS PROCESS ONLY unmutes them
## every frame (AudioServer.set_bus_mute(i, false)); nothing is written to a config or a save, lead.mute_all is never touched.
## After --secs=<s> of game time it writes <--out>/voices.json (R53Ambience.stats per second, the R53 plays, the footsteps by id) and quits.
##   args after "--": the walkthrough's own (--start --max --dmg --nocap) + --secs=<s> --out=<abs dir>

var keeper: bool = false  ## the copy on the root that outlives every scene change (the launcher scene itself is freed by the first JUMP TO)
var secs: float = 60.0
var out_dir: String = ""
var _f: int = 0
var _foot: Dictionary = {}  ## sound id -> plays (footsteps from SoundCues.id_log, the new sounds from R53Sound.log)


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


func _launch() -> void:
	set_process(false)
	set_physics_process(false)
	var k: Node = Node.new()
	k.set_script(load("res://tools/r53a/render_walk.gd"))
	k.set(&"keeper", true)
	k.name = "RenderKeeper"
	get_tree().root.add_child.call_deferred(k)
	F2Tunables.persist = false
	SnowPass.register_f2()  # as tools/r52w/walk_audit.gd: the Snow beat's rows registered before the walk's own setup
	LockTrunk.register_f2()
	var d: Node = Node.new()
	d.set_script(load("res://tools/bots/walkthrough.gd"))
	d.set(&"driver", true)
	d.name = "Walkthrough"
	get_tree().root.add_child.call_deferred(d)


func _unmute() -> void:
	for i: int in AudioServer.bus_count:
		if AudioServer.is_bus_mute(i):
			AudioServer.set_bus_mute(i, false)


func _process(_d: float) -> void:
	_unmute()


func _physics_process(_d: float) -> void:
	_unmute()
	_f += 1
	_count_steps()
	if float(_f) >= secs * 60.0:
		_write()
		get_tree().quit()


var _seen_ticks: Dictionary = {}


## Footsteps by id: SoundCues.id_log (stone, the locked id) and R53Sound.log (the new surfaces), each play counted once by its tick.
func _count_steps() -> void:
	for e: Dictionary in SoundCues.id_log:
		var id: String = String(e.get("id", ""))
		if not id.begins_with("foot_"):
			continue
		var k: String = "%s@%d" % [id, int(e.get("tick", 0))]
		if not _seen_ticks.has(k):
			_seen_ticks[k] = true
			_foot[id] = int(_foot.get(id, 0)) + 1
	for e: Dictionary in R53Sound.log:
		var id: String = String(e.get("id", ""))
		var k: String = "r53:%s@%d" % [id, int(e.get("tick", 0))]
		if not _seen_ticks.has(k):
			_seen_ticks[k] = true
			_foot[id] = int(_foot.get(id, 0)) + 1


func _write() -> void:
	if out_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var live_max: int = 0
	var pool_max: int = 0
	for s: Dictionary in R53Ambience.stats:
		live_max = maxi(live_max, int(s.get("live_max", 0)))
		pool_max = maxi(pool_max, int(s.get("sfx_pool_max", 0)))
	var amb: R53Ambience = R53Ambience.current
	var rec: Dictionary = {
		"seconds": snappedf(float(_f) / 60.0, 0.01), "row_audio": F2Tunables.r53_row(F2Tunables.R53_AUDIO), "scope_audio": R53Scope.audio(),
		"plays_by_id": _foot, "r53_dropped": R53Sound.dropped.size(), "r53_live_max": live_max, "sfx_pool_max": pool_max,
		"spots": amb.spots_played if amb != null else [], "ambience_log": R53Ambience.log, "hits": R53Sound.hit_log.size(),
		"per_second": R53Ambience.stats,
	}
	var f: FileAccess = FileAccess.open(out_dir.path_join("voices.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rec, " "))
		f.close()
