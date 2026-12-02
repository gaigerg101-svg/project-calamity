extends Node
## Run 52 W: the room observer. One node on the root (it outlives every scene change) that reads the game one TICK at a time while a beat walk plays
## (tools/r52w/walk_audit.tscn wraps the walkthrough driver). It writes one JSON line per event to --audit_out=<abs file>:
##   scene       a new scene (path, room id)
##   hitch       a frame over HITCH_MS of wall time (where, the ink state): the join's load under the ink, a chunk's first frame
##   camsnap     the camera moved more than its own caps in one tick (PixelCamera max_step_x 18 / max_step_y 12) with the hero's own step beside it
##   spawn       an enemy entered the world: its place against the view (edge_dx < 0 = INSIDE the view: pop-in), its entrance meta, wake_px
##   chunk_in    a streamed screen entered: does its rect overlap the view (a chunk that streams in while visible), the props that were inside the view
##   stall       the stream wanted the current chunk and it was not in yet
##   ink         every tick a StoryInk iris is up: k, mode (close / hold / open) = the fade, measured
##   solid       the hero's body, shrunk 2 px, overlaps a world collider (the hero inside scenery)
##   hurt        the hero was hurt: where, how much, and whether the thing that hit him was outside the view (an unseen hit)
##   first_view  an enemy's first tick inside the view: its state, how far it had come (an attack that was already started is a pop-in)
##   held        a looping AnimatedSprite2D in the view that held one drawing over HELD_TICKS ticks (aggregated at the end)
## The summary (counts, the worst of each) is rewritten every 600 ticks to <audit_out>.summary.json.
## --audit_pics=<abs dir>: a picture EVERY tick of each real join (a scene change): the 1 s before and the 2.5 s after, held in memory and written when the window ends
## (the lead's --joins ring also takes a join at every chunk step and writes 150 PNGs in one frame: use it for pictures only, never for the numbers).
##   python tools/r52w/walk_audit.py --build=<b> --start=<beat> --stop_at=<ctx> [--pics=<abs dir>] --lean=1 --timeout=300 --max=280

const HITCH_MS: float = 80.0
const SNAP_X: float = 20.0
const SNAP_Y: float = 14.0
const HELD_TICKS: int = 12
const SETTLE_T: int = 20  ## ticks into a room before pop-in counts (its own first frame is "there when he arrives")

var out_path: String = ""
var _f: FileAccess = null
var t: int = 0
var _last_us: int = 0
var _scene_id: int = 0
var _scene_path: String = ""
var _room_t: int = 0
var _cam_last: Vector2 = Vector2.INF
var _hero_last: Vector2 = Vector2.INF
var _stream: AreaStream = null
var _stalls0: int = 0
var _seen: Dictionary = {}  ## enemy instance id -> true once it has been in the view
var _held: Dictionary = {}  ## key -> {since, frame, max, n}
var _held_sum: Dictionary = {}
var _counts: Dictionary = {}
var _worst: Dictionary = {}
var _ink_on: bool = false
var _ink_t0: int = 0
var _ink_full_t: int = -1
var _wall_us_ink: int = 0
var _solid_run: int = 0
var _connected: bool = false
var _finishing: bool = false
var _done_ticks: int = 0
var _own_us: int = 0
var _lock_n: int = 0  ## SnowLock.log entries already seen: a lock closing / opening is a picture-every-tick window too (--audit_pics)
var _added: Array[String] = []  ## nodes entering the tree since the last tick (a long frame's cause: what was made in it)
var _hist: Array = []  ## the last 10 ticks: [cam x, cam y, hero x, hero y, hero state, on floor]
var _walk_heavy: bool = false
var pics_dir: String = ""
const PICS_PRE: int = 60
const PICS_POST: int = 150
var _ring: Array[Image] = []
var _post: Array[Image] = []
var _pic_left: int = 0
var _pic_name: String = ""
var _pic_n: int = 0
var _quiet_until: int = 0  ## ticks after a picture dump: its stall is the tool's, not the game's


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100  # after the camera and the hero have moved this tick
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--audit_out="):
			out_path = a.trim_prefix("--audit_out=")
		elif a.begins_with("--audit_pics="):
			pics_dir = a.trim_prefix("--audit_pics=")
	if out_path != "":
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		_f = FileAccess.open(out_path, FileAccess.WRITE)


