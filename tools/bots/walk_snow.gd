class_name WalkSnow
extends RefCounted
## Run 37 W: the walk's seam for the Snow (tools/bots/walkthrough.gd calls `WalkSnow.tick(self, scene)` once a tick and WalkSnow.context(scene) for the stage name; two
## lines there). In a Snow piece it puts a SnowBot (game/world/snow/snow_bot.gd: the SAME bot the length table uses, by path: Run 23 lesson 4) on the room, style person; the
## walk is in god mode at DAMAGE x10, so the bot's route steps and the enemies that follow him are the coverage; every ASSIST (a teleport onto a step it could not do) is noted.
## Returns true when it handled the scene. The boss arena is E's (its own bot_tick when it has one).

static func tick(bot: Node, scene: Node) -> bool:
	if scene is SnowRoom:
		var r: SnowRoom = scene as SnowRoom
		var sb: SnowBot = r.get_node_or_null(^"WalkSnowBot") as SnowBot
		if sb == null:
			sb = SnowBot.new()
			sb.name = "WalkSnowBot"
			sb.room = r
			sb.style = &"person"
			r.add_child(sb)
			return true
		var tick_n: int = int(sb.get_meta(&"tick_n", 0)) + 1
		sb.set_meta(&"tick_n", tick_n)
		if tick_n % 240 == 0 and bot.has_method(&"_note"):  # where the bot is in its route (a stuck walk names its step)
			var rs: String = str(sb.route[sb.ri]) if sb.ri < sb.route.size() else "end"
			bot.call(&"_note", "snow bot ri=%d/%d %s waiting=%s hero=(%d,%d) gust=%.1f vx=%d" % [sb.ri, sb.route.size(), rs.substr(0, 90), str(sb.waiting), int(r.hero.global_position.x), int(r.hero.global_position.y), r.gust, int(r.hero.velocity.x)])
		if sb.assists > int(sb.get_meta(&"noted", 0)):
			sb.set_meta(&"noted", sb.assists)
			if bot.has_method(&"_note"):
				bot.call(&"_note", "snow ASSIST %s" % (sb.fail_log.back() if not sb.fail_log.is_empty() else ""))
		return true
	if scene != null and scene.scene_file_path.ends_with("rimefang_arena.tscn") and scene.has_method(&"bot_tick"):
		scene.call(&"bot_tick", bot)
		return true
	if scene is Arena46:  # Run 46 R (one hook): the new frozen shaft plays its own route (entrance, fight bot, climber)
		(scene as Arena46).bot_tick(bot)
		return true
	return false


## The stage name ("" for any other scene): snow:<piece>:<sub-area>, with ":wait" while the bot stands on purpose (the stuck check reads that).
static func context(scene: Node) -> String:
	if scene is SnowRoom:
		var r: SnowRoom = scene as SnowRoom
		var sb: SnowBot = r.get_node_or_null(^"WalkSnowBot") as SnowBot
		return "snow:%s:%s%s" % [String(r.rd.get("id", "")), r.sub, ":wait" if sb != null and sb.waiting else ""]
	if scene != null and scene.scene_file_path.ends_with("rimefang_arena.tscn"):
		return "snow:boss" + (":wait" if int(scene.get(&"approach_f")) >= 0 else "")  # her approach (3.8 s) holds him: not a stuck step
	if scene is Arena46:  # Run 46 R (one line): snow:boss46:p<phase>, ":wait" in the entrance
		return (scene as Arena46).walk_context()
	return ""
