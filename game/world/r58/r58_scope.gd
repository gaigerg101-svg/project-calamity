class_name R58Scope
extends RefCounted
## Run 58 lead: where each R58 row acts. EVERY R58 hunk in a shared file asks one of the scope functions below, never the row itself.
##
## where() is R55Scope's (ONE map of the game, tested per real scene path): 1 = the Snow, 2 = the Wasteland (the Eye's arena and the
## new boss's arena included), 3 = the BEGIN story route, 4 = the finale (the Hall / the Cloister / the Fall / Desire), 0 = anywhere else.
## finale() is R56Scope's (where() == 4), the same answer R57Scope gives.
##
## The rules (the brief's ANSWERS 2-4, docs/goal58/LANE_RULES.md):
## - the finale (4): NO R58 row acts there (Desire, the Hall, the hero: frozen). tests/r58_off_test.gd dumps the Hall with every R58 row ON.
## - tutorial(): lane T's new tutorial scene (its own scene in the yard's story slot). OFF = rooms/story/training.tscn exactly.
## - boss_std(): lane B's standard for the Rot Serpent and Rimefang (bar, entrance, death, feedback). Never Desire.
## - flow(): lane F's retry, skip and card changes.
## - area(id): a later `r58_<id>` row (lane Y's rebuilt area, say `r58_snow`): ON only if that row is registered, ON, and not the finale.
## Rows OFF = v3-r57-final exactly, node for node (tests/r58_off_test.gd): a hunk that adds a node, group, meta or child with its row OFF
## turns that proof red.

const ROW_TUTORIAL: StringName = &"r58_tutorial"
const ROW_BOSS_STD: StringName = &"r58_boss_std"
const ROW_FLOW: StringName = &"r58_flow"
const ROWS: Array[StringName] = [ROW_TUTORIAL, ROW_BOSS_STD, ROW_FLOW]


## WORLD > R58 TUTORIAL, BOSSES (the SNOW BOSS tab) > R58 BOSS STANDARD and FEEL > R58 FLOW, at setup (Loadout.register_f2, right after
## R57Scope's rows: every entry path), never lazily (Run 21 lesson 3). Idempotent: a second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_TUTORIAL):
		F2Tunables.add_toggle("WORLD", ROW_TUTORIAL, "R58 TUTORIAL", "ON (Run 58, GG 30 Nov: the tutorial completely redone, the main track): a new place in the yard's story slot, 12 or more lessons, each ending at a closed gate that opens only when its move has been done; it teaches every move he leaves with. OFF: rooms/story/training.tscn exactly, as in Run 57", F2Tunables.R58_TUTORIAL_DEFAULT)
	if not F2Tunables.has(ROW_BOSS_STD):
		F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
		F2Tunables.add_toggle(Rimefang.TAB, ROW_BOSS_STD, "R58 BOSS STANDARD", "ON (Run 58, GG 30 Nov: polish the boss animations, be critical): the Rot Serpent and Rimefang brought to one standard (the health bar, the entrance, the death, the hit feedback). OFF: both fights exactly as in Run 57", F2Tunables.R58_BOSS_STD_DEFAULT)
	if not F2Tunables.has(ROW_FLOW):
		F2Tunables.add_toggle("FEEL", ROW_FLOW, "R58 FLOW", "ON (Run 58, GG 30 Nov: quality of life, the game flows): the retry, skip and card changes. OFF: the retry, the skips and the cards exactly as in Run 57", F2Tunables.R58_FLOW_DEFAULT)


static func where() -> int:
	return R55Scope.where()


## The finale: the Hall, the Cloister, the Fall, Desire (R56Scope's answer, as R57Scope's). No R58 row acts there.
static func finale() -> bool:
	return R56Scope.finale()


## Lane T: the new tutorial (WORLD > R58 TUTORIAL). Never the finale.
static func tutorial() -> bool:
	return F2Tunables.get_b(ROW_TUTORIAL, F2Tunables.R58_TUTORIAL_DEFAULT) and not finale()


## Lane B: the bosses' standard (BOSSES > R58 BOSS STANDARD). Never the finale (Desire is frozen).
static func boss_std() -> bool:
	return F2Tunables.get_b(ROW_BOSS_STD, F2Tunables.R58_BOSS_STD_DEFAULT) and not finale()


## Lane F: the flow (FEEL > R58 FLOW): the retry, skip and card changes. Never the finale.
static func flow() -> bool:
	return F2Tunables.get_b(ROW_FLOW, F2Tunables.R58_FLOW_DEFAULT) and not finale()


## A later area row `r58_<id>` (lane Y registers it at setup with its own default): true only if it is registered, ON, and not the
## finale. A row that does not exist answers false (no hunk acts on a name nobody registered).
static func area(id: StringName) -> bool:
	var row: StringName = StringName("r58_%s" % String(id))
	if not F2Tunables.has(row):
		return false
	return F2Tunables.get_b(row, bool(F2Tunables.row(row).get("default", false))) and not finale()
