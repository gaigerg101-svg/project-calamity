class_name R63Scope
extends RefCounted
## Run 63 lead (step 0): where each R63 row acts. EVERY R63 hunk in a shared file asks one of the scope functions below, never a row.
##
## The rows (docs/kickoff/V3_RUN_63.md, docs/goal63/LANE_RULES.md; the Desire fight and the finale are frozen):
## - combat(): FEEL > R63 COMBAT, lane K: the balance pass (slower weapons, tougher enemies).
## - three_weapons(): SKILLS > R63 THREE WEAPONS, lane K: the three weapons from the sister.
## - yard(): WORLD > R63 YARD, lane W.
## - snow(): WORLD > R63 SNOW, lane W (the Snow -30 %).
## - wasteland(): WORLD > R63 WASTELAND, lane W.
## - beacons(): WORLD > R63 BEACONS, lane W.
## - light(): WORLD > R63 LIGHT, lane A (light on the hero).
## - boss_fs(): BOSSES > R63 FOREST + SNOW BOSS, lane B. The brief's "BOSSES" is a section, not a tab: the row lives on the SNOW BOSS tab
##   (Rimefang.TAB, section BOSSES), as R59 FINAL BOSS, R61 NO CHOICE and R62 BOSS ENDS.
## - boss_wh(): BOSSES > R63 WAR + HALL BOSS, lane H (the same tab).
## - last_fight(): STORY > R63 LAST FIGHT, lane Z (the last fight after the door).
## - grades(): STORY > R63 GRADES, lane G (grades and medals).
## - profile(): STORY > R63 PROFILE, lane G (a finished profile).
## Rows OFF = main at Run 63's start (v3-r62-final + the lead's start commits), node for node (tests/r63_off_test.gd + every older *_off_test).
## Like R62Scope, a scope is its row's value and nothing else: no env or test pin is read here (a test pins a row with F2Tunables.set_value).

const ROW_COMBAT: StringName = &"r63_combat"
const ROW_THREE_WEAPONS: StringName = &"r63_three_weapons"
const ROW_YARD: StringName = &"r63_yard"
const ROW_SNOW: StringName = &"r63_snow"
const ROW_WASTELAND: StringName = &"r63_wasteland"
const ROW_BEACONS: StringName = &"r63_beacons"
const ROW_LIGHT: StringName = &"r63_light"
const ROW_BOSS_FS: StringName = &"r63_boss_fs"
const ROW_BOSS_WH: StringName = &"r63_boss_wh"
const ROW_LAST_FIGHT: StringName = &"r63_last_fight"
const ROW_GRADES: StringName = &"r63_grades"
const ROW_PROFILE: StringName = &"r63_profile"
# R63S begin: lane S (the sound and music add-on, GG live 23:33): MUSIC > R63 SMOOTH / R63 SONGS, SOUND > R63 SFX / R63 STEPS ALL / R63 AMBIENCE
const ROW_SMOOTH: StringName = &"r63_smooth"
const ROW_SONGS: StringName = &"r63_songs"
const ROW_SFX: StringName = &"r63_sfx"
const ROW_STEPS_ALL: StringName = &"r63_steps_all"
const ROW_AMBIENCE: StringName = &"r63_ambience"
# R63S end
const ROWS: Array[StringName] = [ROW_COMBAT, ROW_THREE_WEAPONS, ROW_YARD, ROW_SNOW, ROW_WASTELAND, ROW_BEACONS, ROW_LIGHT, ROW_BOSS_FS,
	ROW_BOSS_WH, ROW_LAST_FIGHT, ROW_GRADES, ROW_PROFILE,
	ROW_SMOOTH, ROW_SONGS, ROW_SFX, ROW_STEPS_ALL, ROW_AMBIENCE]  # R63S: lane S's five
const BOSSES_TAB: String = Rimefang.TAB  ## "SNOW BOSS": the brief's BOSSES rows (section BOSSES; no BOSSES tab exists)
const TABS: Dictionary = {&"r63_combat": "FEEL", &"r63_three_weapons": "SKILLS", &"r63_yard": "WORLD", &"r63_snow": "WORLD",
	&"r63_wasteland": "WORLD", &"r63_beacons": "WORLD", &"r63_light": "WORLD", &"r63_boss_fs": BOSSES_TAB, &"r63_boss_wh": BOSSES_TAB,
	&"r63_last_fight": "STORY", &"r63_grades": "STORY", &"r63_profile": "STORY",
	&"r63_smooth": "MUSIC", &"r63_songs": "MUSIC", &"r63_sfx": "SOUND", &"r63_steps_all": "SOUND", &"r63_ambience": "SOUND"}  # R63S


