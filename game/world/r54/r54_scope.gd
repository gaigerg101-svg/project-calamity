class_name R54Scope
extends RefCounted
## Run 54 lead (REDTEAM 1): where each R54 row acts. EVERY R54 hunk in a shared file asks one of the row functions below, never the row itself.
##
## Places (where()): 1 = the Snow (a "snow_room" in the tree), 2 = the Wasteland (a "wasteland_room" in the tree, or the Eye's arena),
## 3 = the BEGIN story route (the opening scenes, the Forest, the Deep, the Sapheart's arena, the climb out: the showcase), 4 = the Hall / the
## Cloister / the Fall / Desire (the finale scenes), 0 = anywhere else (the Trials, THE HALL of enemies, labs, a test's bare room).
##
## The rules (the brief's switch table + ANSWERS 2-4):
## - the finale (4): ONLY boss_fixes() acts there. Every other row is inert in the finale (the OFF proof checks it).
## - a BUG fix (a defect: restores what was intended) acts on the BEGIN route too: fixes(), boss_fixes(), move_fixes_proven().
## - anything that CHANGES how the BEGIN route looks or plays waits for R54 BEGIN PARTS (OFF: the showcase): fixes_look(), move_fixes(),
##   gameplay(), boss_polish(), and ui() / ui_menu() are the UI's own (see below).

const FINALE_PREFIXES: Array[String] = ["res://rooms/finale/", "res://rooms/boss/desire_arena"]
const OTHER_PREFIXES: Array[String] = ["res://rooms/trials/", "res://rooms/enemies/", "res://rooms/combat/", "res://rooms/test/", "res://rooms/showcase/", "res://rooms/light/", "res://rooms/boss/worm_arena"]
const EYE_SCENE: String = "res://rooms/boss/wasteland_eye.tscn"

static var force: int = -1  ## tests: -1 = read the tree; 0 elsewhere; 1 Snow; 2 Wasteland; 3 BEGIN; 4 the finale


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func where() -> int:
	if force >= 0:
		return force
	var t: SceneTree = _tree()
	if t == null:
		return 0
	if t.get_node_count_in_group(&"snow_room") > 0:
		return 1
	if t.get_node_count_in_group(&"wasteland_room") > 0:
		return 2
	var cs: Node = t.current_scene
	if cs == null:
		return 0
	var sp: String = (cs.get_script() as Script).resource_path if cs.get_script() != null else cs.scene_file_path
	return place_of(sp, cs.scene_file_path)


## The place a current scene is, from its script path and scene path alone (no "snow_room" / "wasteland_room" node in the tree).
## Lane B, 15:16: Rimefang's den and shaft (rooms/snow/boss*/) are not SnowRooms and fell through to the BEGIN route: every Snow path is the Snow.
static func place_of(sp: String, scene_path: String) -> int:
	if scene_path == EYE_SCENE or sp.begins_with("res://rooms/wasteland/") or scene_path.begins_with("res://rooms/wasteland/"):
		return 2
	if sp.begins_with("res://rooms/snow/") or scene_path.begins_with("res://rooms/snow/"):
		return 1
	for p: String in FINALE_PREFIXES:
		if sp.begins_with(p) or scene_path.begins_with(p):
			return 4
	for p: String in OTHER_PREFIXES:
		if sp.begins_with(p):
			return 0
	if sp.begins_with("res://rooms/"):
		return 3
	return 0


static func snow() -> bool:
	return where() == 1


static func wasteland() -> bool:
	return where() == 2


static func begin() -> bool:
	return where() == 3


static func hall() -> bool:
	return where() == 4


## The BEGIN route's non-defect parts: true off the BEGIN route; on it only with R54 BEGIN PARTS (OFF: the showcase).
static func begin_ok() -> bool:
	return where() != 3 or F2Tunables.r54_row(F2Tunables.R54_BEGIN)


## Lane Q: a world / enemy / room BUG fix (a defect). Everywhere but the finale, the BEGIN route included (ANSWERS 3).
static func fixes() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_FIXES)


## Lane Q: a fix that changes how a place looks or plays (not a defect): as fixes(), but on the BEGIN route only with R54 BEGIN PARTS.
static func fixes_look() -> bool:
	return fixes() and begin_ok()


## Lane M: a movement BUG fix. On the BEGIN route only with R54 BEGIN PARTS (REDTEAM 7) ...
static func move_fixes() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_MOVE_FIXES) and begin_ok()


## ... unless it has a red-before / green-after repro in BUGS.md AND the lead's per-tick look: then it acts on the BEGIN route too.
static func move_fixes_proven() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_MOVE_FIXES)


## Lane M: the feel numbers GG tries (coyote, buffers, corner correction, forgiveness, the hero's i-frames / hit stop). OFF by default.
static func move_assists() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_MOVE_ASSISTS)


## Lane M: combat / checkpoint / retry consistency: the Snow, the Wasteland and "elsewhere"; the BEGIN route only with R54 BEGIN PARTS.
static func gameplay() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_GAMEPLAY) and begin_ok()


## Lane B: a boss BUG fix. Everywhere, the finale included (Desire: fixes only; each Hall hunk is listed in tests/r54_off_test.gd).
static func boss_fixes() -> bool:
	return F2Tunables.r54_row(F2Tunables.R54_BOSS_FIXES)


## Lane B: boss polish (Rimefang, the Eye, the Serpent; the Sapheart's part waits for R54 BEGIN PARTS). Never the finale.
static func boss_polish() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_BOSS_POLISH) and begin_ok()


## Lane E (GG live, 28 Nov): enemy attacks (gold, parryable beats; reworked clips; a new enemy type). The Snow, the Wasteland and "elsewhere"
## (the Enemy Hall, the Trials); the BEGIN route only with R54 BEGIN PARTS; never the finale.
static func enemies() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_ENEMIES) and begin_ok()


## Lane Q (UI): a HUD / in-room UI change (anything that lives in a room's tree). Never in the finale.
static func ui() -> bool:
	return where() != 4 and F2Tunables.r54_row(F2Tunables.R54_UI)


## Lane Q (UI): a menu / overlay that is not part of a room (Esc, Settings, Tab, F2, the title, cards): the row alone.
static func ui_menu() -> bool:
	return F2Tunables.r54_row(F2Tunables.R54_UI)
