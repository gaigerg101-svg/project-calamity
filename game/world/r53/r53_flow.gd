class_name R53Flow
extends RefCounted
## Run 53 lane F (owner; the lead wrote the stub): the flow fixes of docs/goal53/FLOW_AUDIT.md as DATA OVERLAYS, one file a room:
## data/flow_r53/<area>/<id>.json (id = the layout's own id: trail, falls, ridge, mountain, join). Only where R53 FLOW acts (R53Scope.flow()):
## rows OFF = nothing is read, every item comes back as it was (Run 52 exactly). Keys:
##   "spawns": {<layout spawn id>: {kind, dx, dy, wake, off}}   a spawn moved, re-kinded, woken later or switched off (after SnowEnemies' overlay)
##   "add":    [{k, x, y (world px), id, ...}]                    new items (a lantern, a spawn ...) in the chunk under (x, y)
##   "checkpoints": [{id, x, y}]                                  checkpoints passed like the layout's own (a death returns him there)
## Never the hero, Desire, a locked number; every entry says why (FLOW_AUDIT id).

static var override: Dictionary = {}  ## tests: "<area>/<id>" -> an overlay instead of the file
static var _cache: Dictionary = {}
static var log: Array[String] = []  ## tests / probes: what was changed


static func reset_for_test() -> void:
	override = {}
	_cache = {}
	log.clear()
	clip_fps_override = {}


static func _read(area: String, id: String) -> Dictionary:
	var key: String = "%s/%s" % [area, id]
	if override.has(key):
		return override[key] as Dictionary
	if not _cache.has(key):
		_cache[key] = R53Overlay.read("flow_r53", area, id)
	return _cache[key] as Dictionary


## The overlay of this Snow room, {} when R53 FLOW does not act here.
static func of_room(room: SnowRoom) -> Dictionary:
	if room == null or not R53Scope.flow():
		return {}
	return _read("snow", String(room.rd.get("id", "")))


## R53Overlay.apply, at the end of SnowRoom._ready (only when R53 FLOW acts): the extra checkpoints.
static func apply(room: Node2D, area: String, id: String, overlay: Dictionary) -> void:
	if room is SnowRoom:
		var sr: SnowRoom = room as SnowRoom
		for v: Variant in (overlay.get("checkpoints", []) as Array):
			var c: Dictionary = v as Dictionary
			sr._cp_list.append({"id": String(c.get("id", "")), "x": float(c.get("x", 0.0)), "y": float(c.get("y", 0.0))})
			log.append("checkpoint %s/%s %s" % [area, id, String(c.get("id", ""))])


## SnowItems.make (one R53 hunk): a layout spawn as the overlay places it; any other item, or no overlay, comes back as it was.
static func placed(it: Dictionary, room: SnowRoom) -> Dictionary:
	if it.is_empty() or String(it.get("k", "")) != "spawn":
		return it
	var ov: Dictionary = of_room(room)
	if ov.is_empty():
		return it
	var ch: Dictionary = (ov.get("spawns", {}) as Dictionary).get(String(it.get("id", "")), {}) as Dictionary
	if ch.is_empty():
		return it
	if bool(ch.get("off", false)):
		log.append("off %s" % String(it.get("id", "")))
		return {}
	var out: Dictionary = it.duplicate()
	out["x"] = float(it.get("x", 0.0)) + float(ch.get("dx", 0.0))
	out["y"] = float(it.get("y", 0.0)) + float(ch.get("dy", 0.0))
	if ch.has("wake"):
		out["wake"] = float(ch["wake"])
	if ch.has("kind"):
		out["kind"] = String(ch["kind"])
	log.append("spawn %s -> %s" % [String(it.get("id", "")), String(out.get("kind", ""))])
	return out


## SnowChunk._ready (one R53 hunk): the overlay's new items standing in this chunk (x in [x0, x0 + width)), in chunk-local px.
static func added(chunk: Node2D, room: SnowRoom, width: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ov: Dictionary = of_room(room)
	if ov.is_empty():
		return out
	for v: Variant in (ov.get("add", []) as Array):
		var a: Dictionary = (v as Dictionary).duplicate()
		var x: float = float(a.get("x", 0.0))
		if x < chunk.position.x or x >= chunk.position.x + width:
			continue
		a["x"] = x - chunk.position.x
		a["y"] = float(a.get("y", 0.0)) - chunk.position.y
		a.erase("why")
		out.append(a)
		log.append("add %s %s" % [String(a.get("k", "")), String(a.get("id", ""))])
	return out


## Leftover 6 (Run 52 NEXT 1): a Wasteland enemy loop's fps while R53 FLOW acts (data/flow_r53/wasteland/clip_fps.json); `fps` (the sheet's own)
## otherwise. Called from one R53 hunk in EnemyArt.frame_at: an id not in the file costs one Dictionary lookup.
const CLIP_FPS_PATH: String = "res://data/flow_r53/wasteland/clip_fps.json"
static var clip_fps_override: Dictionary = {}  ## tests
static var _clip_fps: Dictionary = {}
static var _clip_fps_loaded: bool = false


static func clip_fps(enemy_id: StringName, clip: StringName, fps: int) -> int:
	var table: Dictionary = clip_fps_override
	if table.is_empty():
		if not _clip_fps_loaded:
			_clip_fps_loaded = true
			if FileAccess.file_exists(CLIP_FPS_PATH):
				var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(CLIP_FPS_PATH))
				_clip_fps = v as Dictionary if v is Dictionary else {}
		table = _clip_fps
	var row: Variant = table.get(String(enemy_id))
	if not (row is Dictionary) or not (row as Dictionary).has(String(clip)) or not R53Scope.flow():
		return fps
	return maxi(1, int((row as Dictionary)[String(clip)]))
