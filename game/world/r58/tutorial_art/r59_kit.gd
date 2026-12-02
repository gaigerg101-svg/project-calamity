class_name R59Kit
extends RefCounted
## Run 59 lane Y (row WORLD > R59 TUTORIAL PASS, `R59Scope.tutorial()`; OFF = Run 58's yard, node for node): the tutorial's ONE kit
## (docs/goal59/TUTORIAL_LOOK.md), used by R58TutorialArt only while the row is ON:
##   - every hanging piece (the RedBag, the sacks, the high lamp) hangs from something DRAWN (GG 30 Nov: "a random flying punching bag"):
##     a timber gallows standing on the floor (post + brace + beam + hook, built from parts so it fits any pivot), sacks at one height
##     share ONE drill beam on two posts, and a piece with a ledge <= ceiling_max px above it hangs from that ledge by a short chain;
##   - the plank platforms are ONE continuous timber run (the gallows' own beam: one kit) with iron end plates, never bevelled 92 px slabs;
##   - the opal rim (N7): ONE highlight for everything to be touched: a 1 px ring round the drawing's own silhouette (the outline baked by
##     tools/r59y/kit59.py), whole colours from the opal family (never gold, never amber), pulsing between a bright and a dim step.
## Everything is 1:1, Nearest, alpha 0/255; nothing collides. Parts: assets/world/tutorial58/r59/ (place.json "r59").

const KINDS_HANGING: Array[String] = ["redbag", "sack", "highmark"]
const RIM_DIR: String = "r59/rim/"


## The "r59" block of place.json (an empty dictionary when it has none).
static func cfg(art: R58TutorialArt) -> Dictionary:
	return art.cfg.get("r59", {}) as Dictionary


static func gal(art: R58TutorialArt) -> Dictionary:
	return cfg(art).get("gal", {}) as Dictionary


## The point a hanging piece's drawing hangs from (art space): the RedBag's and the sacks' node is their rope's pivot (the drawing carries its
## own rope from it); the high lamp's node is the lamp's foot, its top (the ring) 17 px higher.
static func hang_point(t: R58TutorialArt.TrainerArt) -> Vector2:
	var p: Vector2 = t.position
	if t.kind == "highmark":
		return p + Vector2(0.0, -float(int(t.anchor.y)))
	return p


## The solid surfaces (ground + layers) of the art, art space.
static func solids(art: R58TutorialArt) -> Array[Rect2]:
	var out: Array[Rect2] = art.ground_rects.duplicate()
	for r: Rect2 in art.oneway_rects:
		if not out.has(r):
			out.append(r)
	return out


## The nearest surface top at or under y (a column [x0, x1] standing on it), or INF.
static func floor_under(art: R58TutorialArt, x0: float, x1: float, y: float) -> float:
	var best: float = INF
	for r: Rect2 in solids(art):
		if r.position.y >= y and r.position.x <= x0 and r.end.x >= x1:
			best = minf(best, r.position.y)
	return best


## The underside of a surface right above p (within max_up px, covering p.x), or -INF.
static func ceiling_over(art: R58TutorialArt, p: Vector2, max_up: float) -> float:
	var best: float = -INF
	for r: Rect2 in solids(art):
		var bottom: float = r.end.y
		if bottom <= p.y + 1.0 and p.y - bottom <= max_up and r.position.x + 4.0 <= p.x and r.end.x - 4.0 >= p.x:
			best = maxf(best, bottom)
	return best


static func _sp(holder: Node2D, t: Texture2D, pos: Vector2, flip: bool = false) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = t
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.flip_h = flip
	s.position = pos.round()
	holder.add_child(s)
	return s


## A run of a texture tiled from a to b along one axis (region + repeat: no image work).
static func _run(holder: Node2D, t: Texture2D, pos: Vector2, length: float, vertical: bool) -> void:
	if t == null or length <= 0.0:
		return
	var s: Sprite2D = _sp(holder, t, pos)
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_rect = Rect2(0.0, 0.0, float(t.get_width()), length) if vertical else Rect2(0.0, 0.0, length, float(t.get_height()))


