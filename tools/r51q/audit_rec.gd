extends Node
## Run 51 lane Q: the audit recorder. The scene tools/r51q/audit.tscn runs the lead's fight runner (tools/r46f/r46f_fight.tscn, every flag it takes) and this node,
## which processes LAST each physics tick (priority 100000) and writes, per tick from the boss's start:
##   <dir>/log.jsonl  one JSON line a tick: the boss's state, brain state, move, clip, drawing, texture, region, flip, facing, wall, _pos, stand_y,
##                    the footing under him, the drawn body's opaque box in world px, the camera view, the marks' box, the hero, the phase
##   <dir>/t%05d.png  the frame the game showed for that tick (the viewport is read one tick late: the image read on tick k is tick k-1's)
## Args (after the runner's own): --audit_dir=<absolute dir> [--audit_png=0] (log only)
## A capture, never a balance run. Read the log with tools/r51q/audit_check.py and lay the shots out with tools/r51q/audit_strip.py.

var _dir: String = ""
var _png: bool = true
var _q_state: String = ""  ## --q_state=<state>: hand the runner this --force_state only once he stands on a footing in PLAN at or after --q_state_at (a clean start, not mid-bound)
var _q_at: int = 90
var _ft: bool = false  ## --audit_ft=1: the real frame times (run WITHOUT --fixed-fps): every _process gap, with his brain state and drawing, into ft.json
var _ft_last: int = 0
var _ft_rows: Array = []
var _ft_br: String = ""
var _ft_clip: String = ""
var _from0: bool = false  ## --audit_from=0: log from the moment the boss exists (the entrance), not from his start
var _k: int = -1
var _f: FileAccess = null
var _bb_cache: Dictionary = {}  ## "<tex rid>|<region>|<flip>" -> Rect2i: the opaque box inside the sprite's own drawn rect (or an empty Rect2i)
var _img_by_rid: Dictionary = {}  ## tex rid -> Image: one read-back per sheet (02:40: a read-back of the whole 16384 px sheet + a 61k get_pixel scan on every new drawing cost 15-80 ms a tick)


func _ready() -> void:
	process_physics_priority = 100000
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--audit_dir="):
			_dir = a.substr(12)
		elif a == "--audit_png=0":
			_png = false
		elif a == "--audit_from=0":
			_from0 = true
		elif a == "--audit_ft=1":
			_ft = true
		elif a.begins_with("--q_state="):
			_q_state = a.substr(10)
		elif a.begins_with("--q_state_at="):
			_q_at = int(a.substr(13))
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)
		_f = FileAccess.open(_dir.path_join("log.jsonl"), FileAccess.WRITE)


func _boss() -> RimefangR46:
	var w: Node = get_tree().root.get_node_or_null(^"World")
	if w == null:
		return null
	return w.get(&"boss") as RimefangR46


func _physics_process(_delta: float) -> void:
	if _f == null:
		return
	var b: RimefangR46 = _boss()
	if b == null or not is_instance_valid(b):
		return
	if _k < 0 and not b.started and not _from0:
		return
	_k += 1
	if _png and _k > 0:
		var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
		img.save_png(_dir.path_join("t%05d.png" % (_k - 1)))
	_ft_br = String(b.brain_state())
	_ft_clip = b._cur_clip
	_f.store_line(JSON.stringify(_row(b)))
	if _q_state != "" and _k >= _q_at and b.state == &"fight" and b.fsm != null and b.fsm.is_in(&"plan") and absf(b._pos.y - b.stand_y()) < 0.5:
		var fight: Node = get_node_or_null(^"../Fight")
		if fight != null:
			fight.set(&"force_state", _q_state)
			print("R51Q STATE %s handed at k=%d" % [_q_state, _k])
		_q_state = ""
	if _k % 60 == 0:
		_f.flush()


func _process(_delta: float) -> void:
	if not _ft or _k < 0:
		return
	var now: int = Time.get_ticks_usec()
	if _ft_last > 0:
		_ft_rows.append([_k, snappedf(float(now - _ft_last) / 1000.0, 0.01), _ft_br, _ft_clip, snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
			snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01)])
	_ft_last = now


func _exit_tree() -> void:
	if _ft and _dir != "":
		var f2: FileAccess = FileAccess.open(_dir.path_join("ft.json"), FileAccess.WRITE)
		f2.store_string(JSON.stringify(_ft_rows))
		f2.close()
	print("R51Q GUARD lifted_ticks=%d lifted_max=%d reads=%d %s" % [R51QFixes.lifted_ticks, R51QFixes.lifted_max, R51QFixes.reads.size(), str(R51QFixes.reads)])
	if _f != null:
		_f.flush()
		_f.close()
		_f = null


