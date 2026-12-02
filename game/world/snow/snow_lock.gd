class_name SnowLock
extends Node2D
## Run 45 W (the lead 15:20: the Snow lock is back in scope): a locked, announced arena in the Snow, built beside DeepEncounters (the Forest's) from data/snow/locks.json, owned by F2 WORLD > R45 ARENA LOCKS.
##   * the exit gate (IceGate: two ice spires) STANDS from the start, so he sees the wall ahead; when he passes `trigger_x` the entry gate rises out of the floor behind him (snow dust, ice chips, a heavy shake: the
##     rise is 36 ticks and nothing hurts him meanwhile), a checkpoint is set INSIDE the arena (a death returns him there, never outside it), and the enemies already standing in the span are wave 0;
##   * later waves come in from above, one at a time (`drop`: a flyer glides down, a walker falls and lands), after a breather of BREATHER_F ticks once the last one is down; a death puts the waves back to the
##     standing ones (the dynamic enemies are freed, the breather restarts: nothing heals in a room, so a longer fight must be fair);
##   * the last enemy down opens both gates (they sink: a light shake). In god mode (the walkthrough) the gates never hold; arriving INSIDE the span (JUMP TO, a later checkpoint) leaves the lock open.
##   locks: {"<layout key>": [{id, x_in, trigger_x, x_out, floor_y, cp: [x, y], waves: [[{kind, x, y?}, ...], ...]}]} (world px; waves[0] is documentation: the enemies already standing between x_in and x_out)
## log (tests): "close:<id>", "spawn:<id>:<wave>", "open:<id>", "reset:<id>".

const PATH: String = "res://data/snow/locks.json"
const BREATHER_F: int = 60
const SPAN_PAD: float = 20.0
static var path_override: String = ""  ## tests

var room: SnowRoom = null
var locks: Array[Dictionary] = []
var log: Array[String] = []
var _first: bool = true


## One line in SnowRoom._ready after the stream is up: the room's locks (none = no node).
static func attach(r: SnowRoom) -> SnowLock:
	if not LockTrunk.on():
		return null
	var p: String = path_override if path_override != "" else PATH
	if not FileAccess.file_exists(p):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not d is Dictionary:
		return null
	var list: Array = (d as Dictionary).get(layout_key(r), []) as Array
	if list.is_empty():
		return null
	var n: SnowLock = SnowLock.new()
	n.name = "SnowLock"
	n.room = r
	for v: Variant in list:
		n.locks.append((v as Dictionary).duplicate(true))
	r.add_child(n)
	return n


## "trail" for Run 37's layout, "trail_r38" for the shaped one (the chunk ids carry it): the lock x's belong to one layout.
static func layout_key(r: SnowRoom) -> String:
	var id: String = String(r.rd.get("id", "trail"))
	var chunks: Array = r.rd.get("chunks", []) as Array
	if not chunks.is_empty() and String((chunks[0] as Dictionary).get("id", "")).contains("_r38"):
		return id + "_r38"
	return id


func _ready() -> void:
	for L: Dictionary in locks:
		var fy: float = float(L.get("floor_y", room.rd.get("floor_y", 320.0)))
		var eg: IceGate = IceGate.new()
		eg.name = "Entry_" + String(L.get("id", ""))
		eg.start_open = true
		eg.position = Vector2(float(L["x_in"]), fy)
		add_child(eg)
		L["entry"] = eg
		var xg: IceGate = IceGate.new()
		xg.name = "Exit_" + String(L.get("id", ""))
		xg.position = Vector2(float(L["x_out"]), fy)
		add_child(xg)
		L["exit"] = xg
		L["wave"] = -1
		L["alive"] = []
		L["done"] = false
		L["wait"] = 0
	if not Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.connect(_on_hero_died)


func _exit_tree() -> void:
	if Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.disconnect(_on_hero_died)


