class_name R62Scope
extends RefCounted
## Run 62 lead: where each R62 row acts. EVERY R62 hunk in a shared file asks one of the scope functions below, never a row.
##
## The rows (docs/kickoff/V3_RUN_62.md; the Desire fight and the finale are frozen):
## - no_dialogue(): STORY > R62 NO DIALOGUE, lane T (D1): no line of talk on the route; short on-screen instructions and indicators instead.
## - titles(): WORLD > R62 TITLES, lanes T + D (D2): a big title at every area's first entry.
## - map(): STORY > R62 MAP (STORY is where R59 TITLE / R59 PATH live; the brief's "UI" tab does not exist): the illustrated linear map (M / Esc > MAP), lane M (D3).
## - concise(): STORY > R62 CONCISE (as R62 MAP), lanes F + T (D5): the concise pass over every word a player reads.
## - boss_ends(): SNOW BOSS tab (section BOSSES; no BOSSES tab exists, as R59 FINAL BOSS and R61 NO CHOICE) > R62 BOSS ENDS, lanes B + D (D8):
##   something left where each boss died.
## - dash_key(): FEEL > R62 DASH KEY ONLY (where R61 FEEL lives), lane B: the dash stays on its key (Left Shift / L); a double-tap of a
##   direction no longer dashes.
## - sling(): FEEL > R62 HOOK SLING, lane B: a jump at a hook ring's arrival slings along the line he was pulled on, never straight
##   up off a one-pixel remainder.
## Rows OFF = v3-r61-final exactly, node for node (tests/r62_off_test.gd).

const ROW_NO_DIALOGUE: StringName = &"r62_no_dialogue"
const ROW_TITLES: StringName = &"r62_titles"
const ROW_MAP: StringName = &"r62_map"
const ROW_CONCISE: StringName = &"r62_concise"
const ROW_BOSS_ENDS: StringName = &"r62_boss_ends"
const ROW_DASH_KEY: StringName = &"r62_dash_key"
const ROW_SLING: StringName = &"r62_sling"
const ROWS: Array[StringName] = [ROW_NO_DIALOGUE, ROW_TITLES, ROW_MAP, ROW_CONCISE, ROW_BOSS_ENDS, ROW_DASH_KEY, ROW_SLING]
const UI_TAB: String = "STORY"  ## where R62 MAP and R62 CONCISE live (the tab of R59 TITLE / R59 PATH; no UI tab exists)
const BOSSES_TAB: String = Rimefang.TAB  ## "SNOW BOSS": where R62 BOSS ENDS lives (Rimefang.TAB, section BOSSES; no BOSSES tab exists)
const TABS: Dictionary = {&"r62_no_dialogue": "STORY", &"r62_titles": "WORLD", &"r62_map": UI_TAB, &"r62_concise": UI_TAB,
	&"r62_boss_ends": BOSSES_TAB, &"r62_dash_key": "FEEL", &"r62_sling": "FEEL"}


## The seven rows at setup (Loadout.register_f2, right after R61Scope's: every entry path), never lazily (Run 21 lesson 3). Idempotent: a
## second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_NO_DIALOGUE):
		F2Tunables.add_toggle("STORY", ROW_NO_DIALOGUE, "R62 NO DIALOGUE", "ON (Run 62, lane T, GG 1 Dec: no dialogue, no story): no line of talk on the route; on-screen instructions and indicators instead. OFF: Run 61's lines", F2Tunables.R62_NO_DIALOGUE_DEFAULT)
	if not F2Tunables.has(ROW_TITLES):
		F2Tunables.add_toggle("WORLD", ROW_TITLES, "R62 TITLES", "ON (Run 62, lanes T + D, GG 1 Dec): a big title at every area's first entry. OFF: as in Run 61", F2Tunables.R62_TITLES_DEFAULT)
	if not F2Tunables.has(ROW_MAP):
		F2Tunables.add_toggle(UI_TAB, ROW_MAP, "R62 MAP", "ON (Run 62, lane M, GG 1 Dec): the illustrated linear map (M / Esc > MAP). OFF: no map, as in Run 61", F2Tunables.R62_MAP_DEFAULT)
	if not F2Tunables.has(ROW_CONCISE):
		F2Tunables.add_toggle(UI_TAB, ROW_CONCISE, "R62 CONCISE", "ON (Run 62, lanes F + T, GG 1 Dec): the concise pass (fewer words, one idea a screen). OFF: as in Run 61", F2Tunables.R62_CONCISE_DEFAULT)
	if not F2Tunables.has(ROW_BOSS_ENDS):
		F2Tunables.section_of_tab[BOSSES_TAB] = "BOSSES"
		F2Tunables.add_toggle(BOSSES_TAB, ROW_BOSS_ENDS, "R62 BOSS ENDS", "ON (Run 62, lanes B + D): something left where each route boss died. OFF: as in Run 61", F2Tunables.R62_BOSS_ENDS_DEFAULT)
	if not F2Tunables.has(ROW_DASH_KEY):
		F2Tunables.add_toggle("FEEL", ROW_DASH_KEY, "R62 DASH KEY ONLY", "ON (Run 62, lane B): the dash stays on its key (Left Shift / L); a double-tap of a direction no longer dashes. OFF = today", F2Tunables.R62_DASH_KEY_DEFAULT)
	if not F2Tunables.has(ROW_SLING):
		F2Tunables.add_toggle("FEEL", ROW_SLING, "R62 HOOK SLING", "ON (Run 62, lane B): a jump at a hook ring's arrival slings along the line he was pulled on, never straight up off a one-pixel remainder. OFF = today", F2Tunables.R62_SLING_DEFAULT)


## No dialogue (STORY > R62 NO DIALOGUE).
static func no_dialogue() -> bool:
	return F2Tunables.get_b(ROW_NO_DIALOGUE, F2Tunables.R62_NO_DIALOGUE_DEFAULT)


## Big area titles (WORLD > R62 TITLES).
static func titles() -> bool:
	return F2Tunables.get_b(ROW_TITLES, F2Tunables.R62_TITLES_DEFAULT)


## The map (STORY > R62 MAP).
static func map() -> bool:
	return F2Tunables.get_b(ROW_MAP, F2Tunables.R62_MAP_DEFAULT)


## The concise pass (STORY > R62 CONCISE).
static func concise() -> bool:
	return F2Tunables.get_b(ROW_CONCISE, F2Tunables.R62_CONCISE_DEFAULT)


## The bosses' ends (SNOW BOSS > R62 BOSS ENDS).
static func boss_ends() -> bool:
	return F2Tunables.get_b(ROW_BOSS_ENDS, F2Tunables.R62_BOSS_ENDS_DEFAULT)


## The dash on its key only (FEEL > R62 DASH KEY ONLY).
static func dash_key() -> bool:
	return F2Tunables.get_b(ROW_DASH_KEY, F2Tunables.R62_DASH_KEY_DEFAULT)


## The hook sling (FEEL > R62 HOOK SLING).
static func sling() -> bool:
	return F2Tunables.get_b(ROW_SLING, F2Tunables.R62_SLING_DEFAULT)
