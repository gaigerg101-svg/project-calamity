class_name RingHangers
extends Node2D
## Run 45 W (the lead's eye on my own pairs, 22 Nov: "the grapple RING floats in the open sky ... every ring must hang from something drawn"): every hook ring of the Snow and the Wasteland (SnowHook, WlRing)
## gets a DRAWN support, found from the room's own colliders, so nothing floats:
##   chain  something solid within UP_MAX above it (a rock overhang, a plank's underside): a chain from the ring up to an iron plate on that surface
##   rope   solid on both sides within SIDE_MAX at the chain's height (a gorge): a sagging rope between two iron eyes, the ring on a short chain from its middle
##   arm    solid on one side only: a beam from that wall to above the ring with a brace under it, the ring on a short chain
##   post   open sky: a post standing on the nearest ground (up to POST_SIDE_MAX to either side, down to POST_DOWN_MAX), an arm to above the ring with a brace, the ring on a short chain (a gallows)
## It draws only (behind the hero, whole pixels, steel / wood or rust iron by the place, no scaling, no dotted line); the hook still latches the ring node. `held_for(ring)` re-reads the colliders at the
## support's ends (the float check's "hang" class: the anchor must itself be held). F2 WORLD > R45 POWER TEACH.

const MASK: int = Actor.L_WORLD | Actor.L_ONEWAY
const RING_R: int = 6
const CHAIN_LEN: float = 12.0  ## ring top to the beam / rope
const UP_MAX: float = 150.0
const SIDE_MAX: float = 330.0
const POST_SIDE_MAX: float = 220.0
const POST_DOWN_MAX: float = 470.0
const RETRY_F: int = 45
const RETRIES: int = 8
const WOOD: Array[Color] = [Color("2e2332"), Color("5a3f3c"), Color("8a6a58")]  ## dark, mid, lit (the Snow's gallows)
const RUST: Array[Color] = [Color("2b1d1a"), Color("5a3a30"), Color("8d7578")]  ## the Wasteland's iron
const STEEL: Array[Color] = [Color("363e66"), Color("5f6a96"), Color("9aa4c8")]

var _plans: Dictionary = {}  ## ring instance id -> plan {kind, ...} ({} = nothing found yet)
var _tries: Dictionary = {}
var _tick: int = 0
var rust: bool = false


## One per room (SnowRoom / WastelandRoom call RingIndicator.attach, which calls this).
static func attach(room: Node2D) -> RingHangers:
	if room == null:
		return null
	for c: Node in room.get_children():
		if c is RingHangers:
			return c as RingHangers
	var r: RingHangers = RingHangers.new()
	r.name = "RingHangers"
	r.z_index = -1  # behind the hero and every body, in front of the painted places
	r.rust = room.is_in_group(&"wasteland_room")
	room.add_child(r)
	return r


## The plan for a ring at world `c` (tests call it with their own colliders). {} when nothing within reach holds it.
func plan_for(c: Vector2) -> Dictionary:
	var p: Dictionary = _plan(c, 1.0)
	if p.is_empty():
		p = _plan(c, 2.2)  # open sky far from everything: the same four ways with a longer reach (a taller post, a longer arm)
	return p


