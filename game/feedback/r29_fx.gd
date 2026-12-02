class_name R29Fx
extends RefCounted
## Run 29 lane F: the pixelfx pass (F2 FX > R29 PIXELFX, ON). The Forest's hand-written effects, the crunch, the empty-handed kit, the
## dash and the parried shot use the pixelfx sheets picked by eye on proofs/fx_pick/ rows F01-F24 (data/fx_picks.json; baked by
## tools/r29/f_fx_build.py into data/fx_catalog_r29f.json, recoloured to each scene's ramp). OFF: Run 28's looks exactly.

const TAB: String = "FX"
const ROW: StringName = &"r29_pixelfx"
const USE_PATH: String = "res://data/fx_r29f_use.json"  ## which sheets ship (the lead's critic, 14:15): the crunch map and the sheets that are off

static var _use: Dictionary = {}


static func use() -> Dictionary:
	if _use.is_empty():
		_use = JSON.parse_string(FileAccess.get_file_as_string(USE_PATH)) as Dictionary
	return _use


## False for a sheet the data turned off.
static func ships(id: StringName) -> bool:
	return not (use().get("off", []) as Array).has(String(id))


static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, ROW, "R29 PIXELFX", "ON (Run 29): the Forest's enemies and the Sapheart, the crunch (light / heavy / kill), the punch and kicks, the dash (ground dust + wind streak, no dithered after-images) and a parried shot use pixelfx sheets picked by eye (data/fx_picks.json rows F01-F24). OFF: Run 28's looks", true)


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


## `new_id` when the pass is ON, else `old_id`.
static func pick(old_id: StringName, new_id: StringName) -> StringName:
	return new_id if on() else old_id


## The crunch spark for a blow of `kind` (ON), else `fallback`.
static func crunch_spark(kind: String, fallback: StringName) -> StringName:
	if not on():
		return fallback
	var id: StringName = StringName(String((use().get("crunch", {}) as Dictionary).get(kind, String(fallback))))
	return id if ships(id) else fallback


## Spawn a pass sheet (only when ON). Returns the sprite or null.
## `over_boss`: the boss's own moments (its kill, its spare) draw in front of its body (z 0); everything else sits behind the hero (z -1,
## FxSpawner.BEHIND_HERO), which put the kill's leaves behind the heart's drawing (the strip: they never showed).
static func spawn(tree: SceneTree, id: StringName, at: Vector2, facing: int = 1, over_boss: bool = false) -> AnimatedSprite2D:
	if not on() or tree == null or not ships(id):
		return null
	var s: AnimatedSprite2D = FxSpawner.spawn_in(tree, id, at, facing, 0.0)
	if s != null and over_boss:
		s.z_index = 0
	return s
