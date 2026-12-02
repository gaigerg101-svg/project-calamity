class_name R56Scope
extends RefCounted
## Run 56 lead: where each R56 row acts. EVERY R56 hunk in a shared file asks one of the row functions below, never the row itself.
##
## where() is R55Scope's (ONE map of the game, tested per real scene path): 1 = the Snow, 2 = the Wasteland, 3 = the BEGIN story route,
## 4 = the finale (the Hall / the Cloister / the Fall / Desire), 0 = anywhere else (the Enemy Hall, the Trials, labs, a test's bare room).
## place() names the first minutes' scenes on the BEGIN route, from the current scene's script and scene path (a test per REAL path):
## "home" | "town" | "training" | "evening" | "card" | "road" | "awakening" | "forest" | "deep"; "" anywhere else.
##
## The rules (the brief's switch table + ANSWERS 2, 5, 12 + GG's live note of 29 Nov 15:47):
## - the finale (4): NO R56 row acts there (Desire, the Hall, the hero: untouched). The OFF proof checks it.
## - tutorial(): the lesson format. Only where the starting tutorial is: home, the town, the yard, the Forest's main layout (first10()).
##   Evening, card, road and awakening take backgrounds and animation only: no beat or timing changes there.
## - ghost(): the silhouette that shows a move. Only inside the lesson format (tutorial() must act too).
## - recap(): the recap stretch before the Sapheart's approach. The BEGIN route only.
## - backgrounds(): the new painted bands and landmarks. Anywhere but the finale; a place is switched by its own data file
##   (data/world_r56/bands/<place>.json): no file = Run 55's art.
## - anim(): the first minutes' animation (the yard's reactions, the first enemies' own clips, idles, living places). Anywhere but the finale.
## - assets(): lane P's asset polish in the other areas (props, foreground and background elements, tiles). Anywhere but the finale; a room is
##   switched by its own data file (data/world_r56/polish/<area>/<id>.json).

const FIRST10: Array[String] = ["home", "town", "training", "forest"]
const STORY_PLACES: Dictionary = {
	"res://rooms/story/home28.gd": "home", "res://rooms/story/town.gd": "town", "res://rooms/story/training.gd": "training",
	"res://rooms/story/evening.gd": "evening", "res://rooms/story/card.gd": "card", "res://rooms/story/road.gd": "road",
	"res://rooms/story/awakening.gd": "awakening", "res://rooms/story/awakening29.gd": "awakening"}
const FOREST_SCENE: String = "res://rooms/forest/forest.tscn"
const DEEP_SCENE: String = "res://rooms/forest/deep.tscn"

static var force_place: String = "-"  ## tests: "-" = read the tree; "" = none of the first minutes' places; else the place id


static func where() -> int:
	return R55Scope.where()


## The first minutes' place a scene is, from its root script path and its scene path alone.
static func place_of(sp: String, scene_path: String) -> String:
	if scene_path == FOREST_SCENE:
		return "forest"
	if scene_path == DEEP_SCENE:
		return "deep"
	return String(STORY_PLACES.get(sp, ""))


static func place() -> String:
	if force_place != "-":
		return force_place
	var t: SceneTree = Engine.get_main_loop() as SceneTree
	if t == null or t.current_scene == null:
		return ""
	var cs: Node = t.current_scene
	var sc: Script = cs.get_script() as Script
	return place_of(sc.resource_path if sc != null else "", cs.scene_file_path)


static func finale() -> bool:
	return where() == 4


## The starting tutorial's places: home, the town, the yard, the Forest's main layout (ANSWERS 2).
static func first10() -> bool:
	return where() == 3 and FIRST10.has(place())


## Lane T: the lesson format (one input a screen, a cap for every step, the twice-gate, the safe return, the first meetings).
static func tutorial() -> bool:
	return first10() and F2Tunables.r56_row(F2Tunables.R56_TUTORIAL)


## The Mill Yard (the rebuilt training ground: GG live, 29 Nov 16:45, docs/goal56/REBUILD.md) is ONE new place. While the lesson format acts
## in the yard, its bands (lane B), its play layer kit (lane P) and its pieces (lane A) are part of it, whatever R56 BACKGROUNDS and R56
## FIRST-MINUTES ANIM say: a grey yard is never a state a row can leave him in. Mill Yard code asks this, never its lane's own row.
static func millyard() -> bool:
	return tutorial() and place() == "training"


## Lane T: the ghost that shows a move. Lives inside the lesson format only.
static func ghost() -> bool:
	return tutorial() and F2Tunables.r56_row(F2Tunables.R56_GHOST)


## Lane T: the recap stretch before the Sapheart's approach. The BEGIN route only.
static func recap() -> bool:
	return where() == 3 and F2Tunables.r56_row(F2Tunables.R56_RECAP)


## Lane B: the new painted bands and landmarks. Never the finale.
static func backgrounds() -> bool:
	return where() != 4 and F2Tunables.r56_row(F2Tunables.R56_BACKGROUNDS)


## Lane A: the first minutes' animation. Never the finale.
static func anim() -> bool:
	return where() != 4 and F2Tunables.r56_row(F2Tunables.R56_ANIM)


## Lane P: asset polish in the other areas. Never the finale.
static func assets() -> bool:
	return where() != 4 and F2Tunables.r56_row(F2Tunables.R56_ASSETS)
