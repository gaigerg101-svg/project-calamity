class_name R57ArtMarks
extends RefCounted
## Run 62 lane D (r62next_d; the lead's walk 1, still 0664: "a flat magenta rectangle under the Procession's leg"): the Iron Procession's LIVE danger
## marks DRAWN instead of a dithered crimson box. B owns WHERE and WHEN (r57_boss.gd `_marks`: {rect, kind red|gold, stage warn|live, shape});
## this file owns the ART inside each live rect, the way R59ArtMarks does for the last fight: B's `_draw_fx` calls `draw_mark(fx, m, t)` by path for a
## live red mark and keeps his own dither when it returns false.
## Rules (the kept mark language): crimson-magenta ramp (R59ArtMarks' colours), the brightest thing on screen; never gold; whole pixels, alpha 0 / 255;
## the drawn opaque pixels touch all four edges of the rect (bbox == rect: the hit area IS the drawn mark, to the pixel); never a flat block, never dotted.
## Shapes drawn: rings (the mortar shell's landing: a burst of crimson spikes out of the ground, 3 ticks), foot / kick / landing / sweep (a ground shock
## wave: a crest leaning toward where it runs). Anything else (column, fan_spot, gold, warn) returns false: B's code mark stays.

const INK: Color = Color("12081a")
const RED_LO: Color = Color("5a1e2e")
const RED_MID: Color = Color("c02a5a")
const RED_HOT: Color = Color("ff4f88")
const CACHE_MAX: int = 128
const BEAT_F: int = 3  ## the burst's spikes swap heights every 3 ticks
const WAVES: Array[StringName] = [&"foot", &"kick", &"landing", &"landing_wave", &"sweep"]

static var _cache: Dictionary = {}


static func draw_mark(ci: CanvasItem, m: Dictionary, t: int) -> bool:
	if ci == null or not m.has("rect"):
		return false
	if StringName(String(m.get("kind", "red"))) != &"red" or StringName(String(m.get("stage", "warn"))) != &"live":
		return false
	var tex: Texture2D = texture_for(m, t)
	if tex == null:
		return false
	var r: Rect2 = m["rect"] as Rect2
	ci.draw_texture(tex, Vector2(roundf(r.position.x), roundf(r.position.y)))
	return true


static func texture_for(m: Dictionary, t: int) -> Texture2D:
	var r: Rect2 = m["rect"] as Rect2
	var w: int = int(roundf(r.size.x))
	var h: int = int(roundf(r.size.y))
	if w < 3 or h < 3 or w > 512 or h > 256:
		return null
	var shape: StringName = StringName(String(m.get("shape", "")))
	var beat: int = (t / BEAT_F) % 2 if t >= 0 else 0
	var dir: int = int(m.get("dir", 0))
	var key: String = "%s|%d|%d|%d|%d" % [shape, w, h, beat, dir]
	if _cache.has(key):
		return _cache[key] as Texture2D
	var img: Image = make(shape, w, h, beat, dir)
	if img == null:
		return null
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func make(shape: StringName, w: int, h: int, beat: int, dir: int) -> Image:
	if shape == &"rings":
		return burst(w, h, beat)
	if shape in WAVES:
		return crest(w, h, dir)
	return null


## The mortar shell's landing: a fan of crimson spikes out of the ground. Heights: the middle spike reaches the rect's top (the top edge touched),
## the outer spikes stand on the base that spans the full width (the bottom, left and right edges touched).
static func burst(w: int, h: int, beat: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(w * h)  # one byte a pixel, row by row (y * w + x): 1 = the mark
	var base_h: int = maxi(2, h / 5)
	for y: int in range(h - base_h, h):
		for x: int in w:
			mask[y * w + x] = 1
	var n: int = 5 if w >= 20 else 3
	var tall: Array[float] = []
	if n == 5:
		tall.assign([0.55, 0.8, 1.0, 0.75, 0.5] if beat == 0 else [0.65, 0.7, 1.0, 0.85, 0.45])
	else:
		tall.assign([0.7, 1.0, 0.65] if beat == 0 else [0.6, 1.0, 0.75])
	var half_w: float = float(w) / float(n * 2) + 0.5
	for i: int in n:
		var cx: float = (float(i) + 0.5) * float(w) / float(n)
		var top: float = float(h) - float(h) * tall[i]
		for y: int in h:
			if float(y) < top:
				continue
			var k: float = (float(y) - top) / maxf(1.0, float(h) - top)  # 0 at the tip, 1 at the ground
			var hw: float = maxf(1.5 if k > 0.15 else 0.5, half_w * k)  # 3 px wide below the tip, so a spike has a crimson inside
			for x: int in w:
				if absf(float(x) + 0.5 - cx) <= hw:
					mask[y * w + x] = 1
	# the middle spike's tip on row 0 (the top edge touched)
	var mid: int = clampi(w / 2, 0, w - 1)
	mask[mid] = 1
	_paint(img, mask, w, h, true)
	return img


## A ground shock wave: a crest leaning toward where it runs (dir +1 = right, -1 = left, 0 = right), full height at the front, down to a third at the
## back; the base row spans the full width.
static func crest(w: int, h: int, dir: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(w * h)  # one byte a pixel, row by row (y * w + x): 1 = the mark
	for x: int in w:
		var u: float = (float(x) + 0.5) / float(w)  # 0 at the back, 1 at the front (drawn facing right)
		var col_h: int = clampi(int(roundf(float(h) * (0.34 + 0.66 * pow(u, 0.8)))), 1, h)
		if x == w - 1:
			col_h = h
		for y: int in range(h - col_h, h):
			mask[y * w + x] = 1
	# the curl: the front's top two rows lean one pixel forward over the front (kept inside the rect)
	if w >= 6 and h >= 6:
		mask[w - 1] = 1
		mask[w + w - 1] = 1
		mask[w - 2] = 1
	_paint(img, mask, w, h, false)
	if dir < 0:
		img.flip_x()
	return img


## Fill: the silhouette's outer pixels ink (so the shape reads on snow, sand and stone), the body mid, a hot core one pixel inside the top edge,
## a low dither (lo / mid) in the bottom third. Every opaque pixel is one of the four colours: alpha 0 / 255.
static func _paint(img: Image, mask: PackedByteArray, w: int, h: int, burst_core: bool) -> void:
	for y: int in h:
		for x: int in w:
			if mask[y * w + x] == 0:
				continue
			var edge: bool = false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h or mask[ny * w + nx] == 0:
					edge = true
					break
			var c: Color = RED_MID
			var thin: bool = (x == 0 or mask[y * w + x - 1] == 0) and (x == w - 1 or mask[y * w + x + 1] == 0) and y < h - 1
			if edge and thin and burst_core:
				c = RED_HOT  # a spike's 1 px tip: hot, never ink (an ink tip read as a dark thorn, not as danger)
			elif edge:
				c = INK
			elif y > 0 and mask[(y - 1) * w + x] == 1 and (y < 2 or mask[(y - 2) * w + x] == 0):
				c = RED_HOT  # the light row under the top outline
			elif burst_core and y < h * 2 / 3 and (x + y) % 2 == 0:
				c = RED_HOT
			elif y >= h * 2 / 3 and (x + y) % 2 == 1:
				c = RED_LO
			img.set_pixel(x, y, c)
