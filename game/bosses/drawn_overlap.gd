class_name DrawnOverlap
extends RefCounted
## Run 19 lane A: the walkthrough's drawn-silhouette reader (tools/bots/walkthrough.gd `_drawn_sprites` / `_opaque` / `_drawn_mask` /
## `_drawn_px_in`, the lead's, copied here so the game and the tests read EXACTLY what the walkthrough reads): every visible Sprite2D and
## AnimatedSprite2D under a node, by its opaque pixels; the hero side leaves out his weapon, effects, eye and wing layers.
## `shared(desire, hero)` = Desire's drawn pixels on his drawn pixels (the walkthrough fails at 40+ for more than 2 ticks).

static var _img_cache: Dictionary = {}


static func shared(desire: Node2D, hero: Node2D) -> int:
	# Run 20 B (the lane check: 190 px shared in the walk while this read 0-23): his ATTACK drawings reach past the 40 x 64 box Run 19 read,
	# so it reads the walkthrough's own 80 x 90 box, cut down to where Desire's opaque pixels are (its cached silhouette bounds): the same
	# count, and the pixel loop only runs where the two can meet
	var box: Rect2 = Rect2(hero.global_position + Vector2(-40.0, -80.0), Vector2(80.0, 90.0))
	var dr: Rect2 = drawn_rect(desire)
	if not dr.has_area() or not dr.intersects(box):
		return 0
	box = box.intersection(dr)
	var hb: Rect2 = drawn_rect(hero, true)  # (lane check: chamber frame p95 26 ms) only where his opaque pixels can be, too
	if not hb.has_area() or not hb.intersects(box):
		return 0
	box = box.intersection(hb)
	var hero_mask: Dictionary = _drawn_mask(hero, box, true)
	if hero_mask.is_empty():
		return 0
	return maxi(0, _drawn_px_in(desire, box, hero_mask))


## Every visible drawn sprite under `root` (Sprite2D, AnimatedSprite2D) as [image, world rect, source rect, flip_h, flip_v]; afterimages,
## glows, shadows, trails, reflections and the hero's weapon/effects layers are not a body.
static func _drawn_sprites(root: Node, hero_side: bool) -> Array:
	var out: Array = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		var ci: CanvasItem = n as CanvasItem
		if ci == null or not ci.is_visible_in_tree() or ci.modulate.a < 0.5 or ci.self_modulate.a < 0.5:
			continue
		var nm: String = String(n.name).to_lower()
		if nm.contains("after") or nm.contains("glow") or nm.contains("shadow") or nm.contains("trail") or nm.contains("reflect") or nm.contains("ghost") or nm.contains("smear"):
			continue
		if hero_side and (nm.contains("weapon") or nm.contains("sword") or nm.contains("bow") or nm.contains("fx") or nm.contains("arc") or nm.contains("eye") or nm.contains("wing")):
			continue  # his body only
		var tex: Texture2D = null
		var r: Rect2 = Rect2()
		var src: Rect2 = Rect2()
		var fh: bool = false
		var fv: bool = false
		var pos: Vector2 = Vector2.ZERO
		if n is Sprite2D:
			var sp: Sprite2D = n as Sprite2D
			if sp.texture == null:
				continue
			tex = sp.texture
			r = sp.get_rect()
			src = sp.region_rect if sp.region_enabled else Rect2(Vector2.ZERO, sp.texture.get_size())
			if not sp.region_enabled and (sp.hframes > 1 or sp.vframes > 1):
				var fs: Vector2 = sp.texture.get_size() / Vector2(sp.hframes, sp.vframes)
				src = Rect2(Vector2(sp.frame % sp.hframes, sp.frame / sp.hframes) * fs, fs)
			fh = sp.flip_h
			fv = sp.flip_v
			pos = sp.global_position
		elif n is AnimatedSprite2D:
			var asp: AnimatedSprite2D = n as AnimatedSprite2D
			if asp.sprite_frames == null or not asp.sprite_frames.has_animation(asp.animation):
				continue
			tex = asp.sprite_frames.get_frame_texture(asp.animation, asp.frame)
			if tex == null:
				continue
			var sz: Vector2 = tex.get_size()
			var off: Vector2 = asp.offset - (sz / 2.0 if asp.centered else Vector2.ZERO)
			r = Rect2(off, sz)
			src = Rect2(Vector2.ZERO, sz)
			if tex is AtlasTexture:
				src = (tex as AtlasTexture).region
				tex = (tex as AtlasTexture).atlas
			fh = asp.flip_h
			fv = asp.flip_v
			pos = asp.global_position
		else:
			continue
		var gs: Vector2 = (n as Node2D).global_scale
		if gs.x < 0.0:
			fh = not fh  # a parent flipped by scale.x = -1
		var tl: Vector2 = pos + r.position
		if gs.x < 0.0:
			tl = pos - Vector2(r.position.x + r.size.x, -r.position.y)
		var rid: RID = tex.get_rid()
		if not _img_cache.has(rid):
			var im0: Image = tex.get_image()
			if im0 != null and im0.is_compressed():
				im0.decompress()
			_img_cache[rid] = im0
		var im: Image = _img_cache[rid] as Image
		if im == null:
			continue
		out.append([im, Rect2(tl, r.size), src, fh, fv])
	return out


