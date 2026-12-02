class_name R60Scope
extends RefCounted
## Run 60 lead: where each R60 row acts. EVERY R60 hunk in a shared file asks one of the scope functions below, never a row.
##
## The rules (docs/goal60/LANE_RULES.md, the "Rows" line; the Desire fight and the finale are frozen):
## - opening(): STORY > R60 OPENING, lane O: the first minutes' hook.
## - frame(): STORY > R60 FRAME (no UI tab exists; STORY is the closest existing tab, as R59 TITLE), lane F: the frame of the game.
## - checkpoints(): STORY > R60 CHECKPOINTS, lane F: checkpoints along the route.
## - upgrades(): SKILLS > R60 UPGRADES (no ECONOMY tab exists; SKILLS, the skill book's tab, is the closest), lane F: upgrades.
## - sfx(): SOUND > R60 SFX (no AUDIO tab exists; SOUND is the sound tab), lane S: the new effect sounds.
## - music(): MUSIC > R60 MUSIC (no AUDIO tab exists; MUSIC is the music tab), lane M: the OST.
## Rows OFF = v3-r59-final exactly, node for node (tests/r60_off_test.gd).

const ROW_OPENING: StringName = &"r60_opening"
const ROW_FRAME: StringName = &"r60_frame"
const ROW_CHECKPOINTS: StringName = &"r60_checkpoints"
const ROW_UPGRADES: StringName = &"r60_upgrades"
const ROW_SFX: StringName = &"r60_sfx"
const ROW_MUSIC: StringName = &"r60_music"
const ROWS: Array[StringName] = [ROW_OPENING, ROW_FRAME, ROW_CHECKPOINTS, ROW_UPGRADES, ROW_SFX, ROW_MUSIC]
const UI_TAB: String = "STORY"  ## where R60 FRAME lives (the brief's "UI" tab does not exist)
const ECONOMY_TAB: String = "SKILLS"  ## where R60 UPGRADES lives (the brief's "ECONOMY" tab does not exist)
const SFX_TAB: String = "SOUND"  ## where R60 SFX lives (the brief's "AUDIO" tab does not exist)
const MUSIC_TAB: String = "MUSIC"  ## where R60 MUSIC lives (the brief's "AUDIO" tab does not exist)
const TABS: Dictionary = {&"r60_opening": "STORY", &"r60_frame": UI_TAB, &"r60_checkpoints": "STORY", &"r60_upgrades": ECONOMY_TAB, &"r60_sfx": SFX_TAB, &"r60_music": MUSIC_TAB}


## The six rows at setup (Loadout.register_f2, right after R59Scope's: every entry path), never lazily (Run 21 lesson 3). Idempotent: a
## second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_OPENING):
		F2Tunables.add_toggle("STORY", ROW_OPENING, "R60 OPENING", "ON (Run 60, lane O): the first minutes' hook. OFF: the opening exactly as in Run 59", F2Tunables.R60_OPENING_DEFAULT)
	if not F2Tunables.has(ROW_FRAME):
		F2Tunables.add_toggle(UI_TAB, ROW_FRAME, "R60 FRAME", "ON (Run 60, lane F): the game's frame. OFF: as in Run 59", F2Tunables.R60_FRAME_DEFAULT)
	if not F2Tunables.has(ROW_CHECKPOINTS):
		F2Tunables.add_toggle("STORY", ROW_CHECKPOINTS, "R60 CHECKPOINTS", "ON (Run 60, lane F): checkpoints along the route. OFF: as in Run 59", F2Tunables.R60_CHECKPOINTS_DEFAULT)
	if not F2Tunables.has(ROW_UPGRADES):
		F2Tunables.add_toggle(ECONOMY_TAB, ROW_UPGRADES, "R60 UPGRADES", "ON (Run 60, lane F): upgrades. OFF: as in Run 59", F2Tunables.R60_UPGRADES_DEFAULT)
	if not F2Tunables.has(ROW_SFX):
		F2Tunables.add_toggle(SFX_TAB, ROW_SFX, "R60 SFX", "ON (Run 60, lane S): the new effect sounds. OFF: the sounds exactly as in Run 59", F2Tunables.R60_SFX_DEFAULT)
	if not F2Tunables.has(ROW_MUSIC):
		F2Tunables.add_toggle(MUSIC_TAB, ROW_MUSIC, "R60 MUSIC", "ON (Run 60, lane M): the OST. OFF: the music exactly as in Run 59", F2Tunables.R60_MUSIC_DEFAULT)


## Lane O: the opening (STORY > R60 OPENING).
static func opening() -> bool:
	return F2Tunables.get_b(ROW_OPENING, F2Tunables.R60_OPENING_DEFAULT)


## Lane F: the frame (STORY > R60 FRAME).
static func frame() -> bool:
	return F2Tunables.get_b(ROW_FRAME, F2Tunables.R60_FRAME_DEFAULT)


## Lane F: checkpoints (STORY > R60 CHECKPOINTS).
static func checkpoints() -> bool:
	return F2Tunables.get_b(ROW_CHECKPOINTS, F2Tunables.R60_CHECKPOINTS_DEFAULT)


## Lane F: upgrades (SKILLS > R60 UPGRADES).
static func upgrades() -> bool:
	return F2Tunables.get_b(ROW_UPGRADES, F2Tunables.R60_UPGRADES_DEFAULT)


## Lane S: the effect sounds (SOUND > R60 SFX).
static func sfx() -> bool:
	return F2Tunables.get_b(ROW_SFX, F2Tunables.R60_SFX_DEFAULT)


## Lane M: the music (MUSIC > R60 MUSIC).
static func music() -> bool:
	return F2Tunables.get_b(ROW_MUSIC, F2Tunables.R60_MUSIC_DEFAULT)