func _emit(kind: String, d: Dictionary) -> void:
	_counts[kind] = int(_counts.get(kind, 0)) + 1
	var row: Dictionary = {"k": kind, "t": t, "rt": _room_t, "room": _scene_path.get_file().get_basename(), "ctx": _ctx()}
	row.merge(d, true)
	if _f != null:
		_f.store_line(JSON.stringify(row))
		_f.flush()


func _ctx() -> String:
	var w: Node = get_tree().root.get_node_or_null(^"Walkthrough")
	return String(w.get(&"ctx")) if w != null and w.get(&"ctx") != null else ""


func _view(cam: Camera2D) -> Rect2:
	var c: Vector2 = cam.get_screen_center_position()
	return Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func _note_worst(key: String, v: float, what: String) -> void:
	var w: Dictionary = _worst.get(key, {"v": -INF, "what": ""}) as Dictionary
	if v > float(w["v"]):
		_worst[key] = {"v": v, "what": what, "t": t}


func _on_spawned(e: Node2D) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null or e == null:
		return
	var sc: Node = get_tree().current_scene
	if sc != null and sc.get_instance_id() != _scene_id:
		_new_scene(sc)  # an enemy made in the new room's own _ready: the room's first frame, not a mid-room spawn
	var v: Rect2 = _view(cam)
	var p: Vector2 = e.global_position
	var dx: float = maxf(v.position.x - p.x, p.x - v.end.x)  # < 0: inside the view in x
	var dy: float = maxf(v.position.y - p.y, p.y - v.end.y)
	var inside: bool = dx < 0.0 and dy < 0.0
	var how: String = String(e.get_meta(&"entrance", ""))
	_emit("spawn", {"name": String(e.name), "cls": String(e.get_class()), "script": String((e.get_script() as Script).resource_path.get_file()) if e.get_script() != null else "", "pos": [roundi(p.x), roundi(p.y)],
		"edge_dx": roundi(dx), "edge_dy": roundi(dy), "inside": inside, "entrance": how, "wake_px": e.get(&"wake_px"), "settled": _room_t > SETTLE_T,
		"standing": e.has_meta(&"standing"), "state": String(e.get(&"state")) if e.get(&"state") != null else ""})
	if inside and _room_t > SETTLE_T and how == "":
		_note_worst("popin_spawn", 1.0, "%s at %s" % [e.name, p])


func _on_chunk_in(i: int, n: Node2D) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	var v: Rect2 = _view(cam)
	var w: float = float(n.get(&"width")) if n.get(&"width") != null else 640.0
	var r: Rect2 = Rect2(n.global_position.x, v.position.y, w, v.size.y)
	var ov: bool = r.intersects(v)
	var props: Array[String] = []
	if ov:
		for c: Node in n.get_children():
			var c2: Node2D = c as Node2D
			if c2 != null and v.has_point(c2.global_position) and props.size() < 8:
				props.append("%s@%d,%d" % [c2.name, roundi(c2.global_position.x), roundi(c2.global_position.y)])
	_emit("chunk_in", {"i": i, "x0": roundi(n.global_position.x), "y0": roundi(n.global_position.y), "w": roundi(w), "view": [roundi(v.position.x), roundi(v.position.y)],
		"overlaps_view": ov, "edge_dx": roundi(minf(absf(n.global_position.x - v.end.x), absf(n.global_position.x + w - v.position.x))), "props_in_view": props, "settled": _room_t > SETTLE_T})
	if ov and _room_t > SETTLE_T:
		_note_worst("chunk_in_view", 1.0, "chunk %d" % i)


