class_name WalkForest
extends RefCounted
## Run 28 W: the walk's seam for the Forest (tools/bots/walkthrough.gd calls `WalkForest.tick(self, scene)` once a tick; lane O adds that
## one line). In the Forest the room's own bot_tick plays it (run right, jump a wall); the Cairnspire card moves on by itself (~3 s).
## Returns true when it handled the scene.


static func tick(bot: Node, scene: Node) -> bool:
	if scene is ForestRoom:
		(scene as ForestRoom).bot_tick(bot)
		return true
	if scene != null and scene.scene_file_path == ForestRoute.BOSS_SCENE:  # lane B's Sapheart arena: its own seam plays it (god mode, x10)
		if scene.has_method(&"bot_tick"):
			scene.call(&"bot_tick", bot)
		return true
	return scene != null and scene.scene_file_path == ForestRoute.CARD_SCENE


## The walk's context name for the Forest's scenes ("" for any other scene).
static func context(scene: Node) -> String:
	if scene is ForestRoom:
		var r: ForestRoom = scene as ForestRoom
		var area: String = "join" if String(r.rd.get("exit", "")) == "hall" else "forest"  # Run 29 W: the showcase route's climb out
		return "%s:s%d" % [area, maxi(0, r.stream.current if r.stream != null else 0)]
	if scene != null and scene.scene_file_path == ForestRoute.CARD_SCENE:
		return "forest:card"
	if scene != null and scene.scene_file_path == ForestRoute.BOSS_SCENE:
		return "forest:boss"
	return ""
