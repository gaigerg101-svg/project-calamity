class_name CombatConfig
extends RefCounted
## Run 05 lane B: data/config.json, read once. The F2 rows of FEEL / ARCS / SOUND take their default from here, and the code reads the rows
## (so the player's saved F2 value wins). A missing key falls back to the value passed in, so a broken file never stops the game.

const PATH: String = "res://data/config.json"
static var _data: Dictionary = {}
static var _loaded: bool = false


static func load_file() -> void:
	_loaded = true
	_data = {}
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed


static func section(name: String) -> Dictionary:
	if not _loaded:
		load_file()
	var s: Variant = _data.get(name, {})
	return s if s is Dictionary else {}


static func get_f(sec: String, key: String, fallback: float) -> float:
	return float(section(sec).get(key, fallback))


static func get_i(sec: String, key: String, fallback: int) -> int:
	return int(section(sec).get(key, fallback))


static func get_b(sec: String, key: String, fallback: bool) -> bool:
	return bool(section(sec).get(key, fallback))