func _on_hurt(pos: Vector2, dmg: int) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var hero: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var near: Array[String] = []
	for g: StringName in [&"enemies", &"hazards", &"snow_hazard", &"projectiles"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			var n2: Node2D = n as Node2D
			if n2 != null and n2.global_position.distance_to(pos) < 90.0 and near.size() < 4:
				near.append("%s:%s@%d,%d" % [g, n.name, roundi(n2.global_position.x), roundi(n2.global_position.y)])
	_emit("hurt", {"pos": [roundi(pos.x), roundi(pos.y)], "dmg": dmg, "near": near, "hero": [roundi(hero.global_position.x), roundi(hero.global_position.y)] if hero != null else [], "cam": [roundi(cam.get_screen_center_position().x), roundi(cam.get_screen_center_position().y)] if cam != null else []})


func _connect_once() -> void:
	if _connected:
		return
	_connected = true
	get_tree().node_added.connect(func(n: Node) -> void:
		if _added.size() < 400:
			var sp: String = String((n.get_script() as Script).resource_path.get_file()) if n.get_script() != null else ""
			_added.append("%s:%s:%s" % [n.get_class(), String(n.name), sp]))
	Events.enemy_spawned.connect(_on_spawned)
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_hazard.connect(func(p: Vector2, d: int) -> void: _on_hurt(p, d))


func _new_scene(sc: Node) -> void:
	if pics_dir != "" and _scene_id != 0 and _pic_left <= 0:
		_pic_n += 1
		_pic_name = "%02d_%s__%s" % [_pic_n, _scene_path.get_file().get_basename(), sc.scene_file_path.get_file().get_basename()]
		_pic_left = PICS_POST
		_post.clear()
	_scene_id = sc.get_instance_id()
	_scene_path = sc.scene_file_path
	_room_t = 0
	_cam_last = Vector2.INF
	_hero_last = Vector2.INF
	_seen.clear()
	_lock_n = 0
	_stalls0 = 0
	_stream = sc.get(&"stream") as AreaStream if sc.get(&"stream") != null else null
	if _stream != null and not _stream.chunk_in.is_connected(_on_chunk_in):
		_stream.chunk_in.connect(_on_chunk_in)
	_emit("scene", {"path": _scene_path, "ink": _ink_state()})


func _ink_state() -> Dictionary:
	var ink: StoryInk = StoryInk.current
	if ink == null or not is_instance_valid(ink):
		return {}
	return {"k": snappedf(ink.k, 0.001), "mode": String(ink.mode)}


func _physics_process(_d: float) -> void:
	t += 1
	_connect_once()
	var w: Node = get_tree().root.get_node_or_null(^"Walkthrough")
	_done_ticks = _done_ticks + 1 if w != null and bool(w.get(&"_done")) else 0
	if _done_ticks >= 3 and not _finishing:
		# the walk's stop_at / reader branch sets _done before _finish(), and _finish() returns at once when _done: still up 3 ticks later = finish it here (writes walk_log.json, quits)
		_finishing = true
		w.set(&"_done", false)
		_summary()
		w.call(&"_finish")
		return
	var now: int = Time.get_ticks_usec()
	var dt_ms: float = float(now - _last_us - _own_us) / 1000.0 if _last_us > 0 else 0.0  # the observer's own work last tick is not the game's
	if _walk_heavy:
		dt_ms = 0.0  # the walk's own stills / scans (its _heavy flag) are not the game's either
	_walk_heavy = w != null and bool(w.get(&"_heavy"))
	_last_us = now
	_own_us = 0
	var tree: SceneTree = get_tree()
	var sc: Node = tree.current_scene
	if sc == null:
		return
	if sc.get_instance_id() != _scene_id:
		_new_scene(sc)
	_room_t += 1
	var ink: Dictionary = _ink_state()
	if not ink.is_empty():
		if not _ink_on:
			_ink_on = true
			_ink_t0 = t
			_ink_full_t = -1
			_wall_us_ink = 0
		_emit("ink", {"ik": ink["k"], "mode": ink["mode"], "ms": snappedf(dt_ms, 0.1), "scene": _scene_path.get_file()})
		_wall_us_ink += int(dt_ms * 1000.0)
	elif _ink_on:
		_ink_on = false
		_emit("ink_done", {"ticks": t - _ink_t0, "wall_ms": snappedf(float(_wall_us_ink) / 1000.0, 0.1)})
		_note_worst("ink_ticks", float(t - _ink_t0), "ink %d ticks, %.0f ms wall" % [t - _ink_t0, float(_wall_us_ink) / 1000.0])
	_pics_tick()
	_lock_tick(sc)
	if dt_ms <= HITCH_MS:
		_added.clear()  # keep only the nodes added since the last quiet tick (a long frame reports what it built)
	if dt_ms > HITCH_MS and t > 3 and t > _quiet_until:
		var made: Array[String] = []
		if dt_ms >= 150.0:  # the nodes made in the tick before this report (the stalled frame builds them)
			var seen: Dictionary = {}
			for a: String in _added:
				var key: String = a.get_slice(":", 0) + ":" + a.get_slice(":", 2)
				seen[key] = int(seen.get(key, 0)) + 1
			for k: Variant in seen.keys():
				made.append("%s x%d" % [String(k), int(seen[k])])
			made.sort()
			if _added.size() <= 12:
				made = _added.duplicate()  # a small frame: the raw names tell what it is
		_emit("hitch", {"ms": snappedf(dt_ms, 0.1), "ink": ink, "scene": _scene_path.get_file(), "made": made.slice(0, 40), "warm": {"shaft_async": SkyShaft._async.size(), "shaft_tex": SkyShaft._tex_cache.size(), "kept": JoinInk._kept.size(), "asked": JoinInk._asked.size(),
			"hall_warm": Chain._shafts_warmed.size(), "drawn": Chain._drawn_warmed, "art_async": EnemyArt._async.size(), "art_cache": EnemyArt._cache.size(), "rf_clips": RimefangClips._cache.keys() if dt_ms >= 300.0 else []}})
		_note_worst("hitch_ms", dt_ms, "%s ink %s" % [_scene_path.get_file(), str(ink)])
		if pics_dir != "" and _pic_left <= 0 and dt_ms >= 300.0 and ink.is_empty():  # a long frame that is not a join: the frames round it too
			_pic_n += 1
			_pic_name = "%02d_hitch_%d_%dms" % [_pic_n, t, int(dt_ms)]
			_pic_left = PICS_POST
			_post.clear()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var hero: Node2D = tree.get_first_node_in_group(&"hero") as Node2D
	if cam == null:
		return
	var v: Rect2 = _view(cam)
	var c: Vector2 = v.get_center()
	if _cam_last != Vector2.INF and _room_t > 2:
		var dc: Vector2 = c - _cam_last
		var dh: Vector2 = (hero.global_position - _hero_last) if hero != null and _hero_last != Vector2.INF else Vector2.ZERO
		if absf(dc.x) > SNAP_X or absf(dc.y) > SNAP_Y:
			_emit("camsnap", {"dcam": [roundi(dc.x), roundi(dc.y)], "dhero": [roundi(dh.x), roundi(dh.y)], "cam": [roundi(c.x), roundi(c.y)], "ink": ink, "hist": _hist.duplicate(),
				"limits": [cam.limit_top, cam.limit_bottom]})
			_note_worst("camsnap_px", maxf(absf(dc.x), absf(dc.y)), "dcam %s dhero %s" % [dc, dh])
	_cam_last = c
	_hist.append([roundi(c.x), roundi(c.y), roundi(hero.global_position.x) if hero != null else 0, roundi(hero.global_position.y) if hero != null else 0,
		String(hero.get(&"state")) if hero != null and hero.get(&"state") != null else "", hero.is_on_floor() if hero is CharacterBody2D else false])
	if _hist.size() > 10:
		_hist.pop_front()
	if hero != null:
		_hero_last = hero.global_position
		_check_solid(hero)
	if _stream != null:
		var st: int = _stream.stalls
		if st > _stalls0:
			_emit("stall", {"n": st - _stalls0, "x": roundi(c.x)})
			_stalls0 = st
	if t % 2 == 0:
		_scan_enemies(v, hero)
		_scan_held(v)
	if t % 600 == 0:
		_summary()
	_own_us = Time.get_ticks_usec() - now


## The hero's own body, shrunk 2 px each way, against the world layer: it only overlaps when he is INSIDE a collider (a resting body touches, never overlaps).
func _check_solid(hero: Node2D) -> void:
	var cs: CollisionShape2D = null
	for ch: Node in hero.get_children():
		if ch is CollisionShape2D:
			cs = ch as CollisionShape2D
			break
	if cs == null or not (cs.shape is RectangleShape2D or cs.shape is CapsuleShape2D):
		return
	var shape: Shape2D = cs.shape.duplicate() as Shape2D
	if shape is RectangleShape2D:
		(shape as RectangleShape2D).size = (shape as RectangleShape2D).size - Vector2(4.0, 4.0)
	else:
		(shape as CapsuleShape2D).radius = maxf(1.0, (shape as CapsuleShape2D).radius - 2.0)
		(shape as CapsuleShape2D).height = maxf(2.0, (shape as CapsuleShape2D).height - 4.0)
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = cs.global_transform
	q.collision_mask = Actor.L_WORLD
	var hits: Array[Dictionary] = hero.get_world_2d().direct_space_state.intersect_shape(q, 2)
	if hits.is_empty():
		_solid_run = 0
		return
	_solid_run += 1
	if _solid_run == 3:  # three ticks in a row: a body in the wall, not a one-tick resolve
		var who: String = ""
		var co: Object = hits[0].get("collider") as Object
		if co is Node:
			who = String((co as Node).get_path())
		_emit("solid", {"hero": [roundi(hero.global_position.x), roundi(hero.global_position.y)], "collider": who})
		_note_worst("solid_ticks", 3.0, who)
	elif _solid_run > 3:
		_note_worst("solid_ticks", float(_solid_run), String((hits[0].get("collider") as Node).get_path()) if hits[0].get("collider") is Node else "")


func _scan_enemies(v: Rect2, hero: Node2D) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e):
			continue
		var id: int = e.get_instance_id()
		if _seen.has(id):
			continue
		if v.grow(-4.0).has_point(e.global_position):
			_seen[id] = true
			var st: String = String(e.get(&"state")) if e.get(&"state") != null else ""
			var hd: float = hero.global_position.distance_to(e.global_position) if hero != null else -1.0
			_emit("first_view", {"name": String(e.name), "script": String((e.get_script() as Script).resource_path.get_file()) if e.get_script() != null else "", "pos": [roundi(e.global_position.x), roundi(e.global_position.y)],
				"state": st, "dist_hero": roundi(hd), "wake_px": e.get(&"wake_px"), "since_room": _room_t})
			if st in ["tell", "attack", "active", "strike", "windup"]:
				_note_worst("first_view_attacking", 1.0, "%s %s" % [e.name, st])


