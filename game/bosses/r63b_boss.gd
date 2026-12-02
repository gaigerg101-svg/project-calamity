class_name R63BBoss
extends RefCounted
## Run 63 lane B (GG 1 Dec ~22:00: "srepant is too easy you can just wlak through tail ... rimfang is too easy ... killing bosses need to be more
## satiisfying"): BOSSES > R63 FOREST + SNOW BOSS (`r63_boss_fs`, registered OFF by the lead's helper, on the SNOW BOSS tab). Every R63B hunk asks
## `on()` (which asks `R63Scope.boss_fs()`), never the row.
## The numbers are data: `data/bosses/r63_bosses.json` (serpent / rimefang / kill_beat). OFF = today node for node.

const ROW: StringName = &"r63_boss_fs"
const DATA: String = "res://data/bosses/r63_bosses.json"
static var force: int = -1  ## tests and readers: 1 = ON, 0 = OFF, -1 = the row
static var _d: Dictionary = {}


static func on() -> bool:
	if force >= 0:
		return force == 1
	return R63Scope.boss_fs()


## The serpent's half of the row (data serpent.on): the row is shared by two bosses, so one can ship while the other is read again.
static func serpent_on() -> bool:
	if serpent_force >= 0:
		return on() and serpent_force == 1
	return on() and bool(part("serpent").get("on", true))


static var serpent_force: int = -1  ## tests and the serpent's stage: 1 / 0 pins the serpent's half, -1 reads data serpent.on


static func cfg() -> Dictionary:
	if _d.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_d = parsed if parsed is Dictionary else {}
	return _d


static func part(key: String) -> Dictionary:
	return cfg().get(key, {}) as Dictionary
