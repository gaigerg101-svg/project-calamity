class_name R61Scope
extends RefCounted
## Run 61 lead: where each R61 row acts. EVERY R61 hunk in a shared file asks one of the scope functions below, never a row.
##
## The rows (docs/kickoff/V3_RUN_61.md; the Desire fight and the finale are frozen):
## - yard(): STORY > R61 YARD, lane O: the yard (spar health, red bags out, the #12 room fix, the mana hint, the Tab step).
## - menu(): STORY > R61 MENU (STORY is where R60 FRAME lives; no UI tab exists), lane F: the concise Esc menu, CHEATS / LAB toggle on the
##   main menu, SKIP ROOM, Tab greyed weapons, title music.
## - death(): FEEL > R61 DEATH, lane F: the real death screen.
## - feel(): FEEL > R61 FEEL, lane B: faster story mana, air acceleration -15 %, the lost mana attack fix if it changes behaviour.
## - no_choice(): SNOW BOSS tab (section BOSSES; no BOSSES tab exists, as R59 FINAL BOSS) > R61 NO CHOICE, lane B: no Kill / Spare anywhere.
## - route(): WORLD > R61 ROUTE, lane B: the grapple given at the Rot Serpent's death, a way opened after Rimefang.
## - snow(): WORLD > R61 SNOW, lane D: the Snow cut by about a fifth, enemies placed to press, drawn wind-ups.
## - sfx(): SOUND > R61 SFX, lane S: a sound for every enemy kind and its attacks.
## - songs(): MUSIC > R61 SONGS, lane M (added 10:45, GG live): GG's five new songs (Snow / Wasteland danger, the Deep, the Trials, the shrine rest).
## Rows OFF = v3-r60-final exactly, node for node (tests/r61_off_test.gd).

const ROW_YARD: StringName = &"r61_yard"
const ROW_MENU: StringName = &"r61_menu"
const ROW_DEATH: StringName = &"r61_death"
const ROW_FEEL: StringName = &"r61_feel"
const ROW_NO_CHOICE: StringName = &"r61_no_choice"
const ROW_ROUTE: StringName = &"r61_route"
const ROW_SNOW: StringName = &"r61_snow"
const ROW_SFX: StringName = &"r61_sfx"
const ROW_SONGS: StringName = &"r61_songs"
const ROWS: Array[StringName] = [ROW_YARD, ROW_MENU, ROW_DEATH, ROW_FEEL, ROW_NO_CHOICE, ROW_ROUTE, ROW_SNOW, ROW_SFX, ROW_SONGS]
const UI_TAB: String = "STORY"  ## where R61 MENU lives (the tab of R60 FRAME; no UI tab exists)
const BOSSES_TAB: String = Rimefang.TAB  ## "SNOW BOSS": where R61 NO CHOICE lives (Rimefang.TAB, section BOSSES; no BOSSES tab exists, as R59 FINAL BOSS)
const SFX_TAB: String = "SOUND"  ## where R61 SFX lives (as R60 SFX)
const SONGS_TAB: String = "MUSIC"  ## where R61 SONGS lives (as R60 MUSIC)
const TABS: Dictionary = {&"r61_yard": "STORY", &"r61_menu": UI_TAB, &"r61_death": "FEEL", &"r61_feel": "FEEL", &"r61_no_choice": BOSSES_TAB,
	&"r61_route": "WORLD", &"r61_snow": "WORLD", &"r61_sfx": SFX_TAB, &"r61_songs": SONGS_TAB}