## The twelve rows at setup (Loadout.register_f2, right after R62Scope's: every entry path), never lazily (Run 21 lesson 3). Idempotent: a
## second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_COMBAT):
		F2Tunables.add_toggle("FEEL", ROW_COMBAT, "R63 COMBAT", "ON (Run 63, lane K, GG 1 Dec: everything dies too quickly): slower weapons, tougher enemies. OFF: as in Run 62", F2Tunables.R63_COMBAT_DEFAULT)
	if not F2Tunables.has(ROW_THREE_WEAPONS):
		F2Tunables.add_toggle("SKILLS", ROW_THREE_WEAPONS, "R63 THREE WEAPONS", "ON (Run 63, lane K): the three weapons from the sister. OFF: as in Run 62", F2Tunables.R63_THREE_WEAPONS_DEFAULT)
	if not F2Tunables.has(ROW_YARD):
		F2Tunables.add_toggle("WORLD", ROW_YARD, "R63 YARD", "ON (Run 63, lane W): the yard's Run 63 pass. OFF: as in Run 62", F2Tunables.R63_YARD_DEFAULT)
	if not F2Tunables.has(ROW_SNOW):
		F2Tunables.add_toggle("WORLD", ROW_SNOW, "R63 SNOW", "ON (Run 63, lane W): the Snow 30 % shorter. OFF: as in Run 62", F2Tunables.R63_SNOW_DEFAULT)
	if not F2Tunables.has(ROW_WASTELAND):
		F2Tunables.add_toggle("WORLD", ROW_WASTELAND, "R63 WASTELAND", "ON (Run 63, lane W): the Wasteland's Run 63 pass. OFF: as in Run 62", F2Tunables.R63_WASTELAND_DEFAULT)
	if not F2Tunables.has(ROW_BEACONS):
		F2Tunables.add_toggle("WORLD", ROW_BEACONS, "R63 BEACONS", "ON (Run 63, lane W): the beacons. OFF: as in Run 62", F2Tunables.R63_BEACONS_DEFAULT)
	if not F2Tunables.has(ROW_LIGHT):
		F2Tunables.add_toggle("WORLD", ROW_LIGHT, "R63 LIGHT", "ON (Run 63, lane A): light on the hero. OFF: as in Run 62", F2Tunables.R63_LIGHT_DEFAULT)
	if not F2Tunables.has(ROW_BOSS_FS):
		F2Tunables.section_of_tab[BOSSES_TAB] = "BOSSES"
		F2Tunables.add_toggle(BOSSES_TAB, ROW_BOSS_FS, "R63 FOREST + SNOW BOSS", "ON (Run 63, lane B): the Forest and Snow bosses by moments. OFF: as in Run 62", F2Tunables.R63_BOSS_FS_DEFAULT)
	if not F2Tunables.has(ROW_BOSS_WH):
		F2Tunables.section_of_tab[BOSSES_TAB] = "BOSSES"
		F2Tunables.add_toggle(BOSSES_TAB, ROW_BOSS_WH, "R63 WAR + HALL BOSS", "ON (Run 63, lane H): the Wasteland and Cairnspire bosses by moments. OFF: as in Run 62", F2Tunables.R63_BOSS_WH_DEFAULT)
	if not F2Tunables.has(ROW_LAST_FIGHT):
		F2Tunables.add_toggle("STORY", ROW_LAST_FIGHT, "R63 LAST FIGHT", "ON (Run 63, lane Z): the last fight after the door. OFF: as in Run 62", F2Tunables.R63_LAST_FIGHT_DEFAULT)
	if not F2Tunables.has(ROW_GRADES):
		F2Tunables.add_toggle("STORY", ROW_GRADES, "R63 GRADES", "ON (Run 63, lane G): grades and medals. OFF: as in Run 62", F2Tunables.R63_GRADES_DEFAULT)
	if not F2Tunables.has(ROW_PROFILE):
		F2Tunables.add_toggle("STORY", ROW_PROFILE, "R63 PROFILE", "ON (Run 63, lane G): a finished profile. OFF: as in Run 62", F2Tunables.R63_PROFILE_DEFAULT)
	# R63S begin
	if not F2Tunables.has(ROW_SMOOTH):
		F2Tunables.add_toggle("MUSIC", ROW_SMOOTH, "R63 SMOOTH", "ON (Run 63, lane S): fewer, slower music switches (4 s area crossfades, an area tune only after 8 s there and 10 s in one room, none within 20 s of the last but a boss start / death / cutscene, danger in 1.5 s out 5 s and only for an enemy on screen, a tune always resumed). OFF: as in Run 62", F2Tunables.R63_SMOOTH_DEFAULT)
	if not F2Tunables.has(ROW_SONGS):
		F2Tunables.add_toggle("MUSIC", ROW_SONGS, "R63 SONGS", "ON (Run 63, lane S): GG's new songs (the aurora sky in the Snow, the climb out of the Forest, home, evening). OFF: as in Run 62", F2Tunables.R63_SONGS_DEFAULT)
	if not F2Tunables.has(ROW_SFX):
		F2Tunables.add_toggle("SOUND", ROW_SFX, "R63 SFX", "ON (Run 63, lane S): GG's el63 sounds (boss hit / hurt / stagger, the silent boss attacks, weapon tiers, small UI, the snow step and landing). OFF: as in Run 62", F2Tunables.R63_SFX_DEFAULT)
	if not F2Tunables.has(ROW_STEPS_ALL):
		F2Tunables.add_toggle("SOUND", ROW_STEPS_ALL, "R63 STEPS ALL", "ON (Run 63, lane S; with R63 SFX): steps and landings on stone, wood, grass, ash, metal and ice. OFF: only the snow step and landing are new", F2Tunables.R63_STEPS_ALL_DEFAULT)
	if not F2Tunables.has(ROW_AMBIENCE):
		F2Tunables.add_toggle("SOUND", ROW_AMBIENCE, "R63 AMBIENCE", "ON (Run 63, lane S; with R63 SFX): a quiet bed under the music in the Snow, the Forest, the Wasteland and the halls (-18 dB, 2 s crossfades). OFF: none", F2Tunables.R63_AMBIENCE_DEFAULT)
	# R63S end


