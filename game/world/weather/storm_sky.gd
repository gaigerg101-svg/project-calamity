class_name StormSky
extends CanvasLayer
## The rain room's night sky made ONLY of palette bands: the `belltower` biome ramp of art/palette.json (indigo to slate blue). Built
## once into a 640 x 360 image (one texel = one screen pixel, no painted picture): flat dithered bands from a dark top to a pale
## haze at the horizon, three layers of flat-bottomed storm cloud (dark undersides, a lit top edge), far dark ridges and tree line.
## A second copy of the picture is built one lightning step brighter; `strike()` swaps to it for the flash and puts a pixelfx bolt
## (world_bolt_a/b/c) at the cloud base. It sits on a canvas layer behind the world: the room's CanvasModulate never touches it.

const W: int = 640
const H: int = 360
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const BOLTS: Array[StringName] = [&"world_bolt_a", &"world_bolt_b", &"world_bolt_c"]

@export var horizon_y: int = 262
@export var seed_value: int = 7

var sprite: Sprite2D = null
var bolt_sprite: AnimatedSprite2D = null
var ramp: Array[Color] = []
var colours_used: Dictionary[int, bool] = {}  ## the distinct colours in the picture (tests: all must come from the ramp)
var strikes: int = 0
var lit: bool = false

var _dark_tex: ImageTexture = null
var _lit_tex: ImageTexture = null
var _shift: int = 0  ## 0 for the resting picture, 3 for the lit one (ramp steps added to every colour)


func _ready() -> void:
	layer = -100
	ramp = belltower_ramp()
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dark_tex = ImageTexture.create_from_image(build_image(0))
	_lit_tex = ImageTexture.create_from_image(build_image(3))
	sprite.texture = _dark_tex
	add_child(sprite)


## The belltower biome (14 steps, dark to light) from the palette file; the fallback is the same 14 hex values.
static func belltower_ramp() -> Array[Color]:
	var out: Array[Color] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	if parsed is Dictionary:
		var biomes: Dictionary = (parsed as Dictionary).get("biomes", {})
		for h: Variant in (biomes.get("belltower", []) as Array):
			out.append(Color(String(h)))
	if out.size() < 14:
		out.clear()
		for h: String in ["0d1024", "131833", "1a2142", "222b54", "2c3764", "394572", "4a577f", "5e6a90", "767f9e", "8f8aa0", "a8949c", "b8957e", "cf9d68", "e6c28a"]:
			out.append(Color(h))
	return out


func build_image(shift: int) -> Image:
	_shift = shift
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGB8)
	if shift == 0:
		colours_used.clear()
	for y: int in H:
		for x: int in W:
			_put(img, x, y, _sky_at(x, y))
	_clouds(img)
	_ridges(img)
	return img


func _step(i: int) -> Color:
	return ramp[clampi(i + _shift, 0, ramp.size() - 1)]


func _put(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, c)
	colours_used[c.to_rgba32()] = true


func _dither_pick(pos: float, x: int, y: int) -> Color:
	var lo: int = floori(pos)
	var f: float = pos - float(lo)
	var t: float = clampf((f - 0.4) / 0.6, 0.0, 1.0)
	var th: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
	return _step(lo + 1) if t > th else _step(lo)


func _sky_at(x: int, y: int) -> Color:
	var t: float = float(mini(y, horizon_y)) / float(horizon_y)
	return _dither_pick(0.0 + pow(t, 1.6) * 5.2, x, y)


