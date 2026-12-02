class_name BandedLight
extends PointLight2D
## A PointLight2D whose falloff is STEPPED (2-4 flat bands), so light stays pixel art: no smooth gradient anywhere.
## The light texture is built in code at its real size (2 x radius px, one texel = one screen pixel, never scaled), each
## texel one of a few flat levels. Night 02 B4 (the dark rooms read as discs): the bands are narrow towards the centre, the
## OUTERMOST band is very faint (F2 OUTER BAND, about the room's own ambient, so the circle's edge is barely there), and the
## step from one band to the next is a 1-2 px ORDERED DITHER (a 4 x 4 Bayer mask, F2 BAND DITHER) instead of a hard ring.
## Textures are cached per (radius, bands, outer level, dither). Position the light on a whole pixel.
##
##   var sun: BandedLight = BandedLight.make(220, 4, Color("ffb070"), 0.6)
##   room.add_child(sun)
##   sun.rebuild(180, 3)     # a new radius / band count (F2)

const CORE_FRAC: float = 0.30           ## the brightest band reaches this far out (fraction of the radius)
const DEFAULT_OUTER: float = 0.10       ## the outermost band's level (the centre is 1.0)
const DEFAULT_DITHER: float = 1.5       ## half the width of the dither zone at every band edge, in pixels
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## Run 11 E-1 (GG's "glow box", docs/reports/run11/E-1.md): every light texture carries this many px of black on each side. Without
## it, a small light (the 24 px bolt / arrow glow) drew a flat-edged square: Godot samples a light's picture out of one shared light
## atlas, and the texels at the right and bottom of a picture that fills its square edge to edge came back lit, so the wall behind
## showed the light's square instead of its circle. With a black margin the edge texels are black and the glow stays round.
## A multiple of 4 keeps the 4 x 4 Bayer dither in the same place relative to the circle.
const PAD: int = 8

static var _cache: Dictionary[int, Texture2D] = {}
static var _at_cache: Dictionary[String, Texture2D] = {}

var radius_px: int = 64
var bands: int = 4
var base_energy: float = 1.0  ## the energy before any flicker / fade a host applies
var _style: int = 0           ## the style the texture was built with (the F2 rows change it)
var pixel_style: bool = true  ## false = the big key lights (the sun): even bands, no dither (the Bright room's look)
var hard: bool = false  ## Run 10 LightRig: hard band edges (no dither zone): 3 flat steps that read as pixel art at 1x
var soft: bool = false  ## Run 13: the picture is soft_texture(); the F2 band rows never rebuild it


## A new light of `radius` px with `band_count` flat bands.
static func make(radius: int, band_count: int, col: Color, e: float, pixel: bool = true) -> BandedLight:
	var l: BandedLight = BandedLight.new()
	l.pixel_style = pixel
	l.color = col
	l.base_energy = e
	l.energy = e
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.shadow_enabled = false
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.rebuild(radius, band_count)
	return l


## The F2 values that shape every light (LIGHT tab).
static func outer_level() -> float:
	return clampf(F2Tunables.get_f(&"light_outer_band", DEFAULT_OUTER), 0.0, 0.6)


static func dither_px() -> float:
	return clampf(F2Tunables.get_f(&"light_dither", DEFAULT_DITHER), 0.0, 4.0)


## The level of band k (0 = the brightest, innermost .. n-1 = the faintest, outermost): 1.0 down to `outer`, geometric steps.
static func band_level(k: int, n: int, outer: float) -> float:
	if n <= 1:
		return 1.0
	return pow(maxf(outer, 0.01), float(k) / float(n - 1))


## Where band k ends, as a fraction of the radius: the core ends at CORE_FRAC, the outermost at 1.0, geometric between (narrow bands inside).
static func band_edge(k: int, n: int) -> float:
	if n <= 1:
		return 1.0
	return CORE_FRAC * pow(1.0 / CORE_FRAC, float(k) / float(n - 1))


