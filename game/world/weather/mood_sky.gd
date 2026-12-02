class_name MoodSky
extends Node2D
## Run 13 lane D: a mood's sky, on its own canvas layer behind the world: flat bands from `top` to `low` (8 steps, each step's edge a 4 x 4 ordered dither),
## an optional low sun (a disc above 1.0, so the true glow makes it shine), and for the wasteland the dead god: one vast dark shape sunk in the haze (flat
## bands only, a few arcs of rib; no detail, placeholder by design). Whole pixels; built once into a 640 x 360 image.

const W: int = 640
const H: int = 360
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var top: Color = Color("2e2273")
var low: Color = Color("ff7a66")
var sun: bool = false
var god: bool = false
var _sprite: Sprite2D = null


## Run 14 C: `extras` (Mood.PRESETS): "fog" + "fog_k" = a ground fog in flat dithered bands over the low third (the band he plays in gets a value gap
## from him); "ridge" = one far, pale ridge line on the horizon (depth, never darker than the sky behind his head).
func build(t: Color, l: Color, with_sun: bool, with_god: bool, extras: Dictionary = {}) -> void:
	top = t
	low = l
	sun = with_sun
	god = with_god
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var steps: int = 8
	for y: int in H:
		var k: float = float(y) / float(H - 1) * float(steps - 1)
		for x: int in W:
			var b: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			var s: float = floorf(k + (b - 0.5) * 0.9 + 0.5) / float(steps - 1)
			img.set_pixel(x, y, top.lerp(low, clampf(pow(s, 1.3), 0.0, 1.0)))
	if god:
		var body: Color = top.darkened(0.25)
		var rib: Color = top.lerp(low, 0.15)
		for y: int in range(40, H):
			for x: int in W:
				var dx: float = (float(x) - 430.0) / 260.0
				var dy: float = (float(y) - 330.0) / 230.0
				if dx * dx + dy * dy < 1.0:  # the god's sunken back, a dark dome in the haze
					var b2: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
					if dy > -0.8 or b2 < 0.5:
						img.set_pixel(x, y, body)
		var thick: int = int(extras.get("ribs_px", 1))
		for r: int in 5:  # ribs: arcs rising out of it
			var cx: float = 300.0 + float(r) * 62.0
			for a: int in 90:
				var t2: float = float(a) / 89.0 * PI
				var p: Vector2i = Vector2i(roundi(cx + cos(t2) * 26.0), roundi(150.0 + float(r % 2) * 12.0 - sin(t2) * 60.0))
				if p.x >= 0 and p.x < W and p.y >= 0 and p.y < H:
					img.set_pixel(p.x, p.y, rib)
					for e: int in range(1, thick + 1):  # Run 16 C s4: bone has body: the lit edge, then ibs_px of its dark side
						if p.y + e < H:
							img.set_pixel(p.x, p.y + e, body)
	if extras.has("glare"):  # Run 16 C s4: where the mood's light comes from, in the sky itself: an oval patch lifted towards a colour in 2 flat steps
		var g: Array = extras["glare"] as Array  # x, y, rx, ry, colour, strength
		var gc: Color = g[4] as Color
		var gk: float = float(g[5])
		for yg: int in range(maxi(int(g[1]) - int(g[3]), 0), mini(int(g[1]) + int(g[3]) + 1, H)):
			for xg: int in range(maxi(int(g[0]) - int(g[2]), 0), mini(int(g[0]) + int(g[2]) + 1, W)):
				var qx: float = float(xg - int(g[0])) / float(g[2])
				var qy: float = float(yg - int(g[1])) / float(g[3])
				var d2: float = qx * qx + qy * qy
				if d2 >= 1.0:
					continue
				var bg: float = (float(BAYER[(yg & 3) * 4 + (xg & 3)]) + 0.5) / 16.0
				var lvl: float = 2.0 if d2 + (bg - 0.5) * 0.12 < 0.3 else (1.0 if d2 + (bg - 0.5) * 0.2 < 0.9 else 0.0)  # two flat steps, dithered borders
				if lvl > 0.0:
					img.set_pixel(xg, yg, img.get_pixel(xg, yg).lerp(gc, gk * lvl * 0.5))
	if extras.has("ridge"):
		var rc: Color = top.lerp(low, float(extras["ridge"]))  # a step darker than the sky at the horizon, far lighter than him
		for x2: int in W:
			var h1: int = 262 + int(round(9.0 * sin(float(x2) * 0.017 + 0.6) + 5.0 * sin(float(x2) * 0.061 + 2.0) + 2.0 * sin(float(x2) * 0.19)))
			for y2: int in range(h1, H):
				img.set_pixel(x2, y2, rc)
	if extras.has("fog"):
		var fc: Color = extras["fog"] as Color
		var fk: float = float(extras.get("fog_k", 0.8))
		for y3: int in range(210, H):
			var k3: float = clampf(float(y3 - 210) / 90.0, 0.0, 1.0) * fk
			var lv: float = floorf(k3 * 5.0) / 5.0  # five flat bands
			var nxt: float = minf(lv + 0.2, fk)
			var f3: float = k3 * 5.0 - floorf(k3 * 5.0)
			for x3: int in W:
				var b3: float = (float(BAYER[(y3 & 3) * 4 + (x3 & 3)]) + 0.5) / 16.0
				var a3: float = nxt if f3 > 0.5 and (f3 - 0.5) * 2.0 > b3 else lv
				if a3 > 0.0:
					img.set_pixel(x3, y3, img.get_pixel(x3, y3).lerp(fc, a3))
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.centered = false
		_sprite.show_behind_parent = true  # Run 14 C: the sun (drawn by this node) was hidden behind its own sky image since Run 13
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	_sprite.texture = ImageTexture.create_from_image(img)
	queue_redraw()


func _draw() -> void:
	if sun:  # a low sun: its disc is a light (above 1.0), the true glow draws its halo
		var c: Vector2 = Vector2(150.0, 250.0)
		# Run 16 C s4 (own grade: "the sun's halo is the same soft halo"): the sun is stepped rings in the palette's own colours, drawn here: a
		# pale core (yard_13), a ring of peach (umbra_4), then two rings where the ordered dither thins the peach out into the sky (half, then a
		# quarter of the pixels). It was a white disc over 1.0 whose halo the glow pass drew. Nothing here is over 1.0: no bloom on top of it.
		var core: Color = Color("f6e2ae")
		var peach: Color = Color("ffc890")
		for y: int in range(-20, 21):
			for x: int in range(-20, 21):
				var d2: int = x * x + y * y
				var bay: int = BAYER[((int(c.y) + y) & 3) * 4 + ((int(c.x) + x) & 3)]
				if d2 <= 81:
					draw_rect(Rect2(c.x + float(x), c.y + float(y), 1.0, 1.0), core)
				elif d2 <= 144 or (d2 <= 256 and bay < 8) or (d2 <= 400 and bay < 4):
					draw_rect(Rect2(c.x + float(x), c.y + float(y), 1.0, 1.0), peach)
