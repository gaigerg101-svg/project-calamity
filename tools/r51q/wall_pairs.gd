extends Node
## Run 51 lane Q (AUDIT 12, the den's wall moves): for each phase of the den and each hero x on the main floor (every 16 px), does a WALL LAUNCH pair exist
## (RimefangR46.r50_wall_pair_for: both faces on the hero's screen, 160..launch_max_px apart, no pillar between) and does a WALL SWIPE wall exist
## (the face nearest him within wall_max_px, in view)? Prints the coverage and the faces. Headless:
##   python tools/godot_slot.py --timeout 120 -- --headless --path . res://tools/r51q/wall_pairs.tscn


func _ready() -> void:
	F2Tunables.persist = false
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.set_value(F2Tunables.R49_DEN, true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	var room: Node2D = (load("res://rooms/snow/boss49/arena49.tscn") as PackedScene).instantiate() as Node2D
	room.name = "World"
	get_tree().root.add_child.call_deferred(room)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: RimefangR46 = room.get(&"boss") as RimefangR46
	if b == null:
		print("R51Q PAIRS no boss")
		get_tree().quit(1)
		return
	var sw: Dictionary = (RimefangR46.r46_data().get("moves", {}) as Dictionary).get("wall_swipe", {}) as Dictionary
	var wall_max: float = float(sw.get("wall_max_px", 220))
	for ph: int in [1, 2, 3]:
		b.phase = ph
		b.geo.load_phase(ph)
		b._apply_geo()
		var fs: Array[String] = []
		for f: Dictionary in b.geo.faces():
			fs.append("%s@%d%s" % [String(f.get("kind", "")), roundi((f["pos"] as Vector2).x), ("(" + String(f.get("pillar", "")) + ")") if String(f.get("pillar", "")) != "" else ""])
		var x0: float = b.geo.x_min()
		var x1: float = b.geo.x_max()
		var n: int = 0
		var launch_n: int = 0
		var swipe_n: int = 0
		var launch_x: Array[int] = []
		var swipe_x: Array[int] = []
		var x: float = x0
		while x <= x1:
			n += 1
			var hf: Vector2 = Vector2(x, b.floor_y)
			b._pos = Vector2(clampf(x + 300.0, x0, x1), b.floor_y)
			b.mv.clear()
			if not b.r50_wall_pair_for(hf).is_empty():
				launch_n += 1
				launch_x.append(roundi(x))
			var w: Dictionary = b.geo.wall_near(x)
			if not w.is_empty() and absf((w["pos"] as Vector2).x - x) <= wall_max:
				var wx: float = (w["pos"] as Vector2).x
				if wx >= x - 320.0 + 8.0 and wx <= x + 320.0 - 8.0:
					swipe_n += 1
					swipe_x.append(roundi(x))
			x += 16.0
		print("R51Q PAIRS phase %d floor %d..%d (%d hero spots): launch pair %d (%.0f %%) %s | swipe wall %d (%.0f %%) %s" % [ph, roundi(x0), roundi(x1), n, launch_n,
			100.0 * float(launch_n) / float(maxi(1, n)), _spans(launch_x), swipe_n, 100.0 * float(swipe_n) / float(maxi(1, n)), _spans(swipe_x)])
		print("R51Q FACES phase %d: %s (launch %d..%d px)" % [ph, " ".join(fs), roundi(R46Geo.LAUNCH_MIN_PX), roundi(b.geo.launch_max_px)])
	get_tree().quit(0)


func _spans(xs: Array[int]) -> String:
	var out: Array[String] = []
	var a: int = -1
	var p: int = -1
	for x: int in xs:
		if a < 0:
			a = x
		elif x != p + 16:
			out.append("%d-%d" % [a, p])
			a = x
		p = x
	if a >= 0:
		out.append("%d-%d" % [a, p])
	return "[" + ", ".join(out) + "]"