## The banded round texture: the level of a texel is the band its distance falls in; within `dither` px of a band edge it is the one
## or the other by the Bayer mask (the lit side wins more often the nearer it is).
static func band_texture(radius: int, band_count: int, pixel: bool = true, w_override: float = -1.0) -> Texture2D:
	var r: int = clampi(radius, 4, 640)
	var n: int = clampi(band_count, 1, 8)
	if not pixel:
		return _flat_texture(r, n)
	var outer: float = outer_level()
	var w: float = dither_px() if w_override < 0.0 else w_override
	var key: int = ((r * 16 + n) * 1000 + roundi(outer * 100.0)) * 100 + roundi(w * 10.0) + (0 if w_override < 0.0 else 50_000_000)
	if _cache.has(key):
		return _cache[key]
	var size: int = r * 2 + PAD * 2
	var data: PackedByteArray = PackedByteArray()
	data.resize(size * size * 4)
	var c: float = (float(size) - 1.0) * 0.5
	var edges: PackedFloat32Array = PackedFloat32Array()
	var lv: PackedFloat32Array = PackedFloat32Array()
	for k: int in n:
		edges.append(band_edge(k, n) * float(r))
		lv.append(band_level(k, n, outer))
	for y: int in size:
		for x: int in size:
			var dist: float = sqrt((float(x) - c) * (float(x) - c) + (float(y) - c) * (float(y) - c))
			var level: float = 0.0
			var bayer: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			for k: int in n:
				if dist < edges[k] - w:
					level = lv[k]
					break
				if dist < edges[k] + w:
					# inside the dither zone of this edge: the lit (inner) level or the next one out
					var inner: float = lv[k]
					var next: float = lv[k + 1] if k + 1 < n else 0.0
					var u: float = 0.5 + (edges[k] - dist) / (2.0 * maxf(w, 0.001))
					level = inner if bayer < u else next
					break
			var v: int = roundi(level * 255.0)
			var i: int = (y * size + x) * 4
			data[i] = v
			data[i + 1] = v
			data[i + 2] = v
			data[i + 3] = 255
	var img: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Run 10 lane E: the light of a beam. A horizontal capsule `length` px long (between the two end centres) and `radius` px thick on each
## side, banded by the distance to the beam's centre line exactly like the round texture (same levels, same dithered edges). The middle
## is one dithered 4-px column stamped along (blit), only the two round ends are worked out per texel, so a 600 px laser costs ~1 ms
## the first time; textures are cached per (length in 16 px steps, radius, bands, style). A rig rotates the light to the beam's angle.
## `step`: the length is rounded up to this many px (16 for beams; Run 11 E-1b: 4 for a bolt or an arrow, whose light must end at its tail).
static func capsule_texture(length: int, radius: int, band_count: int, w_override: float = -1.0, step: int = 16) -> Texture2D:
	var r: int = clampi(radius, 4, 128)
	var n: int = clampi(band_count, 1, 8)
	var st: int = clampi(step, 1, 64)
	var lq: int = clampi((length + st - 1) / st * st, 0, 2048)
	var outer: float = outer_level()
	var w: float = dither_px() if w_override < 0.0 else w_override
	var key: int = -(((lq * 256 + r) * 16 + n) * 1000 + style_key()) - 7 - (0 if w_override < 0.0 else 3) - (0 if st == 16 else st * 100_000_000)
	if _cache.has(key):
		return _cache[key]
	var wid: int = lq + r * 2 + PAD * 2
	var hgt: int = r * 2 + PAD * 2
	var img: Image = Image.create(wid, hgt, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)  # the PAD margin: black, alpha 255
	var c: float = (float(hgt) - 1.0) * 0.5
	var edges: PackedFloat32Array = PackedFloat32Array()
	var lv: PackedFloat32Array = PackedFloat32Array()
	for k: int in n:
		edges.append(band_edge(k, n) * float(r))
		lv.append(band_level(k, n, outer))
	var col: Image = Image.create(4, hgt, false, Image.FORMAT_RGBA8)
	for y: int in hgt:
		for x: int in 4:
			col.set_pixel(x, y, _level_color(absf(float(y) - c), x, y, edges, lv, w))
	var x0: int = PAD + r
	while x0 < PAD + r + lq:
		img.blit_rect(col, Rect2i(0, 0, mini(4, PAD + r + lq - x0), hgt), Vector2i(x0, 0))
		x0 += 4
	for y: int in hgt:
		for x: int in r + PAD:
			var dy: float = float(y) - c
			var dl: float = sqrt(pow(float(PAD + r) - 0.5 - float(x), 2.0) + dy * dy)  # left end, centre at (PAD + r - 0.5, c)
			img.set_pixel(x, y, _level_color(dl, x, y, edges, lv, w))
			var xr: int = PAD + r + lq + x
			var dr: float = sqrt(pow(float(x) + 0.5, 2.0) + dy * dy)
			img.set_pixel(xr, y, _level_color(dr, xr, y, edges, lv, w))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Run 11 E-2 (PixelGuard: no node is ever rotated, rule 2): the beam capsule worked out AT its angle, so the light needs no rotation.
