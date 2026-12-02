class_name R63Gauntlet
extends Node2D
## Run 63 W (W4, WORLD > R63 WASTELAND; GG 1 Dec: "wastleland needs more enimies these areas are too easy and should have a few areas that force up
## those walls and do mini gaughtlents"). SnowLock's arena (game/world/snow/snow_lock.gd, Run 45) on the Wasteland's rooms, its rules kept:
##   * the exit wall STANDS from the start (he sees it ahead); passing `trigger_x` raises the entry wall behind him (36 ticks, nothing hurts meanwhile),
##     a checkpoint is set INSIDE, and the waves come in from above one wave at a time after a breather (SnowLock.BREATHER_F) once the last one is down;
##   * a death puts the waves back to the first (the ones that came in are freed): nothing heals in a room, so a longer fight must be fair (Run 24 lesson 5);
##   * the last foe down opens both walls and lights the exit's beacon (WORLD > R63 BEACONS' drawing in the Wasteland's ember; dim while it holds);
##   * he can always get out (Run 58 lesson 3): a wave with no kill for STALL_F ticks and no foe of it within NEAR_PX of him is spent (its foes are
##     taken away: one stuck out of reach never holds the walls), and the whole arena opens after CAP_F ticks whatever is left;
##   * in god mode (the walkthrough) the walls never hold; arriving inside or past a span (JUMP TO, a later checkpoint) leaves it open.
## The walls are SnowLock's IceGate drawings toned to the Wasteland's ash and rust (modulate; no new picture). Data: data/wasteland/r63_gauntlets.json
## {"<rd id>": [{id, x_in, trigger_x, x_out, floor_y, cp: [x, y], waves: [[{kind, x, y?}, ...], ...]}]}. OFF = nothing is added.

const PATH: String = "res://data/wasteland/r63_gauntlets.json"
const WALL_TONE: Color = Color("a08878")  ## the ice spires in ash and rust
const STALL_F: int = 30 * 60
const NEAR_PX: float = 520.0
const CAP_F: int = 120 * 60
static var path_override: String = ""  ## tests
static var on_override: int = -1
static var current: R63Gauntlet = null  ## the scene's arenas (the walk bot asks holds())


## The nearest living foe of a held arena (the walk bot walks to it and fights; a grenadier lobbing from the far wall is not "near").
static func nearest_foe(p: Vector2) -> Node2D:
	if current == null or not is_instance_valid(current):
		return null
	var best: Node2D = null
	for G: Dictionary in current.gauntlets:
		if bool(G.get("done", true)):
			continue
		for e: Variant in (G.get("alive", []) as Array):
			if is_instance_valid(e) and not (e as IchorEnemy).dead and (best == null or (e as Node2D).global_position.distance_to(p) < best.global_position.distance_to(p)):
				best = e as Node2D
	return best


## True while a sealed arena holds world x `x` (its walls up, its waves not done): the walk bot fights on instead of assisting through a wall.
static func holds(x: float) -> bool:
	if current == null or not is_instance_valid(current):
		return false
	for G: Dictionary in current.gauntlets:
		if not bool(G.get("done", true)) and int(G.get("wave", -1)) >= 0 and x >= float(G["x_in"]) - 8.0 and x <= float(G["x_out"]) + 8.0:
			return true
	return false

var room: Node2D = null  ## a WastelandRoom (hero, cam, rd, set_checkpoint)
var gauntlets: Array[Dictionary] = []
var log: Array[String] = []
var _first: bool = true


static func on() -> bool:
	if on_override >= 0:
		return on_override == 1
	return R63Scope.wasteland()


static func read(id: String) -> Array:
	var p: String = path_override if path_override != "" else PATH
	if not FileAccess.file_exists(p):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return ((d as Dictionary).get(id, []) as Array) if d is Dictionary else []


## One line in WastelandRoom._ready after its stream is up: the room's gauntlets (none = no node).
static func attach(r: Node2D) -> R63Gauntlet:
	if not on() or r == null:
		return null
	var rd: Dictionary = r.get(&"rd") as Dictionary if r.get(&"rd") is Dictionary else {}
	var id: String = String(rd.get("id", ""))
	var list: Array = read(id)
	var adds: Array = read_adds(id)
	if list.is_empty() and adds.is_empty():
		return null
	var n: R63Gauntlet = R63Gauntlet.new()
	n.name = "R63Gauntlet"
	n.room = r
	for v: Variant in list:
		n.gauntlets.append((v as Dictionary).duplicate(true))
	for a: Variant in adds:
		n.adds.append((a as Dictionary).duplicate(true))
	r.add_child(n)
	return n


