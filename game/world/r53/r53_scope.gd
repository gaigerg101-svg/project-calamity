class_name R53Scope
extends RefCounted
## Run 53 lead (REDTEAM 1): where the R53 rows act. The Snow-scope rows (R53 FLOW / LOOK / AUDIO / WORLD ANIM) act ONLY while a Snow room
## (group "snow_room") or a Wasteland place (group "wasteland_room") is in the tree; the BEGIN rows (R53 FLOW BEGIN / LOOK BEGIN) only while the
## Forest, the Deep or the Sapheart's arena is the current scene. The Hall, the Cloister, the Fall, Desire, the Trials, the opening: never.
## Every R53 hunk in a shared file (hit_feedback.gd, pixel_camera.gd, music.gd, sound cues) asks one of flow() / look() / audio() / world_anim().

const BEGIN_SCRIPTS: Array[String] = ["res://rooms/forest/forest.gd", "res://rooms/boss/forest_boss.gd"]

static var force: int = -1  ## tests: -1 = read the tree; 0 = nowhere; 1 = the Snow; 2 = the BEGIN route


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## 1 = a Snow room or a Wasteland place is in the tree; 2 = the BEGIN route is the current scene; 0 = anywhere else.
static func where() -> int:
	if force >= 0:
		return force
	var t: SceneTree = _tree()
	if t == null:
		return 0
	if t.get_node_count_in_group(&"snow_room") > 0 or t.get_node_count_in_group(&"wasteland_room") > 0:
		return 1
	var cs: Node = t.current_scene
	if cs != null and cs.get_script() != null and (cs.get_script() as Script).resource_path in BEGIN_SCRIPTS:
		return 2
	return 0


static func snow() -> bool:
	return where() == 1


static func begin() -> bool:
	return where() == 2


## The row that acts here: the Snow row in the Snow, the BEGIN row on the BEGIN route, false elsewhere.
static func flow() -> bool:
	var w: int = where()
	return (w == 1 and F2Tunables.r53_row(F2Tunables.R53_FLOW)) or (w == 2 and F2Tunables.r53_row(F2Tunables.R53_FLOW_BEGIN))


static func look() -> bool:
	var w: int = where()
	return (w == 1 and F2Tunables.r53_row(F2Tunables.R53_LOOK)) or (w == 2 and F2Tunables.r53_row(F2Tunables.R53_LOOK_BEGIN))


## R53 AUDIO has no BEGIN row: the Snow / Wasteland only (the BEGIN route keeps Run 52's sound until GG asks).
static func audio() -> bool:
	return where() == 1 and F2Tunables.r53_row(F2Tunables.R53_AUDIO)


## R53 WORLD ANIM: the Snow parts by the row; the BEGIN parts need the row AND R53 LOOK BEGIN (the brief's switch table).
static func world_anim() -> bool:
	var w: int = where()
	if not F2Tunables.r53_row(F2Tunables.R53_WORLD_ANIM):
		return false
	return w == 1 or (w == 2 and F2Tunables.r53_row(F2Tunables.R53_LOOK_BEGIN))
