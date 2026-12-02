class_name R59ArtMarks
extends RefCounted
## Run 60 lane D: the last fight's danger marks DRAWN (X3). B owns WHERE and WHEN (danger_marks(): {rect, kind red|gold|move, stage warn|live,
## shape}); this file owns the ART inside each rect: B calls `draw_mark(ci, m, t)` by path for every mark that does not draw itself, and draws
## its own fallback when this returns false (the blink's floor mark, kind "move", stays B's opal one).
## Rules: crimson-magenta (WarnedShot's ramp), the brightest thing on screen; gold ONLY on the gold question's glint; whole pixels, alpha 0 / 255
## (an ordered dither, never a flat block, never a dotted line); the drawn opaque pixels fill the rect's box exactly (bbox == rect: the hit area IS
## the drawn mark; tests/r60_d_marks_test.gd). Each mark is an image made once per (shape, kind, stage, size, beat) and cached.
## Shapes: sweep (the crook's low arc: a crescent on the floor ahead of him), glint (a four-point seal at the lantern), wave_warn (a rune strip at his
## feet), wave (a crest of fire that travels), column_warn / column (a falling column: its two seals and its edges, then the column itself).

const INK: Color = Color("12081a")
const RED_LO: Color = Color("5a1e2e")
const RED_MID: Color = Color("c02a5a")
const RED_HOT: Color = Color("ff4f88")
const GOLD_LO: Color = Color("a8781c")
const GOLD_MID: Color = Color("ffc934")
const GOLD_HOT: Color = Color("fff08a")
const CACHE_MAX: int = 256
const BEAT_F: int = 4  ## the warn's dither crawls one step every 4 ticks (two beats)

static var _cache: Dictionary = {}


static func draw_mark(ci: CanvasItem, m: Dictionary, t: int) -> bool:
	if ci == null or not m.has("rect"):
		return false
	var kind: StringName = StringName(String(m.get("kind", "red")))
	if kind == &"move":
		return false
	var img_tex: Texture2D = texture_for(m, t)
	if img_tex == null:
		return false
	var r: Rect2 = m["rect"] as Rect2
	ci.draw_texture(img_tex, Vector2(roundf(r.position.x), roundf(r.position.y)))
	return true


static func texture_for(m: Dictionary, t: int) -> Texture2D:
	var r: Rect2 = m["rect"] as Rect2
	var w: int = int(roundf(r.size.x))
	var h: int = int(roundf(r.size.y))
	if w < 2 or h < 2 or w > 2048 or h > 1024:
		return null
	var shape: StringName = StringName(String(m.get("shape", "")))
	var gold: bool = StringName(String(m.get("kind", "red"))) == &"gold"
	var live: bool = StringName(String(m.get("stage", "warn"))) == &"live"
	var beat: int = (t / BEAT_F) % 2 if t >= 0 else 0
	var key: String = "%s|%d|%d|%d|%d|%d" % [shape, int(gold), int(live), w, h, beat]
	# R61B begin
	var flip: bool = int(m.get("dir", 1)) < 0
	key += "|f" if flip else ""
	# R61B end
	if _cache.has(key):
		return _cache[key] as Texture2D
	var img: Image = make(shape, gold, live, w, h, beat)
	# R61B begin
	var drawn: Image = r61b_drawn(shape, gold, live, w, h, beat)
	if drawn != null:
		img = drawn
		if flip:
			img.flip_x()
	# R61B end
	if img == null:
		return null
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func clear_cache() -> void:
	_cache.clear()


# R61B begin
## Run 61 B (NEXT 9, WORLD > R61 ROUTE): lane D's DRAWN marks as PNGs in R61B_DIR, by name (shape -> file stem), two frames each (`beat`). Used only
## when the picture is exactly the rect's size and its opaque pixels touch all four edges (the hit area IS the rect, unchanged to the pixel);
## anything else (a missing file, R61 ROUTE OFF, gold) keeps Run 60's code mark. Drawn facing right; a mark with "dir" < 0 is flipped.
const R61B_DIR: String = "res://art/bosses/r59/marks/"
const R61B_STEMS: Dictionary = {&"sweep": "sweep", &"wave_warn": "ring", &"wave": "wave", &"column_warn": "column", &"column": "column"}