## The opaque box of the drawing on the body, in world px (Rect2 with size 0 when nothing is drawn).
func _body_box(b: RimefangR46) -> Rect2:
	var spr: Sprite2D = b.body
	if spr == null or spr.texture == null or not spr.is_visible_in_tree():
		return Rect2()
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(spr.texture.get_size()))
	var key: String = "%d|%s|%s" % [spr.texture.get_rid().get_id(), str(reg), str(spr.flip_h)]
	var loc: Rect2i
	if _bb_cache.has(key):
		loc = _bb_cache[key] as Rect2i
	else:
		var rid: int = spr.texture.get_rid().get_id()
		var img: Image = _img_by_rid.get(rid, null) as Image
		if img == null:
			img = spr.texture.get_image()
			if img != null and img.is_compressed():
				img.decompress()
			_img_by_rid[rid] = img
		loc = Rect2i()
		if img != null:
			var used: Rect2i = img.get_region(reg).get_used_rect()  # alpha is 0 or 255 (zero-mixel rule 3): the used rect is the drawn box
			if used.size.x > 0 and used.size.y > 0:
				var ux: int = (reg.size.x - used.position.x - used.size.x) if spr.flip_h else used.position.x
				loc = Rect2i(ux, used.position.y, used.size.x, used.size.y)
		_bb_cache[key] = loc
	if loc.size.x <= 0:
		return Rect2()
	var top_left: Vector2 = spr.global_position + spr.offset - (Vector2(reg.size) * 0.5 if spr.centered else Vector2.ZERO)
	return Rect2(top_left + Vector2(loc.position), Vector2(loc.size))


func _marks_box(b: RimefangR46) -> Array:
	var have: bool = false
	var r: Rect2 = Rect2()
	for d: Dictionary in b._rects:
		var rr: Rect2 = d.get("r", Rect2()) as Rect2
		r = rr if not have else r.merge(rr)
		have = true
	for d: Dictionary in b._patches:
		var rr2: Rect2 = d.get("r", Rect2()) as Rect2
		r = rr2 if not have else r.merge(rr2)
		have = true
	for d: Dictionary in b._lines:
		var a: Vector2 = d.get("a", Vector2.ZERO) as Vector2
		var c: Vector2 = d.get("b", Vector2.ZERO) as Vector2
		var rl: Rect2 = Rect2(a, Vector2.ZERO).expand(c)
		r = rl if not have else r.merge(rl)
		have = true
	if not have:
		return []
	return [roundi(r.position.x), roundi(r.position.y), roundi(r.end.x), roundi(r.end.y), b._rects.size() + b._patches.size() + b._lines.size()]


func _view(b: RimefangR46) -> Array:
	var w: Node = get_tree().root.get_node_or_null(^"World")
	var cam: Camera2D = w.get(&"cam") as Camera2D if w != null else null
	if cam == null:
		cam = get_viewport().get_camera_2d()
	if cam == null:
		return []
	var cc: Vector2 = cam.get_screen_center_position()
	return [roundi(cc.x - 320.0), roundi(cc.y - 180.0)]


func _row(b: RimefangR46) -> Dictionary:
	var bb: Rect2 = Rect2() if _ft else _body_box(b)  # a frame-time run reads no pixels (the first read-back of a sheet is 10-15 ms)
	var foot_y: float = b.stand_y() if b.geo != null else b.floor_y
	var under: float = NAN
	if b.geo != null:
		var ft: Dictionary = b.geo.footing_at(b._pos.x, b._pos.y - 4.0)
		if not ft.is_empty():
			under = (ft["pos"] as Vector2).y
	var spr: Sprite2D = b.body
	var hero: Hero = b.hero
	var hz: int = 0
	if b._hazards_root != null and is_instance_valid(b._hazards_root):
		hz = b._hazards_root.get_child_count()
	var hb: Rect2 = Rect2(b.global_position + b.hurtbox.rect.position, b.hurtbox.rect.size) if b.hurtbox != null else Rect2()
	return {
		"k": _k, "bt": b.tick, "st": String(b.state), "br": String(b.brain_state()), "mv": String(b.cur.get("id", "")), "pose": b.pose,
		"clip": b._cur_clip, "fr": b._cur_frame, "tex": spr.texture.resource_path.get_file() if spr.texture != null else "",
		"reg": [roundi(spr.region_rect.position.x), roundi(spr.region_rect.position.y), roundi(spr.region_rect.size.x), roundi(spr.region_rect.size.y)],
		"vis": spr.is_visible_in_tree(), "flip": spr.flip_h, "face": b.facing_f, "wall": b.on_wall, "ws": b.wall_side,
		"pos": [snappedf(b._pos.x, 0.1), snappedf(b._pos.y, 0.1)], "gp": [roundi(b.global_position.x), roundi(b.global_position.y)],
		"sy": roundi(foot_y), "under": (roundi(under) if not is_nan(under) else null), "floor": roundi(b.floor_y),
		"bb": ([roundi(bb.position.x), roundi(bb.position.y), roundi(bb.end.x), roundi(bb.end.y)] if bb.size.x > 0.0 else []),
		"hb": [roundi(hb.position.x), roundi(hb.position.y), roundi(hb.end.x), roundi(hb.end.y)],
		"view": _view(b), "marks": _marks_box(b), "hz": hz,
		"hero": ([roundi(hero.global_position.x), roundi(hero.global_position.y)] if hero != null and is_instance_valid(hero) else []),
		"ph": b.phase, "hp": snappedf(b.hp_ratio(), 0.001),
	}
