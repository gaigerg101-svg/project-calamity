class_name WalkWasteland
extends RefCounted
## Run 41 B: the walk's seam for the rebuilt Wasteland (tools/bots/walkthrough.gd calls `WalkWasteland.tick(self, scene)` once a tick and WalkWasteland.context(scene) for the stage name;
## four one-line hooks there). In the Wasteland it puts a WastelandBot (game/world/wasteland/wl_bot.gd: a copy of the Snow's SnowBot with the same four human rules, by path: Run 23
## lesson 4) on the room, style person; the walk is in god mode at DAMAGE x10, so the bot's route steps and the enemies that follow him are the coverage; every ASSIST is noted.


static func tick(bot: Node, scene: Node) -> bool:
	# R57W begin
	if scene != null and scene.has_method(&"r57_bot_tick"):
		scene.call(&"r57_bot_tick", bot)  # Run 57 W: the new Wasteland boss's arena plays its own fight (rooms/boss/wasteland_r57.tscn, R57Arena)
		return true
	# R57W end
	if scene is WastelandRoom and not (scene as WastelandRoom).rd.is_empty() and (scene as WastelandRoom).rd.has("route"):
		var r: WastelandRoom = scene as WastelandRoom
		var wb: WastelandBot = r.get_node_or_null(^"WalkWastelandBot") as WastelandBot
		if wb == null:
			# R63K begin: Run 63 K (the lead's concession list): the double-tap pin (double_tap_ticks = 2, never restored) is gone: with FEEL > R62 DASH
			# KEY ONLY (ON since Run 62) a person's double tap never dashes, so the bot plays the player's own setting
			# R63K end
			wb = WastelandBot.new()
			wb.name = "WalkWastelandBot"
			wb.room = r
			wb.style = &"person"
			r.add_child(wb)
			if bot.has_method(&"_note"):
				bot.call(&"_note", "wasteland gates: kit grapple=%s dash=%s double_jump=%s, progression grapple=%s dash=%s, relic line=%s, chain gates=%s" % [str(Kit.has(&"grapple")), str(Kit.has(&"dash")), str(Kit.has(&"double_jump")), str(Progression.unlocked(&"grapple")), str(Progression.unlocked(&"dash")), str(r.hero.relics.has(&"line")), str(Chain.gates())])
			return true
		var tick_n: int = int(wb.get_meta(&"tick_n", 0)) + 1
		wb.set_meta(&"tick_n", tick_n)
		if tick_n % 240 == 0 and bot.has_method(&"_note"):
			var rs: String = str(wb.route[wb.ri]) if wb.ri < wb.route.size() else "end"
			bot.call(&"_note", "wasteland bot ri=%d/%d %s waiting=%s hero=(%d,%d) vx=%d" % [wb.ri, wb.route.size(), rs.substr(0, 90), str(wb.waiting), int(r.hero.global_position.x), int(r.hero.global_position.y), int(r.hero.velocity.x)])
		var nf: int = int(wb.get_meta(&"nfail", 0))
		while nf < wb.fail_log.size():  # every failed try, not only assists (what the walk's bot saw)
			if bot.has_method(&"_note"):
				bot.call(&"_note", "wasteland try: " + String(wb.fail_log[nf]).substr(0, 300))
			nf += 1
		wb.set_meta(&"nfail", nf)
		if wb.assists > int(wb.get_meta(&"noted", 0)):
			wb.set_meta(&"noted", wb.assists)
			if bot.has_method(&"_note"):
				bot.call(&"_note", "wasteland ASSIST %s" % (wb.fail_log.back() if not wb.fail_log.is_empty() else ""))
		return true
	return false


## The stage name ("" for any other scene): wasteland:<place>:<sub-area>, with ":wait" while the bot stands on purpose (the stuck check reads that).
static func context(scene: Node) -> String:
	# R57W begin
	if scene != null and scene.has_method(&"r57_walk_context"):
		return String(scene.call(&"r57_walk_context"))
	# R57W end
	if scene is WastelandRoom and (scene as WastelandRoom).rd.has("route"):
		var r: WastelandRoom = scene as WastelandRoom
		var wb: WastelandBot = r.get_node_or_null(^"WalkWastelandBot") as WastelandBot
		return "wasteland:%s:%s%s" % [String(r.rd.get("id", "")), r.sub, ":wait" if wb != null and wb.waiting else ""]
	return ""
