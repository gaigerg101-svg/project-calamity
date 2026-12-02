class_name R58Ridge
extends RefCounted
## Run 58 lane Y: THE SNOW RIDGE's bands rebuilt (row WORLD > R58 RIDGE, `r58_ridge`; docs/goal58/RIDGE_PLAN.md v2, ROW A): new far and mid
## pictures for the live ridge (data/snow/ridge_r38.json: 17 chunks, 10,560 px; today's sky dissolve and near band kept) and the aurora's
## sky with a SOFT dithered lower edge (game/world/r58/ridge/r58_aurora.gdshader; SnowAurora.lit_at() untouched: the Rime Wisp is seen
## exactly where it was). No layout, collision, platform, enemy or route changes.
## Acts only with the row ON AND R38 SNOW WHOLE ON (the live ridge), never in the finale (R58Scope.area). OFF, or WHOLE OFF = today exactly.

const ROW: StringName = &"r58_ridge"
const DEFAULT_ON: bool = F2Tunables.R58_RIDGE_DEFAULT  # Run 58 lead: the default lives with the other R58 rows (tools/r58/flip.py writes it and MIGRATIONS[21])
const TODAY_JSON: String = "res://art/arenas/snow/ridge/layers_r41.json"
const NEW_JSON: String = "res://art/arenas/ridge58/layers.json"
const AURORA_SHADER_PATH: String = "res://game/world/r58/ridge/r58_aurora.gdshader"
## Run 58 Y (the lead 14:10): the Snow-to-Wasteland join's sister row WORLD > R58 JOIN (`r58_join`, OFF = today): its far band (a dithered
## striped block where the picture ended, a see-through rib) replaced by the ridge's new far.
const JOIN_ROW: StringName = &"r58_join"
const JOIN_TODAY_JSON: String = "res://art/arenas/snow/join/layers.json"
const JOIN_NEW_JSON: String = "res://art/arenas/join58/layers.json"


## WORLD > R58 RIDGE at setup (Loadout.register_f2, never lazily: Run 21 lesson 3). Idempotent.
static func register_f2() -> void:
	if not F2Tunables.has(JOIN_ROW):
		F2Tunables.add_toggle("WORLD", JOIN_ROW, "R58 JOIN", "Run 58 Y (the audit's row 3, the lead 14:10): the Snow-to-Wasteland join's far band replaced by the ridge's new far (today's ended in a dithered striped block and carried a see-through rib). OFF: the join exactly as in Run 57", false)
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("WORLD", ROW, "R58 RIDGE", "Run 58 Y (the audit's weakest area, GG 30 Nov: 'find areas that are weak and inconsistent and start them from scratch'): the Snow Ridge's far and mid painted new (moonlit ridgelines, a warm horizon glow and far beacon fires: a second light temperature; pale moonlit snowfields behind both walk lines) and the aurora with a soft lower edge. Layout, collision and enemies unchanged. Needs R38 SNOW WHOLE ON. OFF: the ridge exactly as in Run 57", DEFAULT_ON)


static func on() -> bool:
	return R58Scope.area(&"ridge") and SnowRoom.whole_on()


static func join_on() -> bool:
	return R58Scope.area(&"join")


## The band json the ridge reads: the new one with the row ON (only when the room asks for today's ridge json).
static func layers_json(path: String) -> String:
	if path == TODAY_JSON and on() and FileAccess.file_exists(NEW_JSON):
		return NEW_JSON
	if path == JOIN_TODAY_JSON and join_on() and FileAccess.file_exists(JOIN_NEW_JSON):
		return JOIN_NEW_JSON
	return path


## The aurora sky's shader for a scene: the soft-edged variant on the ridge with the row ON, else `base` (today's).
static func aurora_shader(scene_id: String, base: Shader) -> Shader:
	if scene_id == "ridge" and on() and ResourceLoader.exists(AURORA_SHADER_PATH):
		return load(AURORA_SHADER_PATH) as Shader
	return base
