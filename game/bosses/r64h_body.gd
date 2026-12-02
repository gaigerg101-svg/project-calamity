class_name R64HBody
extends RefCounted
## Run 64 lane H, P5 (GG 2 Dec 07:56: "all the bosses need contact damage like a terraria boss"; 09:0x: "all the bosses need a constant active hitbox
## make sure it works"): the BODY a touch reads, taken from the DRAWN pixels so it is never a box larger than the drawing. The Iron Procession's legs
## (its far-leg sprite, drawn behind him) and the Headmaster's robe and head (inside his drawn body box, never the crook) are cut into horizontal bands;
## in each band every run of opaque columns (gaps up to `gap` px joined, runs under `min_w` px dropped: dither specks) becomes one rect from the run's
## top-most to its bottom-most opaque row in that band. Cached per drawing (image, source rect, size, flips) and clip, so a drawing is scanned once.
## The rects go to lane B's shared rule (R64Contact.tick), which owns the cost, the push and the grace.

static var _cache: Dictionary = {}
static var scans: int = 0  ## tests and perf: drawings scanned (not served from the cache)


## The drawn body under `root` inside `clip` (world px) as world rects. Empty when nothing is drawn there.
static func parts(root: Node, clip: Rect2, band: int = 8, gap: int = 3, min_w: int = 3) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if root == null or not is_instance_valid(root) or clip.size.x < 1.0 or clip.size.y < 1.0:
		return out
	var sprites: Array = DrawnOverlap._drawn_sprites(root, false)
	if sprites.is_empty():
		return out
	var o: Vector2 = ((sprites[0] as Array)[1] as Rect2).position.round()  # everything is cached relative to the first sprite's top-left
	var c0: Rect2i = Rect2i(Vector2i(clip.position.round()), Vector2i(clip.size.round()))
	var key: String = "%d,%d,%d,%d|%d|%d|%d" % [c0.position.x - int(o.x), c0.position.y - int(o.y), c0.size.x, c0.size.y, band, gap, min_w]
	for e: Array in sprites:
		var w: Rect2 = e[1] as Rect2
		key += "|%d:%s:%d,%d:%s:%s:%s" % [(e[0] as Image).get_instance_id(), str(e[2]), int(w.position.x - o.x), int(w.position.y - o.y), str(w.size), str(e[3]), str(e[4])]
	var rel: Array = []
	if _cache.has(key):
		rel = _cache[key] as Array
	else:
		rel = _scan(sprites, c0, band, gap, min_w, o)
		_cache[key] = rel
		scans += 1
		if _cache.size() > 4000:
			_cache.clear()
	for v: Variant in rel:
		var r: Rect2 = v as Rect2
		out.append(Rect2(r.position + o, r.size))
	return out


static func _scan(sprites: Array, c0: Rect2i, band: int, gap: int, min_w: int, o: Vector2) -> Array:
	var rel: Array = []
	var y: int = c0.position.y
	while y < c0.end.y:
		var y_end: int = mini(y + band, c0.end.y)
		var top: PackedInt32Array = PackedInt32Array()
		var bot: PackedInt32Array = PackedInt32Array()
		top.resize(c0.size.x)
		bot.resize(c0.size.x)
		for i: int in c0.size.x:
			top[i] = 999999
			bot[i] = -999999
			var x: int = c0.position.x + i
			for yy: int in range(y, y_end):
				for e: Array in sprites:
					if DrawnOverlap._opaque(e, x, yy):
						top[i] = mini(top[i], yy)
						bot[i] = maxi(bot[i], yy)
						break
		var i0: int = 0
		while i0 < c0.size.x:
			if bot[i0] < top[i0]:
				i0 += 1
				continue
			var i1: int = i0
			var t: int = top[i0]
			var b: int = bot[i0]
			var j: int = i0 + 1
			while j < c0.size.x:
				if bot[j] >= top[j]:
					i1 = j
					t = mini(t, top[j])
					b = maxi(b, bot[j])
					j += 1
				elif j - i1 <= gap:
					j += 1
				else:
					break
			if i1 - i0 + 1 >= min_w:
				rel.append(Rect2(Vector2(float(c0.position.x + i0) - o.x, float(t) - o.y), Vector2(float(i1 - i0 + 1), float(b - t + 1))))
			i0 = i1 + 1
		y = y_end
	return rel


## The union box of some rects (tests, the bot's "where the body is").
static func bounds(rs: Array[Rect2]) -> Rect2:
	var out: Rect2 = Rect2()
	for i: int in rs.size():
		out = rs[i] if i == 0 else out.merge(rs[i])
	return out
