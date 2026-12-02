extends Node
## Run 53 lane F: the per-tick FEEL log (camera + hits), a node on the root beside the R52 room observer (tools/r53f/walk_feel.tscn).
## Every physics tick AFTER the camera (priority 300): one JSON array line to --feel_out=<abs file>:
##   ["c", t, room, cam_x, cam_y, off_x, off_y, hero_x, hero_y, state, on_floor]   (cam = PixelCamera.base_pos(), off = its shake offset)
## and one object line per event:
##   {"k":"hit", t, room, victim, weight, kind, hf_freeze, cr_freeze, push, shake, dmg, tier}   (HitFeedback.log + Crunch.log rows of this tick)
##   {"k":"knock", t, room, victim, dx, ticks}   the victim's measured x travel from the hit to the end of its freeze + push (whole px)
##   {"k":"hurt", t, room, dmg}   the hero was hurt (Events.hero_hurt)
##   {"k":"land", t, room, dy_floor}   the hero landed on a floor dy px from the last floor he stood on
## --feel_pics=<abs dir>: a picture every tick of the first --feel_pics_max (6) landings with |dy_floor| >= 20 px: 6 ticks before, 18 after,
## into <dir>/<room>_land<k>/<tick>.png (the same landings ON and OFF: the bot walks the same route).

const PRE: int = 6
const POST: int = 30
const LAND_PX: float = 20.0

var out_path: String = ""
var pics_dir: String = ""
var pics_max: int = 6
var hits_max: int = 0  ## --feel_hits=<n>: also a picture every tick round the first n heavy blows / kills on a heavy-weight enemy (6 before, 18 after)
var _hit_caps: int = 0
var enemy_win: String = ""
var need_max: float = 30.0
var _last_hero: Vector2 = Vector2.INF
var _warp_caps: int = 0
var _enemy_done: bool = false
var _f: FileAccess = null
var _t: int = 0
var _hf_tick: int = -1
var _cr_tick: int = -1
var _pending: Array[Dictionary] = []
var _floor_y: float = NAN
var _ring: Array[Image] = []
var _cap_left: int = 0
var _cap_name: String = ""
var _cap_i: int = 0
var _caps: int = 0


func _ready() -> void:
	process_physics_priority = 300
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--feel_out="):
			out_path = a.substr(11)
		elif a.begins_with("--feel_pics="):
			pics_dir = a.substr(12)
		elif a.begins_with("--feel_pics_max="):
			pics_max = int(a.substr(16))
		elif a.begins_with("--feel_need_max="):
			need_max = float(a.substr(16))  # landings that need a re-frame up to this many px (default 30: J-09's band; 400 catches a hook warp)
		elif a.begins_with("--feel_hits="):
			hits_max = int(a.substr(12))
		elif a.begins_with("--feel_enemy="):
			enemy_win = a.substr(13)  # a name fragment: one picture window the first time such an enemy is within 260 px of him
	if out_path != "":
		_f = FileAccess.open(out_path, FileAccess.WRITE)
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_landed.connect(_on_landed)
	Events.hero_respawned.connect(_on_respawned)


func _room() -> String:
	var cs: Node = get_tree().current_scene
	if cs == null:
		return ""
	var r: Variant = cs.get(&"rd")
	if r is Dictionary and (r as Dictionary).has("id"):
		return String((r as Dictionary)["id"])
	return String(cs.scene_file_path.get_file().get_basename())


func _line(v: Variant) -> void:
	if _f != null:
		_f.store_line(JSON.stringify(v))


func _on_hurt(_pos: Vector2, damage: int) -> void:
	_line({"k": "hurt", "t": _t, "room": _room(), "dmg": damage})


## A respawn (a pit, a hazard): a picture window round it (the death beat's hold and the view's return), at most --feel_resp=<n> (default 2).
var resp_max: int = 2
var _resp_caps: int = 0


