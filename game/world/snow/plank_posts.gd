class_name PlankPosts
extends Node2D
## Run 45 W (GG 22 Nov, the Snow screenshots: "planks without posts"; the lead: nothing floats): a one-way plank of the Snow whose painted picture draws NOTHING under its ends (tools/r45w/plank_audit.py reads
## the chunk pictures: 82 of the 217 planks; data/snow/plank_posts.json lists them by world x / y) gets a drawn support, found from the colliders around it, in this order:
##   * a WALL bracket: a solid within WALL_MAX px of a plank end at its level: a 4 px timber from the wall to the end and a diagonal strut under it;
##   * a POST: ground within POST_MAX px under it: a 7 px timber with X braces standing on a foot plate (a narrow plank: one under its middle; a wide one: one under each end);
##   * a CHAIN: a ceiling within UP_MAX px over it: two chains up to a plate on the ceiling;
##   * nothing: it is recorded in `bare` (the float check and the report name it).
## Attached by SnowChunk after it builds its planks (one line there); drawn behind the hero and every body, in front of the painted places (z -1), whole pixels in the Snow's gallows wood. Owned by F2 WORLD > R45 PERCHES
## (the same switch as the crows' and the hive's supports: "things hang from something drawn").

const DATA_PATH: String = "res://data/snow/plank_posts.json"
const MASK: int = Actor.L_WORLD
const WALL_MAX: float = 34.0
const POST_MAX: float = 300.0
const UP_MAX: float = 200.0
const WIDE: float = 110.0
const RETRY_F: int = 45
const RETRIES: int = 6
const WOOD: Array[Color] = [Color("2e2332"), Color("5a3f3c"), Color("8a6a58")]

static var _rows: Dictionary = {}  ## "x|y" (world, rounded) -> true
static var _piers: Array[Dictionary] = []  ## the audit's painted piers {x, y (world, the first row under the pier), w, col, row (picture coordinates)}
static var _loaded: bool = false
const PIER_GAP_MIN: float = 14.0  ## a painted pier that stops this far (or more) above the ground under it is standing on air
const PIER_DOWN_MAX: float = 460.0
const TILE_H: int = 16  ## the pier's own last rows, repeated down to the ground

var entries: Array[Dictionary] = []  ## [{rect (chunk-local, the plank's 8 px top slab), done, supports: [{kind, ...}], tries}]
var bare: Array[Rect2] = []  ## planks with no support found (global rects)
var pier_entries: Array[Dictionary] = []  ## [{x, y (global), w, col, row, done, y1: the ground (0 = none / not needed)}]
var _tick: int = 0
var _need_play: bool = false  ## a pier was planned before the chunk's painted picture was in: draw it again when it is


static func on() -> bool:
	return Perch.on()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not d is Dictionary:
		return
	for r: Dictionary in ((d as Dictionary).get("planks", []) as Array):
		_rows["%d|%d" % [roundi(float(r["x"])), roundi(float(r["y"]))]] = true
	for pr: Variant in ((d as Dictionary).get("piers", []) as Array):
		_piers.append(pr as Dictionary)


static func hangs(world_x: float, world_y: float) -> bool:
	_load()
	return _rows.has("%d|%d" % [roundi(world_x), roundi(world_y)])


## One line in SnowChunk._ready, after the planks are built: the chunk's own listed planks get a support node. Returns it (null: none listed / row OFF).
static func attach(chunk: Node2D, platforms: Array[Rect2]) -> PlankPosts:
	if not on():
		return null
	var list: Array[Rect2] = []
	for p: Rect2 in platforms:
		if hangs(chunk.position.x + p.position.x, chunk.position.y + p.position.y):
			list.append(Rect2(p.position, Vector2(p.size.x, 8.0)))
	_load()
	var cw: float = float(chunk.get(&"width")) if chunk.get(&"width") != null else 640.0
	var mine: Array[Dictionary] = []
	for pr: Dictionary in _piers:
		var px: float = float(pr["x"])
		if px >= chunk.position.x and px < chunk.position.x + cw:
			mine.append(pr)
	if list.is_empty() and mine.is_empty():
		return null
	var n: PlankPosts = PlankPosts.new()
	n.name = "PlankPosts"
	n.z_index = -1
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for r: Rect2 in list:
		n.entries.append({"rect": r, "done": false, "supports": [] as Array[Dictionary], "tries": 0})
	for pr2: Dictionary in mine:
		n.pier_entries.append({"x": float(pr2["x"]), "y": float(pr2["y"]), "w": int(pr2["w"]), "col": int(pr2["col"]), "row": int(pr2["row"]), "done": false, "y1": 0.0, "tries": 0})
	chunk.add_child(n)
	return n


