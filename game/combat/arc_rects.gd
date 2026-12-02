class_name ArcRects
extends RefCounted
## Run 05 lane B (B2): the arc sheets' own opaque pixels as hit boxes. data/arc_rects.json (written offline by tools/arcs/arc_rects.py from the
## sheets) holds, per effect id and per aim-angle row, one bounding box per SHEET frame, relative to the sheet pivot, facing right, not grown.
## The attack's hit rect on an active frame is that frame's box (the arc spawns at arc_frame(); sheet frame = tick * fps / 60), grown ~25%
## (config arcs.hit_grow) and moved from the pivot to the hero's origin (the pivot sits on the chest socket + offset). Boxes are visible only in F2 debug.

const PATH: String = "res://data/arc_rects.json"
const EXTRA_PATH: String = "res://data/arc_rects_r7a.json"  ## Run 07 A: the arcs baked from the sword keys (tools/pixellab/arc_follow.py); a separate file so tools/arcs/arc_rects.py never drops them
static var _data: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_data = {}
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
	if FileAccess.file_exists(EXTRA_PATH):  # Run 07 A
		var more: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXTRA_PATH))
		if more is Dictionary:
			_data.merge(more)


static func reload() -> void:
	_loaded = false
	_load()


static func has(id: StringName) -> bool:
	_load()
	return _data.has(String(id))


static func info(id: StringName) -> Dictionary:
	_load()
	var v: Variant = _data.get(String(id), {})
	return v if v is Dictionary else {}


static func fps(id: StringName) -> float:
	return float(info(id).get("fps", 30.0))


static func frames(id: StringName) -> int:
	return int(info(id).get("frames", 0))


static func pivot(id: StringName) -> Vector2:
	var p: Array = info(id).get("pivot", [0, 0])
	return Vector2(float(p[0]), float(p[1]))


static func hit_frames(id: StringName) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for v: Variant in (info(id).get("hit_frames", []) as Array):
		out.append(int(v))
	return out


## The angle row (in degrees, as the sheet lists them) closest to `angle_deg` (blow angle relative to facing, clockwise positive).
static func nearest_angle(id: StringName, angle_deg: float) -> float:
	var best: float = 0.0
	var err: float = INF
	for v: Variant in (info(id).get("angles", [0]) as Array):
		var a: float = float(v)
		var e: float = absf(angle_difference(deg_to_rad(a), deg_to_rad(angle_deg)))
		if e < err:
			err = e
			best = a
	return best


static func _row_key(angle_deg: float) -> String:
	return str(int(roundf(angle_deg))) if is_equal_approx(angle_deg, roundf(angle_deg)) else str(angle_deg)


## The raw box of sheet frame `sheet_f` in the row `angle_deg` (relative to the pivot, facing right). Rect2() when the frame is empty or unknown.
static func frame_rect(id: StringName, angle_deg: float, sheet_f: int, front: bool = false) -> Rect2:
	var rows: Variant = info(id).get("rects_front" if front and info(id).has("rects_front") else "rects", {})
	if not (rows is Dictionary):
		return Rect2()
	var row: Variant = (rows as Dictionary).get(_row_key(angle_deg), null)
	if not (row is Array):
		return Rect2()
	var arr: Array = row
	if sheet_f < 0 or sheet_f >= arr.size() or arr[sheet_f] == null:
		return Rect2()
	var b: Array = arr[sheet_f]
	return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))


## Grows a box about its centre by `grow` (0.25 = 25% bigger each way), whole pixels.
static func grown(r: Rect2, grow: float) -> Rect2:
	if not r.has_area():
		return r
	var c: Vector2 = r.get_center()
	var s: Vector2 = (r.size * (1.0 + grow)).ceil()
	return Rect2((c - s * 0.5).round(), s)


## The sheet frame shown `tick` physics ticks after the sprite spawned.
static func sheet_frame(id: StringName, tick: int) -> int:
	return maxi(0, int(floorf(float(tick) * fps(id) / 60.0)))


## One hit rect per active frame of an attack (hero-local, facing right): `start_f..start_f+count-1` are the attack frames, the arc spawned on
## `arc_f`, its pivot sits at `origin` (the chest socket + offset, hero-local). An empty frame repeats the last good box (a box never blinks off
## mid swing; frames before the first box take it); no data at all returns [].
static func hit_rects_for(id: StringName, angle_deg: float, arc_f: int, start_f: int, count: int, origin: Vector2, grow: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not has(id):
		return out
	var row: float = nearest_angle(id, angle_deg)
	var raw: Array[Rect2] = []
	for i: int in count:
		raw.append(frame_rect(id, row, sheet_frame(id, start_f + i - arc_f), true))
	var first: Rect2 = Rect2()
	for r: Rect2 in raw:
		if r.has_area():
			first = r
			break
	var last: Rect2 = first
	for r: Rect2 in raw:
		if r.has_area():
			last = r
		var g: Rect2 = grown(last, grow)
		if g.has_area():
			# growing never reaches behind his body (a steep up/down row may reach back a little more) or below the floor
			var xmin: float = -4.0 - 30.0 * absf(sin(deg_to_rad(row)))
			var gx0: float = maxf(g.position.x + origin.x, xmin)
			var gy1: float = minf(g.position.y + origin.y + g.size.y, 2.0)
			g = Rect2(gx0, g.position.y + origin.y, g.end.x + origin.x - gx0, gy1 - (g.position.y + origin.y))
			out.append(g)
		else:
			out.append(Rect2())
	return out
