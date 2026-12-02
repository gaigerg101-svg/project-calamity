class_name SnowItems
extends RefCounted
## Run 37 W: the factory for the Snow chunk's `items` ([{k, x, y, ...}], chunk-local px): one node per thing that needs one. Data only; the look
## of each is a few whole-pixel rects in the palette (lane A's painted kit replaces the drawn stand-ins by name when it lands).
##   ring (SnowHook)  lantern (SnowLantern)  pole (SnowPole)  shrine (SnowShrine)  slot (StorySlot)  spawn (an enemy scene or a named marker)
##   crumble / icicle / thin_ice (the hazards)


static func make(it: Dictionary, chunk: Node2D, room: SnowRoom) -> Node2D:
	it = SnowEnemies.placed(it)  # Run 40 E hook (lead 18:12): data/snow/enemies.json "_overlay" moves / wakes a spawn by its id; any other item comes back as it was
	# R53 begin
	it = R53Flow.placed(it, room)  # Run 53 lane F: data/flow_r53/snow/<id>.json "spawns" (FLOW_AUDIT), only where R53 FLOW acts; else as it was
	# R53 end
	var k: String = String(it.get("k", ""))
	var n: Node2D = null
	match k:
		"ring":
			var h: SnowHook = SnowHook.new()
			h.name = "Ring%d" % chunk.get_child_count()
			n = h
		"lantern":
			var l: SnowLantern = SnowLantern.new()
			l.lantern_id = String(it.get("id", ""))
			n = l
		"pole":
			n = SnowPole.new()
		"shrine":
			var s: SnowShrine = SnowShrine.new()
			s.shrine_id = String(it.get("id", "shrine"))
			n = s
		"slot":
			var m: StorySlot = StorySlot.new()
			m.slot_id = String(it.get("id", ""))
			n = m
		"spawn":
			n = _spawn(it, chunk, room)
		"brazier":
			var b: SnowBrazier = SnowBrazier.new()
			b.brazier_id = String(it.get("id", ""))
			n = b
		"crumble":
			n = SnowCrumble.make(it)
		"icicle":
			n = SnowIcicle.make(it)
		"thin_ice":
			n = SnowThinIce.make(it)
		"seal":
			n = SnowSeal.make(it)  # Run 42 A: the exam yard's ice seal (null unless F2 R42 NEW ASSETS is ON)
	if n == null:
		return null
	n.position = Vector2(float(it.get("x", 0.0)), float(it.get("y", 0.0)))
	chunk.add_child(n)
	return n


## An enemy: E's scene when data/snow/enemies.json names one that exists (a put-down one stays down while the place lasts), else a named marker.
static func _spawn(it: Dictionary, chunk: Node2D, room: SnowRoom) -> Node2D:
	var kind: String = String(it.get("kind", ""))
	var key: String = "%s:%s" % [chunk.name, String(it.get("id", kind))]
	if SnowRoom.killed.has(key) or not SnowRoom.spawn_on:
		return null
	var path: String = SnowRoom.enemy_scene_path(kind)
	if path != "" and ResourceLoader.exists(path):
		var ps: PackedScene = SnowRoom.enemy_cache.get(path, null) as PackedScene
		if ps == null:
			ps = load(path) as PackedScene
			SnowRoom.enemy_cache[path] = ps
		var e: Node2D = ps.instantiate() as Node2D
		if e != null:
			e.set_meta(&"snow_key", key)
			if it.has("wake"):
				e.set(&"wake_px", float(it["wake"]))  # E's IchorEnemy: stands still until he is this close
			return e
	var mk: Marker2D = Marker2D.new()
	mk.name = "Spawn_%s" % kind
	mk.set_meta(&"snow_kind", kind)
	return mk