## A post from y_top down to the floor fy at x (its left edge): the shaft tiled, the foot on the floor.
static func _post(art: R58TutorialArt, holder: Node2D, x: float, y_top: float, fy: float) -> void:
	var g: Dictionary = gal(art)
	var foot: Texture2D = art.tex(String(g.get("foot", "")))
	var shaft: Texture2D = art.tex(String(g.get("shaft", "")))
	var fh: float = float(foot.get_height()) if foot != null else 0.0
	_run(holder, shaft, Vector2(x, y_top), fy - fh - y_top, true)
	if foot != null:
		_sp(holder, foot, Vector2(x, fy - fh))


## The frames of one room's hanging pieces, rebuilt whole (the room's trainers may be made late). Returns the holder (or null).
static func build_frames(art: R58TutorialArt, room_k: int, pieces: Array) -> Node2D:
	var g: Dictionary = gal(art)
	if g.is_empty() or pieces.is_empty():
		return null
	var holder: Node2D = Node2D.new()
	holder.name = "R59Frames_%d" % room_k
	holder.z_index = -8  # behind every trainer (the bag swings in front of its own gallows), in front of the back walls (-20)
	art.add_child(holder)
	var sacks: Array = []
	for pv: Variant in pieces:
		var t: R58TutorialArt.TrainerArt = pv as R58TutorialArt.TrainerArt
		if t == null or not is_instance_valid(t):
			continue
		var hp: Vector2 = hang_point(t)
		var ceil_y: float = ceiling_over(art, hp, float(g.get("ceiling_max", 96)))
		if ceil_y > -INF:
			_from_ceiling(art, holder, hp, ceil_y)
			art._count("r59_hang_ceiling")
		elif t.kind == "sack":
			sacks.append(hp)
		elif _gallows(art, holder, hp):
			art._count("r59_gallows")
		else:  # no floor for a gallows: a longer chain from whatever surface is above it (never a rope to the view's top)
			var far_y: float = ceiling_over(art, hp, 400.0)
			if far_y > -INF:
				_from_ceiling(art, holder, hp, far_y)
				art._count("r59_hang_ceiling")
	if not sacks.is_empty():
		_beams(art, holder, sacks)
	return holder


## A short chain from the ledge's underside to the hang point, an iron hook plate at the ledge.
static func _from_ceiling(art: R58TutorialArt, holder: Node2D, hp: Vector2, ceil_y: float) -> void:
	var g: Dictionary = gal(art)
	var rope: Texture2D = art.tex(String(art.cfg.get("rope_v", "rope_v.png")))
	var hook: Texture2D = art.tex(String(g.get("hook", "")))
	var hk: Array = g.get("hook_pivot", [6, 8]) as Array
	var hook_y: float = ceil_y
	if hook != null:
		_sp(holder, hook, Vector2(hp.x - float(hk[0]), ceil_y))
		hook_y = ceil_y + float(hk[1])
	if rope != null and hp.y > hook_y:
		_run(holder, rope, Vector2(hp.x - 1.0, hook_y), hp.y - hook_y, true)