## A capsule `length` px between its end centres, `radius` px thick, banded by the distance to the segment like capsule_texture,
## centred in its own box (plus PAD). `ang_deg` is the beam's angle (screen, +y down), in ANGLE_STEP buckets; lengths in 16 px steps.
## Only the texels near the line are worked out (one pass along the long axis), so a 600 px beam costs a few ms the first time.
const ANGLE_STEP: float = 0.5


static func capsule_at_texture(length: int, radius: int, band_count: int, ang_deg: float, w_override: float = 0.0) -> Texture2D:
	var r: int = clampi(radius, 4, 128)
	var n: int = clampi(band_count, 1, 8)
	var lq: int = clampi((length + 15) / 16 * 16, 0, 2048)
	var ab: int = posmod(roundi(ang_deg / ANGLE_STEP), roundi(360.0 / ANGLE_STEP))
	var w: float = dither_px() if w_override < 0.0 else w_override
	var key: String = "at|%d|%d|%d|%d|%d|%d" % [lq, r, n, ab, style_key(), roundi(w * 10.0)]
	if _at_cache.has(key):
		return _at_cache[key]
	var a: float = deg_to_rad(float(ab) * ANGLE_STEP)
	var d: Vector2 = Vector2(cos(a), sin(a))
	var half: Vector2 = Vector2(absf(d.x), absf(d.y)) * float(lq) * 0.5 + Vector2.ONE * float(r + PAD)
	var wid: int = int(ceil(half.x)) * 2
	var hgt: int = int(ceil(half.y)) * 2
	var img: Image = Image.create(wid, hgt, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var data: PackedByteArray = img.get_data()  # written as bytes: much cheaper than set_pixel per texel
	var c: Vector2 = Vector2(float(wid), float(hgt)) * 0.5
	var p0: Vector2 = c - d * float(lq) * 0.5
	var p1: Vector2 = c + d * float(lq) * 0.5
	var outer: float = outer_level()
	var edges: PackedFloat32Array = PackedFloat32Array()
	var lv: PackedFloat32Array = PackedFloat32Array()
	for k: int in n:
		edges.append(band_edge(k, n) * float(r))
		lv.append(band_level(k, n, outer))
	var reach: float = float(r) + w + 1.0
	var seg: Vector2 = p1 - p0
	var seg2: float = maxf(seg.length_squared(), 0.0001)
	var along_x: bool = absf(d.x) >= absf(d.y)
	var major: int = wid if along_x else hgt
	var minor: int = hgt if along_x else wid
	var span: float = reach / maxf(absf(d.x) if along_x else absf(d.y), 0.0001)
	for i: int in major:
		var fi: float = float(i) + 0.5
		# the line's minor coordinate at this major coordinate (clamped to the segment's ends plus the caps)
		var t_line: float = (fi - (p0.x if along_x else p0.y)) / ((d.x if along_x else d.y) if absf(d.x if along_x else d.y) > 0.0001 else 0.0001)
		var mid: float = (p0.y + d.y * t_line) if along_x else (p0.x + d.x * t_line)
		var lo: int = maxi(0, floori(mid - span - reach))
		var hi: int = mini(minor - 1, ceili(mid + span + reach))
		for j: int in range(lo, hi + 1):
			var px: Vector2 = Vector2(fi, float(j) + 0.5) if along_x else Vector2(float(j) + 0.5, fi)
			var t: float = clampf((px - p0).dot(seg) / seg2, 0.0, 1.0)
			var dist: float = px.distance_to(p0 + seg * t)
			if dist > reach:
				continue
			var x: int = i if along_x else j
			var y: int = j if along_x else i
			var v: int = roundi(_level_color(dist, x, y, edges, lv, w).r * 255.0)
			var o: int = (y * wid + x) * 4
			data[o] = v
			data[o + 1] = v
			data[o + 2] = v
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create_from_data(wid, hgt, false, Image.FORMAT_RGBA8, data))
	_at_cache[key] = tex
	return tex


