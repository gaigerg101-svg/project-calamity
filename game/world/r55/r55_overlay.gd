class_name R55Overlay
extends RefCounted
## Run 55 lead: ONE R55 room hook. R53Overlay.apply (called once at the end of _ready in SnowRoom, WastelandRoom, ForestRoom and the forest
## boss's arena) ends by calling R55Overlay.apply(room, area, id), beside R54's call (NOT inside R54Overlay.apply: it returns early when R54
## FIXES is off). In this order:
## - lane N: this room's entries of data/enemies/r55/placements.json -> R55Spawn.apply, only while R55Scope.new_enemies();
## - lane D: data/world_r55/<area>/<id>.json -> R55World.apply, only while R55Scope.world_art().
## Rows OFF = nothing is read, nothing is added: Run 54 exactly.
## area: "snow" | "wasteland" | "forest" | "deep" | "sapheart"; id: the room's own id.
##
## placements.json (lane N owns it): {"<area>/<id>": [{"kind": "<enemy id>", "x": 0, "y": 0, ...}, ...]}. A room gets an entry only after the
## lead's look and a real-damage balance run of that room ON beside OFF (ANSWERS 7); until then lane N points placements_path at a test file.

static var placements_path: String = "res://data/enemies/r55/placements.json"  ## tests point this at res://tests/fixtures/ or user://tests/
static var log: Array[String] = []  ## tests: "spawn:<area>/<id>" / "world:<area>/<id>" per hook called


static func placements(area: String, id: String) -> Array:
	if not FileAccess.file_exists(placements_path):
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(placements_path))
	if not (v is Dictionary):
		return []
	var e: Variant = (v as Dictionary).get("%s/%s" % [area, id], [])
	return e as Array if e is Array else []


static func apply(room: Node2D, area: String, id: String) -> void:
	if room == null:
		return
	if R55Scope.new_enemies():
		R55Spawn.apply(room, area, id, placements(area, id))
		log.append("spawn:%s/%s" % [area, id])
	if R55Scope.world_art():
		R55World.apply(room, area, id, R53Overlay.read("world_r55", area, id))
		log.append("world:%s/%s" % [area, id])
