class_name SunsetSky
extends CanvasLayer
## A sunset sky made ONLY of palette bands: the `yard` biome ramp of art/palette.json (plum sky, rose haze, gold horizon).
## Built once at room start into a 640 x 360 image, one texel = one screen pixel, no painted or generated picture:
## flat bands blended with a 4x4 ordered dither where two bands meet, a low sun with stepped halo rings, a few rose cloud
## streaks lit gold underneath, and two far ridges. It sits on a canvas layer behind the world, so the room's CanvasModulate
## and lights never touch it (the sky is its own light).

const W: int = 640
const H: int = 360
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

@export var horizon_y: int = 236
## Run 14 C (critic, Run 13: the hero is dark plum on dark plum hills): a ground haze over the near ridge, paler towards the floor, so the band he
## plays in is lighter than he is. Off by default (the Golem arena keeps its sky); the glow room turns it on.
@export var ground_haze: bool = false
@export var sun_pos: Vector2i = Vector2i(58, 44)  ## high on the left: the god rays fan out from here
@export var sun_radius: int = 15

var sprite: Sprite2D = null
var ramp: Array[Color] = []
var colours_used: Dictionary[int, bool] = {}  ## the distinct colours in the picture (tests: all must come from the ramp)


func _ready() -> void:
	layer = -100
	ramp = yard_ramp()
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = ImageTexture.create_from_image(build_image())
	add_child(sprite)


## The yard biome (13 steps, dark to light) from the palette file; the fallback is the same 13 hex values.
static func yard_ramp() -> Array[Color]:
	var out: Array[Color] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	if parsed is Dictionary:
		var biomes: Dictionary = (parsed as Dictionary).get("biomes", {})
		for h: Variant in (biomes.get("yard", []) as Array):
			out.append(Color(String(h)))
	if out.size() < 13:
		out.clear()
		for h: String in ["17122b", "221a3d", "31244f", "443060", "5b3d6e", "774a78", "94587a", "b0687a", "c97f6e", "dc9a64", "e8b66c", "f0cf8c", "f6e2ae"]:
			out.append(Color(h))
	return out


func build_image() -> Image:
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGB8)
	colours_used.clear()
	for y: int in H:
		for x: int in W:
			_put(img, x, y, _sky_at(x, y))
	_sun(img)
	_clouds(img)
	_ridges(img)
	if ground_haze:
		_haze(img)
	return img


## Flat bands of the ramp's rose-plum steps over the near ridge, each band's edge an ordered dither: mist lying in the valley.
func _haze(img: Image) -> void:
	var y0: int = horizon_y + 26
	for y: int in range(y0, H):
		var k: float = clampf(float(y - y0) / 70.0, 0.0, 1.0)
		var pos: float = 2.0 + k * 3.4  # ramp step 2 (the ridge) up to between 5 and 6
		for x: int in W:
			_put(img, x, y, _dither_pick(pos + 0.25 * sin(float(x) * 0.02 + float(y) * 0.05), x, y))


func _put(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, c)
	colours_used[c.to_rgba32()] = true


## Ramp position (0 = darkest ... 12 = lightest) with ordered dither between two neighbouring steps.
func _dither_pick(pos: float, x: int, y: int) -> Color:
	var lo: int = clampi(int(floorf(pos)), 0, ramp.size() - 1)
	var hi: int = mini(lo + 1, ramp.size() - 1)
	var f: float = pos - float(lo)
	# the blend is squeezed into the last 60% of a band so each band stays a flat colour first
	var t: float = clampf((f - 0.4) / 0.6, 0.0, 1.0)
	var th: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
	return ramp[hi] if t > th else ramp[lo]


func _sky_at(x: int, y: int) -> Color:
	if y >= horizon_y:
		return ramp[2]  # under the horizon the ridges draw over this
	var t: float = float(y) / float(horizon_y)  # 0 top .. 1 horizon
	var pos: float = 1.0 + pow(t, 1.35) * 10.6  # steps 1 .. 11
	# the sky warms towards the sun side: a flat shift of up to a step on the left
	pos += 0.9 * clampf(1.0 - float(x) / 420.0, 0.0, 1.0) * t
	return _dither_pick(minf(pos, float(ramp.size() - 1) - 0.01), x, y)


func _sun(img: Image) -> void:
	var cx: int = sun_pos.x
	var cy: int = sun_pos.y
	# stepped halo: three rings, each a dithered blend of the ring colour over the sky already there
	var rings: Array[Dictionary] = [
		{"r": sun_radius * 5, "c": 9, "p": 0.28}, {"r": sun_radius * 3, "c": 10, "p": 0.45}, {"r": sun_radius * 2, "c": 11, "p": 0.62},
	]
	for ring: Dictionary in rings:
		var rr: int = int(ring["r"])
		for y: int in range(maxi(0, cy - rr), mini(horizon_y, cy + rr + 1)):
			for x: int in range(maxi(0, cx - rr), mini(W, cx + rr + 1)):
				var d: float = sqrt(float((x - cx) * (x - cx) + (y - cy) * (y - cy)))
				if d <= float(rr):
					var th: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
					if float(ring["p"]) * (1.0 - d / float(rr) * 0.5) > th:
						_put(img, x, y, ramp[int(ring["c"])])
	for y: int in range(cy - sun_radius, cy + sun_radius + 1):
		for x: int in range(cx - sun_radius, cx + sun_radius + 1):
			if y < horizon_y + 4 and (x - cx) * (x - cx) + (y - cy) * (y - cy) <= sun_radius * sun_radius:
				_put(img, x, y, ramp[12] if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= (sun_radius - 3) * (sun_radius - 3) else ramp[11])


## Rose cloud streaks: flat ellipses, lit gold on the underside facing the sun.
func _clouds(img: Image) -> void:
	var streaks: Array[Vector4] = [  # cx, cy, rx, ry
		Vector4(200, 150, 90, 7), Vector4(330, 118, 120, 6), Vector4(520, 160, 100, 8), Vector4(430, 196, 70, 5), Vector4(90, 120, 60, 5),
		Vector4(560, 96, 70, 5),
	]
	for s: Vector4 in streaks:
		for y: int in range(int(s.y - s.w), int(s.y + s.w) + 1):
			for x: int in range(int(s.x - s.z), int(s.x + s.z) + 1):
				if x < 0 or x >= W or y < 0 or y >= horizon_y:
					continue
				var dx: float = (float(x) - s.x) / s.z
				var dy: float = (float(y) - s.y) / s.w
				if dx * dx + dy * dy > 1.0:
					continue
				var under: bool = dy > 0.15
				var lit_end: bool = dx < -0.35  # the end facing the sun on the left
				var idx: int = 6
				if under:
					idx = 9 if lit_end else 8
				elif dy < -0.45:
					idx = 5
				_put(img, x, y, ramp[idx])


## Two far ridges below the horizon: plum, then a darker one in front. Deterministic from sines (no random).
func _ridges(img: Image) -> void:
	for x: int in W:
		var h1: int = horizon_y - 6 + int(round(7.0 * sin(float(x) * 0.021) + 4.0 * sin(float(x) * 0.07 + 1.0)))
		var h2: int = horizon_y + 12 + int(round(5.0 * sin(float(x) * 0.033 + 2.0) + 3.0 * sin(float(x) * 0.09)))
		for y: int in range(maxi(h1, 0), H):
			_put(img, x, y, ramp[4])
		for y: int in range(maxi(h2, 0), H):
			_put(img, x, y, ramp[2] if y > h2 + 1 else ramp[3])