func _scan_held(v: Rect2) -> void:
	for n: Node in get_tree().root.find_children("*", "AnimatedSprite2D", true, false):
		var s: AnimatedSprite2D = n as AnimatedSprite2D
		if s == null or not s.is_visible_in_tree() or not s.is_playing() or s.sprite_frames == null:
			continue
		if not v.has_point(s.global_position):
			continue
		var anim: StringName = s.animation
		if s.sprite_frames.get_frame_count(anim) < 2 or not s.sprite_frames.get_animation_loop(anim):
			continue
		var key: String = "%s|%s" % [String(s.get_path()).get_slice("/", 2) + "/.../" + String(s.name), String(anim)]
		var h: Dictionary = _held.get(key, {"since": t, "frame": s.frame}) as Dictionary
		if int(h["frame"]) != s.frame:
			var held: int = t - int(h["since"])
			if held > HELD_TICKS:
				var sm: Dictionary = _held_sum.get(key, {"max": 0, "n": 0, "frames": s.sprite_frames.get_frame_count(anim), "fps": s.sprite_frames.get_animation_speed(anim)}) as Dictionary
				sm["max"] = maxi(int(sm["max"]), held)
				sm["n"] = int(sm["n"]) + 1
				_held_sum[key] = sm
			h = {"since": t, "frame": s.frame}
		_held[key] = h