func _ready() -> void:
	add_to_group(&"plank_posts")


func _physics_process(_d: float) -> void:
	_tick += 1
	if _need_play and _tick % 10 == 0 and get_parent() != null and get_parent().get_node_or_null(^"Play") != null:
		_need_play = false
		queue_redraw()
	if _tick != 3 and _tick % RETRY_F != 0:
		return
	var changed: bool = false
	for e: Dictionary in entries:
		if bool(e["done"]) or int(e["tries"]) > RETRIES:
			continue
		e["tries"] = int(e["tries"]) + 1
		var sup: Array[Dictionary] = plan(get_world_2d().direct_space_state, global_rect(e["rect"] as Rect2))
		if not sup.is_empty():
			e["supports"] = sup
			e["done"] = true
			changed = true
		elif int(e["tries"]) > RETRIES:
			bare.append(global_rect(e["rect"] as Rect2))
	for pe: Dictionary in pier_entries:
		if bool(pe["done"]) or int(pe["tries"]) > RETRIES:
			continue
		pe["tries"] = int(pe["tries"]) + 1
		var g: float = plan_pier(get_world_2d().direct_space_state, float(pe["x"]) + float(int(pe["w"])) * 0.5, float(pe["y"]))
		if g > 0.0:
			pe["y1"] = g
			pe["done"] = true
			changed = true
		elif g == 0.0:
			pe["done"] = true  # it stands on the ground (or over nothing: left as painted)
	if changed:
		queue_redraw()


func global_rect(r: Rect2) -> Rect2:
	return Rect2(to_global(r.position), r.size)


func local_support(s: Dictionary) -> Dictionary:
	var out: Dictionary = s.duplicate()
	for k: String in ["x", "wx"]:
		if out.has(k):
			out[k] = to_local(Vector2(float(out[k]), 0.0)).x
	for k2: String in ["y", "y0", "y1"]:
		if out.has(k2):
			out[k2] = to_local(Vector2(0.0, float(out[k2]))).y
	return out


## A painted pier that ends at world (x, y): the y of the ground it should reach when it stops at least PIER_GAP_MIN above it (a pier standing on air), 0 when it stands on the ground or over nothing within
## PIER_DOWN_MAX, -1 when the ground is not there to read yet (the chunk under it is not streamed in: ask again).
static func plan_pier(space: PhysicsDirectSpaceState2D, x: float, y: float) -> float:
	var h: Dictionary = _hit(space, Vector2(x, y + 1.0), Vector2(x, y + PIER_DOWN_MAX))
	if h.is_empty():
		return -1.0
	var gy: float = (h["position"] as Vector2).y
	return gy if gy - y >= PIER_GAP_MIN else 0.0


static func _hit(space: PhysicsDirectSpaceState2D, a: Vector2, b: Vector2) -> Dictionary:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(a, b, MASK)
	return space.intersect_ray(q)


