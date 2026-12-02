class_name R61SnowKinds
extends RefCounted
## Run 61 D (GG 1 Dec 08:05, N20: "the enemies arent really threatnening"; WORLD > R61 SNOW, OFF = today exactly): each Snow kind's reach and timing
## changes live in data/enemies_r61/<id>.json ({"data": {...}, "attacks": {<attack>: {...}}}, the R52 overlay's shape) and are laid over the R52
## overlay by one hunk in IchorEnemy.r52_overlay, only with the row ON: R61 > R52 > R45 > base. No file = the kind as today.

static var root: String = "res://data/enemies_r61"  ## a test points it at a fixture folder
static var _extra_has: Dictionary = {}  ## "<sheet base>" -> "<base>_r61.json" or "" (checked once on disk)


## The art: `base` is the kind's sheet path without extension (EnemyArt.r55_base_for); "<base>_r61.json" when the row is ON and the file is
## there (an extra sheet entry {png, cell, anchor, clips} whose clips REPLACE the same names: tools/r61d/kinds61.py writes them), else "".
static func extra_for(base: String) -> String:
	if base == "" or not R61Scope.snow():
		return ""
	if not _extra_has.has(base):
		_extra_has[base] = (base + "_r61.json") if FileAccess.file_exists(base + "_r61.json") and ResourceLoader.exists(base + "_r61.png") else ""
	return String(_extra_has[base])


## The placement: data/snow/enemies.json "_overlay_r61" laid over "_overlay" (SnowEnemies.overlay() returns it only with the row ON):
## "spawns" entries REPLACE the base entry of the same id (restate dx / dy / wake when moving one the base already moved); "add" entries are appended;
## "drop_add": [ids] removes base "add" entries. Keys starting with "_" are notes.
static func merged_overlay(base: Dictionary, r61: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	if r61.is_empty():
		return out
	var sp: Dictionary = (out.get("spawns", {}) as Dictionary).duplicate(true)
	for k: Variant in (r61.get("spawns", {}) as Dictionary).keys():
		if not String(k).begins_with("_"):
			sp[k] = ((r61["spawns"] as Dictionary)[k] as Dictionary).duplicate(true)
	out["spawns"] = sp
	var drop: Array = r61.get("drop_add", []) as Array
	var adds: Array = []
	for a: Variant in (out.get("add", []) as Array):
		if not drop.has(String((a as Dictionary).get("id", ""))):
			adds.append(a)
	for a: Variant in (r61.get("add", []) as Array):
		adds.append((a as Dictionary).duplicate(true))
	out["add"] = adds
	return out


static func over(id: String, ov52: Dictionary) -> Dictionary:
	var p: String = "%s/%s.json" % [root, id]
	if not FileAccess.file_exists(p):
		return ov52
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (v is Dictionary):
		return ov52
	return IchorEnemy.r52_deep_merge(ov52.duplicate(true), v as Dictionary)