func _plan(c: Vector2, reach: float) -> Dictionary:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var top_y: float = c.y - float(RING_R) - CHAIN_LEN  # where the beam / rope runs
	var up: Dictionary = _ray(space, Vector2(c.x, c.y - float(RING_R) - 1.0), Vector2(c.x, c.y - UP_MAX))
	if not up.is_empty():
		return {"kind": "chain", "at": c, "to": (up["position"] as Vector2)}
	var lx: Dictionary = _ray(space, Vector2(c.x - 4.0, top_y), Vector2(c.x - SIDE_MAX * reach, top_y))
	var rx: Dictionary = _ray(space, Vector2(c.x + 4.0, top_y), Vector2(c.x + SIDE_MAX * reach, top_y))
	if not lx.is_empty() and not rx.is_empty() and reach <= 1.0 and (rx["position"] as Vector2).x - (lx["position"] as Vector2).x <= 420.0:  # a rope across a gorge, never a 1000 px wire
		return {"kind": "rope", "at": c, "a": lx["position"] as Vector2, "b": rx["position"] as Vector2, "y": top_y}
	var best: Dictionary = {}
	var best_cost: float = INF
	if not lx.is_empty():
		best = {"kind": "arm", "at": c, "wall": lx["position"] as Vector2, "dir": -1, "y": top_y}
		best_cost = 0.6 * (c.x - (lx["position"] as Vector2).x)
	if not rx.is_empty() and 0.6 * ((rx["position"] as Vector2).x - c.x) < best_cost:
		best = {"kind": "arm", "at": c, "wall": rx["position"] as Vector2, "dir": 1, "y": top_y}
		best_cost = 0.6 * ((rx["position"] as Vector2).x - c.x)
	# a post on the nearest ground (cheapest: near and short)
	var off: float = 0.0
	while off <= POST_SIDE_MAX * reach:
		for sgn: int in ([1, -1] if off > 0.0 else [1]):
			var px: float = c.x + float(sgn) * off
			var g: Dictionary = _ray(space, Vector2(px, top_y), Vector2(px, top_y + POST_DOWN_MAX * reach))
			if g.is_empty():
				continue
			var gy: float = (g["position"] as Vector2).y
			var cost: float = 0.6 * off + 0.5 * (gy - top_y)  # a short gallows on a near lip beats a tall mast in the middle of a chasm
			if cost < best_cost and gy - top_y >= 24.0:
				best_cost = cost
				best = {"kind": "post", "at": c, "base": Vector2(px, gy), "y": top_y, "dir": -sgn}
		off += 20.0
	return best


func _ray(space: PhysicsDirectSpaceState2D, a: Vector2, b: Vector2) -> Dictionary:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(a, b, MASK)
	return space.intersect_ray(q)


## Does a collider still hold the plan's anchor ends? (the float check's "hang": the anchor itself is held.)
func held_for(ring: Node2D) -> bool:
	var p: Dictionary = _plans.get(ring.get_instance_id(), {}) as Dictionary
	if p.is_empty():
		return false
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	match String(p["kind"]):
		"chain":
			return not _ray(space, (p["to"] as Vector2) + Vector2(0.0, 3.0), (p["to"] as Vector2) + Vector2(0.0, -3.0)).is_empty()
		"rope":
			return _touch(space, p["a"] as Vector2, -1) and _touch(space, p["b"] as Vector2, 1)
		"arm":
			return _touch(space, p["wall"] as Vector2, int(p["dir"]))
		"post":
			var b: Vector2 = p["base"] as Vector2
			return not _ray(space, b + Vector2(0.0, -4.0), b + Vector2(0.0, 3.0)).is_empty()
	return false


## A collider within 3 px of `at`, looking along x (`toward` = +1 looks right).
func _touch(space: PhysicsDirectSpaceState2D, at: Vector2, toward: int) -> bool:
	return not _ray(space, at + Vector2(float(-toward) * 4.0, 0.0), at + Vector2(float(toward) * 3.0, 0.0)).is_empty()


## The plan for this ring now (made when missing), and whether a collider holds its anchor: the float check's call.
func ensure(ring: Node2D) -> bool:
	var id: int = ring.get_instance_id()
	if (_plans.get(id, {}) as Dictionary).is_empty():
		_plans[id] = plan_for(ring.global_position)
		queue_redraw()
	return held_for(ring)


func plan_of(ring: Node2D) -> Dictionary:
	return _plans.get(ring.get_instance_id(), {}) as Dictionary


