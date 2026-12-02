extends RefCounted
## Run 63 K (C1: "everything dies way too quickly"): a READ-ONLY walk probe for the hits-to-kill and room-seconds table. The walk loads it by path:
##   python tools/bots/walkthrough.py --build=c1 --start=<forest_s1|snow_s1|wasteland_w1> --stop_at=<ctx> --dmg=1 --nogod=1 --nocap=1 --fast=1
##     --class=<sword|magic|bow> --probe=res://tools/r63k/c1_probe.gd   (env R63K_OUT = an absolute file for the rows; R63K_WEAPON = ferrum|arcanum|sagitta)
## It never drives. With R63K_WEAPON set it puts that weapon in his hand at every new scene (a JUMP TO start after the spar keeps the beat's class:
## Run 62 NEXT 8c) and owns it in the chain; every scene's first tick prints the weapon in hand (Run 61 lesson 1).
## Rows (one line each, flushed): ARRIVAL, SCENE, ROOM (a new room key: the scene + its checkpoint id, else its 640 px screen), KILL (kind, blows = the foe's
## hits_taken, seconds first blow -> death, room), HURT (room, nearest kind), DEATH (room). tools/r63k/c1_sum.py makes the table from them.

var walk: Node = null
var _f: FileAccess = null
var _t: int = 0
var _scene_id: int = 0
var _room: String = ""
var _want: StringName = &""
var _seen: Dictionary = {}  ## enemy instance id -> {kind, first_t, hits, room}
var _hero: Hero = null


func attach(w: Node) -> void:
	walk = w
	var path: String = OS.get_environment("R63K_OUT")
	if path == "":
		path = "user://r63k_c1_probe.txt"
	_f = FileAccess.open(path, FileAccess.WRITE)
	_want = StringName(OS.get_environment("R63K_WEAPON"))
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(_on_died)
	_row("# R63K C1 probe weapon=%s god=%s dmg_x=%s combat_row=%s" % [String(_want), str(F2Tunables.get_b(CheatsPage.GOD, false)),
		str(F2Tunables.get_f(CheatsPage.DAMAGE_X, 1.0)), str(_combat_on())])


func _combat_on() -> bool:
	if F2Tunables.has(&"r63_combat"):
		return F2Tunables.get_b(&"r63_combat", false)
	return false


func _row(s: String) -> void:
	if _f != null:
		_f.store_line("%d %s" % [_t, s])
		_f.flush()


func tick(scene: Node) -> void:
	_t += 1
	if scene == null:
		return
	var h: Hero = scene.get(&"hero") as Hero if &"hero" in scene else null
	if h == null:
		h = scene.get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null:
		return
	_hero = h
	if scene.get_instance_id() != _scene_id:
		_scene_id = scene.get_instance_id()
		_put_weapon(h)
		_row("SCENE %s weapon=%s level=%d max_hp=%d hp=%d" % [scene.scene_file_path.get_file(), String(Loadout.weapon), Loadout.level(), h.max_hp, h.hp])
	var cp: String = str(scene.get(&"cp_id")) if &"cp_id" in scene else ""
	var room: String = scene.scene_file_path.get_file().get_basename() + ":" + (cp if cp != "" and cp != "<null>" else "x" + str(int(h.global_position.x / 640.0)))
	if room != _room:
		_room = room
		_row("ROOM %s x=%d" % [room, int(h.global_position.x)])
	for n: Node in scene.get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or not is_instance_valid(e):
			continue
		var id: int = e.get_instance_id()
		if not _seen.has(id):
			_seen[id] = {"kind": String(e.enemy_id), "first_t": -1, "hits": 0, "room": "", "hp": e.health.max_hp, "done": false}
		var s: Dictionary = _seen[id]
		if bool(s["done"]):
			continue
		if e.hits_taken > 0 and int(s["first_t"]) < 0:
			s["first_t"] = _t
			s["room"] = _room
		s["hits"] = e.hits_taken
		if e.dead:
			s["done"] = true
			_row("KILL kind=%s blows=%d secs=%.2f hp=%d blocked=%d room=%s" % [s["kind"], e.hits_taken,
				float(_t - int(s["first_t"])) / 60.0 if int(s["first_t"]) >= 0 else -1.0, int(s["hp"]), e.blocked_hits, String(s["room"]) if String(s["room"]) != "" else _room])


func _put_weapon(h: Hero) -> void:
	if _want == &"":
		return
	if Chain.gates() and not Chain.owns(_want):
		Chain.grant(_want)
	Loadout.set_value("weapon", _want)
	if h.combat != null:
		h.combat.select_weapon(_want)


func _nearest_kind() -> String:
	if _hero == null or not is_instance_valid(_hero):
		return "?"
	var kind: String = "hazard"
	var best: float = 140.0
	for n: Node in _hero.get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e):
			continue
		var d: float = e.global_position.distance_to(_hero.global_position)
		if d < best:
			best = d
			kind = String(e.get(&"enemy_id")) if e.get(&"enemy_id") != null else String(e.name)
	return kind


func _on_hurt(_pos: Vector2, dmg: int) -> void:
	_row("HURT room=%s kind=%s dmg=%d hp=%d" % [_room, _nearest_kind(), dmg, _hero.hp if _hero != null and is_instance_valid(_hero) else -1])


func _on_died(_pos: Vector2) -> void:
	_row("DEATH room=%s" % _room)
