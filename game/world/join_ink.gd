class_name JoinInk
extends RefCounted
## Run 52 W (docs/goal52/ROOM_AUDIT.md J-01..J-05; F2 WORLD > R52 SNOW ROOMS and R52 FOREST ROOMS): the ink a room join closes with, measured per tick.
## Run 51: every join that has one is StoryInk.close(tree, 40, done, 30) = 70 ticks (1.17 s) of iris, plus the next room's load while it is black; and three of the
## BEGIN route's joins (the Forest -> the Deep Forest, the Deep Forest -> the Sapheart, the Sapheart -> the climb out) have NO ink: a hard cut, the last frame held
## 430-540 ms while the next room builds, and the next room's first frame drawn before its grade and parallax are set (a one-tick flash).
## RESEARCH.md s.3 (the room-to-room bar): a fade out in 8-10 ticks, in 8-12 ticks, the whole join under 0.4 s.
## With the row ON for the place the scene being LEFT is in (rooms/snow/** -> R52 SNOW ROOMS; rooms/forest/** and the Sapheart's arena -> R52 FOREST ROOMS):
##   StoryInk.close(tree, 40, .., 30) closes in CLOSE_F and opens in OPEN_F ticks (StoryInk.close reads pair());
##   cut_to_ink(tree, path) (ForestRoute._go's hook) is a join with an ink where Run 51 cut, and warms the next scene on a thread while the iris closes (the load is under the ink, not after it).
## OFF (the Forest rows' showcase default): Run 51's 40 / 30 and its cuts, exactly.

const CLOSE_F: int = 10
const OPEN_F: int = 12
const OLD_CLOSE_F: int = 40
const OLD_OPEN_F: int = 30
const FOREST_PREFIXES: Array[String] = ["res://rooms/forest/", "res://rooms/boss/forest_boss", "res://rooms/forest/cairnspire_card"]
const SNOW_PREFIX: String = "res://rooms/snow/"
const WASTELAND_PREFIXES: Array[String] = ["res://rooms/wasteland/", "res://rooms/boss/wasteland_eye"]  ## the route's last stretch (Rib Gate -> the Wasteland -> the Warden's Eye -> the card) rides the Snow row: the same pace from the Snow to the Hall's gate
const CLIMB_OUT: String = "res://rooms/forest/join_hall"

static var log: Array[String] = []  ## tests: "ink snow 12/12", "cut forest" ...
static var _kept: Dictionary[String, Resource] = {}
static var _asked: Dictionary[String, bool] = {}


## "snow" | "forest" | "": which place the scene being left is in.
static func area_of(scene: Node) -> String:
	if scene == null:
		return ""
	var p: String = scene.scene_file_path
	if p.begins_with(SNOW_PREFIX):
		return "snow"
	for wp: String in WASTELAND_PREFIXES:
		if p.begins_with(wp):
			return "snow"
	if p.begins_with(CLIMB_OUT) and SnowPass.on():
		return "snow"  # the climb out with the Snow on the route ends in the Snow's first room: that join (and the warm-up before it) belongs to R52 SNOW ROOMS
	for pre: String in FOREST_PREFIXES:
		if p.begins_with(pre):
			return "forest"
	return ""


static func row_on(area: String) -> bool:
	match area:
		"snow":
			return F2Tunables.get_b(F2Tunables.R52_SNOW_ROOMS, F2Tunables.R52_SNOW_ROOMS_DEFAULT)
		"forest":
			return F2Tunables.get_b(F2Tunables.R52_FOREST_ROOMS, F2Tunables.R52_FOREST_ROOMS_DEFAULT)
	return false


## The (close, open) ticks of a join ink leaving `scene`: Run 51's 40 / 30 unless its place's row is ON.
static func pair(scene: Node) -> Vector2i:
	if row_on(area_of(scene)):
		return Vector2i(CLOSE_F, OPEN_F)
	return Vector2i(OLD_CLOSE_F, OLD_OPEN_F)