func _physics_process(_d: float) -> void:
	if room == null or room.hero == null:
		return
	var hx: float = room.hero.global_position.x
	if _first:  # the room has put him where he starts by now: arriving inside or beyond a span (JUMP TO, a later checkpoint) leaves its lock open
		_first = false
		for L0: Dictionary in locks:
			if hx > float(L0["trigger_x"]):
				L0["done"] = true
				(L0["entry"] as IceGate).queue_free()
				(L0["exit"] as IceGate).queue_free()
	for L: Dictionary in locks:
		if bool(L["done"]):
			continue
		var eg: IceGate = L["entry"] as IceGate
		var xg: IceGate = L["exit"] as IceGate
		if F2Tunables.get_b(CheatsPage.GOD, false):  # the walkthrough (god, no fighting bot): the gates never hold it
			eg.open()
			xg.open()
			L["done"] = true
			continue
		var w: int = int(L["wave"])
		if w < 0:
			if hx >= float(L["trigger_x"]) and hx < float(L["x_out"]) - 40.0:
				L["wave"] = 0
				L["alive"] = _standing(L)
				L["wait"] = BREATHER_F
				eg.close()
				var cp: Array = L.get("cp", [float(L["x_in"]) + 70.0, float(L.get("floor_y", 320.0))]) as Array
				room.set_checkpoint(Vector2(float(cp[0]), float(cp[1]) - 2.0), "lock_" + String(L.get("id", "")))
				log.append("close:" + String(L.get("id", "")))
			continue
		if _any_alive(L):
			continue
		# R63W begin: lane G's grades (STORY > R63 GRADES; a no-op OFF): a wave cleared pays once per game
		if int(L.get("r63_paid", -1)) < w:
			L["r63_paid"] = w
			R63Grades.wave_cleared(String(L.get("id", "")), w, (L.get("waves", []) as Array).size())
		# R63W end
		if int(L["wait"]) > 0:  # the breather: the last one is down, the next comes in after a pause
			L["wait"] = int(L["wait"]) - 1
			continue
		var waves: Array = L.get("waves", []) as Array
		if w + 1 < waves.size():
			_enter(L, w + 1)
		else:
			L["done"] = true
			xg.open()
			eg.open()
			log.append("open:" + String(L.get("id", "")))


func _any_alive(L: Dictionary) -> bool:
	for n: Variant in (L["alive"] as Array):
		if is_instance_valid(n) and not (n as IchorEnemy).dead:
			return true
	return false


## The enemies standing between the gates when the arena begins: wave 0.
func _standing(L: Dictionary) -> Array:
	var out: Array = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead or e.has_meta(&"snow_lock") or e.is_queued_for_deletion():
			continue
		if e.global_position.x >= float(L["x_in"]) - SPAN_PAD and e.global_position.x <= float(L["x_out"]) + SPAN_PAD:
			out.append(e)
	return out


func _enter(L: Dictionary, w: int) -> void:
	L["wave"] = w
	var alive: Array = []
	var fy: float = float(L.get("floor_y", room.rd.get("floor_y", 320.0)))
	for v: Variant in ((L.get("waves", []) as Array)[w] as Array):
		var s: Dictionary = v as Dictionary
		var path: String = SnowRoom.enemy_scene_path(String(s.get("kind", "")))
		if path == "" or not ResourceLoader.exists(path):
			continue
		var n: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
		if n == null:
			continue
		n.set_meta(&"snow_lock", String(L.get("id", "")))
		EnemyEntrance.bring(room, n, Vector2(float(s.get("x", 0.0)), float(s.get("y", fy))), &"drop", room.cam, null)
		alive.append(n)
	L["alive"] = alive
	L["wait"] = BREATHER_F
	log.append("spawn:%s:%d" % [String(L.get("id", "")), w])


## A death while an arena is running: the enemies that came in are freed, the waves go back to the standing ones, the breather restarts. He returns to the checkpoint inside (SnowRoom._on_hero_died).
func _on_hero_died(_pos: Vector2) -> void:
	for L: Dictionary in locks:
		if bool(L["done"]) or int(L["wave"]) < 0:
			continue
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			if n.has_meta(&"snow_lock") and String(n.get_meta(&"snow_lock")) == String(L.get("id", "")):
				n.queue_free()
		L["wave"] = 0
		L["alive"] = _standing(L)
		L["wait"] = BREATHER_F * 2
		log.append("reset:" + String(L.get("id", "")))
