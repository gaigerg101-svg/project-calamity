class_name FloatProbe
extends RefCounted
## Run 45 W (GG 22 Nov: "a crow just floating on nothing", "why is there like a floating beehive"): the one reader of "does this thing stand on, hang from or fly from something drawn".
## Shared by tools/r45w/float_check.gd (the headless check every lane's check runs) and by the props that join it (group &"float_checked": float_sprite() -> Sprite2D, float_mode() -> &"stand" | &"hang").
##   * `rows(sprite)`: the drawing's lowest opaque row (world y of its bottom edge), the world x span of its lowest two rows, and the highest opaque row (read from the PNG, alpha > 0.5).
##   * `stands(space, rows)`: a collider (world, or a one-way ledge / branch) whose top sits within [foot - SINK_PX, foot + TOL_PX] under any of the lowest-row x samples.
##   * `hangs(space, rows)`: a collider within TOL_PX of the highest row (the cord's end), and when that collider belongs to a prop with `float_anchor_supported()` that prop must say true (the anchor is itself supported).
## A sprite that is not opaque anywhere has no rows ({}); the caller reports it as unreadable, never as a pass.

const TOL_PX: float = 2.0  ## the feet may hang this far over the surface (a 2 px gap is a hover, not a stand)
const SINK_PX: float = 6.0  ## the feet may sit this far into a surface before it counts as buried (warned by the tool)
const MASK: int = Actor.L_WORLD | Actor.L_ONEWAY


## The rows of a sprite's current drawing, in world px: {foot_y, x0, x1, top_y, top_x0, top_x1} or {} when it draws nothing.
static func rows(s: Sprite2D) -> Dictionary:
	if s == null or s.texture == null:
		return {}
	var img: Image = s.texture.get_image()
	if img == null or img.is_empty():
		return {}
	if img.is_compressed():
		img.decompress()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var ox: int = 0
	var oy: int = 0
	if s.region_enabled:
		ox = int(s.region_rect.position.x)
		oy = int(s.region_rect.position.y)
		w = int(s.region_rect.size.x)
		h = int(s.region_rect.size.y)
	var low: int = -1
	var high: int = -1
	for y: int in range(h - 1, -1, -1):
		for x: int in w:
			if img.get_pixel(ox + x, oy + y).a > 0.5:
				low = y
				break
		if low >= 0:
			break
	if low < 0:
		return {}
	for y2: int in h:
		for x2: int in w:
			if img.get_pixel(ox + x2, oy + y2).a > 0.5:
				high = y2
				break
		if high >= 0:
			break
	var lo_span: Vector2i = _span(img, ox, oy, w, maxi(0, low - 1), low)
	var hi_span: Vector2i = _span(img, ox, oy, w, high, mini(h - 1, high + 1))
	var tl: Vector2 = s.offset - (Vector2(float(w), float(h)) * 0.5 if s.centered else Vector2.ZERO)
	var gt: Transform2D = s.global_transform
	var foot: Vector2 = gt * (tl + Vector2(0.0, float(low + 1)))
	var top: Vector2 = gt * (tl + Vector2(0.0, float(high)))
	var xs: Array[float] = []
	for px: int in [lo_span.x, lo_span.y + 1]:
		xs.append((gt * (tl + Vector2(float(_flip(s, px, w)), 0.0))).x)
	var txs: Array[float] = []
	for tp: int in [hi_span.x, hi_span.y + 1]:
		txs.append((gt * (tl + Vector2(float(_flip(s, tp, w)), 0.0))).x)
	return {"foot_y": foot.y, "x0": minf(xs[0], xs[1]), "x1": maxf(xs[0], xs[1]), "top_y": top.y,
		"top_x0": minf(txs[0], txs[1]), "top_x1": maxf(txs[0], txs[1])}


static func _flip(s: Sprite2D, px: int, w: int) -> int:
	return w - px if s.flip_h else px


## The first and last opaque column in rows y0..y1 (inclusive) of the drawing.
static func _span(img: Image, ox: int, oy: int, w: int, y0: int, y1: int) -> Vector2i:
	var a: int = w
	var b: int = -1
	for y: int in range(y0, y1 + 1):
		for x: int in w:
			if img.get_pixel(ox + x, oy + y).a > 0.5:
				a = mini(a, x)
				b = maxi(b, x)
	if b < 0:
		return Vector2i(0, 0)
	return Vector2i(a, b)


## Does a collider hold the feet? {ok, hit_y, gap, collider}: gap = surface y - foot_y (> 0 = the surface is lower than the feet = floating by that many px; the nearest surface under the feet
## within 600 px is reported when it is not held, hit_y = INF when there is none).
static func stands(space: PhysicsDirectSpaceState2D, r: Dictionary) -> Dictionary:
	if r.is_empty():
		return {"ok": false, "hit_y": INF, "gap": INF, "collider": null, "unreadable": true}
	var foot: float = float(r["foot_y"])
	var x0: float = float(r["x0"])
	var x1: float = float(r["x1"])
	var xs: Array[float] = [(x0 + x1) * 0.5]
	var x: float = x0
	while x <= x1:
		xs.append(x)
		x += 3.0
	xs.append(x1)
	var best_gap: float = INF
	var best_hit: float = INF
	var hit_obj: Object = null
	for sx: float in xs:
		for above: float in [SINK_PX + 2.0, 100.0]:  # the second ray starts high: it finds a floor the drawing is buried under (a Mawroot waiting underground), never a pass
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(sx, foot - above), Vector2(sx, foot + 600.0), MASK)
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				continue
			var hy: float = (hit["position"] as Vector2).y
			var gap: float = hy - foot
			if best_gap == INF or absf(gap) < absf(best_gap):
				best_gap = gap
				best_hit = hy
				hit_obj = hit.get("collider") as Object
			if gap <= TOL_PX and gap >= -SINK_PX:
				return {"ok": true, "hit_y": hy, "gap": gap, "collider": hit.get("collider")}
	return {"ok": false, "hit_y": best_hit, "gap": best_gap, "collider": hit_obj}


## Does a collider hold the cord's end from above (within TOL_PX of the top row), and is that anchor itself held? {ok, anchor_supported, collider}.
static func hangs(space: PhysicsDirectSpaceState2D, r: Dictionary) -> Dictionary:
	if r.is_empty():
		return {"ok": false, "anchor_supported": false, "collider": null, "unreadable": true}
	var top: float = float(r["top_y"])
	var cx: float = (float(r["top_x0"]) + float(r["top_x1"])) * 0.5
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(cx, top + 4.0), Vector2(cx, top - TOL_PX - 1.0), MASK)
	q.hit_from_inside = true
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return {"ok": false, "anchor_supported": false, "collider": null}
	var col: Object = hit.get("collider") as Object
	var sup: bool = true  # the world's own solids are held by definition
	var n: Node = col as Node
	while n != null:
		if n.has_method(&"float_anchor_supported"):
			sup = bool(n.call(&"float_anchor_supported"))
			break
		n = n.get_parent()
	return {"ok": true, "anchor_supported": sup, "collider": col}
