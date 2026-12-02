class_name R57Scope
extends RefCounted
## Run 57 lead: where each R57 row acts. EVERY R57 hunk in a shared file asks one of the scope functions below, never the row itself.
##
## where() is R55Scope's (ONE map of the game, tested per real scene path): 1 = the Snow, 2 = the Wasteland (the Eye's arena included),
## 3 = the BEGIN story route, 4 = the finale (the Hall / the Cloister / the Fall / Desire), 0 = anywhere else.
##
## The rules (the brief's ANSWERS 2, 7, 9):
## - the finale (4): NO R57 row acts there (Desire, the Hall, the hero: untouched). The OFF proof checks it.
## - boss_on(): the swap point (EyeArena.take() picks BOSS_SCENE instead of the Eye's arena). ON is harmless until lane W's scene exists.
## - wasteland_boss(): the new boss's own arena only (the current scene IS BOSS_SCENE).
## - no_fall(): the spar awakening, the bridge that holds, the walk into the Forest. Never the finale.
## - moonshot(): the broken parts stay as wreck. Only inside the new boss's arena (needs R57 WASTELAND BOSS).

const ROW_BOSS: StringName = &"r57_boss"
const ROW_NO_FALL: StringName = &"r57_no_fall"
const ROW_MOONSHOT: StringName = &"r57_moonshot"
const ROW_LINES: StringName = &"r57_lines"  ## lane S (added 30 Nov 00:35): the Wasteland's 8 written lines said on today's route
const ROWS: Array[StringName] = [ROW_BOSS, ROW_NO_FALL, ROW_MOONSHOT, ROW_LINES]
const BOSS_SCENE: String = "res://rooms/boss/wasteland_r57.tscn"  ## lane W's arena (does not exist at step 0)
const EYE_SCENE: String = "res://rooms/boss/wasteland_eye.tscn"

static var force_arena: int = -1  ## tests: -1 = read the tree; 0 = not the new boss's arena; 1 = it is


## BOSSES > R57 WASTELAND BOSS and WORLD > R57 MOONSHOT, at setup (Loadout.register_f2, beside R42Enemies'), never lazily.
static func register_f2() -> void:
	if not F2Tunables.has(ROW_BOSS):
		F2Tunables.section_of_tab[Rimefang.TAB] = "BOSSES"
		F2Tunables.add_toggle(Rimefang.TAB, ROW_BOSS, "R57 WASTELAND BOSS", "ON (Run 57, GG 29 Nov: \"new boss fight ... in that war like wastland area\"): a new boss ends the Wasteland in its own arena (rooms/boss/wasteland_r57.tscn). OFF: the Warden's Eye exactly as Run 56", F2Tunables.R57_BOSS_DEFAULT)
	if not F2Tunables.has(ROW_MOONSHOT):
		F2Tunables.add_toggle("WORLD", ROW_MOONSHOT, "R57 MOONSHOT", "ON (Run 57): the new Wasteland boss's broken parts fall and stay in its arena as wreck (a platform and cover). Acts only with R57 WASTELAND BOSS ON. OFF: no wreck", F2Tunables.R57_MOONSHOT_DEFAULT)


## STORY > R57 NO FALL, at setup (the top of Story.register_f2), never lazily.
static func register_story() -> void:
	if not F2Tunables.has(ROW_NO_FALL):
		F2Tunables.add_toggle("STORY", ROW_NO_FALL, "R57 NO FALL", "ON (Run 57, GG 29 Nov: \"remove the fall during the tutorial where the person is caught by desire\"): Desire wakes at the end of the spar with Seren and the class is picked there; the bridge holds, a path leads down, he walks into the Forest. OFF: the bridge fall and Desire's catch, Run 56 exactly", F2Tunables.R57_NO_FALL_DEFAULT)
	if not F2Tunables.has(ROW_LINES):
		F2Tunables.add_toggle("STORY", ROW_LINES, "R57 WASTELAND LINES", "ON (Run 57): the Wasteland's eight written lines (data/story/wasteland.json, drafts from Run 31) are said on today's route. OFF: they stay unsaid, as in Run 56", F2Tunables.R57_LINES_DEFAULT)


## Lane S: the Wasteland's written lines (data/story/wasteland.json) said on today's route. Never the finale.
static func lines() -> bool:
	return F2Tunables.get_b(ROW_LINES, F2Tunables.R57_LINES_DEFAULT) and not finale()


static func where() -> int:
	return R55Scope.where()


static func finale() -> bool:
	return R56Scope.finale()


## The swap point's question (EyeArena.take()): the row ON, not the finale, and lane W's arena exists.
static func boss_on() -> bool:
	return F2Tunables.get_b(ROW_BOSS, F2Tunables.R57_BOSS_DEFAULT) and not finale() and ResourceLoader.exists(BOSS_SCENE)


## True when the current scene is the new boss's arena (a test forces it with force_arena).
static func in_arena() -> bool:
	if force_arena >= 0:
		return force_arena == 1
	var t: SceneTree = Engine.get_main_loop() as SceneTree
	if t == null or t.current_scene == null:
		return false
	return t.current_scene.scene_file_path == BOSS_SCENE


## Lane W: the new boss's code acts only in its own arena, with its row ON.
static func wasteland_boss() -> bool:
	return boss_on() and in_arena()


## Lane S: the no-fall chain (the spar awakening, the bridge holds, the walk into the Forest). Never the finale.
static func no_fall() -> bool:
	return F2Tunables.get_b(ROW_NO_FALL, F2Tunables.R57_NO_FALL_DEFAULT) and not finale()


## Lane D: the wreck that stays. Only inside the new boss's arena, with both rows ON.
static func moonshot() -> bool:
	return F2Tunables.get_b(ROW_MOONSHOT, F2Tunables.R57_MOONSHOT_DEFAULT) and wasteland_boss()