## The supports of one plank (global rect of its slab): [] = nothing found. Wall brackets first, then posts, then chains.
static func plan(space: PhysicsDirectSpaceState2D, r: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var under: float = r.end.y
	var ends: Array[float] = [r.position.x + 5.0, r.end.x - 6.0]
	# 1. a wall within WALL_MAX of an end, at the plank's level
	for i: int in 2:
		var dir: float = -1.0 if i == 0 else 1.0
		var h: Dictionary = _hit(space, Vector2(ends[i], under + 3.0), Vector2(ends[i] + dir * WALL_MAX, under + 3.0))
		if not h.is_empty():
			out.append({"kind": "wall", "x": ends[i], "wx": (h["position"] as Vector2).x, "y": under})
	if not out.is_empty():
		return out
	# 2. ground under it: one post under the middle (narrow) or under each end (wide)
	var xs: Array[float] = []
	if r.size.x >= WIDE:
		xs.append(ends[0])
		xs.append(ends[1])
	else:
		xs.append(r.position.x + r.size.x * 0.5)
	var posts: Array[Dictionary] = []
	for x: float in xs:
		var d: Dictionary = _hit(space, Vector2(x, under + 1.0), Vector2(x, under + POST_MAX))
		if not d.is_empty():
			posts.append({"kind": "post", "x": x, "y0": under, "y1": (d["position"] as Vector2).y})
	if posts.size() == xs.size():
		return posts
	# 3. a ceiling over it: a chain at each end
	var chains: Array[Dictionary] = []
	for x2: float in ends:
		var u: Dictionary = _hit(space, Vector2(x2, r.position.y - 2.0), Vector2(x2, r.position.y - UP_MAX))
		if not u.is_empty():
			chains.append({"kind": "chain", "x": x2, "y0": r.position.y, "y1": (u["position"] as Vector2).y})
	if chains.size() == 2:
		return chains
	return posts  # whatever posts were found (a wide plank with one end over a pit), else []


func _draw() -> void:
	var play: Sprite2D = get_parent().get_node_or_null(^"Play") as Sprite2D if get_parent() != null else null
	if play == null:
		for pe0: Dictionary in pier_entries:
			if float(pe0["y1"]) > 0.0:
				_need_play = true
	if play != null and play.texture != null:
		for pe: Dictionary in pier_entries:  # a painted pier that stopped in the air: its own last rows, repeated down to the ground
			if float(pe["y1"]) <= 0.0:
				continue
			var top: Vector2 = to_local(Vector2(float(pe["x"]), float(pe["y"])))
			var bottom_y: float = to_local(Vector2(0.0, float(pe["y1"]) + 2.0)).y  # 2 px into the ground: it stands in it
			var wpx: int = int(pe["w"])
			var y: float = top.y
			while y < bottom_y:
				var hh: float = minf(float(TILE_H), bottom_y - y)
				draw_texture_rect_region(play.texture, Rect2(top.x, y, float(wpx), hh), Rect2(float(int(pe["col"])), float(int(pe["row"]) - TILE_H), float(wpx), hh))
				y += hh
	for e: Dictionary in entries:
		for s0: Dictionary in (e["supports"] as Array[Dictionary]):
			var s: Dictionary = local_support(s0)
			match String(s["kind"]):
				"post":
					_post(float(s["x"]), float(s["y0"]), float(s["y1"]))
				"wall":
					_bracket(float(s["x"]), float(s["wx"]), float(s["y"]))
				"chain":
					_chain(float(s["x"]), float(s["y0"]), float(s["y1"]))


func _post(x: float, y0: float, y1: float) -> void:
	var xi: float = roundf(x)
	var top: float = roundf(y0)
	var base: float = roundf(y1)
	var h: float = base - top
	draw_rect(Rect2(xi - 4.0, top, 9, h), WOOD[0])  # a 9 px timber with a dark edge and a lit left face
	draw_rect(Rect2(xi - 3.0, top, 7, h - 1.0), WOOD[1])
	draw_rect(Rect2(xi - 3.0, top, 2, h - 1.0), WOOD[2])
	var y: float = top + 36.0  # X braces down a tall post
	while y < base - 26.0:
		for i: int in 24:
			var t: float = float(i) / 23.0
			draw_rect(Rect2(roundf(xi - 11.0 + 22.0 * t), roundf(y + 24.0 * t), 2, 2), WOOD[1])
			draw_rect(Rect2(roundf(xi + 11.0 - 22.0 * t), roundf(y + 24.0 * t), 2, 2), WOOD[1])
		y += 48.0
	draw_rect(Rect2(xi - 7.0, top, 15, 3), WOOD[0])  # the cap plate under the plank
	draw_rect(Rect2(xi - 6.0, top, 13, 2), WOOD[2])
	draw_rect(Rect2(xi - 8.0, base - 4.0, 17, 4), WOOD[0])  # the foot plate
	draw_rect(Rect2(xi - 7.0, base - 4.0, 15, 3), WOOD[1])


func _bracket(x: float, wx: float, y: float) -> void:
	var xa: float = roundf(minf(x, wx))
	var xb: float = roundf(maxf(x, wx))
	var yy: float = roundf(y)
	draw_rect(Rect2(xa, yy, xb - xa + 1.0, 5), WOOD[0])  # a 5 px beam from the wall to the plank's end
	draw_rect(Rect2(xa, yy + 1.0, xb - xa + 1.0, 3), WOOD[1])
	draw_rect(Rect2(xa, yy + 1.0, xb - xa + 1.0, 1), WOOD[2])
	var dirn: float = 1.0 if wx < x else -1.0  # the strut goes from the wall, down 18 px, up to the beam 18 px out
	var n: int = 18
	for i: int in n:
		var t: float = float(i) / float(n - 1)
		draw_rect(Rect2(roundf(wx + dirn * 18.0 * t), roundf(yy + 20.0 - 15.0 * t), 3, 3), WOOD[1])


func _chain(x: float, y0: float, y1: float) -> void:
	var xi: float = roundf(x)
	var y: float = roundf(y1)
	var top: float = roundf(y0)
	var k: int = 0
	while y < top:
		draw_rect(Rect2(xi - 1.0, y, 2, 2 if k % 2 == 0 else 1), WOOD[1] if k % 2 == 0 else WOOD[2])
		y += 3.0
		k += 1
	draw_rect(Rect2(xi - 4.0, roundf(y1), 9, 3), WOOD[0])  # the plate on the ceiling
	draw_rect(Rect2(xi - 3.0, roundf(y1), 7, 2), WOOD[1])
