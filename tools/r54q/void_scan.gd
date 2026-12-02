extends Node
## Run 54 lane Q: holes to the kill plane. Loads a SnowRoom / WastelandRoom (spawns off) and, chunk by chunk, tests the line just above the
## hero's kill plane (kill_y - 2) every 2 px for world solids (L_WORLD | L_ONEWAY). Every run of open columns at least the hero's width
## (12 px) is a hole a fall can reach the kill plane through (a hurt + a respawn). For each hole it climbs the centre column to the first solid
## and prints the open height; a hole whose open height is under the hero's body (46 px) is sealed above and cannot be entered.
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path . res://tools/r54q/void_scan.tscn -- --room=res://rooms/snow/ridge.tscn [--fix=on]
## Prints "R54Q HOLE room=<id> x=<x0>-<x1> w=<w> open_from_y=<y>" per hole and "R54Q VOIDSCAN room=<id> fix=<on|off> holes=<n> [x0-x1 ...]".

const STEP: float = 2.0
const HERO_W: float = 12.0
const HERO_H: float = 46.0


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	F2Tunables.register_r54()
	var fix: bool = _arg("fix", "off") == "on"
	F2Tunables.set_value(F2Tunables.R54_FIXES, fix)
	SnowRoom.spawn_on = false
	var path: String = _arg("room", "res://rooms/snow/ridge.tscn")
	var room: Node2D = (load(path) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child.call_deferred(room)
	for i: int in 6:
		await get_tree().physics_frame
	var hero: Node2D = room.get_node_or_null(^"Hero") as Node2D
	var st: AreaStream = room.get(&"stream") as AreaStream
	if hero == null or st == null:
		print("R54Q VOIDSCAN FAIL no hero / stream in ", path)
		get_tree().quit(1)
		return
	hero.set_physics_process(false)
	st.focus = null  # the scan moves the window itself (the stream would free every chunk far from the camera)
	var kill_y: float = float(hero.get(&"kill_y"))
	var top: float = float(room.get(&"room_top")) if room.get(&"room_top") != null else -400.0
	var room_w: float = float(st.chunks.back().get("x1", 0.0))
	var space: PhysicsDirectSpaceState2D = room.get_world_2d().direct_space_state
	var holes: Array[String] = []
	var plugs: Array = []
	var run0: float = -1.0
	var x: float = 0.0
	var loaded: int = -1
	while x <= room_w:
		var c: int = st.index_at(x)
		if c != loaded:
			for k: int in st.live.keys():
				if absi(k - c) > 1:
					(st.live[k] as Node).queue_free()
					st.live.erase(k)
			st.warm(x)
			loaded = c
			for i: int in 2:
				await get_tree().physics_frame
		var open: bool = not _solid(space, Vector2(x, kill_y - 2.0))
		if open and run0 < 0.0:
			run0 = x
		if (not open or x + STEP > room_w) and run0 >= 0.0:
			var x1: float = x - STEP if not open else x
			if x1 - run0 + STEP >= HERO_W:
				var cx: float = (run0 + x1) * 0.5
				var y: float = kill_y - 2.0
				while y > top and not _solid(space, Vector2(cx, y)):
					y -= STEP
				var h: float = kill_y - y
				if h >= HERO_H:
					holes.append("%d-%d" % [roundi(run0), roundi(x1)])
					plugs.append(_plug(space, room, run0, x1, kill_y))
					print("R54Q HOLE room=%s x=%d-%d w=%d open_from_y=%d" % [room.get(&"rd").get("id", path.get_file()) if room.get(&"rd") is Dictionary else path.get_file(), roundi(run0), roundi(x1), roundi(x1 - run0 + STEP), roundi(y)])
			run0 = -1.0
		x += STEP
	var rid: String = String((room.get(&"rd") as Dictionary).get("id", path.get_file())) if room.get(&"rd") is Dictionary else path.get_file()
	print("R54Q VOIDSCAN room=%s fix=%s kill_y=%d holes=%d %s" % [rid, "on" if fix else "off", roundi(kill_y), holes.size(), str(holes)])
	print("R54Q PLUGS %s" % JSON.stringify(plugs))
	get_tree().quit(0)


## A plug for one hole: its top 28 px under the floor of the nearest pit in the data (352 when none), as wide as the crack is at that line
## (the crack's walls lean, so the line under the floor can be wider than the hole at the kill plane), down to 440.
func _plug(space: PhysicsDirectSpaceState2D, room: Node2D, x0: float, x1: float, kill_y: float) -> Array:
	var top: float = 352.0
	var best: float = INF
	var rd: Dictionary = room.get(&"rd") as Dictionary if room.get(&"rd") is Dictionary else {}
	for pv: Variant in (rd.get("pits", []) as Array):
		var pt: Array = pv as Array
		var d: float = minf(absf(float(pt[0]) - x0), absf(float(pt[1]) - x1))
		if d < 80.0 and d < best:
			best = d
			top = minf(352.0, float(pt[2]) + 28.0)
	var cx: float = (x0 + x1) * 0.5
	var a: float = cx
	var b: float = cx
	var y: float = top + 2.0
	if not _solid(space, Vector2(cx, y)):
		while a > x0 - 80.0 and not _solid(space, Vector2(a - STEP, y)):
			a -= STEP
		while b < x1 + 80.0 and not _solid(space, Vector2(b + STEP, y)):
			b += STEP
	return [roundi(minf(a, x0) - 2.0), roundi(top), roundi(maxf(b, x1) + 2.0), roundi(kill_y + 32.0)]


func _solid(space: PhysicsDirectSpaceState2D, p: Vector2) -> bool:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = Actor.L_WORLD | Actor.L_ONEWAY
	return not space.intersect_point(q, 1).is_empty()