static func _opaque(e: Array, x: int, y: int) -> bool:
	var im: Image = e[0] as Image
	var w: Rect2 = e[1] as Rect2
	var src: Rect2 = e[2] as Rect2
	var lx: int = x - int(w.position.x)
	if bool(e[3]):
		lx = int(w.size.x) - 1 - lx
	var ly: int = y - int(w.position.y)
	if bool(e[4]):
		ly = int(w.size.y) - 1 - ly
	if lx < 0 or ly < 0 or lx >= int(w.size.x) or ly >= int(w.size.y):
		return false
	var px: int = int(src.position.x) + lx
	var py: int = int(src.position.y) + ly
	return px >= 0 and py >= 0 and px < im.get_width() and py < im.get_height() and im.get_pixel(px, py).a > 0.5


## The hero's drawn body pixels inside `box` as a set {Vector2i: true}; empty when nothing could be read.
static func _drawn_mask(root: Node, box: Rect2, hero_side: bool) -> Dictionary:
	var m: Dictionary = {}
	for e: Array in _drawn_sprites(root, hero_side):
		var w: Rect2 = e[1] as Rect2
		if not w.intersects(box):
			continue
		var cut: Rect2 = w.intersection(box)
		for y: int in range(int(cut.position.y), int(cut.end.y)):
			for x: int in range(int(cut.position.x), int(cut.end.x)):
				if _opaque(e, x, y):
					m[Vector2i(x, y)] = true
	return m


## Opaque pixels of Desire's drawn sprites inside `box` that are also in `mask` (his drawn body); -1 when nothing could be read.
static func _drawn_px_in(root: Node, box: Rect2, mask: Dictionary = {}) -> int:
	var total: int = -1
	var seen: Dictionary = {}
	for e: Array in _drawn_sprites(root, false):
		var w: Rect2 = e[1] as Rect2
		if total < 0:
			total = 0
		if not w.intersects(box):
			continue
		var cut: Rect2 = w.intersection(box)
		for y: int in range(int(cut.position.y), int(cut.end.y)):
			for x: int in range(int(cut.position.x), int(cut.end.x)):
				var k: Vector2i = Vector2i(x, y)
				if seen.has(k) or (not mask.is_empty() and not mask.has(k)):
					continue
				if _opaque(e, x, y):
					seen[k] = true
					total += 1
	return total


static var _bbox_cache: Dictionary = {}


## Run 19 A: the world rect round every opaque pixel drawn under `root` (its silhouette's bounds, not its sprites' cells); empty Rect2 when
## nothing is drawn. Cached per drawing and flip.
static func drawn_rect(root: Node, hero_side: bool = false) -> Rect2:
	var out: Rect2 = Rect2()
	var any: bool = false
	for e: Array in _drawn_sprites(root, hero_side):
		var im: Image = e[0] as Image
		var w: Rect2 = e[1] as Rect2
		var src: Rect2 = e[2] as Rect2
		var key: String = "%d|%s|%s|%s|%s" % [im.get_instance_id(), str(src), str(w.size), str(e[3]), str(e[4])]
		var lb: Rect2
		if _bbox_cache.has(key):
			lb = _bbox_cache[key] as Rect2
		else:
			var x0: int = 99999
			var y0: int = 99999
			var x1: int = -1
			var y1: int = -1
			for ly: int in int(w.size.y):
				for lx: int in int(w.size.x):
					var px: int = int(src.position.x) + lx
					var py: int = int(src.position.y) + ly
					if px < 0 or py < 0 or px >= im.get_width() or py >= im.get_height() or im.get_pixel(px, py).a <= 0.5:
						continue
					var ox: int = (int(w.size.x) - 1 - lx) if bool(e[3]) else lx
					var oy: int = (int(w.size.y) - 1 - ly) if bool(e[4]) else ly
					x0 = mini(x0, ox)
					y0 = mini(y0, oy)
					x1 = maxi(x1, ox)
					y1 = maxi(y1, oy)
			lb = Rect2() if x1 < 0 else Rect2(float(x0), float(y0), float(x1 - x0 + 1), float(y1 - y0 + 1))
			if _bbox_cache.size() > 2000:
				_bbox_cache.clear()
			_bbox_cache[key] = lb
		if not lb.has_area():
			continue
		var wr: Rect2 = Rect2(w.position + lb.position, lb.size)
		out = wr if not any else out.merge(wr)
		any = true
	return out