static func read_adds(id: String) -> Array:
	var p: String = path_override if path_override != "" else PATH
	if not FileAccess.file_exists(p):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return (((d as Dictionary).get("adds", {}) as Dictionary).get(id, []) as Array) if d is Dictionary else []


var adds: Array[Dictionary] = []  ## foes added on his line outside the arenas: placed (standing) when he comes within ADD_PX (their chunk is streamed in)
const ADD_PX: float = 700.0


func _tick_adds(hx: float) -> void:
	for a: Dictionary in adds:
		if bool(a.get("placed", false)) or absf(hx - float(a.get("x", 0.0))) > ADD_PX:
			continue
		a["placed"] = true
		var path: String = WastelandItems.scene_path(String(a.get("kind", "")))
		if path == "" or not ResourceLoader.exists(path):
			continue
		var e: Node2D = (load(path) as PackedScene).instantiate() as Node2D
		if e == null:
			continue
		e.name = String(a.get("id", "R63Add"))
		e.position = Vector2(float(a.get("x", 0.0)), float(a.get("y", 320.0)))
		e.set_meta(&"r63_add", true)
		room.add_child(e)
		log.append("add:" + String(a.get("id", "")))


func _hero() -> Node2D:
	return room.get(&"hero") as Node2D if room != null else null


func _ready() -> void:
	current = self
	for G: Dictionary in gauntlets:
		var fy: float = float(G.get("floor_y", 320.0))
		var eg: IceGate = IceGate.new()
		eg.name = "Entry_" + String(G.get("id", ""))
		eg.start_open = true
		eg.position = Vector2(float(G["x_in"]), fy)
		eg.modulate = WALL_TONE
		add_child(eg)
		G["entry"] = eg
		var xg: IceGate = IceGate.new()
		xg.name = "Exit_" + String(G.get("id", ""))
		xg.position = Vector2(float(G["x_out"]), fy)
		xg.modulate = WALL_TONE
		add_child(xg)
		G["exit"] = xg
		var bc: R63Beacons.Beacon = R63Beacons.Beacon.new()  # the exit's beacon (W2's own: the lantern and its light shaft): dim while the walls hold, lit when they sink
		bc.name = "Beacon_" + String(G.get("id", ""))
		bc.area = "wasteland"
		bc.root = room
		bc.fixed_at = Vector2(float(G["x_out"]) + 40.0, fy)
		bc.lit_override = 0
		room.add_child.call_deferred(bc)  # (the room is still in its own _ready)
		G["beacon"] = bc
		G["wave"] = -1
		G["alive"] = []
		G["done"] = false
		G["wait"] = 0
		G["f"] = 0
		G["kill_f"] = 0
		G["kills"] = 0
	if not Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.connect(_on_hero_died)
	_place_embers.call_deferred()


## Lane A's burning drums (R63Ember: a light source on his line, group r63_glow) where data/wasteland/r63_gauntlets.json "embers" names them:
## the wire field's dark stretch (the lead 04:00) and one or two in each arena.
func _place_embers() -> void:
	var p: String = path_override if path_override != "" else PATH
	if room == null or not FileAccess.file_exists(p):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	var rd: Dictionary = room.get(&"rd") as Dictionary if room.get(&"rd") is Dictionary else {}
	var list: Array = (((d as Dictionary).get("embers", {}) as Dictionary).get(String(rd.get("id", "")), []) as Array) if d is Dictionary else []
	for v: Variant in list:
		var a: Array = v as Array
		R63Ember.place(room, Vector2(float(a[0]), float(a[1])))


static func _beacon_tex(lit: bool) -> Texture2D:
	var p: String = R63Beacons.ART % ["wasteland", "lit" if lit else "dim"]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _exit_tree() -> void:
	if Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.disconnect(_on_hero_died)


func _open(G: Dictionary, why: String) -> void:
	G["done"] = true
	(G["exit"] as IceGate).open()
	(G["entry"] as IceGate).open()
	var bc: R63Beacons.Beacon = G.get("beacon", null) as R63Beacons.Beacon
	if bc != null and is_instance_valid(bc):
		bc.lit_override = 1
	log.append("open:%s:%s" % [String(G.get("id", "")), why])
	print("R63W GAUNTLET %s open (%s) after %.1f s, kills %d" % [String(G.get("id", "")), why, float(int(G["f"])) / 60.0, int(G["kills"])])