## True when a join leaving `tree.current_scene` takes the short ink (the row for that place is ON).
static func short_on(tree: SceneTree) -> bool:
	return tree != null and row_on(area_of(tree.current_scene))


## Ask the loader for `path` on a thread, now: the room it names is decoded while the hero is still in this one (or while the iris closes). Idempotent.
## It also asks for what the room's own _ready would load on the main thread inside the join's black: its painted bands / far layers and its first two screens (`deps`).
static func warm(path: String) -> void:
	if path == "" or _asked.has(path) or not ResourceLoader.exists(path):
		return
	_request(path, "PackedScene")
	for d: String in deps(path):
		_request(d, "")


static func _request(path: String, type: String) -> void:
	if path == "" or _asked.has(path) or not ResourceLoader.exists(path):
		return
	_asked[path] = true
	if DisplayServer.get_name() == "headless":
		return  # Run 36 P0: no threaded texture loads under the headless dummy renderer (it races); the tests read asked()
	ResourceLoader.load_threaded_request(path, type, true)


## What a Forest or Snow room loads in its own _ready: the layout's far layers / painted bands (the big PNGs: `load(path)` per band on the main thread was the join's stall) and its first two screens.
static func deps(scene_path: String) -> Array[String]:
	var out: Array[String] = []
	var base: String = scene_path.get_file().get_basename()
	var json: String = ""
	if scene_path.begins_with("res://rooms/forest/") or scene_path.begins_with("res://rooms/wasteland/"):  # the Wasteland's layout has the same shape (chunks, layers)
		json = "%s%s.json" % [scene_path.get_base_dir() + "/", base]
	elif scene_path.begins_with(SNOW_PREFIX) and not scene_path.contains("/boss"):
		json = SnowRoom.data_for("res://data/snow/%s.json" % base)
	if json == "" or not FileAccess.file_exists(json):
		return out
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(json))
	if not (v is Dictionary):
		return out
	var d: Dictionary = v as Dictionary
	var chunks: Array = d.get("chunks", []) as Array
	for k: int in mini(2, chunks.size()):
		out.append(String((chunks[k] as Dictionary).get("path", "")))
	for lv: Variant in (d.get("layers", []) as Array):  # the Forest: resident strips
		out.append(String((lv as Dictionary).get("path", "")))
	for bv: Variant in (d.get("bands", []) as Array):  # the Snow: painted bands, each a layers.json of PNGs
		var jp: String = String((bv as Dictionary).get("json", ""))
		if jp == "" or not FileAccess.file_exists(jp):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
		var layers: Array = []
		if parsed is Array:
			layers = parsed as Array
		elif parsed is Dictionary:
			layers = (parsed as Dictionary).get("layers", []) as Array
		for lv: Variant in layers:
			out.append(String((lv as Dictionary).get("path", "")))
	return out


## True once `warm(path)` asked for it (tests).
static func asked(path: String) -> bool:
	return _asked.has(path)


## Take the warmed scenes out of the loader (kept by reference until `forget`), so the scene change finds them cached.
static func collect() -> void:
	for p: String in _asked.keys():
		if _kept.has(p):
			continue
		if DisplayServer.get_name() == "headless":
			continue
		var st: int = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_kept[p] = ResourceLoader.load_threaded_get(p)


static func forget() -> void:
	_kept.clear()
	_asked.clear()


## ForestRoute._go's hook: a scene change that has NO ink running (a Run 51 cut) leaving a Forest or Snow place whose row is ON closes a short ink first, the scene changes
## under it, and the next scene is warmed on a thread while it closes. False = not ours (row OFF, an ink is already up, or the place is neither): the plain change.
static func cut_to_ink(tree: SceneTree, path: String) -> bool:
	if tree == null or not short_on(tree) or StoryInk.up() or path == "":
		return false
	log.append("cut->ink %s %s" % [area_of(tree.current_scene), path.get_file()])
	warm(path)
	StoryInk.close(tree, CLOSE_F, func() -> void:
		collect()
		tree.change_scene_to_file.call_deferred(path), OPEN_F)
	return true
