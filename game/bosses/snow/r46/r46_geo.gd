class_name R46Geo
extends RefCounted
## Run 46 lane F: the place Rimefang fights in, per phase. Lane R's Arena46 when there is one (duck-typed: `segment_rect(n)`, `perches(n)`, `anchors_for_phase(n)`,
## `boss_spawn(n)`, `checkpoint(n)`; R46Geo never names the class, so this file parses before R's head merges), else Run 45's hall (data/bosses/rimefang_arena.json:
## one segment, the hall floor, the two hall faces, the platforms, the chain rings) so the new fight also plays in the old room (tests, the stub).
## A perch: {pos: Vector2, kind: &"floor" | &"ledge" | &"wall_l" | &"wall_r", x0, x1 (floor/ledge span) or y0, y1 (wall span), breaks: "" | id}.

var arena: Node = null
var phase: int = 1
var rect: Rect2 = Rect2(0, 0, 960, 900)  ## the segment's rectangle (world px)
var footings: Array[Dictionary] = []  ## floor + ledge perches (he stands on them)
var walls: Array[Dictionary] = []  ## wall_l / wall_r perches (he clings / runs on them)
var anchors: Array[Vector2] = []  ## the grapple anchors live this phase (where a ring is)
var spawn: Vector2 = Vector2(800, 860)
# R49 begin: lane A's den (Run 49): free pillars he can cling to on either face. A pillar is NEVER an edge of his arena (x_min / x_max read the walls only) and never a
# footing (its top is listed by the arena as a ledge of its own); its two faces are synthesized as wall perches for the cling and the launch.
var pillars: Array[Dictionary] = []  ## {pos, kind: &"pillar", id, x0, x1 (the two faces), y0, y1}
var den: bool = false  ## set by the boss when the arena is the den: wall_far / wall_near then include pillar faces and a launch has a range
var aim_x: float = NAN  ## the hero's x, set by the boss every tick in the den (a launch crosses toward him)
# R49 end


static func from_arena(a: Node, n: int) -> R46Geo:
	var g: R46Geo = R46Geo.new()
	g.arena = a
	g.load_phase(n)
	return g


func has_arena() -> bool:
	return arena != null and is_instance_valid(arena) and arena.has_method(&"perches")


func load_phase(n: int) -> void:
	phase = n
	footings.clear()
	walls.clear()
	anchors.clear()
	# R49 begin
	pillars.clear()
	# R49 end
	if has_arena():
		_from_arena46(n)
	else:
		_from_old_hall()
	_merge_spans()


## Floor / ledge pieces that touch at the same height are one footing for him (lane R's bridge is three planks of one walk line); a broken piece is left out by
## perches(n), so after a collapse the line is two footings again.
func _merge_spans() -> void:
	footings.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a.get("x0", 0.0)) < float(c.get("x0", 0.0)))
	var out: Array[Dictionary] = []
	for p: Dictionary in footings:
		var last: Dictionary = out[out.size() - 1] if not out.is_empty() else {}
		if not last.is_empty() and absf((last["pos"] as Vector2).y - (p["pos"] as Vector2).y) < 2.0 and float(p.get("x0", 0.0)) <= float(last.get("x1", 0.0)) + 2.0 and last["kind"] == p["kind"]:
			last["x1"] = maxf(float(last.get("x1", 0.0)), float(p.get("x1", 0.0)))
			last["pos"] = Vector2((float(last["x0"]) + float(last["x1"])) * 0.5, (last["pos"] as Vector2).y)
			if String(p.get("breaks", "")) != "":
				last["breaks"] = String(p["breaks"])
			continue
		out.append(p.duplicate())
	footings = out


func _from_arena46(n: int) -> void:
	if arena.has_method(&"segment_rect"):
		rect = arena.call(&"segment_rect", n) as Rect2
	for v: Variant in (arena.call(&"perches", n) as Array):
		var p: Dictionary = (v as Dictionary).duplicate()
		var pos: Variant = p.get("pos", Vector2.ZERO)
		p["pos"] = pos if pos is Vector2 else Vector2(float((pos as Array)[0]), float((pos as Array)[1]))
		p["kind"] = StringName(String(p.get("kind", "floor")))
		_add_perch(p)
	if arena.has_method(&"anchors_for_phase"):
		for a: Variant in (arena.call(&"anchors_for_phase", n) as Array):
			anchors.append(a as Vector2 if a is Vector2 else Vector2(float((a as Array)[0]), float((a as Array)[1])))
	if arena.has_method(&"boss_spawn"):
		var s: Variant = arena.call(&"boss_spawn", n)
		spawn = s as Vector2 if s is Vector2 else Vector2(float((s as Array)[0]), float((s as Array)[1]))
	elif not footings.is_empty():
		spawn = footings[0]["pos"] as Vector2