## The balance pass (FEEL > R63 COMBAT).
static func combat() -> bool:
	return F2Tunables.get_b(ROW_COMBAT, F2Tunables.R63_COMBAT_DEFAULT)


## The three weapons (SKILLS > R63 THREE WEAPONS).
static func three_weapons() -> bool:
	return F2Tunables.get_b(ROW_THREE_WEAPONS, F2Tunables.R63_THREE_WEAPONS_DEFAULT)


## The yard (WORLD > R63 YARD).
static func yard() -> bool:
	return F2Tunables.get_b(ROW_YARD, F2Tunables.R63_YARD_DEFAULT)


## The Snow (WORLD > R63 SNOW).
static func snow() -> bool:
	return F2Tunables.get_b(ROW_SNOW, F2Tunables.R63_SNOW_DEFAULT)


## The Wasteland (WORLD > R63 WASTELAND).
static func wasteland() -> bool:
	return F2Tunables.get_b(ROW_WASTELAND, F2Tunables.R63_WASTELAND_DEFAULT)


## The beacons (WORLD > R63 BEACONS).
static func beacons() -> bool:
	return F2Tunables.get_b(ROW_BEACONS, F2Tunables.R63_BEACONS_DEFAULT)


## Light on the hero (WORLD > R63 LIGHT).
static func light() -> bool:
	return F2Tunables.get_b(ROW_LIGHT, F2Tunables.R63_LIGHT_DEFAULT)


## The Forest + Snow bosses (SNOW BOSS > R63 FOREST + SNOW BOSS).
static func boss_fs() -> bool:
	return F2Tunables.get_b(ROW_BOSS_FS, F2Tunables.R63_BOSS_FS_DEFAULT)


## The Wasteland + Cairnspire bosses (SNOW BOSS > R63 WAR + HALL BOSS).
static func boss_wh() -> bool:
	return F2Tunables.get_b(ROW_BOSS_WH, F2Tunables.R63_BOSS_WH_DEFAULT)


## The last fight after the door (STORY > R63 LAST FIGHT).
static func last_fight() -> bool:
	return F2Tunables.get_b(ROW_LAST_FIGHT, F2Tunables.R63_LAST_FIGHT_DEFAULT)


## Grades and medals (STORY > R63 GRADES).
static func grades() -> bool:
	return F2Tunables.get_b(ROW_GRADES, F2Tunables.R63_GRADES_DEFAULT)


## The finished profile (STORY > R63 PROFILE).
static func profile() -> bool:
	return F2Tunables.get_b(ROW_PROFILE, F2Tunables.R63_PROFILE_DEFAULT)


# R63S begin
## Lane S: fewer, slower music switches (MUSIC > R63 SMOOTH).
static func smooth() -> bool:
	return F2Tunables.get_b(ROW_SMOOTH, F2Tunables.R63_SMOOTH_DEFAULT)


## Lane S: GG's new songs (MUSIC > R63 SONGS).
static func songs() -> bool:
	return F2Tunables.get_b(ROW_SONGS, F2Tunables.R63_SONGS_DEFAULT)


## Lane S: GG's el63 sounds (SOUND > R63 SFX).
static func sfx() -> bool:
	return F2Tunables.get_b(ROW_SFX, F2Tunables.R63_SFX_DEFAULT)


## Lane S: the other surfaces' steps (SOUND > R63 STEPS ALL; the game asks R63Audio.steps_all(), which also needs R63 SFX).
static func steps_all() -> bool:
	return F2Tunables.get_b(ROW_STEPS_ALL, F2Tunables.R63_STEPS_ALL_DEFAULT)


## Lane S: the ambience beds (SOUND > R63 AMBIENCE; the game asks R63Audio.ambience(), which also needs R63 SFX).
static func ambience() -> bool:
	return F2Tunables.get_b(ROW_AMBIENCE, F2Tunables.R63_AMBIENCE_DEFAULT)
# R63S end