func _on_respawned(pos: Vector2) -> void:
	_line({"k": "respawn", "t": _t, "room": _room(), "x": roundi(pos.x), "y": roundi(pos.y)})
	if pics_dir != "" and _resp_caps < resp_max and _cap_left <= 0:
		_resp_caps += 1
		_start_cap("%s_resp%d" % [_room(), _resp_caps], {"vx": roundi(pos.x), "vy": roundi(pos.y)}, 1)


func _on_landed(pos: Vector2, _fall_speed: float) -> void:
	var dy: float = 0.0 if is_nan(_floor_y) else pos.y - _floor_y
	_line({"k": "land", "t": _t, "room": _room(), "dy_floor": roundi(dy), "x": roundi(pos.x)})
	var need: float = 0.0  # how far the view must re-frame for this floor (his y - 24 against the view's y now): 12-30 px is where Run 20's carry snapped (J-09)
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam is PixelCamera:
		need = (pos.y - 24.0) - float((cam as PixelCamera).base_pos().y)
	if pics_dir != "" and absf(dy) >= LAND_PX and absf(need) > 12.0 and absf(need) <= need_max and (need_max <= 30.0 or absf(need) > 100.0) and _caps < pics_max and _cap_left <= 0:
		_caps += 1
		_start_cap("%s_land%d" % [_room(), _caps], {"need": roundi(need), "dy_floor": roundi(dy)}, 1)


## A picture window: the ring's PRE ticks before, POST after. `ahead` = 1 when called inside the hero's tick (a landing: my tick has not run yet).
func _start_cap(cname: String, meta: Dictionary, ahead: int = 0) -> void:
	_cap_name = cname
	_cap_left = POST
	_cap_i = 0
	var d: String = pics_dir.path_join(_cap_name)
	DirAccess.make_dir_recursive_absolute(d)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var m: Dictionary = meta.duplicate()
	m["t"] = _t + ahead
	m["room"] = _room()
	m["first_tick"] = _t + ahead - PRE - 1  # frame i shows tick first_tick + i (a viewport image is the last rendered frame)
	if cam is PixelCamera:
		var b: Vector2i = (cam as PixelCamera).base_pos()
		m["cam"] = [b.x, b.y]
	var mf: FileAccess = FileAccess.open(d.path_join("meta.json"), FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(m))
		mf.close()
	for im: Image in _ring:  # the ticks before
		im.save_png(d.path_join("%04d.png" % _cap_i))
		_cap_i += 1