func _from_old_hall() -> void:
	var ar: Dictionary = Rimefang.arena()
	var rr: Array = ar.get("rect", [0, 0, 960, 900]) as Array
	rect = Rect2(float(rr[0]), float(rr[1]), float(rr[2]), float(rr[3]))
	var fy: float = float(ar.get("floor_y", 860))
	var faces: Array = ar.get("hall_faces", []) as Array
	var x0: float = 24.0
	var x1: float = 936.0
	for f: Variant in faces:
		var fd: Dictionary = f as Dictionary
		if String(fd.get("side", "")) == "left":
			x0 = float(fd.get("x", 24))
		else:
			x1 = float(fd.get("x", 936))
		var k: StringName = &"wall_l" if String(fd.get("side", "")) == "left" else &"wall_r"
		_add_perch({"pos": Vector2(float(fd.get("x", 0)), float(fd.get("y1", fy)) - 80.0), "kind": k, "y0": float(fd.get("y0", fy - 280.0)), "y1": float(fd.get("y1", fy)), "breaks": ""})
	_add_perch({"pos": Vector2((x0 + x1) * 0.5, fy), "kind": &"floor", "x0": x0 + 30.0, "x1": x1 - 30.0, "breaks": ""})
	for p: Variant in (ar.get("platforms", []) as Array):
		var pa: Array = p as Array
		if float(pa[1]) < float(ar.get("roof_y", 560)):
			continue  # the shaft's ledges are above the hall's roof: out of the boss's segment
		_add_perch({"pos": Vector2(float(pa[0]) + float(pa[2]) * 0.5, float(pa[1])), "kind": &"ledge", "x0": float(pa[0]) + 8.0, "x1": float(pa[0]) + float(pa[2]) - 8.0, "breaks": ""})
	for c: Variant in (ar.get("chains", []) as Array):
		var ring: Array = (c as Dictionary).get("ring", []) as Array
		if ring.size() >= 2 and float(ring[1]) > float(ar.get("roof_y", 560)):
			anchors.append(Vector2(float(ring[0]), float(ring[1])))
	var ia: Array = ar.get("intro_at", [800, 860]) as Array
	spawn = Vector2(float(ia[0]), float(ia[1]))
	rect = Rect2(rect.position.x, float(ar.get("roof_y", 560)), rect.size.x, fy - float(ar.get("roof_y", 560)) + 40.0)


func _add_perch(p: Dictionary) -> void:
	var k: StringName = p["kind"] as StringName
	# R49 begin: a pillar is its own list (never a footing, never an edge)
	if k == &"pillar":
		pillars.append(p)
		return
	# R49 end
	if k == &"wall_l" or k == &"wall_r":
		walls.append(p)
	else:
		footings.append(p)


## The main footing (the widest floor or ledge): where the floor fight happens this phase.
func main_footing() -> Dictionary:
	var best: Dictionary = {}
	var bw: float = -1.0
	for p: Dictionary in footings:
		var w: float = float(p.get("x1", 0.0)) - float(p.get("x0", 0.0))
		if p["kind"] == &"floor":
			w += 4000.0  # a floor beats any ledge
		if w > bw:
			bw = w
			best = p
	return best