## One timber gallows: its hook at the hang point, the post `reach` px to the side that has a floor (left first, then right).
static func _gallows(art: R58TutorialArt, holder: Node2D, hp: Vector2) -> bool:
	var g: Dictionary = gal(art)
	var head: Texture2D = art.tex(String(g.get("head", "")))
	var arm: Texture2D = art.tex(String(g.get("arm", "")))
	var endt: Texture2D = art.tex(String(g.get("end", "")))
	if head == null or arm == null or endt == null:
		return false
	var ep: Array = g.get("end_pivot", [16, 20]) as Array
	var pw: float = float(g.get("post_w", 19))
	var reach: float = float(g.get("reach", 90))
	var beam_top: float = hp.y - float(ep[1])
	var low: float = beam_top + float(head.get_height()) + 18.0
	var tries: Array = []
	for rr: float in [reach, reach - 20.0, reach + 30.0, reach + 60.0]:  # the post where there is floor under it (a pit, a gap: the next reach)
		if rr >= float(head.get_width()) + float(ep[0]):
			tries.append([-1, rr])
			tries.append([1, rr])
	for tv: Variant in tries:
		var side: int = int((tv as Array)[0])
		reach = float((tv as Array)[1])
		var post_x: float = hp.x - reach if side < 0 else hp.x + reach - pw
		var fy: float = floor_under(art, post_x, post_x + pw, hp.y)
		if fy == INF or fy < low or fy > 360.0:
			continue
		var flip: bool = side > 0
		var hw: float = float(head.get_width())
		var ew: float = float(endt.get_width())
		if not flip:
			_sp(holder, head, Vector2(post_x, beam_top))
			var end_x: float = hp.x - float(ep[0])
			_run(holder, arm, Vector2(post_x + hw, beam_top), end_x - (post_x + hw), false)
			_sp(holder, endt, Vector2(end_x, beam_top))
		else:
			var hx: float = post_x + pw - hw
			_sp(holder, head, Vector2(hx, beam_top), true)
			var end_x2: float = hp.x - (ew - 1.0 - float(ep[0]))
			_sp(holder, endt, Vector2(end_x2, beam_top), true)
			_run(holder, arm, Vector2(end_x2 + ew, beam_top), hx - (end_x2 + ew), false)
		_post(art, holder, post_x, beam_top + float(head.get_height()), fy)
		return true
	return false


## Sacks at about one height share ONE drill beam on two posts; each hangs from its own hook (a short chain when it hangs lower).
static func _beams(art: R58TutorialArt, holder: Node2D, pts: Array) -> void:
	var g: Dictionary = gal(art)
	var head: Texture2D = art.tex(String(g.get("head", "")))
	var arm: Texture2D = art.tex(String(g.get("arm", "")))
	var hook: Texture2D = art.tex(String(g.get("hook", "")))
	var rope: Texture2D = art.tex(String(art.cfg.get("rope_v", "rope_v.png")))
	if head == null or arm == null:
		return
	pts.sort_custom(func(a: Variant, b: Variant) -> bool: return (a as Vector2).x < (b as Vector2).x)
	var groups: Array = []
	for pv: Variant in pts:
		var p: Vector2 = pv as Vector2
		var put: bool = false
		for grp: Variant in groups:
			var ga: Array = grp as Array
			var last: Vector2 = ga[ga.size() - 1] as Vector2
			if absf(last.y - p.y) <= 24.0 and p.x - last.x <= 220.0:
				ga.append(p)
				put = true
				break
		if not put:
			groups.append([p])
	var hk: Array = g.get("hook_pivot", [6, 8]) as Array
	var pw: float = float(g.get("post_w", 19))
	var hw: float = float(head.get_width())
	for grp2: Variant in groups:
		var ga2: Array = grp2 as Array
		var top_y: float = INF
		var x_min: float = INF
		var x_max: float = -INF
		for pv2: Variant in ga2:
			var q: Vector2 = pv2 as Vector2
			top_y = minf(top_y, q.y)
			x_min = minf(x_min, q.x)
			x_max = maxf(x_max, q.x)
		var beam_top: float = top_y - 8.0 - float(arm.get_height())
		var lx: float = x_min - 44.0
		var rx: float = x_max + 44.0 - pw
		var fl: float = floor_under(art, lx, lx + pw, top_y)
		var fr: float = floor_under(art, rx, rx + pw, top_y)
		if fl == INF or fr == INF:  # no floor under one end: each sack gets its own gallows (or a chain from a surface above)
			for pv4: Variant in ga2:
				if not _gallows(art, holder, pv4 as Vector2):
					var far_y: float = ceiling_over(art, pv4 as Vector2, 400.0)
					if far_y > -INF:
						_from_ceiling(art, holder, pv4 as Vector2, far_y)
			continue
		_sp(holder, head, Vector2(lx, beam_top))
		_sp(holder, head, Vector2(rx + pw - hw, beam_top), true)
		_run(holder, arm, Vector2(lx + hw, beam_top), (rx + pw - hw) - (lx + hw), false)
		_post(art, holder, lx, beam_top + float(head.get_height()), fl)
		_post(art, holder, rx, beam_top + float(head.get_height()), fr)
		var hook_y: float = beam_top + float(arm.get_height())
		for pv3: Variant in ga2:
			var s: Vector2 = pv3 as Vector2
			if hook != null:
				_sp(holder, hook, Vector2(s.x - float(hk[0]), hook_y - 1.0))
			var chain_top: float = hook_y - 1.0 + float(hk[1])
			if rope != null and s.y > chain_top:
				_run(holder, rope, Vector2(s.x - 1.0, chain_top), s.y - chain_top, true)
		art._count("r59_beam")