## Three decks of flat-bottomed cloud: far (pale, small), mid, near (dark, big). Ellipse unions with a flat underside.
func _clouds(img: Image) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var decks: Array[Dictionary] = [
		{"y": 150, "n": 9, "rx": [40, 80], "ry": [10, 18], "body": 4, "top": 6, "under": 3},
		{"y": 96, "n": 8, "rx": [60, 110], "ry": [14, 26], "body": 3, "top": 5, "under": 2},
		{"y": 44, "n": 7, "rx": [80, 150], "ry": [18, 34], "body": 2, "top": 3, "under": 1},
	]
	for d: Dictionary in decks:
		for i: int in int(d["n"]):
			var cx: int = rng.randi_range(-30, W + 30)
			var cy: int = int(d["y"]) + rng.randi_range(-14, 14)
			var rx: int = rng.randi_range((d["rx"] as Array)[0], (d["rx"] as Array)[1])
			var ry: int = rng.randi_range((d["ry"] as Array)[0], (d["ry"] as Array)[1])
			for y: int in range(cy - ry, cy + int(float(ry) * 0.45) + 1):
				for x: int in range(cx - rx, cx + rx + 1):
					if x < 0 or x >= W or y < 0 or y >= horizon_y:
						continue
					var dx: float = float(x - cx) / float(rx)
					var dy: float = float(y - cy) / float(ry)
					if dx * dx + dy * dy > 1.0:
						continue
					var top: bool = dy < -0.55
					var under: bool = y > cy + int(float(ry) * 0.2)
					var idx: int = int(d["top"]) if top else (int(d["under"]) if under else int(d["body"]))
					# a ragged dither between the body and the lit top
					if idx == int(d["body"]) and dy < -0.3 and (BAYER[(y & 3) * 4 + (x & 3)] < 6):
						idx = int(d["top"])
					_put(img, x, y, _step(idx))


func _ridges(img: Image) -> void:
	for x: int in W:
		# Night 02 B5: two bands of far hills behind the ridges (the Bright room's depth, in the storm's own colours): the farthest is the
		# palest and bluest (ramp step 3 with a lit rim of step 4 in a dither), the nearer one a step darker. Flat bands, no painting.
		var hf: int = horizon_y - 16 + int(round(9.0 * sin(float(x) * 0.011 + 0.5) + 4.0 * sin(float(x) * 0.05 + 1.0)))
		var hm: int = horizon_y - 3 + int(round(7.0 * sin(float(x) * 0.02 + 3.0) + 3.0 * sin(float(x) * 0.07)))
		for y: int in range(maxi(hf, 0), H):
			_put(img, x, y, _step(3))
		if x % 3 != 0:
			_put(img, x, hf, _step(4))
		for y: int in range(maxi(hm, 0), H):
			_put(img, x, y, _step(2))
		var h1: int = horizon_y + 4 + int(round(6.0 * sin(float(x) * 0.017 + 1.0) + 3.0 * sin(float(x) * 0.06)))
		var h2: int = horizon_y + 24 + int(round(5.0 * sin(float(x) * 0.031 + 2.0) + 3.0 * sin(float(x) * 0.09)))
		for y: int in range(maxi(h1, 0), H):
			_put(img, x, y, _step(1))
		for y: int in range(maxi(h2, 0), H):
			_put(img, x, y, _step(0))
		# a tree line on the near ridge: stepped crowns every few pixels
		if x % 7 < 4 and (x / 7) % 3 != 0:
			var crown: int = 3 + (x * 13 / 7) % 5
			for y: int in range(h2 - crown, h2):
				_put(img, x, y, _step(0))


## A lightning step: the sky shows the brighter picture and a bolt (one of three pixelfx sheets) cracks down at `x`. Call unstrike()
## when the flash is over (the room does, two frames later).
func strike(x: float, pick: int) -> void:
	strikes += 1
	lit = true
	sprite.texture = _lit_tex
	var id: StringName = BOLTS[posmod(pick, BOLTS.size())]
	if bolt_sprite == null or not is_instance_valid(bolt_sprite):
		bolt_sprite = AnimatedSprite2D.new()
		bolt_sprite.name = "Bolt"
		add_child(bolt_sprite)
	var anim: StringName = FxSpawner.configure(bolt_sprite, id, 1, 0.0)
	if anim == &"":
		return
	bolt_sprite.position = Vector2(roundf(x), 56.0)  # the cloud base; the pivot is the top of the bolt
	bolt_sprite.visible = true
	bolt_sprite.play(anim)
	if not bolt_sprite.animation_finished.is_connected(_on_bolt_done):
		bolt_sprite.animation_finished.connect(_on_bolt_done)


func unstrike() -> void:
	lit = false
	sprite.texture = _dark_tex


func _on_bolt_done() -> void:
	if bolt_sprite != null:
		bolt_sprite.visible = false