## The footing under x nearest below y (or {} when none): what he would land on.
func footing_at(x: float, y: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	for p: Dictionary in footings:
		if x < float(p.get("x0", 0.0)) - 1.0 or x > float(p.get("x1", 0.0)) + 1.0:
			continue
		var fy: float = (p["pos"] as Vector2).y
		var d: float = fy - y
		if d >= -24.0 and d < bd:
			bd = d
			best = p
	return best


## The footing nearest a point (any span), and the point on it: {perch, at}.
func nearest_footing(to: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var at: Vector2 = to
	var bd: float = INF
	for p: Dictionary in footings:
		var fy: float = (p["pos"] as Vector2).y
		var x: float = clampf(to.x, float(p.get("x0", 0.0)), float(p.get("x1", 0.0)))
		var q: Vector2 = Vector2(x, fy)
		var d: float = q.distance_to(to)
		if d < bd:
			bd = d
			best = p
			at = q
	return {"perch": best, "at": at}


## The wall face farther from x (the wall launch crosses to it) or nearer (it runs up it).
func wall_near(x: float) -> Dictionary:
	# R49 begin
	if den:
		return _den_near(x)
	# R49 end
	var best: Dictionary = {}
	var bd: float = INF
	for w: Dictionary in walls:
		var d: float = absf((w["pos"] as Vector2).x - x)
		if d < bd:
			bd = d
			best = w
	return best


func wall_far(x: float) -> Dictionary:
	# R49 begin
	if den:
		var lt: Dictionary = launch_target(x, aim_x if not is_nan(aim_x) else x)
		if not lt.is_empty():
			return lt
	# R49 end
	var best: Dictionary = {}
	var bd: float = -1.0
	for w: Dictionary in walls:
		var d: float = absf((w["pos"] as Vector2).x - x)
		if d > bd:
			bd = d
			best = w
	return best


## The left and right x where a body stops (the walls, else the segment's sides).
func x_min() -> float:
	var x: float = rect.position.x + 24.0
	for w: Dictionary in walls:
		if w["kind"] == &"wall_l":
			x = maxf(x, (w["pos"] as Vector2).x)
	return x


func x_max() -> float:
	var x: float = rect.end.x - 24.0
	for w: Dictionary in walls:
		if w["kind"] == &"wall_r":
			x = minf(x, (w["pos"] as Vector2).x)
	return x


## The highest anchor near x (a chain dive's hang), within the segment.
func high_anchor(x: float, max_dx: float, min_y: float = -INF) -> Variant:
	var best: Variant = null
	var by: float = INF
	for a: Vector2 in anchors:
		if absf(a.x - x) <= max_dx and rect.has_point(a) and a.y < by and a.y >= min_y:  # min_y: never above his screen (the lead's play: the camera lost both at the top edge)
			by = a.y
			best = a
	return best


## Calls on the arena (no-ops without one): the phase, a collapse, a spur.
func arena_call(method: StringName, args: Array) -> Variant:
	if arena != null and is_instance_valid(arena) and arena.has_method(method):
		return arena.callv(method, args)
	return null
# R49 begin: the den's wall faces (Run 49 F). Walls and the two faces of every pillar, each as a wall perch ({pos, kind: wall_l | wall_r, y0, y1}): a face on the boss's RIGHT is a
# wall_r (the boss stands to its left), a face on his left a wall_l. A launch crosses toward the hero by up to `launch_max_px`, never the whole 1920 px of the room.
const LAUNCH_MIN_PX: float = 160.0
var launch_max_px: float = 1000.0


func faces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w: Dictionary in walls:
		out.append(w)
	for p: Dictionary in pillars:
		var ym: float = (float(p.get("y0", 0.0)) + float(p.get("y1", 0.0))) * 0.5
		out.append({"pos": Vector2(float(p.get("x0", 0.0)), ym), "kind": &"wall_r", "y0": float(p.get("y0", 0.0)), "y1": float(p.get("y1", 0.0)), "pillar": String(p.get("id", "pillar"))})
		out.append({"pos": Vector2(float(p.get("x1", 0.0)), ym), "kind": &"wall_l", "y0": float(p.get("y0", 0.0)), "y1": float(p.get("y1", 0.0)), "pillar": String(p.get("id", "pillar"))})
	return out


func _den_near(x: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	for f: Dictionary in faces():
		var d: float = absf((f["pos"] as Vector2).x - x)
		if d < bd:
			bd = d
			best = f
	return best


## The face a launch from the wall nearest `from_x` crosses to: the face nearest `hero_x` among those `LAUNCH_MIN_PX`..`launch_max_px` away from it. {} when none (the move is then not offered).
func launch_target(from_x: float, hero_x: float) -> Dictionary:
	var from_face: Dictionary = _den_near(from_x)
	if from_face.is_empty():
		return {}
	var fx: float = (from_face["pos"] as Vector2).x
	var best: Dictionary = {}
	var bd: float = INF
	for f: Dictionary in faces():
		var x: float = (f["pos"] as Vector2).x
		var gap: float = absf(x - fx)
		if gap < LAUNCH_MIN_PX or gap > launch_max_px or (f.get("pillar", "") != "" and f.get("pillar", "") == from_face.get("pillar", "x")):
			continue
		var d: float = absf(x - hero_x)
		if d < bd:
			bd = d
			best = f
	return best


## The wall face nearest the hero within `max_dx` (a chain dive hangs on it): {} when none.
func face_near(hero_x: float, max_dx: float) -> Dictionary:
	var f: Dictionary = _den_near(hero_x)
	return f if not f.is_empty() and absf((f["pos"] as Vector2).x - hero_x) <= max_dx else {}
# R49 end