## The plank layer as ONE continuous timber run over the rect (end plates at both ends), tiled with no gap: N10.
static func planks(art: R58TutorialArt, r: Rect2) -> void:
	var c: Dictionary = cfg(art)
	var m: Texture2D = art.tex(String(c.get("plank_m", "")))
	var l: Texture2D = art.tex(String(c.get("plank_l", "")))
	var rt: Texture2D = art.tex(String(c.get("plank_r", "")))
	if m == null:
		return
	var holder: Node2D = Node2D.new()
	holder.name = "R59Plank_%d_%d" % [int(r.position.x), int(r.position.y)]
	holder.position = r.position
	holder.z_index = -5
	art.add_child(holder)
	var lw: float = float(l.get_width()) if l != null else 0.0
	var rw: float = float(rt.get_width()) if rt != null else 0.0
	if r.size.x < lw + rw + 4.0:
		lw = 0.0
		rw = 0.0
	_run(holder, m, Vector2(lw, 0.0), r.size.x - lw - rw, false)
	if lw > 0.0:
		_sp(holder, l, Vector2.ZERO)
	if rw > 0.0:
		_sp(holder, rt, Vector2(r.size.x - rw, 0.0))
	art._count("r59_plank_run")
	art.r59_plank_rects.append(r)


## A narrow strip of the plank timber (beside a trapdoor's drawing), named so the seam check counts it.
static func fill(art: R58TutorialArt, r: Rect2, nm: String) -> void:
	var m: Texture2D = art.tex(String(cfg(art).get("plank_m", "")))
	if m == null or r.size.x <= 0.0:
		return
	var s: Sprite2D = Sprite2D.new()
	s.name = nm
	s.texture = m
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_rect = Rect2(0.0, 0.0, r.size.x, float(m.get_height()))
	s.position = r.position.round()
	s.z_index = -5
	art.add_child(s)


