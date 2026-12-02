class_name PlaytestLog
extends Node
## Run 35 lane U, item 7 (brief: "Every session writes user://playtest/<date_time>.json ... this is how the next runs learn from real people"). One file per session, written as it goes (every
## 30 s, on each death or stuck spot, and when the window closes), so a crash or a quit loses nothing:
##   {"version": 1, "started": "2026-11-19T12:03:11", "build": "...", "weapon": "ferrum", "beats": [{"id", "minutes"}], "deaths": [{"t", "room", "beat", "x", "y", "killer"}],
##    "stills": [{"t", "seconds", "room", "beat", "x", "y"}], "end": {"t", "room", "beat", "x", "y"}, "play_seconds": 123.4}
## "t" is play time in seconds (the unpaused physics ticks / 60). A beat is the room, and inside the Forest and the Deep the JUMP TO beat the hero's x is in (data/test/jumps.json). A "still" is
## the hero standing within 6 px for more than 10 s with his input free (not a cutscene, not a menu). The killer is the last thing that hit him (Events.hit_landed) or "hazard".
## Esc > SAVE LOG copies the file to the Desktop (save_to_desktop); tools/playtest_report.py turns any number of these into one table. Live play only: tests, headless runs and tapes write
## nothing unless a test points `dir` at user://tests/ (rule: every saved file gets a `static var <x>_path` the tests redirect).

const VERSION: int = 1
const STILL_TICKS: int = 600  ## 10 s
const STILL_PX: float = 6.0
const SAVE_EVERY: int = 1800  ## 30 s
const TICKS_PER_S: float = 60.0

static var dir: String = "user://playtest/"
static var instance: PlaytestLog = null
static var force: bool = false  ## tests: write even without a window

var path: String = ""
var data: Dictionary = {}
var play_ticks: int = 0
var beat: String = ""
var beat_since: int = 0
var beat_ticks: Dictionary = {}  ## beat id -> unpaused ticks spent
var anchor: Vector2 = Vector2.INF
var still_ticks: int = 0
var still_logged: bool = false
var last_killer: String = ""
var _since_save: int = 0
var _dirty: bool = false
var _last_where: Dictionary = {}  ## the place as of the last second he was in play (a quit tears the room down before the last save)


static func live() -> bool:
	return force or (DisplayServer.get_name() != "headless" and GameSettings.live())


## The one log of this run (made on first call in live play, under the root so it outlives rooms).
static func ensure(tree: SceneTree) -> PlaytestLog:
	if not live() or tree == null:
		return null
	if instance != null and is_instance_valid(instance):
		return instance
	var log: PlaytestLog = PlaytestLog.new()
	log.name = "PlaytestLog"
	log.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(log)
	instance = log
	return log


static func available() -> bool:
	return live() and instance != null and is_instance_valid(instance) and instance.path != ""


## Esc > SAVE LOG: the latest file copied to the Desktop. Returns the destination ("" = nothing to save).
static func save_to_desktop() -> String:
	if not available():
		return ""
	instance.save()
	var desk: String = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if desk == "":
		return ""
	var dest: String = desk.path_join("calamity_playtest_%s" % instance.path.get_file())
	var err: Error = DirAccess.copy_absolute(ProjectSettings.globalize_path(instance.path), dest)
	return dest if err == OK else ""


static func reset_for_test() -> void:
	if instance != null and is_instance_valid(instance):
		instance.free()
	instance = null


func _ready() -> void:
	_start()
	Events.hero_died.connect(_on_died)
	Events.hit_landed.connect(_on_hit)
	Events.hero_hazard.connect(_on_hazard)
	get_tree().root.close_requested.connect(finish)


func _start() -> void:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%04d-%02d-%02d_%02d-%02d-%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"], dt["second"]]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	path = dir.path_join("%s.json" % stamp)
	data = {"version": VERSION, "started": Time.get_datetime_string_from_system(), "build": _build(), "weapon": String(Loadout.weapon), "beats": [], "deaths": [], "stills": [], "end": {}, "play_seconds": 0.0}
	save()


static func _build() -> String:
	var v: Variant = ProjectSettings.get_setting("application/config/version", "")
	return String(v) if v != null else ""


func _exit_tree() -> void:
	finish()
	if instance == self:
		instance = null


## The room and beat the hero is in now: the scene's name; in the Forest / Deep the JUMP TO beat his x is in.
func where() -> Dictionary:
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var scene: Node = get_tree().current_scene
	var room: String = scene.scene_file_path.get_file().get_basename() if scene != null and scene.scene_file_path != "" else (scene.name if scene != null else "")
	var x: float = hero.global_position.x if hero != null else 0.0
	var y: float = hero.global_position.y if hero != null else 0.0
	return {"room": room, "beat": beat_at(room, x), "x": roundi(x), "y": roundi(y)}