## The grey of one texel at `dist` px from the light's centre (or centre line), with the ordered dither at band edges.
static func _level_color(dist: float, x: int, y: int, edges: PackedFloat32Array, lv: PackedFloat32Array, w: float) -> Color:
	var n: int = edges.size()
	var bayer: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
	var level: float = 0.0
	for k: int in n:
		if dist < edges[k] - w:
			level = lv[k]
			break
		if dist < edges[k] + w:
			var nxt: float = lv[k + 1] if k + 1 < n else 0.0
			var u: float = 0.5 + (edges[k] - dist) / (2.0 * maxf(w, 0.001))
			level = lv[k] if bayer < u else nxt
			break
	var v: float = float(roundi(level * 255.0)) / 255.0
	return Color(v, v, v, 1.0)


func rebuild(radius: int, band_count: int) -> void:
	radius_px = radius
	bands = band_count
	_style = style_key()
	texture = soft_texture(radius) if soft else band_texture(radius, band_count, pixel_style, 0.0 if hard else -1.0)


## Run 16 C (GG: "glows today are smooth round blobs": stepped rings with dithered edges, no smooth gradients). A level in `steps` flat steps:
## the value is cut to the step under it, and only within `edge` of the next step up does the 4x4 Bayer mask decide between the two. So a
## falloff becomes a few flat rings whose borders are an ordered dither a couple of pixels wide, never a ramp of 32 greys.
const SOFT_STEPS: int = 4
static func stepped(v: float, x: int, y: int, steps: int = SOFT_STEPS, edge: float = 0.3) -> float:
	var q: float = clampf(v, 0.0, 1.0) * float(steps)
	var fl: float = floorf(q)
	var fr: float = q - fl
	if fr > 1.0 - edge and (fr - (1.0 - edge)) / edge > (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0:
		fl += 1.0
	return minf(fl, float(steps)) / float(steps)


## Run 13 (critic b1: "hard flat discs"): a round falloff, (1 - d^2)^2. Run 16 C: in SOFT_STEPS flat rings with dithered borders (it was 32 levels,
## which read as a smooth blob). Black margin as every light texture (PAD).
static func soft_texture(radius: int) -> Texture2D:
	var r: int = clampi(radius, 4, 640)
	var key: int = -900_000_000 - r
	if _cache.has(key):
		return _cache[key]
	var size: int = r * 2 + PAD * 2
	var data: PackedByteArray = PackedByteArray()
	data.resize(size * size * 4)
	var c: float = (float(size) - 1.0) * 0.5
	for y: int in size:
		for x: int in size:
			var d: float = sqrt((float(x) - c) * (float(x) - c) + (float(y) - c) * (float(y) - c)) / float(r)
			var v: float = pow(clampf(1.0 - d * d, 0.0, 1.0), 2.0)
			var lv: int = roundi(stepped(v, x, y) * 255.0) if d < 1.0 else 0
			var i: int = (y * size + x) * 4
			data[i] = lv
			data[i + 1] = lv
			data[i + 2] = lv
			data[i + 3] = 255
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data))
	_cache[key] = tex
	return tex


## A number that changes when an F2 row that shapes the texture changes.
static func style_key() -> int:
	return roundi(outer_level() * 100.0) * 100 + roundi(dither_px() * 10.0)


func _physics_process(_delta: float) -> void:
	if pixel_style and _style != style_key():
		rebuild(radius_px, bands)  # the F2 OUTER BAND / BAND DITHER rows were moved


