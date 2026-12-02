class_name R59Paths
extends RefCounted
## Run 59 lane H (N19, GG 30 Nov: "the desire is a secret boss"): the rule that opens a door after the last fight at Cairnspire, read from
## data/story/paths.json (the story decision is GG's and his partner's: it is data, never code). Asked only with BOSSES > R59 FINAL BOSS ON
## (the arena itself is reached only then, or by JUMP TO). The default: the Hall's door shows after the final boss on any path, as a side door.

const PATH: String = "res://data/story/paths.json"
const LEANS: Array[String] = ["sparing", "killing", "mixed"]

static var data_override: Dictionary = {}  ## tests: a rule set instead of the file
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if not data_override.is_empty():
		return data_override
	if _data.is_empty() and FileAccess.file_exists(PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = v as Dictionary if v is Dictionary else {}
	return _data


static func door(id: String) -> Dictionary:
	return (data().get("doors", {}) as Dictionary).get(id, {}) as Dictionary


## True when door `id` shows: its "opens" rule ("after_final_boss" needs the fight at Cairnspire ended, "always", "never") and his lean in its "paths".
## An unknown door or rule shows nothing (a typo in the file never opens the Hall by accident).
static func open(id: String, final_done: bool, lean: String) -> bool:
	var d: Dictionary = door(id)
	if d.is_empty():
		return false
	var rule: String = String(d.get("opens", "never"))
	var ok: bool = (rule == "always") or (rule == "after_final_boss" and final_done)
	if not ok:
		return false
	var paths: Array = d.get("paths", LEANS) as Array
	return paths.has(lean)


## "side" (a side door off the corridor; the route's own end stays the far edge) or "" (no mark).
static func mark(id: String) -> String:
	return String(door(id).get("mark", ""))


static func hook(id: String) -> StringName:
	return StringName(String(door(id).get("hook", "")))


## His lean so far (sparing / killing / mixed): lane F's GameState record when it exists (asked by name, so this file parses before F merges),
## else the one result this lane knows (the fight at Cairnspire: killed = killing, spared = sparing), else mixed.
static func lean() -> String:
	var gs: Node = Engine.get_main_loop().root.get_node_or_null(^"GameState") if Engine.get_main_loop() is SceneTree else null
	if gs != null and gs.has_method(&"path_lean"):
		var v: Variant = gs.call(&"path_lean")
		var s: String = String(v).to_lower()
		if LEANS.has(s):
			return s
	if R59Route.result == &"killed":
		return "killing"
	if R59Route.result == &"spared":
		return "sparing"
	return "mixed"


static func reset_for_test() -> void:
	data_override = {}
	_data = {}