## Timber posts (the gallows' own post) under every plank run, down to the next surface under each (a lower run or the ground): the
## platforms stand on something (the lead 20:42: "floating shelves"). Called once a room's ground and layers are all known.
static func plank_posts(art: R58TutorialArt, from: int) -> void:
	var g: Dictionary = gal(art)
	var shaft: Texture2D = art.tex(String(cfg(art).get("post_shaft", g.get("shaft", ""))))  # one step lighter, an edge light (the lead 21:24)
	var foot: Texture2D = art.tex(String(g.get("foot", "")))
	if shaft == null:
		return
	var pw: float = float(shaft.get_width())
	var mt: Texture2D = art.tex(String(cfg(art).get("plank_m", "")))
	var ph: float = float(mt.get_height()) if mt != null else 12.0
	for i: int in range(from, art.r59_plank_rects.size()):
		var r: Rect2 = art.r59_plank_rects[i]
		var xs: Array[float] = []
		var n: int = maxi(2, int(ceilf(r.size.x / 220.0)) + 1)
		for j: int in n:
			xs.append(roundf(r.position.x + 20.0 + (r.size.x - 40.0 - pw) * float(j) / float(n - 1)))
		var holder: Node2D = Node2D.new()
		holder.name = "R59Posts_%d_%d" % [int(r.position.x), int(r.position.y)]
		holder.z_index = -7
		art.add_child(holder)
		for x: float in xs:
			var top: float = r.position.y + ph
			var fy: float = INF
			for s: Rect2 in solids(art):
				if s != r and s.position.y >= top and s.position.x <= x and s.end.x >= x + pw:
					fy = minf(fy, s.position.y)
			if fy == INF or fy > 360.0 or fy - top < 6.0:
				continue
			var on_ground: bool = not art.r59_plank_rects.has(_rect_at(art, x, fy))  # on stone: the foot; on a lower run: the shaft only
			if on_ground and foot != null and fy - top > float(foot.get_height()) + 4.0:
				_run(holder, shaft, Vector2(x, top), fy - top - float(foot.get_height()), true)
				_sp(holder, foot, Vector2(x - 4.0, fy - float(foot.get_height())))
			else:
				_run(holder, shaft, Vector2(x, top), fy - top, true)
			art._count("r59_post")


static func _rect_at(art: R58TutorialArt, x: float, y: float) -> Rect2:
	for s: Rect2 in solids(art):
		if absf(s.position.y - y) < 0.5 and s.position.x <= x and s.end.x >= x:
			return s
	return Rect2()


## The opal rim of a trainer (N7): a Sprite2D of the drawing's baked outline, under the drawing, coloured from the opal family.
class Rim:
	extends Sprite2D

	var art: R58TutorialArt = null
	var colors: Array[Color] = []
	var dims: Array[Color] = []
	var step: int = 24
	var _rims: Dictionary = {}  ## the drawing's texture -> its rim texture (null when it has none)

	func setup(a: R58TutorialArt) -> void:
		art = a
		name = "OpalRim"
		centered = false
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = -1
		visible = false
		var c: Dictionary = R59Kit.cfg(a)
		for h: Variant in c.get("rim_colors", ["#f8f2e0", "#9af5dc"]) as Array:
			colors.append(Color(String(h)))
		for h2: Variant in c.get("rim_dim", ["#b5b4d0", "#2ed0be"]) as Array:
			dims.append(Color(String(h2)))
		step = maxi(1, int(c.get("rim_step", 24)))

	func rim_for(t: Texture2D) -> Texture2D:
		if t == null:
			return null
		if _rims.has(t):
			return _rims[t] as Texture2D
		var f: String = t.resource_path.get_file()
		var rt: Texture2D = art.tex(R59Kit.RIM_DIR + f) if f != "" else null
		_rims[t] = rt
		return rt

	## Follows the drawing (its texture, region and offset) and shows only while `on`.
	func follow(d: Sprite2D, on: bool) -> void:
		var rt: Texture2D = rim_for(d.texture) if on and d != null else null
		visible = rt != null and d.visible
		if not visible:
			return
		texture = rt
		region_enabled = d.region_enabled
		if d.region_enabled:
			region_rect = Rect2(d.region_rect.position, d.region_rect.size + Vector2(2.0, 2.0))
		position = d.position - Vector2(1.0, 1.0)
		var f: int = int(Engine.get_physics_frames())
		var i: int = (f / (step * 2)) % maxi(1, colors.size())
		var bright: bool = (f / step) % 2 == 0
		var c: Color = colors[i] if bright or dims.is_empty() else dims[i % dims.size()]
		self_modulate = Color(c.r, c.g, c.b, 1.0)