func _physics_process(_d: float) -> void:
	_tick += 1
	if _tick % 15 != 0:
		return
	var changed: bool = false
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not _is_ours(r):
			continue
		var id: int = r.get_instance_id()
		if _plans.has(id) and not (_plans[id] as Dictionary).is_empty():
			continue
		if _tries.get(id, 0) >= RETRIES or _tick < int(_tries.get(-id, 0)):
			continue
		_tries[id] = int(_tries.get(id, 0)) + 1
		_tries[-id] = _tick + RETRY_F  # the neighbour screens' colliders may not be in yet: ask again a little later
		var p: Dictionary = plan_for(r.global_position)
		_plans[id] = p
		changed = true
	if changed:
		queue_redraw()


## The rings this draws for: the Snow's and the Wasteland's (not the lab's free ring, not a moving ward).
static func _is_ours(r: Node2D) -> bool:
	var s: Script = r.get_script() as Script
	if s == null:
		return false
	var cls: String = String(s.get_global_name())
	return cls == "SnowHook" or cls == "WlRing"


func _draw() -> void:
	# R53 begin
	if has_meta(&"r53_shiver"):
		_draw_r53()  # Run 53 lane A (F2 WORLD > R53 WORLD ANIM, R53Life): a chain or rope he passes shivers on whole pixels; no meta = the drawing below
		return
	# R53 end
	var pal: Array[Color] = RUST if rust else WOOD
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not _is_ours(r):
			continue
		var p: Dictionary = _plans.get(r.get_instance_id(), {}) as Dictionary
		if p.is_empty():
			continue
		var c: Vector2 = r.global_position.round()
		match String(p["kind"]):
			"chain":
				var to: Vector2 = (p["to"] as Vector2).round()
				_chain(Vector2(c.x, c.y - float(RING_R) - 1.0), to.y + 2.0)
				_plate(to)
			"rope":
				var a: Vector2 = (p["a"] as Vector2).round()
				var b: Vector2 = (p["b"] as Vector2).round()
				_rope(a, b, c.x, float(p["y"]), pal)
				_chain(Vector2(c.x, c.y - float(RING_R) - 1.0), float(p["y"]) + float(sag(a, b, c.x)))
				_eye(a)
				_eye(b)
			"arm":
				var w: Vector2 = (p["wall"] as Vector2).round()
				var dr: int = int(p["dir"])
				_beam(Vector2(w.x, float(p["y"])), Vector2(c.x, float(p["y"])), pal)
				_brace(w, float(p["y"]), -dr, minf(24.0, absf(c.x - w.x) * 0.5), pal)
				_chain(Vector2(c.x, c.y - float(RING_R) - 1.0), float(p["y"]) + 3.0)
				_plate(Vector2(w.x, float(p["y"])))
			"post":
				var base: Vector2 = (p["base"] as Vector2).round()
				var y: float = float(p["y"])
				_post(base, y, pal)
				_beam(Vector2(base.x - float(int(p["dir"])) * 2.0, y), Vector2(c.x, y), pal)
				_brace(Vector2(base.x, y + 22.0), y, -int(p["dir"]), minf(22.0, absf(c.x - base.x) * 0.5), pal)
				_chain(Vector2(c.x, c.y - float(RING_R) - 1.0), y + 3.0)


static func sag(a: Vector2, b: Vector2, x: float) -> int:
	var t: float = clampf((x - a.x) / maxf(1.0, b.x - a.x), 0.0, 1.0)
	return roundi(6.0 * 4.0 * t * (1.0 - t))


## A chain from `from` (the ring's top) up to y `to_y`: 2 px wide links, a light edge, one px gap every third row.
func _chain(from: Vector2, to_y: float) -> void:
	var y: float = from.y
	var i: int = 0
	while y > to_y:
		if i % 3 != 2:
			draw_rect(Rect2(from.x - 1.0, y - 1.0, 2, 1), STEEL[1])
			draw_rect(Rect2(from.x - 1.0, y - 1.0, 1, 1), STEEL[2])
		else:
			draw_rect(Rect2(from.x, y - 1.0, 1, 1), STEEL[0])
		y -= 1.0
		i += 1