## The eight rows at setup (Loadout.register_f2, right after R60Scope's: every entry path), never lazily (Run 21 lesson 3). Idempotent: a
## second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_YARD):
		F2Tunables.add_toggle("STORY", ROW_YARD, "R61 YARD", "ON (Run 61, lane O): the yard (spar health, red bags out, the stuck room fixed, the mana hint, the Tab step). OFF: the yard exactly as in Run 60", F2Tunables.R61_YARD_DEFAULT)
	if not F2Tunables.has(ROW_MENU):
		F2Tunables.add_toggle(UI_TAB, ROW_MENU, "R61 MENU", "ON (Run 61, lane F): the concise Esc menu, CHEATS / LAB on the main menu, SKIP ROOM, greyed weapons in Tab, title music. OFF: as in Run 60", F2Tunables.R61_MENU_DEFAULT)
	if not F2Tunables.has(ROW_DEATH):
		F2Tunables.add_toggle("FEEL", ROW_DEATH, "R61 DEATH", "ON (Run 61, lane F): the real death screen. OFF: as in Run 60", F2Tunables.R61_DEATH_DEFAULT)
	if not F2Tunables.has(ROW_FEEL):
		F2Tunables.add_toggle("FEEL", ROW_FEEL, "R61 FEEL", "ON (Run 61, lane B): faster story mana, air acceleration -15 %, the mana attack fix. OFF: as in Run 60", F2Tunables.R61_FEEL_DEFAULT)
	if not F2Tunables.has(ROW_NO_CHOICE):
		F2Tunables.section_of_tab[BOSSES_TAB] = "BOSSES"
		F2Tunables.add_toggle(BOSSES_TAB, ROW_NO_CHOICE, "R61 NO CHOICE", "ON (Run 61, lane B): no Kill / Spare choice anywhere. OFF: the choice as in Run 60", F2Tunables.R61_NO_CHOICE_DEFAULT)
	if not F2Tunables.has(ROW_ROUTE):
		F2Tunables.add_toggle("WORLD", ROW_ROUTE, "R61 ROUTE", "ON (Run 61, lane B): the grapple given at the Rot Serpent's death, a way opened after Rimefang. OFF: the route as in Run 60", F2Tunables.R61_ROUTE_DEFAULT)
	if not F2Tunables.has(ROW_SNOW):
		F2Tunables.add_toggle("WORLD", ROW_SNOW, "R61 SNOW", "ON (Run 61, lane D): the Snow cut by about a fifth, enemies placed to press, drawn wind-ups. OFF: the Snow exactly as in Run 60", F2Tunables.R61_SNOW_DEFAULT)
	if not F2Tunables.has(ROW_SFX):
		F2Tunables.add_toggle(SFX_TAB, ROW_SFX, "R61 SFX", "ON (Run 61, lane S): a sound for every enemy kind and its attacks. OFF: the sounds exactly as in Run 60", F2Tunables.R61_SFX_DEFAULT)
	if not F2Tunables.has(ROW_SONGS):
		F2Tunables.add_toggle(SONGS_TAB, ROW_SONGS, "R61 SONGS", "ON (Run 61, lane M): GG's five new songs (Snow and Wasteland danger, the Deep, the Trials, the shrine rest). OFF: the music exactly as in Run 60", F2Tunables.R61_SONGS_DEFAULT)


## Lane O: the yard (STORY > R61 YARD).
static func yard() -> bool:
	return F2Tunables.get_b(ROW_YARD, F2Tunables.R61_YARD_DEFAULT)


## Lane F: the menus (STORY > R61 MENU).
static func menu() -> bool:
	return F2Tunables.get_b(ROW_MENU, F2Tunables.R61_MENU_DEFAULT)


## Lane F: the death screen (FEEL > R61 DEATH).
static func death() -> bool:
	return F2Tunables.get_b(ROW_DEATH, F2Tunables.R61_DEATH_DEFAULT)


## Lane B: the feel (FEEL > R61 FEEL).
static func feel() -> bool:
	return F2Tunables.get_b(ROW_FEEL, F2Tunables.R61_FEEL_DEFAULT)


## Lane B: no Kill / Spare (SNOW BOSS > R61 NO CHOICE).
static func no_choice() -> bool:
	return F2Tunables.get_b(ROW_NO_CHOICE, F2Tunables.R61_NO_CHOICE_DEFAULT)


## Lane B: the route (WORLD > R61 ROUTE).
static func route() -> bool:
	return F2Tunables.get_b(ROW_ROUTE, F2Tunables.R61_ROUTE_DEFAULT)


## Lane D: the Snow (WORLD > R61 SNOW).
static func snow() -> bool:
	return F2Tunables.get_b(ROW_SNOW, F2Tunables.R61_SNOW_DEFAULT)


## Lane S: the enemy sounds (SOUND > R61 SFX).
static func sfx() -> bool:
	return F2Tunables.get_b(ROW_SFX, F2Tunables.R61_SFX_DEFAULT)


## Lane M: GG's five new songs (MUSIC > R61 SONGS).
static func songs() -> bool:
	return F2Tunables.get_b(ROW_SONGS, F2Tunables.R61_SONGS_DEFAULT)