## The old even bands (Night 02 B1a): level (k + 1) / n, no dither. The sun of the Bright room keeps them.
static func _flat_texture(r: int, n: int) -> Texture2D:
	var key: int = -(r * 16 + n)
	if _cache.has(key):
		return _cache[key]
	var size: int = r * 2 + PAD * 2
	var data: PackedByteArray = PackedByteArray()
	data.resize(size * size * 4)
	var c: float = (float(size) - 1.0) * 0.5
	var inv: float = 1.0 / float(r)
	for y: int in size:
		for x: int in size:
			var d: float = sqrt((float(x) - c) * (float(x) - c) + (float(y) - c) * (float(y) - c)) * inv
			var level: float = 0.0
			if d < 1.0:
				level = float(mini(int(floorf((1.0 - d) * float(n))) + 1, n)) / float(n)
			var v: int = roundi(level * 255.0)
			var i: int = (y * size + x) * 4
			data[i] = v
			data[i + 1] = v
			data[i + 2] = v
			data[i + 3] = 255
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data))
	_cache[key] = tex
	return tex


## The distinct light levels this light shows (not counting 0): the band levels, faintest first (tests).
func levels() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	if not pixel_style:
		for i: int in bands:
			out.append(float(i + 1) / float(bands))
		return out
	var outer: float = outer_level()
	for k: int in range(bands - 1, -1, -1):
		out.append(band_level(k, bands, outer))
	return out


## Run 25 lane L (the lead, 11:45: "light lands on surfaces, never a free circle round the source"): a banded light texture of a SHAPE,
## the same flat steps and ordered-dither band edges as band_texture, cached per (shape, size, bands). Sizes in px, the picture 1:1.
##   "ellipse"  rx x ry (a pool on the wall behind a flame: taller than wide)
##   "floor"    rx x ry, ry a few px (the pool on the floor under a source)
##   "cone"     apex at the top centre, widening to rx at the bottom, ry tall (the light falling from a lantern or a candle stand)
##   "band"     rx x ry, a horizontal band whose ends fade only in its last 15 % (wider than the view: no visible ends; a moonlit floor band)
##   "shaft"    a band rx wide (half width) and ry long, leaning `slant` px per row (a sky shaft or a window's beam): brighter at its top
##   "strip"    Run 26 (the judge: "both floor light pools are flat oval shapes"): a pool lying ON the floor's top, seen edge on: rx half width,
##              ry rows; brightest along its top row (the walk line), flat steps down its rows and over the outer 40 % of each end; straight
##              sides, no curve (never an oval), no dither
## The light's `offset` puts the shape where it belongs (a cone's apex at the flame): see RoomLights.
static var _shape_cache: Dictionary[String, Texture2D] = {}