func _plate(at: Vector2) -> void:
	draw_rect(Rect2(at.x - 3.0, at.y - 1.0, 7, 3), STEEL[0])
	draw_rect(Rect2(at.x - 2.0, at.y - 1.0, 5, 2), STEEL[1])
	draw_rect(Rect2(at.x, at.y - 1.0, 1, 1), STEEL[2])  # the rivet


func _eye(at: Vector2) -> void:
	draw_rect(Rect2(at.x - 2.0, at.y - 2.0, 4, 4), STEEL[0])
	draw_rect(Rect2(at.x - 1.0, at.y - 1.0, 2, 2), STEEL[2])


func _rope(a: Vector2, b: Vector2, mid_x: float, y: float, pal: Array[Color]) -> void:
	var x: float = a.x
	while x <= b.x:
		var yy: float = y + float(sag(a, b, x))
		draw_rect(Rect2(x, yy, 1, 1), pal[1])
		if int(x) % 5 == 0:
			draw_rect(Rect2(x, yy - 1.0, 1, 1), pal[2])  # a light strand every few px
		x += 1.0


func _beam(a: Vector2, b: Vector2, pal: Array[Color]) -> void:
	var x0: float = minf(a.x, b.x)
	var x1: float = maxf(a.x, b.x)
	draw_rect(Rect2(x0, a.y - 2.0, x1 - x0 + 1.0, 6), pal[0])  # a 6 px beam
	draw_rect(Rect2(x0, a.y - 1.0, x1 - x0 + 1.0, 4), pal[1])
	draw_rect(Rect2(x0, a.y - 1.0, x1 - x0 + 1.0, 1), pal[2])


## A 45 degree strut from the wall point `w` (its top end at y `beam_y`, `dir` = which way the beam runs from the wall: +1 right) down the wall by `len`.
func _brace(w: Vector2, beam_y: float, dir: int, len: float, pal: Array[Color]) -> void:
	var n: int = int(len)
	for i: int in n:
		var x: float = w.x + float(dir * (n - i))
		var y: float = beam_y + 3.0 + float(i)
		draw_rect(Rect2(x - 1.0, y, 2, 2), pal[1])
		draw_rect(Rect2(x - 1.0, y, 1, 1), pal[2])


func _post(base: Vector2, top_y: float, pal: Array[Color]) -> void:
	var h: float = base.y - top_y
	draw_rect(Rect2(base.x - 5.0, top_y - 1.0, 11, h + 1.0), pal[0])  # a real timber: 9 px with a dark edge, a lit left face
	draw_rect(Rect2(base.x - 4.0, top_y, 9, h), pal[1])
	draw_rect(Rect2(base.x - 4.0, top_y, 2, h), pal[2])
	var y: float = top_y + 44.0  # cross braces down a tall mast (an X every 56 px) so it reads as scaffolding, not a stick
	while y < base.y - 30.0:
		for i: int in 28:
			var t: float = float(i) / 27.0
			draw_rect(Rect2(base.x - 12.0 + 24.0 * t - 1.0, y + 28.0 * t - 1.0, 2, 2), pal[1])
			draw_rect(Rect2(base.x + 12.0 - 24.0 * t - 1.0, y + 28.0 * t - 1.0, 2, 2), pal[1])
		y += 56.0
	draw_rect(Rect2(base.x - 8.0, top_y - 3.0, 17, 3), pal[0])  # a cap plate
	draw_rect(Rect2(base.x - 7.0, top_y - 3.0, 15, 2), pal[2])
	draw_rect(Rect2(base.x - 9.0, base.y - 4.0, 19, 4), pal[0])  # the foot plate
	draw_rect(Rect2(base.x - 8.0, base.y - 4.0, 17, 3), pal[1])