## A Snow arena lock closing or opening (SnowLock.log "close:<id>" / "open:<id>"): the same per-tick picture window as a join, and a line in the event log.
func _lock_tick(sc: Node) -> void:
	var lk: Node = sc.get_node_or_null(^"SnowLock")
	if lk == null and sc.get(&"encounters") != null:
		lk = sc.get(&"encounters") as Node  # the Deep Forest's arena locks (DeepEncounters.log: close / place / spawn / open) use the same windows
	if lk == null:
		return
	var lg: Array = lk.get(&"log") as Array
	while _lock_n < lg.size():
		var e: String = String(lg[_lock_n])
		_lock_n += 1
		_emit("lock", {"entry": e})
		if pics_dir != "" and _pic_left <= 0 and (e.begins_with("close:") or e.begins_with("open:") or e.begins_with("spawn:")):
			_pic_n += 1
			_pic_name = "%02d_lock_%s" % [_pic_n, e.replace(":", "_")]
			_pic_left = PICS_POST
			_post.clear()


func _grab() -> Image:
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	return img


func _pics_tick() -> void:
	if pics_dir == "":
		return
	var img: Image = _grab()
	if img == null:
		return
	if _pic_left > 0:
		_post.append(img)
		_pic_left -= 1
		if _pic_left == 0:
			var dir: String = pics_dir.path_join(_pic_name)
			DirAccess.make_dir_recursive_absolute(dir)
			var i: int = 0
			for im: Image in _ring + _post:
				im.save_png(dir.path_join("%04d.png" % i))
				i += 1
			_emit("pics", {"dir": dir, "frames": i, "pre": _ring.size()})
			_ring.clear()
			_post.clear()
			_quiet_until = t + 3
	else:
		_ring.append(img)
		if _ring.size() > PICS_PRE:
			_ring.pop_front()


func _summary() -> void:
	if out_path == "":
		return
	var f: FileAccess = FileAccess.open(out_path + ".summary.json", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"ticks": t, "counts": _counts, "worst": _worst, "held": _held_sum}, " "))
	f.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_summary()