func _physics_process(_d: float) -> void:
	_t += 1
	var tree: SceneTree = get_tree()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	var room: String = _room()
	if hero != null and need_max > 30.0 and _last_hero != Vector2.INF and hero.global_position.distance_to(_last_hero) >= 100.0 and pics_dir != "" and _cap_left <= 0 and _warp_caps < 2:
		_warp_caps += 1  # a warp (the bot's ASSIST, a respawn): the view's catch-up, per tick
		_start_cap("%s_warp%d" % [room, _warp_caps], {"vx": roundi(hero.global_position.x), "vy": roundi(hero.global_position.y)})
	if hero != null:
		_last_hero = hero.global_position
	if cam is PixelCamera and hero != null:
		var pc: PixelCamera = cam as PixelCamera
		var b: Vector2i = pc.base_pos()
		var fl: bool = (hero as CharacterBody2D).is_on_floor() if hero is CharacterBody2D else false
		if fl:
			_floor_y = hero.global_position.y
		_line(["c", _t, room, b.x, b.y, pc.shake_now.x, pc.shake_now.y, roundi(hero.global_position.x), roundi(hero.global_position.y), String(hero.get(&"state")), fl])
	# hits landed this tick (HitFeedback runs first, then Impact.land -> Crunch.land)
	var hf: Dictionary = {}
	if not HitFeedback.log.is_empty():
		var r: Dictionary = HitFeedback.log[HitFeedback.log.size() - 1]
		if int(r.get("tick", -1)) != _hf_tick and r.has("damage"):
			_hf_tick = int(r.get("tick", -1))
			hf = r
	var cr: Dictionary = {}
	if not Crunch.log.is_empty():
		var c: Dictionary = Crunch.log[Crunch.log.size() - 1]
		if int(c.get("tick", -1)) != _cr_tick:
			_cr_tick = int(c.get("tick", -1))
			cr = c
	if not hf.is_empty() or not cr.is_empty():
		var vname: String = String(hf.get("victim", cr.get("victim", "")))
		_line({"k": "hit", "t": _t, "room": room, "victim": vname, "weight": String(hf.get("weight", "")), "kind": String(cr.get("kind", "")),
			"hf_freeze": int(hf.get("freeze", -1)), "cr_freeze": int(cr.get("freeze", -1)), "push": int(cr.get("push", -1)), "shake": int(cr.get("shake", -1)),
			"dmg": int(hf.get("damage", -1)), "tier": String(hf.get("tier", ""))})
		var v: Node2D = _victim_by_name(vname)
		var hk: String = String(cr.get("kind", ""))
		if pics_dir != "" and _hit_caps < hits_max and _cap_left <= 0 and v != null and String(hf.get("weight", "")) == "heavy" and hk in ["finisher", "kill", "special", "kick"]:
			_hit_caps += 1
			_start_cap("%s_hit%d_%s" % [room, _hit_caps, hk], {"victim": vname, "kind": hk, "vx": roundi(v.global_position.x), "vy": roundi(v.global_position.y)})
		if v != null:
			var wait: int = maxi(int(hf.get("freeze", 0)), int(cr.get("freeze", 0))) + int(Crunch.cfg().get("push_ticks", 6)) + 4
			_pending.append({"v": v, "x0": v.global_position.x, "end": _t + wait, "ticks": wait, "name": vname, "room": room})
	for i: int in range(_pending.size() - 1, -1, -1):
		var p: Dictionary = _pending[i]
		if _t >= int(p["end"]):
			var v: Node2D = p["v"] as Node2D
			if is_instance_valid(v):
				_line({"k": "knock", "t": _t, "room": String(p["room"]), "victim": String(p["name"]), "dx": roundi(v.global_position.x - float(p["x0"])), "ticks": int(p["ticks"])})
			_pending.remove_at(i)
	if enemy_win != "" and hero != null:  # the drawing every near enemy shows this tick (a loop's ticks per drawing, measured)
		for e2: Node in tree.get_nodes_in_group(&"enemies"):
			if e2 is Node2D and e2.has_method(&"_frame_index") and (e2 as Node2D).global_position.distance_to(hero.global_position) < 420.0:
				_line(["e", _t, room, String(e2.name), String(e2.get(&"clip")), int(e2.call(&"_frame_index"))])
	if enemy_win != "" and not _enemy_done and pics_dir != "" and _cap_left <= 0 and hero != null:
		for e: Node in tree.get_nodes_in_group(&"enemies"):
			if e is Node2D and (enemy_win == "*" or String(e.name).contains(enemy_win)) and (e as Node2D).global_position.distance_to(hero.global_position) < 260.0:
				_enemy_done = true
				var ep: Vector2 = (e as Node2D).global_position
				_start_cap("%s_enemy_%s" % [room, String(e.name)], {"victim": String(e.name), "vx": roundi(ep.x), "vy": roundi(ep.y)})
				break
	_pics()
	if _f != null and _t % 600 == 0:
		_f.flush()


func _victim_by_name(n: String) -> Node2D:
	if n == "":
		return null
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		if e.name == n and e is Node2D:
			return e as Node2D
	return null


func _pics() -> void:
	if pics_dir == "" or (_caps >= pics_max and _hit_caps >= hits_max and _resp_caps >= resp_max and (enemy_win == "" or _enemy_done) and (need_max <= 30.0 or _warp_caps >= 2) and _cap_left <= 0):
		return
	var im: Image = get_viewport().get_texture().get_image()
	if _cap_left > 0:
		im.save_png(pics_dir.path_join(_cap_name).path_join("%04d.png" % _cap_i))
		_cap_i += 1
		_cap_left -= 1
		return
	_ring.append(im)
	if _ring.size() > PRE:
		_ring.pop_front()


func _exit_tree() -> void:
	if _f != null:
		_f.flush()
		_f.close()
