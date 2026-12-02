class_name RuinsLayer
extends CanvasLayer
## A parallax backdrop for the Golem's arena (Night 02 polish): the broken colonnade of the old cliff-test hall standing on the far ridge.
## Two silhouette layers made ONLY of `yard` palette steps (plum against the sunset): far arches (they slide a little with the camera) and
## nearer columns with chipped tops (they slide more). Each is one image, one texel = one screen pixel; the layer's offset is a whole
## number of pixels (a fraction of the camera's x), so nothing is ever scaled or smeared. Sits between the sky (-100) and the sunbeams (-90).

const H: int = 360
const W_VIEW: int = 640

@export var room_width: int = 896
@export var far_factor: float = 0.12
@export var near_factor: float = 0.28
var cam: Camera2D = null

var far: Sprite2D = Sprite2D.new()
var near: Sprite2D = Sprite2D.new()
var ramp: Array[Color] = []
var colours_used: Dictionary[int, bool] = {}
var _center_x: float = 320.0


func _ready() -> void:
	layer = -95
	ramp = SunsetSky.yard_ramp()
	var span: int = W_VIEW + int(ceilf(float(maxi(room_width - W_VIEW, 0)) * near_factor)) + 8
	for s: Sprite2D in [far, near]:
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
	far.texture = ImageTexture.create_from_image(_arches(span))
	near.texture = ImageTexture.create_from_image(_columns(span))
	_place()


func _physics_process(_delta: float) -> void:
	_place()


## Whole-pixel offsets: the picture moves against the camera by a fraction of how far it has moved from the room's first view.
func _place() -> void:
	var cx: float = cam.global_position.x if cam != null else _center_x
	far.position = Vector2(-roundf((cx - _center_x) * far_factor), 0.0)
	near.position = Vector2(-roundf((cx - _center_x) * near_factor), 0.0)


func _hash(a: int, b: int) -> float:
	var x: int = (a * 374761393 + b * 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0


func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, c)
	colours_used[c.to_rgba32()] = true


## Far: a row of arches 64 px across on piers 14 px wide, 90 px tall, standing on the horizon, a lit lower edge on the pier sides facing the sun.
func _arches(w: int) -> Image:
	var img: Image = Image.create_empty(w, H, false, Image.FORMAT_RGBA8)
	var base: int = 262
	var body: Color = ramp[4]
	var lit: Color = ramp[6]
	var pier: int = 14
	var span: int = 64
	var step: int = pier + span
	var n: int = w / step + 2
	for i: int in n:
		var x0: int = i * step - 20
		var top: int = base - 88 + int(_hash(i, 3) * 14.0)
		var broken: bool = _hash(i, 5) > 0.7
		# the pier
		for x: int in pier:
			for y: int in range(top + (10 if broken and x > 6 else 0), base):
				var edge: bool = x == pier - 1
				_put(img, x0 + x, y, lit if edge and y % 3 != 0 else body)
		# the arch over the next bay: a half circle of stone 8 px thick
		if not (broken and _hash(i, 7) > 0.5):
			for x: int in span:
				var dx: float = (float(x) + 0.5 - float(span) * 0.5) / (float(span) * 0.5)
				var arc: float = sqrt(maxf(0.0, 1.0 - dx * dx))
				var yo: int = top + 22 - int(arc * 20.0)
				for y: int in range(yo, yo + 8):
					_put(img, x0 + pier + x, y, body)
	return img


## Near: free-standing columns with a square capital, chipped or broken tops, now and then a fallen drum at the foot; darker than the arches.
func _columns(w: int) -> Image:
	var img: Image = Image.create_empty(w, H, false, Image.FORMAT_RGBA8)
	var base: int = 276
	var body: Color = ramp[2]
	var lit: Color = ramp[4]
	var x: int = 18
	var i: int = 0
	while x < w:
		var cw: int = 12 + int(_hash(i, 1) * 4.0)
		var h: int = 58 + int(_hash(i, 2) * 52.0)
		var broken: bool = _hash(i, 3) > 0.55
		var top: int = base - h
		for dx: int in cw:
			var chip: int = int(_hash(dx + i * 31, 9) * 6.0) if broken else 0
			for y: int in range(top + chip, base):
				_put(img, x + dx, y, lit if dx == cw - 1 and y % 2 == 0 else body)
		if not broken:  # the capital: a block a little wider than the shaft, one lit line
			for dx: int in range(-3, cw + 3):
				for y: int in range(top - 5, top):
					_put(img, x + dx, y, body)
				_put(img, x + dx, top - 5, lit)
		if _hash(i, 4) > 0.6:  # a fallen drum
			for dx: int in range(cw + 4, cw + 4 + 14):
				for y: int in range(base - 7, base):
					_put(img, x + dx, y, body)
		x += cw + 54 + int(_hash(i, 6) * 70.0)
		i += 1
	return img