# R53 begin
## Run 53 lane A: the same supports, each ring's chain / rope shivering by its meta "r53_shiver_dx" (whole pixels): the middle of a chain steps
## sideways, a rope's middle steps up or down, both ends stay on their plate / eyes / ring (nothing comes loose; the ring itself never moves).
func _draw_r53() -> void:
	var pal: Array[Color] = RUST if rust else WOOD
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not _is_ours(r):
			continue
		var p: Dictionary = _plans.get(r.get_instance_id(), {}) as Dictionary
		if p.is_empty():
			continue
		var dx: int = int(r.get_meta(&"r53_shiver_dx", 0))
		var c: Vector2 = r.global_position.round()
		match String(p["kind"]):
			"chain":
				var to: Vector2 = (p["to"] as Vector2).round()
				_chain_r53(Vector2(c.x, c.y - float(RING_R) - 1.0), to.y + 2.0, dx)
				_plate(to)
			"rope":
				var a: Vector2 = (p["a"] as Vector2).round()
				var b: Vector2 = (p["b"] as Vector2).round()
				_rope_r53(a, b, float(p["y"]), pal, dx)
				_chain_r53(Vector2(c.x, c.y - float(RING_R) - 1.0), float(p["y"]) + float(sag(a, b, c.x)), 0)
				_eye(a)
				_eye(b)
			"arm":
				var w: Vector2 = (p["wall"] as Vector2).round()
				var dr: int = int(p["dir"])
				_beam(Vector2(w.x, float(p["y"])), Vector2(c.x, float(p["y"])), pal)
				_brace(w, float(p["y"]), -dr, minf(24.0, absf(c.x - w.x) * 0.5), pal)
				_chain_r53(Vector2(c.x, c.y - float(RING_R) - 1.0), float(p["y"]) + 3.0, dx)
				_plate(Vector2(w.x, float(p["y"])))
			"post":
				var base: Vector2 = (p["base"] as Vector2).round()
				var y: float = float(p["y"])
				_post(base, y, pal)
				_beam(Vector2(base.x - float(int(p["dir"])) * 2.0, y), Vector2(c.x, y), pal)
				_brace(Vector2(base.x, y + 22.0), y, -int(p["dir"]), minf(22.0, absf(c.x - base.x) * 0.5), pal)
				_chain_r53(Vector2(c.x, c.y - float(RING_R) - 1.0), y + 3.0, dx)


## The chain with its middle third `dx` px aside (the links next to the ring and to the top stay put).
func _chain_r53(from: Vector2, to_y: float, dx: int) -> void:
	var y: float = from.y
	var i: int = 0
	var length: float = maxf(1.0, from.y - to_y)
	while y > to_y:
		var f: float = (from.y - y) / length
		var ox: float = float(dx) if f > 0.25 and f < 0.75 else 0.0
		if i % 3 != 2:
			draw_rect(Rect2(from.x - 1.0 + ox, y - 1.0, 2, 1), STEEL[1])
			draw_rect(Rect2(from.x - 1.0 + ox, y - 1.0, 1, 1), STEEL[2])
		else:
			draw_rect(Rect2(from.x + ox, y - 1.0, 1, 1), STEEL[0])
		y -= 1.0
		i += 1


## The rope with its two quarter spans `dx` px up or down (the eyes and the middle, where the ring's chain hangs, stay put).
func _rope_r53(a: Vector2, b: Vector2, y: float, pal: Array[Color], dx: int) -> void:
	var x: float = a.x
	var span: float = maxf(1.0, b.x - a.x)
	while x <= b.x:
		var f: float = (x - a.x) / span
		var oy: float = float(dx) if (f > 0.15 and f < 0.4) else (float(-dx) if (f > 0.6 and f < 0.85) else 0.0)
		var yy: float = y + float(sag(a, b, x)) + oy
		draw_rect(Rect2(x, yy, 1, 1), pal[1])
		if int(x) % 5 == 0:
			draw_rect(Rect2(x, yy - 1.0, 1, 1), pal[2])
		x += 1.0
# R53 end