static func shape_texture(shape: String, rx: int, ry: int, band_count: int, slant: float = 0.0, outer_ov: float = -1.0) -> Texture2D:
	var n: int = clampi(band_count, 1, 8)
	rx = clampi(rx, 2, 400)
	ry = clampi(ry, 2, 400)
	var key: String = "%s|%d|%d|%d|%d|%d" % [shape, rx, ry, n, roundi(slant * 100.0), style_key()]
	if outer_ov >= 0.0:  # Run 42 L: a place light's own faintest band (a flatter pool: 1, 0.6, 0.35 instead of 1, 0.32, 0.1)
		key += "|o%d" % roundi(outer_ov * 100.0)
	if _shape_cache.has(key):
		return _shape_cache[key]
	var lean: int = int(ceil(absf(slant) * float(ry)))
	var w: int = (rx * 2 + lean if shape == "shaft" else rx * 2) + PAD * 2
	var h: int = (ry if shape == "cone" or shape == "shaft" or shape == "strip" or shape == "plume" or shape == "pool" else ry * 2) + PAD * 2
	var data: PackedByteArray = PackedByteArray()
	data.resize(w * h * 4)
	var outer: float = outer_level() if outer_ov < 0.0 else clampf(outer_ov, 0.01, 0.9)
	var dz: float = 1.5  # dither half width, px
	# GG (Build 2 screenshots): a floor pool's dither read as a dotted strip and a shaft's as a screen door: a floor pool and a shaft are
	# SOLID flat bands; only a floor pool's two ends keep a short dither (measured along its length), a shaft none
	if shape == "shaft" or shape == "strip" or shape == "plume":
		dz = 0.0
	elif shape == "pool":
		dz = 3.0  # the rim is an ordered dither of 3 px (no hard edge)
	for y: int in h:
		for x: int in w:
			var px: float = float(x - PAD) + 0.5
			var py: float = float(y - PAD) + 0.5
			var d: float = 9.0
			var scale_px: float = 1.0  # px per unit of d at this texel (for the dither width)
			match shape:
				"ellipse", "floor":
					var ex: float = (px - float(rx)) / float(rx)
					var ey: float = (py - float(ry)) / float(ry)
					d = sqrt(ex * ex + ey * ey)
					scale_px = float(mini(rx, ry)) if shape == "ellipse" else float(rx)  # a floor pool: the dither only where it ends along the floor
				"band":  # a wide horizontal band (a moonlit floor band): no ends on screen, brightest on its middle row, banded up and down
					var ey2: float = absf(py - float(ry)) / float(ry)
					var ex2: float = maxf(0.0, absf(px - float(rx)) - float(rx) * 0.85) / maxf(1.0, float(rx) * 0.15)
					d = maxf(ey2, ex2)
					scale_px = float(ry)
				"pool":  # Run 43 L (GG: a lamp pool is a falloff, not a lit box): a HALF ellipse on the walk line's top rows: brightest on the top row under the lamp, thinning down and out as an ellipse, an ordered-dither rim (Bayer, 3 px), nothing above the line and nothing below `ry`
					if py >= 0.0 and py <= float(ry):
						var epx: float = (px - float(rx)) / float(rx)
						var epy: float = py / float(ry)
						d = sqrt(epx * epx + epy * epy)
						scale_px = float(mini(rx, ry)) * 0.6
				"cone":
					if py >= 0.0 and py <= float(ry):
						var t: float = py / float(ry)
						var hw: float = maxf(2.0, float(rx) * (0.2 + 0.8 * t))
						d = maxf(absf(px - float(rx)) / hw, t * 0.9)
						scale_px = hw
				"strip":
					if py >= 0.0 and py <= float(ry):
						var exs: float = maxf(0.0, absf(px - float(rx)) - float(rx) * 0.6) / maxf(1.0, float(rx) * 0.4)
						d = maxf(exs, py / float(ry) * 0.999)
						scale_px = float(rx)
				"plume":  # Run 42 L (a vent's column): stands on its foot (the bottom row), brightest there, narrowing and fading upward; solid flat bands
					if py >= 0.0 and py <= float(ry):
						var df: float = 1.0 - py / float(ry)  # 0 at the foot, 1 at the top
						var hw2: float = maxf(2.0, float(rx) * (1.0 - 0.5 * df))
						d = maxf(absf(px - float(rx)) / hw2, df * 0.9)
						scale_px = hw2
				"shaft":
					if py >= 0.0 and py <= float(ry):
						var t2: float = py / float(ry)
						var cx: float = float(rx) + (slant * py if slant >= 0.0 else float(lean) + slant * py)
						d = maxf(absf(px - cx) / float(rx), t2 * 0.85)
						scale_px = float(rx)
			var level: float = 0.0
			if d < 1.0 + dz / maxf(scale_px, 1.0):
				var bayer: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
				var u: float = d * float(n)  # band index (0 = the core)
				var k: int = int(floorf(u))
				var fr: float = u - float(k)
				var edge: float = dz / maxf(scale_px, 1.0) * float(n)  # dither zone width in band units
				if fr > 1.0 - edge and bayer < (fr - (1.0 - edge)) / maxf(edge, 0.001) * 0.5 + 0.0:
					k += 1
				level = band_level(k, n, outer) if k < n else 0.0
			var v: int = roundi(level * 255.0)
			var i: int = (y * w + x) * 4
			data[i] = v
			data[i + 1] = v
			data[i + 2] = v
			data[i + 3] = 255
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data))
	_shape_cache[key] = tex
	return tex
