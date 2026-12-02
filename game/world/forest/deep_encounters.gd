class_name DeepEncounters
extends Node2D
## Run 31 F: the Deep's encounters and finds, from rooms/forest/deep_encounters.json. Built by the Deep's ForestRoom, at room level.
## Run 32 L (GG: "in this more glowy night area things just spawn in, it's so forced"; docs/goal32/LEVEL_DESIGN.md rules 3-4):
##   * wave 0 STANDS in the room before he arrives: placed when its screen streams in (one screen ahead, off screen), still (wake_px)
##     until he comes near enough to see it. A screen leaving the window takes its unwoken, unkilled enemies with it (placed again).
##   * more waves only in a LOCKED, ANNOUNCED arena (gate_x >= 0): the exit gate stands from the start (he sees it from the way in);
##     when he passes trigger_x an entry gate grows out of the ground behind him; each later enemy comes in through an EnemyEntrance
##     ("entrance": "burrow" climbs out of the ground at its spot, "drop" comes down from the canopy; default: flyers drop, walkers burrow).
##   * an encounter without a gate has one wave (its enemies standing), never more.
##   encounters: [{id, chunk, trigger_x, gate_x (or -1), waves: [[{scene, x, y, entrance?}, ...], ...]}]  (x/y chunk-local)
##   caches: [{id, chunk, x, y, ichor}]  an IchorCache each.
##   finds: [{id, kind: "dash2", chunk, x, y}]  Run 35 M: a DashBurl each (the second dash charge; only with F2 FEEL > R35 DASH ON).
## log (tests): "place:<id>", "close:<id>", "spawn:<id>:<wave>", "open:<id>".

const PATH: String = "res://rooms/forest/deep_encounters.json"
const WAKE_PX: float = 260.0  ## a standing enemy acts once he is this near (x): on screen (half a screen is 320) before it moves
const ENTRY_BACK_PX: float = 40.0  ## the entry gate stands this far behind trigger_x
static var path_override: String = ""  ## tests

var room: ForestRoom = null
var encs: Array[Dictionary] = []
var log: Array[String] = []
var _chunk_index: Dictionary = {}  ## chunk id -> its index in room.stream.chunks


func _ready() -> void:
	var p: String = path_override if path_override != "" else PATH
	if not FileAccess.file_exists(p):
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary
	var x0s: Dictionary = {}
	var i: int = 0
	for c: Variant in (room.rd.get("chunks", []) as Array):
		var cid: String = String((c as Dictionary).get("id", ""))
		x0s[cid] = float((c as Dictionary).get("x0", 0.0))
		_chunk_index[cid] = i
		i += 1
	var fy: float = float(room.rd.get("floor_y", 320.0))
	for v: Variant in (d.get("encounters", []) as Array):
		var e: Dictionary = (v as Dictionary).duplicate(true)
		e["x0"] = float(x0s.get(String(e.get("chunk", "")), 0.0))
		e["wave"] = -1
		e["alive"] = []
		e["placed"] = []
		e["killed"] = {}
		e["done"] = false
		if float(e.get("gate_x", -1.0)) >= 0.0:
			var g: RootGate = RootGate.new()
			g.name = "Gate_" + String(e.get("id", ""))
			g.position = Vector2(float(e["x0"]) + float(e["gate_x"]), fy)
			add_child(g)
			e["gate"] = g
			var eg: RootGate = RootGate.new()
			eg.name = "Entry_" + String(e.get("id", ""))
			eg.start_open = true
			eg.position = Vector2(float(e["x0"]) + float(e.get("trigger_x", 0.0)) - ENTRY_BACK_PX, fy)
			add_child(eg)
			e["entry"] = eg
		encs.append(e)
	for v: Variant in (d.get("caches", []) as Array):
		var c: Dictionary = v as Dictionary
		var k: IchorCache = IchorCache.new()
		k.cache_id = String(c.get("id", ""))
		k.ichor = int(c.get("ichor", 6))
		k.position = Vector2(float(x0s.get(String(c.get("chunk", "")), 0.0)) + float(c.get("x", 0.0)), float(c.get("y", 320.0)))
		add_child(k)
	for v: Variant in (d.get("finds", []) as Array):  # Run 35 M: the second-wind burl (R35 DASH's second charge)
		var f: Dictionary = v as Dictionary
		if String(f.get("kind", "")) != "dash2" or not R35Move.dash_on():
			continue
		var b: DashBurl = DashBurl.new()
		b.find_id = String(f.get("id", ""))
		b.position = Vector2(float(x0s.get(String(f.get("chunk", "")), 0.0)) + float(f.get("x", 0.0)), float(f.get("y", 320.0)))
		add_child(b)


## The room's first frame (ForestRoom, right after the stream's warm): the standing enemies of the screens already in.
func place_now() -> void:
	for e: Dictionary in encs:
		if int(e["wave"]) < 0:
			_keep_standing(e)


func gated(e: Dictionary) -> bool:
	return e.has("gate")


func _chunk_live(e: Dictionary) -> bool:
	if room.stream == null:
		return false
	return room.stream.live.has(int(_chunk_index.get(String(e.get("chunk", "")), -1)))


