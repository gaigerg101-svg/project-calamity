class_name BeamLine
extends Node2D
## Run 12 contract 2 (docs/design/R12_CONTRACTS.md, lane C; GG shots 1 + 2: "why is this beam made of little pieces instead of one line?",
## the bow laser "a flat lilac slab"): ONE continuous beam at any angle, drawn in code with whole pixels (zero-mixel: no texture is scaled or
## rotated; every rect sits on the pixel grid; every colour is opaque, the soft rim is an ordered dither).
## The line is a pixel-perfect thick line: each pixel along the major axis is coloured by its perpendicular distance to the true line, in bands
## (white-hot core, then the owner's ramp outwards, the outermost band dithered). A bright pulse travels from the hand to the end (the lance
## of fx pick 41 in spirit), the origin flickers, and an impact burst sits at the end. The first ticks flash wider ("it fires"), the last ticks
## taper to the core (it never pops off). Beam (game/combat/beam.gd) owns one and moves it; lighting keeps reading the Beam.

## Perpendicular half-widths of the bands, px (core, hot, mid, rim). The magic beam is wider than the bow's lance.
const HALVES_MAGIC: PackedFloat32Array = [0.9, 2.25, 3.5, 4.75]  ## pass 2: a thinner white core, so the beam reads violet, not a cream pipe
const HALVES_LANCE: PackedFloat32Array = [0.9, 1.9, 2.9, 3.9]
const PULSE_GAP_PX: int = 28  ## a bright pulse every this many px along the beam
const PULSE_LEN_PX: int = 7
const PULSE_SPEED_PX_F: int = 9  ## px per tick the pulses travel outwards
const FLASH_F: int = 3  ## first ticks: every band 1 px wider and a bigger muzzle (the release)
const TAPER_F: int = 5  ## last ticks: the bands drop away one by one
const REDRAW_EVERY_F: int = 1

var a: Vector2i = Vector2i.ZERO  ## local start pixel (the Beam sits at the hand, so usually 0,0)
var b: Vector2i = Vector2i.ZERO  ## local end pixel
var halves: PackedFloat32Array = HALVES_MAGIC
var colors: Array[Color] = []  ## core, hot, mid, rim (from the owner's ramp)
var impact: bool = true  ## draw the burst at the end
var muzzle: bool = true
var life_f: int = 0  ## the owner's life (for the taper); 0 = no taper
var tick: int = 0
var pulses: bool = true
var seed_i: int = 0


const CORE_HOT: Color = Color("#f8f2e0")  ## the palette's warm white (fx pick 41's core)


## The 4 band colours from a ramp (dark -> light, art/palette.json): the white-hot core, then the ramp from its top down.
static func band_colors(ramp: Array[Color]) -> Array[Color]:
	var out: Array[Color] = [CORE_HOT]
	if ramp.is_empty():
		out.append_array([Color(0.8, 0.8, 1.0), Color(0.5, 0.5, 0.9), Color(0.3, 0.3, 0.6)])
		return out
	var n: int = ramp.size()
	for k: int in 3:
		out.append(ramp[clampi(n - 1 - k, 0, n - 1)])
	return out


func setup(from_local: Vector2i, to_local: Vector2i, ramp: Array[Color], band_halves: PackedFloat32Array, life: int) -> void:
	material = LightRoom.emissive_material()  # the beam IS the light: the room's darkness never greys its white core (pass 1 catch)
	a = from_local
	b = to_local
	colors = band_colors(ramp)
	halves = band_halves
	life_f = life
	queue_redraw()


func set_ends(from_local: Vector2i, to_local: Vector2i) -> void:
	if from_local == a and to_local == b:
		return
	a = from_local
	b = to_local
	queue_redraw()


func step() -> void:
	tick += 1
	if tick % REDRAW_EVERY_F == 0:
		queue_redraw()


## The band half-widths this tick (the release flash, the taper).
func halves_now() -> PackedFloat32Array:
	var h: PackedFloat32Array = halves.duplicate()
	if tick < FLASH_F:  # the release: the coloured bands 1 px wider, the white core NOT (critic b1: a wider core read as a fat cream pipe)
		for k: int in range(1, h.size()):
			h[k] += 1.0
	if life_f > 0:
		var left: int = life_f - tick
		if left < TAPER_F:  # the outer bands go first, down to the core alone
			var keep: int = clampi(h.size() - (TAPER_F - left), 1, h.size())
			for k: int in range(keep, h.size()):
				h[k] = h[keep - 1]
	return h


