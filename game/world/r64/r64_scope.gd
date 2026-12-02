class_name R64Scope
extends RefCounted
## Run 64 (lane R, the rows at setup): where each R64 row acts. EVERY R64 hunk in a shared file asks one of the scope functions below, never a row.
##
## The rows (docs/kickoff/V3_RUN_64.md, docs/goal64/LANE_RULES.md):
## - polish(): FEEL > R64 POLISH, lanes K and R: P1 mana standing still, P3 the area tune at its title, P4 the boss title, P6 the double-tap dash.
## - contact(): BOSSES > R64 CONTACT, lanes B and H: P5 body contact damage on every boss. The brief's "BOSSES" is a section, not a tab: the row
##   lives on the SNOW BOSS tab (Rimefang.TAB, section BOSSES), as R63 FOREST + SNOW BOSS and R63 WAR + HALL BOSS.
## Rows OFF = main at Run 64's start (v3-r63-final + the lead's step 0 commits), node for node (tests/r64_off_test.gd + every older *_off_test,
## each pins the two R64 rows OFF). The lead flips them with MIGRATIONS[27] (SAVE_VERSION 27) at 3:05; this file never writes a default.
## Like R63Scope, a scope is its row's value and nothing else: no env or test pin is read here (a test pins a row with F2Tunables.set_value).

const ROW_POLISH: StringName = &"r64_polish"
const ROW_CONTACT: StringName = &"r64_contact"
const ROWS: Array[StringName] = [ROW_POLISH, ROW_CONTACT]
const BOSSES_TAB: String = Rimefang.TAB  ## "SNOW BOSS": the brief's BOSSES rows (section BOSSES; no BOSSES tab exists)
const TABS: Dictionary = {&"r64_polish": "FEEL", &"r64_contact": BOSSES_TAB}


## The two rows at setup (Loadout.register_f2, right after R63Scope's: every entry path), never lazily (Run 21 lesson 3). Idempotent: a
## second call keeps the values.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_POLISH):
		F2Tunables.add_toggle("FEEL", ROW_POLISH, "R64 POLISH", "ON (Run 64, lanes K and R, GG 2 Dec): mana fills faster standing still, an area's tune starts with its title, a boss's name card before each boss fight, a double press of A or D dashes. OFF: as in Run 63", F2Tunables.R64_POLISH_DEFAULT)
	if not F2Tunables.has(ROW_CONTACT):
		F2Tunables.section_of_tab[BOSSES_TAB] = "BOSSES"
		F2Tunables.add_toggle(BOSSES_TAB, ROW_CONTACT, "R64 CONTACT", "ON (Run 64, lanes B and H, GG 2 Dec): touching a boss's body costs 1, pushes him out, then a grace with no chain hits. OFF: as in Run 63", F2Tunables.R64_CONTACT_DEFAULT)


## The final polish (FEEL > R64 POLISH): P1, P3, P4, P6.
static func polish() -> bool:
	return F2Tunables.get_b(ROW_POLISH, F2Tunables.R64_POLISH_DEFAULT)


## Boss body contact damage (SNOW BOSS > R64 CONTACT): P5.
static func contact() -> bool:
	return F2Tunables.get_b(ROW_CONTACT, F2Tunables.R64_CONTACT_DEFAULT)