static func r61b_path(shape: StringName, live: bool, beat: int) -> String:
	if not R61B_STEMS.has(shape):
		return ""
	return "%s%s_%s_%d.png" % [R61B_DIR, R61B_STEMS[shape], "live" if live else "warn", beat]


static func r61b_drawn(shape: StringName, gold: bool, live: bool, w: int, h: int, beat: int) -> Image:
	if gold or not R61Scope.route():
		return null
	var p: String = r61b_path(shape, live, beat)
	if p == "" or not ResourceLoader.exists(p):
		return null
	var tex: Texture2D = load(p) as Texture2D
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null or img.get_width() != w or img.get_height() != h:
		return null
	img = img.duplicate() as Image
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var used: Rect2i = img.get_used_rect()
	if used != Rect2i(0, 0, w, h):
		return null  # the hit area must be the drawn mark's box
	return img
# R61B end


## The mark's image (w x h, RGBA8): every shape touches all four edges of its box.
static func make(shape: StringName, gold: bool, live: bool, w: int, h: int, beat: int) -> Image:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lo: Color = GOLD_LO if gold else RED_LO
	var mid: Color = GOLD_MID if gold else RED_MID
	var hot: Color = GOLD_HOT if gold else RED_HOT
	match shape:
		&"glint":
			_glint(img, w, h, live, lo, mid, hot)
		&"sweep":
			_sweep(img, w, h, live, beat, lo, mid, hot)
		&"wave_warn":
			_rune_strip(img, w, h, live, beat, lo, mid, hot)
		&"wave":
			_crest(img, w, h, live, beat, lo, mid, hot)
		&"column_warn", &"column":
			_column(img, w, h, live or shape == &"column", beat, lo, mid, hot)
		_:
			_seal_box(img, w, h, live, beat, lo, mid, hot)
	_close_box(img, w, h, mid)
	return img


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))


static func _on(img: Image, x: int, y: int) -> bool:
	return img.get_pixel(x, y).a > 0.5


## A four-point seal: a cross of light through the centre, diagonal sparks, an ink heart. 8 x 8 at the lantern (red; gold on the question).
static func _glint(img: Image, w: int, h: int, live: bool, lo: Color, mid: Color, hot: Color) -> void:
	var cx: float = (float(w) - 1.0) * 0.5
	var cy: float = (float(h) - 1.0) * 0.5
	for y: int in h:
		for x: int in w:
			var dx: float = absf(float(x) - cx)
			var dy: float = absf(float(y) - cy)
			if dx <= 0.6 or dy <= 0.6:
				_px(img, x, y, hot if (dx + dy) < float(mini(w, h)) * 0.35 else mid)
			elif absf(dx - dy) < 0.6 and dx < cx * 0.75:
				_px(img, x, y, mid if live else lo)
	_px(img, int(cx), int(cy), INK if not live else hot)


## The crook's low sweep: the whole rect (the hit is all 110 x 32) as a field lying on the floor: a solid floor line, a shallow arc on top (the
## crook's path), no side walls (never a box outline), an ordered dither between them that thickens toward the floor; sparse while it warns, dense
## and hot when live.
static func _sweep(img: Image, w: int, h: int, live: bool, beat: int, lo: Color, mid: Color, hot: Color) -> void:
	var cx: float = (float(w) - 1.0) * 0.5
	var sag: float = minf(4.0, float(h) * 0.2)
	for x: int in w:
		var nx: float = (float(x) - cx) / maxf(1.0, cx)
		var top: int = int(roundf(sag * nx * nx))  # 0 in the middle, `sag` at both ends: a shallow arc
		for y: int in range(top, h):
			if y == top or y >= h - 2:
				_px(img, x, y, hot if live else mid)
				continue
			var depth: float = float(y - top) / maxf(1.0, float(h - 2 - top))  # 0 at the arc .. 1 at the floor
			var amount: float = (0.35 + 0.45 * depth) if live else (0.04 + 0.30 * depth)
			if _dith(x, y, beat, amount):
				_px(img, x, y, (hot if depth > 0.5 else mid) if live else (mid if depth > 0.7 else lo))