## The beam's rects in local pixels: Array of [x, y, w, h, band]. Static so tests can measure the raster at any angle without a scene.
## For every pixel along the major axis it puts the runs of each band across the line (core in the middle, bands outward on both sides).
## `pulse_at(i)` (i = px along the beam) widens the core there (the travelling pulse); pass an invalid Callable for none.
static func raster(p0: Vector2i, p1: Vector2i, h: PackedFloat32Array, pulse_at: Callable = Callable()) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var d: Vector2 = Vector2(p1 - p0)
	var len_px: float = d.length()
	if len_px < 0.5:
		return out
	var x_major: bool = absf(d.x) >= absf(d.y)
	var steps: int = absi(p1.x - p0.x) if x_major else absi(p1.y - p0.y)
	var sgn: int = (1 if (p1.x - p0.x) >= 0 else -1) if x_major else (1 if (p1.y - p0.y) >= 0 else -1)
	var slope: float = (d.y / d.x) if x_major else (d.x / d.y)
	var cosv: float = (absf(d.x) if x_major else absf(d.y)) / len_px  # perpendicular distance = minor offset * cosv
	var nb: int = h.size()
	var lo_prev: int = 0
	var hi_prev: int = 0
	for i: int in steps + 1:
		var major: int = (p0.x if x_major else p0.y) + i * sgn
		var c: float = float(p0.y if x_major else p0.x) + 0.5 + float(i * sgn) * slope  # the true line's minor coordinate at this pixel's centre
		var widen: float = 0.0
		if pulse_at.is_valid():
			widen = float(pulse_at.call(i))
		for k: int in nb:
			var hk: float = (h[k] + (widen if k <= 1 else 0.0)) / maxf(cosv, 0.0001)
			var lo: int = ceili(c - hk - 0.5)
			var hi: int = floori(c + hk - 0.5)
			if k == 0:
				if hi < lo:  # the core is never empty: the pixel the line passes through
					lo = floori(c)
					hi = lo
				_put(out, x_major, major, lo, hi, 0)
			else:
				if lo < lo_prev:
					_put(out, x_major, major, lo, lo_prev - 1, k)
				if hi > hi_prev:
					_put(out, x_major, major, hi_prev + 1, hi, k)
				lo = mini(lo, lo_prev)
				hi = maxi(hi, hi_prev)
			lo_prev = lo
			hi_prev = hi
	return out


static func _put(out: Array[PackedInt32Array], x_major: bool, major: int, lo: int, hi: int, band: int) -> void:
	if hi < lo:
		return
	if x_major:
		out.append(PackedInt32Array([major, lo, 1, hi - lo + 1, band]))
	else:
		out.append(PackedInt32Array([lo, major, hi - lo + 1, 1, band]))


## Every pixel of a raster (tests): Dictionary Vector2i -> band.
static func pixels(rects: Array[PackedInt32Array]) -> Dictionary:
	var px: Dictionary = {}
	for r: PackedInt32Array in rects:
		for yy: int in r[3]:
			for xx: int in r[2]:
				var p: Vector2i = Vector2i(r[0] + xx, r[1] + yy)
				if not px.has(p) or int(px[p]) > r[4]:
					px[p] = r[4]
	return px


## The travelling pulses this tick, or none: Run 25 A (the Run 24 critic: the bow laser ended as a white dashed line) the taper has no pulses,
## so when the bands drop away the core ends as one solid line (a pulse on a lone core drew dashes of the hot band).
func pulse_now() -> Callable:
	if not pulses or tapering():
		return Callable()
	return Callable(self, &"_pulse")


func tapering() -> bool:
	return life_f > 0 and life_f - tick < TAPER_F


func _pulse(i: int) -> float:
	var travel: int = tick * PULSE_SPEED_PX_F
	var m: int = posmod(i - travel, PULSE_GAP_PX)
	return 0.75 if m < PULSE_LEN_PX and i > 6 else 0.0


func _draw() -> void:
	if colors.size() < 4:
		return
	var h: PackedFloat32Array = halves_now()
	var rects: Array[PackedInt32Array] = raster(a, b, h, pulse_now())
	var rim_band: int = h.size() - 1
	for r: PackedInt32Array in rects:
		var band: int = r[4]
		var col: Color = colors[0] if band == 0 else colors[mini(band, 3)]
		if band == rim_band and rim_band > 1:  # the outermost band: an ordered dither (no translucency), crawling with the tick
			for yy: int in r[3]:
				for xx: int in r[2]:
					var px: int = r[0] + xx
					var py: int = r[1] + yy
					if (px + py + tick) % 2 == 0:
						draw_rect(Rect2(px, py, 1, 1), col)
			continue
		draw_rect(Rect2(r[0], r[1], r[2], r[3]), col)
	if muzzle:
		_draw_muzzle()
	if impact:
		_draw_impact()


## The origin: a flickering disc (core in the middle, the hot band round it), its radius stepping 3 / 5 / 4 by tick.
func _draw_muzzle() -> void:
	var rad: int = [4, 6, 5, 3][tick % 4] if tick >= FLASH_F else 7
	_disc(a, rad, colors[2])
	_disc(a, maxi(1, rad - 2), colors[1])
	_disc(a, maxi(1, rad - 4), colors[0])


## The end: a burst (disc + short rays) re-rolled every 2 ticks, so it crackles where the beam lands.
func _draw_impact() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_i, tick / 2, 7))
	var rad: int = 4 + rng.randi_range(0, 2) + (2 if tick < FLASH_F else 0)
	for n: int in 6:
		var ang: float = rng.randf() * TAU
		var ln: int = rng.randi_range(rad + 1, rad + 5)
		var tip: Vector2i = b + Vector2i(roundi(cos(ang) * ln), roundi(sin(ang) * ln))
		_pixel_line(b, tip, colors[1] if n % 2 == 0 else colors[2])
	_disc(b, rad, colors[2])
	_disc(b, maxi(1, rad - 2), colors[1])
	_disc(b, maxi(1, rad - 3), colors[0])


func _disc(c: Vector2i, r: int, col: Color) -> void:
	for dy: int in range(-r, r + 1):
		var w: int = int(floor(sqrt(float(r * r - dy * dy) + 0.25)))
		draw_rect(Rect2(c.x - w, c.y + dy, w * 2 + 1, 1), col)


func _pixel_line(p0: Vector2i, p1: Vector2i, col: Color) -> void:
	var n: int = maxi(absi(p1.x - p0.x), absi(p1.y - p0.y))
	for i: int in n + 1:
		var t: float = float(i) / float(maxi(1, n))
		var p: Vector2 = Vector2(p0).lerp(Vector2(p1), t)
		draw_rect(Rect2(roundi(p.x), roundi(p.y), 1, 1), col)
