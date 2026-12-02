class_name R59Scope
extends RefCounted
## Run 59 lead: where each R59 row acts. EVERY R59 hunk in a shared file asks one of the scope functions below, never a row.
##
## where() is R55Scope's (ONE map of the game, tested per real scene path): 1 = the Snow, 2 = the Wasteland, 3 = the BEGIN story route,
## 4 = the finale (the Hall / the Cloister / the Fall / Desire), 0 = anywhere else. finale() is R58Scope's (= R56Scope's: where() == 4).
##
## The rules (docs/goal59/LANE_RULES.md; the Desire fight and the finale are frozen):
## - tutorial(): WORLD > R59 TUTORIAL PASS, lanes T and Y: the tutorial's fixes, its rooms' look and Seren's animations. OFF = Run 58's yard
##   exactly. Never the finale.
## - fades(): FEEL > R59 FADES, lane F: the fade helper on restarts, deaths and scene changes. Never the finale.
## - talk_key(): STORY > R59 TALK KEY, lane F: the key that advances dialogue (Space no longer does). Everywhere.
## - title(): STORY > R59 TITLE (no UI tab exists; STORY is the closest existing tab), lane F: the front end opens like the real game (the
##   lab button stays). Everywhere.
## - path(): STORY > R59 PATH, lane F: Tab shows the path and the ending. Everywhere.
## - final_boss(): SNOW BOSS tab (section BOSSES) > R59 FINAL BOSS, lane H: the last fight at Cairnspire. OFF = the route ends in the Hall
##   exactly as today. Never the finale (Desire stays a separate, frozen fight).
## Rows OFF = v3-r58-final exactly, node for node (tests/r59_off_test.gd): a hunk that adds a node, group, meta or child with its row OFF
## turns that proof red.

const ROW_TUTORIAL: StringName = &"r59_tutorial"
const ROW_FADES: StringName = &"r59_fades"
const ROW_TALK_KEY: StringName = &"r59_talk_key"
const ROW_TITLE: StringName = &"r59_title"
const ROW_PATH: StringName = &"r59_path"
const ROW_FINAL_BOSS: StringName = &"r59_final_boss"
const ROWS: Array[StringName] = [ROW_TUTORIAL, ROW_FADES, ROW_TALK_KEY, ROW_TITLE, ROW_PATH, ROW_FINAL_BOSS]
const UI_TAB: String = "STORY"  ## where R59 TITLE and R59 PATH live (the brief's "UI" tab does not exist)


## The six rows at setup (Loadout.register_f2, right after R58Scope's: every entry path), never lazily (Run 21 lesson 3). Idempotent: a
## second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_TUTORIAL):
		F2Tunables.add_toggle("WORLD", ROW_TUTORIAL, "R59 TUTORIAL PASS", "ON (Run 59, GG 30 Nov 18:20: the tutorial was buggy, ugly, unresponsive and too long): lanes T and Y's pass on Run 58's yard (fewer repeats, fixes, the rooms' look, Seren's animations). OFF: Run 58's yard exactly", F2Tunables.R59_TUTORIAL_DEFAULT)
	if not F2Tunables.has(ROW_FADES):
		F2Tunables.add_toggle("FEEL", ROW_FADES, "R59 FADES", "ON (Run 59): a short fade on restarts, deaths and scene changes. OFF: the cuts exactly as in Run 58", F2Tunables.R59_FADES_DEFAULT)
	if not F2Tunables.has(ROW_TALK_KEY):
		F2Tunables.add_toggle("STORY", ROW_TALK_KEY, "R59 TALK KEY", "ON (Run 59, GG 30 Nov: Space must not advance dialogue): dialogue advances on its own key. OFF: as in Run 58", F2Tunables.R59_TALK_KEY_DEFAULT)
	if not F2Tunables.has(ROW_TITLE):
		F2Tunables.add_toggle(UI_TAB, ROW_TITLE, "R59 TITLE", "ON (Run 59, GG 30 Nov: it opens like the real game; the lab button stays): the new front end. OFF: the title as in Run 58", F2Tunables.R59_TITLE_DEFAULT)
	if not F2Tunables.has(ROW_PATH):
		F2Tunables.add_toggle(UI_TAB, ROW_PATH, "R59 PATH", "ON (Run 59, GG 30 Nov: Tab shows the path and the ending): the path page in Tab. OFF: Tab as in Run 58", F2Tunables.R59_PATH_DEFAULT)
	if not F2Tunables.has(ROW_FINAL_BOSS):
		F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
		F2Tunables.add_toggle(Rimefang.TAB, ROW_FINAL_BOSS, "R59 FINAL BOSS", "ON (Run 59, GG 30 Nov: Desire is a secret boss; a new final boss at Cairnspire): the last fight at Cairnspire (rooms/boss/cairnspire_r59.tscn). OFF: the route ends in the Hall exactly as today", F2Tunables.R59_FINAL_BOSS_DEFAULT)


static func where() -> int:
	return R55Scope.where()


## The finale: the Hall, the Cloister, the Fall, Desire (R58Scope's answer). tutorial(), fades() and final_boss() never act there.
static func finale() -> bool:
	return R58Scope.finale()


## Lanes T and Y: the tutorial pass (WORLD > R59 TUTORIAL PASS). Never the finale.
static func tutorial() -> bool:
	return F2Tunables.get_b(ROW_TUTORIAL, F2Tunables.R59_TUTORIAL_DEFAULT) and not finale()


## Lane F: the fades (FEEL > R59 FADES). Never the finale.
static func fades() -> bool:
	return F2Tunables.get_b(ROW_FADES, F2Tunables.R59_FADES_DEFAULT) and not finale()


## Lane F: the talk key (STORY > R59 TALK KEY). Everywhere.
static func talk_key() -> bool:
	return F2Tunables.get_b(ROW_TALK_KEY, F2Tunables.R59_TALK_KEY_DEFAULT)


## Lane F: the front end (STORY > R59 TITLE). Everywhere.
static func title() -> bool:
	return F2Tunables.get_b(ROW_TITLE, F2Tunables.R59_TITLE_DEFAULT)


## Lane F: the path page in Tab (STORY > R59 PATH). Everywhere.
static func path() -> bool:
	return F2Tunables.get_b(ROW_PATH, F2Tunables.R59_PATH_DEFAULT)


## Lane H: the last fight at Cairnspire (BOSSES > R59 FINAL BOSS). Never the finale.
static func final_boss() -> bool:
	return F2Tunables.get_b(ROW_FINAL_BOSS, F2Tunables.R59_FINAL_BOSS_DEFAULT) and not finale()