## A flat rune strip at his feet (the hall sweep's warn): a solid floor line, ink-backed, with short rune ticks rising from it.
static func _rune_strip(img: Image, w: int, h: int, live: bool, beat: int, lo: Color, mid: Color, hot: Color) -> void:
	for x: int in w:
		_px(img, x, h - 1, hot if live else mid)
		if h >= 3:
			_px(img, x, h - 2, INK)
	var step: int = 6
	for x0: int in range(beat * 3, w, step):
		for y: int in range(0, h - 2):
			_px(img, x0, y, mid)
			if x0 + 1 < w and y == 0:
				_px(img, x0 + 1, y, lo)
	_px(img, 0, 0, mid)
	_px(img, w - 1, 0, mid)


## A travelling crest of fire (the hall sweep's wave): a tongue shape, dense dither inside a solid rim, the hot core low.
static func _crest(img: Image, w: int, h: int, live: bool, beat: int, lo: Color, mid: Color, hot: Color) -> void:
	var cx: float = (float(w) - 1.0) * 0.5
	for y: int in h:
		var fy: float = float(y) / float(maxi(1, h - 1))  # 0 top .. 1 floor
		var half: float = (float(w) * 0.5) * clampf(0.25 + 0.85 * fy, 0.0, 1.0)
		for x: int in w:
			var dx: float = absf(float(x) - cx)
			if dx > half:
				continue
			if dx > half - 1.2 or y == h - 1:
				_px(img, x, y, hot if live else mid)
			elif _dith(x, y, beat, 0.85 if fy > 0.55 else 0.5):
				_px(img, x, y, hot if fy > 0.55 else mid)
	for x: int in w:
		_px(img, x, h - 1, hot if live else mid)


## A falling column: warn = its two seals (top at the lid, bottom on the floor) and its two edges, a sparse dither between; live = the column
## itself, a dense dither inside solid edges, the seals hot.
static func _column(img: Image, w: int, h: int, live: bool, beat: int, lo: Color, mid: Color, hot: Color) -> void:
	var seal: int = mini(6, h / 4)
	for y: int in h:
		var in_seal: bool = y < seal or y >= h - seal
		for x: int in w:
			var edge: bool = x == 0 or x == w - 1
			if edge:
				_px(img, x, y, hot if live else mid)
			elif in_seal:
				var sx: int = x % 6
				var sy: int = (y if y < seal else h - 1 - y)
				if sy == 0 or sx == 0 or (sx == sy % 6):
					_px(img, x, y, hot if live else mid)
				else:
					_px(img, x, y, INK)
			elif live:
				if _dith(x, y, beat, 0.6):
					_px(img, x, y, hot if (x + y + beat) % 3 != 0 else mid)
			elif _dith(x, y, beat, 0.12):
				_px(img, x, y, lo)


## Any other shape: an ink-backed seal box (solid rim, the inside dithered).
static func _seal_box(img: Image, w: int, h: int, live: bool, beat: int, lo: Color, mid: Color, hot: Color) -> void:
	for y: int in h:
		for x: int in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				_px(img, x, y, hot if live else mid)
			elif _dith(x, y, beat, 0.6 if live else 0.2):
				_px(img, x, y, hot if live else lo)


## The box's four edges each carry at least one drawn pixel (bbox == rect): a corner pixel where an edge is empty.
static func _close_box(img: Image, w: int, h: int, c: Color) -> void:
	var top: bool = false
	var bot: bool = false
	for x: int in w:
		top = top or _on(img, x, 0)
		bot = bot or _on(img, x, h - 1)
	var lft: bool = false
	var rgt: bool = false
	for y: int in h:
		lft = lft or _on(img, 0, y)
		rgt = rgt or _on(img, w - 1, y)
	if not top:
		_px(img, w / 2, 0, c)
	if not bot:
		_px(img, w / 2, h - 1, c)
	if not lft:
		_px(img, 0, h - 1, c)
	if not rgt:
		_px(img, w - 1, h - 1, c)


## An ordered (Bayer 4x4) dither at `amount` (0..1), crawling one column per beat.
static func _dith(x: int, y: int, beat: int, amount: float) -> bool:
	const B4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var v: int = B4[((y & 3) << 2) | ((x + beat) & 3)]
	return float(v) / 16.0 < amount