## The beat id for a room and x: the last forest / deep beat of JUMP TO whose x is not past the hero (data/test/jumps.json), else the room's own name.
static func beat_at(room: String, x: float) -> String:
	if not (room.begins_with("forest") or room.begins_with("deep") or room.contains("forest")):
		return room
	var kind: String = "deep" if room.contains("deep") else "forest"
	var best: String = room
	var best_x: float = -1.0
	for b: Variant in (JumpTo.data().get("beats", []) as Array):
		var bd: Dictionary = b as Dictionary
		if String(bd.get("kind", "")) != kind:
			continue
		var bx: float = float(bd.get("x", 0.0))
		if bx <= x and bx > best_x:
			best_x = bx
			best = String(bd.get("id", room))
	return best


func _physics_process(_d: float) -> void:
	if get_tree().paused:
		return
	var hero: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	var locked: bool = hero == null or hero.input == null or hero.input.is_locked()
	step(hero.global_position if hero != null else Vector2.INF, locked)


## One unpaused physics tick: the clock, the beat, the stuck timer. `locked` = his input is taken (a cutscene, a held unlock): that never counts as standing still.
func step(pos: Vector2, locked: bool) -> void:
	play_ticks += 1
	_since_save += 1
	if play_ticks % 60 == 1 and get_tree() != null and get_tree().current_scene != null:
		var w: Dictionary = where()
		_last_where = w
		if String(w["beat"]) != beat:
			note_beat(String(w["beat"]))
	beat_ticks[beat] = int(beat_ticks.get(beat, 0)) + 1
	if locked or pos == Vector2.INF or anchor == Vector2.INF or pos.distance_to(anchor) > STILL_PX:
		anchor = pos
		still_ticks = 0
		still_logged = false
	else:
		still_ticks += 1
		if still_ticks > STILL_TICKS and not still_logged:
			still_logged = true
			var w2: Dictionary = where()
			(data["stills"] as Array).append({"t": snappedf(float(play_ticks) / TICKS_PER_S, 0.1), "seconds": snappedf(float(still_ticks) / TICKS_PER_S, 0.1), "room": w2["room"], "beat": w2["beat"], "x": w2["x"], "y": w2["y"]})
			_dirty = true
	if _dirty or _since_save >= SAVE_EVERY:
		save()


func note_beat(id: String) -> void:
	beat = id
	beat_since = play_ticks


func _on_hit(attacker: Node, victim: Node, _pos: Vector2, _damage: int) -> void:
	if victim is Hero and attacker != null and is_instance_valid(attacker):
		last_killer = _killer_name(attacker)


func _on_hazard(_pos: Vector2, _damage: int) -> void:
	last_killer = "hazard"


static func _killer_name(n: Node) -> String:
	var s: Script = n.get_script() as Script
	var gname: String = String(s.get_global_name()) if s != null else ""
	return gname if gname != "" else String(n.name)


func _on_died(pos: Vector2) -> void:
	record_death(pos)


func record_death(pos: Vector2) -> void:
	var w: Dictionary = where()
	(data["deaths"] as Array).append({"t": snappedf(float(play_ticks) / TICKS_PER_S, 0.1), "room": w["room"], "beat": w["beat"], "x": roundi(pos.x), "y": roundi(pos.y), "killer": last_killer if last_killer != "" else "unknown"})
	last_killer = ""
	_dirty = true
	save()


## The file as it is now: minutes per beat, the end place, the weapon.
func snapshot() -> Dictionary:
	var beats: Array = []
	for id: Variant in beat_ticks:
		beats.append({"id": String(id), "minutes": snappedf(float(int(beat_ticks[id])) / TICKS_PER_S / 60.0, 0.01)})
	data["beats"] = beats
	data["weapon"] = String(Loadout.weapon)
	data["play_seconds"] = snappedf(float(play_ticks) / TICKS_PER_S, 0.1)
	if not _last_where.is_empty():
		var w: Dictionary = _last_where
		data["end"] = {"t": data["play_seconds"], "room": w["room"], "beat": w["beat"], "x": w["x"], "y": w["y"]}
	return data


func save() -> void:
	if path == "":
		return
	_dirty = false
	_since_save = 0
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(snapshot(), "\t"))
	f.close()


func finish() -> void:
	save()