func _physics_process(_d: float) -> void:
	if room == null or room.hero == null:
		return
	var hx: float = room.hero.global_position.x
	for e: Dictionary in encs:
		if bool(e["done"]):
			continue
		if F2Tunables.get_b(CheatsPage.GOD, false) and gated(e):  # the walkthrough (god, no fighting bot): the gates never hold it
			(e["gate"] as RootGate).open()
			(e["entry"] as RootGate).open()
		if not gated(e):  # one standing wave, nothing more comes: kept standing while its screen is in the window
			_keep_standing(e)
			continue
		var w: int = int(e["wave"])
		if w < 0:
			_keep_standing(e)
			if hx >= float(e["x0"]) + float(e.get("trigger_x", 0.0)) and bool(e.get("placed_once", false)):
				e["wave"] = 0
				e["alive"] = (e["placed"] as Array).duplicate()
				var eg: RootGate = e["entry"] as RootGate
				if hx > eg.global_position.x + 30.0 and not F2Tunables.get_b(CheatsPage.GOD, false):
					eg.close()
					if room.cam != null:
						room.cam.shake(2, 18)  # the arena is announced: a whole-pixel 2 px shake while the wall rises
				log.append("close:" + String(e.get("id", "")))
			continue
		var alive: Array = e["alive"]
		var any: bool = false
		for n: Variant in alive:
			if is_instance_valid(n) and not (n as IchorEnemy).dead:
				any = true
				break
		if any:
			continue
		var waves: Array = e.get("waves", []) as Array
		# R63G begin
		R63Grades.wave_cleared(String(e.get("id", "")), w, waves.size())  # Run 63 G (G1 / W5): a gated room's wave cleared pays (a no-op with the row OFF)
		# R63G end
		if w + 1 < waves.size():
			_enter(e, w + 1)
		else:
			e["done"] = true
			(e["gate"] as RootGate).open()
			(e["entry"] as RootGate).open()
			log.append("open:" + String(e.get("id", "")))


## Wave 0 stands in the room while its screen is in the stream's window (placed off screen as the screen streams in).
func _keep_standing(e: Dictionary) -> void:
	var placed: Array = e["placed"]
	var live: bool = _chunk_live(e)
	if live and placed.is_empty():
		var waves: Array = e.get("waves", []) as Array
		if waves.is_empty():
			return
		var list: Array = waves[0] as Array
		for k: int in list.size():
			if (e["killed"] as Dictionary).has(k):
				continue
			var n: IchorEnemy = _make(list[k] as Dictionary)
			if n == null:
				continue
			n.position = _spot(e, list[k] as Dictionary)
			n.wake_px = WAKE_PX
			n.set_meta(&"standing", true)
			n.set_meta(&"enc_k", k)
			n.tree_exiting.connect(_on_gone.bind(e, n))
			room.add_child(n)
			placed.append(n)
		e["placed_once"] = true
		log.append("place:" + String(e.get("id", "")))
	elif not live and not placed.is_empty():
		for n: Variant in placed:  # its screen left the window before he met them: they go with it (placed again when it comes back)
			if is_instance_valid(n) and not (n as IchorEnemy).dead:
				(n as IchorEnemy).set_meta(&"unplaced", true)
				(n as IchorEnemy).queue_free()
		placed.clear()


func _on_gone(e: Dictionary, n: IchorEnemy) -> void:
	if n.dead and not n.has_meta(&"unplaced"):
		(e["killed"] as Dictionary)[int(n.get_meta(&"enc_k", -1))] = true


func _spot(e: Dictionary, s: Dictionary) -> Vector2:
	return Vector2(float(e["x0"]) + float(s.get("x", 0.0)), float(s.get("y", room.rd.get("floor_y", 320.0))))


func _make(s: Dictionary) -> IchorEnemy:
	var ps: PackedScene = load(String(s.get("scene", ""))) as PackedScene
	if ps == null:
		return null
	return ps.instantiate() as IchorEnemy


## A later wave of a locked arena: each enemy through its entrance (seen coming in).
func _enter(e: Dictionary, w: int) -> void:
	e["wave"] = w
	var alive: Array = []
	for v: Variant in ((e.get("waves", []) as Array)[w] as Array):
		var s: Dictionary = v as Dictionary
		var n: IchorEnemy = _make(s)
		if n == null:
			continue
		var how: StringName = StringName(String(s.get("entrance", "")))
		if how == &"":
			var sc: String = String(s.get("scene", ""))
			how = &"drop" if (sc.contains("moth") or sc.contains("crow") or sc.contains("husk")) else &"burrow"
		var at: Vector2 = _spot(e, s)
		EnemyEntrance.bring(room, n, at, how, room.cam, _ground_at(at.x))
		alive.append(n)
	e["alive"] = alive
	log.append("spawn:%s:%d" % [String(e.get("id", "")), w])


## The painted ground under world x: the streamed screen's "Play" picture (the burrow's cover is cut from it).
func _ground_at(x: float) -> Sprite2D:
	if room.stream == null:
		return null
	for k: int in room.stream.live:
		var ch: Node2D = room.stream.live[k]
		if not is_instance_valid(ch):
			continue
		var c: Dictionary = room.stream.chunks[k]
		if x >= float(c.get("x0", 0.0)) and x < float(c.get("x1", 0.0)):
			return ch.get_node_or_null(^"Play") as Sprite2D
	return null