func _physics_process(_d: float) -> void:
	var h: Node2D = _hero()
	if h == null:
		return
	var hx: float = h.global_position.x
	_tick_adds(hx)
	if _first:  # the room has put him where he starts by now: arriving inside or past a span leaves it open
		_first = false
		for G0: Dictionary in gauntlets:
			if hx > float(G0["trigger_x"]):
				G0["done"] = true
				(G0["entry"] as IceGate).queue_free()
				(G0["exit"] as IceGate).queue_free()
				var b0: R63Beacons.Beacon = G0.get("beacon", null) as R63Beacons.Beacon
				if b0 != null and is_instance_valid(b0):
					b0.lit_override = 1
	for G: Dictionary in gauntlets:
		if bool(G["done"]):
			continue
		var eg: IceGate = G["entry"] as IceGate
		var w: int = int(G["wave"])
		if F2Tunables.get_b(CheatsPage.GOD, false):  # the walkthrough (god, no fighting bot): the walls never hold it
			_open(G, "god")
			continue
		if w < 0:
			if hx >= float(G["trigger_x"]) and hx < float(G["x_out"]) - 40.0:
				G["wave"] = 0
				G["wait"] = SnowLock.BREATHER_F / 2
				eg.close()
				var cp: Array = G.get("cp", [float(G["x_in"]) + 70.0, float(G.get("floor_y", 320.0))]) as Array
				if room.has_method(&"set_checkpoint"):
					room.call(&"set_checkpoint", Vector2(float(cp[0]), float(cp[1]) - 2.0), "r63g_" + String(G.get("id", "")))
				log.append("close:" + String(G.get("id", "")))
				print("R63W GAUNTLET %s close" % String(G.get("id", "")))
			continue
		G["f"] = int(G["f"]) + 1
		if int(G["f"]) >= CAP_F:
			_free_wave(G)
			_open(G, "cap")
			continue
		var n_alive: int = _alive_n(G)
		if n_alive > 0:
			G["kill_f"] = int(G["kill_f"]) + 1
			if int(G["kill_f"]) >= STALL_F and not _any_near(G, h):  # a wave that cannot be finished never holds the walls
				_free_wave(G)
				log.append("stall:%s:%d" % [String(G.get("id", "")), w])
			continue
		var waves: Array = G.get("waves", []) as Array
		if w >= 1 and int(G.get("paid", 0)) < w:  # lane G's grades (a no-op with R63 GRADES OFF): a wave cleared pays once per game
			G["paid"] = w
			R63Grades.wave_cleared(String(G.get("id", "")), w - 1, waves.size())
		if int(G["wait"]) > 0:  # the breather: the last one is down, the next comes in after a pause
			G["wait"] = int(G["wait"]) - 1
			continue
		if w < waves.size():
			_enter(G, w)
		else:
			_open(G, "cleared")


func _alive_n(G: Dictionary) -> int:
	var n: int = 0
	var keep: Array = []
	for e: Variant in (G["alive"] as Array):
		if is_instance_valid(e) and not (e as IchorEnemy).dead:
			n += 1
			keep.append(e)
		else:
			G["kills"] = int(G["kills"]) + 1
			G["kill_f"] = 0
	G["alive"] = keep
	return n


func _any_near(G: Dictionary, h: Node2D) -> bool:
	for e: Variant in (G["alive"] as Array):
		if is_instance_valid(e) and (e as Node2D).global_position.distance_to(h.global_position) <= NEAR_PX:
			return true
	return false


func _free_wave(G: Dictionary) -> void:
	for e: Variant in (G["alive"] as Array):
		if is_instance_valid(e):
			(e as Node).queue_free()
	G["alive"] = []


func _enter(G: Dictionary, w: int) -> void:
	var alive: Array = []
	var fy: float = float(G.get("floor_y", 320.0))
	for v: Variant in ((G.get("waves", []) as Array)[w] as Array):
		var s: Dictionary = v as Dictionary
		var path: String = WastelandItems.scene_path(String(s.get("kind", "")))
		if path == "" or not ResourceLoader.exists(path):
			continue
		var n: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
		if n == null:
			continue
		n.set_meta(&"r63_gauntlet", String(G.get("id", "")))
		EnemyEntrance.bring(room, n, Vector2(float(s.get("x", 0.0)), float(s.get("y", fy))), &"drop", room.get(&"cam") as PixelCamera, null)
		alive.append(n)
	G["alive"] = alive
	G["wave"] = w + 1
	G["wait"] = SnowLock.BREATHER_F
	G["kill_f"] = 0
	log.append("spawn:%s:%d" % [String(G.get("id", "")), w])


## A death while an arena runs: the foes that came in are freed, the waves start again from the first (he returns to the checkpoint inside).
func _on_hero_died(_pos: Vector2) -> void:
	for G: Dictionary in gauntlets:
		if bool(G["done"]) or int(G["wave"]) < 0:
			continue
		_free_wave(G)
		G["wave"] = 0
		G["wait"] = SnowLock.BREATHER_F * 2
		G["kill_f"] = 0
		log.append("reset:" + String(G.get("id", "")))
