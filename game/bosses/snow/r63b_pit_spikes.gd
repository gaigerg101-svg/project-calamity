class_name R63BPitSpikes
extends Node2D
## Run 63 lane B, B2: the ice spikes along the bottom of the den's phase-3 pit (arena46.gd's R63B hunk adds it; shown from the collapse's first warning
## tick). Lane A's drawing (art/bosses/r63/pit_spikes_<0|1>.png, 32 x 24, tileable, base row at the bottom) when it is on disk; until then hand pixels:
## the same size, ice ramp (dusk blue, never white), an ink edge, one crimson tip pixel per spike (danger, never gold). Whole pixels, no scale.

const ART: String = "res://art/bosses/r63/pit_spikes_%d.png"
const TILE_W: int = 32
const TILE_H: int = 24
const INK: Color = Color("0b0912")
const ICE_LO: Color = Color("2e4a6b")
const ICE_MID: Color = Color("4f7aa3")
const ICE_HI: Color = Color("8fb8d8")
const TIP: Color = Color("c02a5a")

var arena: Node = null
var _tex: Array[Texture2D] = []
var _hand: Array[ImageTexture] = []


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i: int in 2:
		var p: String = ART % i
		if ResourceLoader.exists(p):
			_tex.append(load(p) as Texture2D)
	if _tex.is_empty():
		for i: int in 2:
			_hand.append(ImageTexture.create_from_image(_hand_tile(i)))
	queue_redraw()


## A 32 x 24 tile of three spikes (heights by variant), base row at y 23.
static func _hand_tile(v: int) -> Image:
	var img: Image = Image.create(TILE_W, TILE_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var spikes: Array = [[5, 19], [16, 23], [26, 16]] if v == 0 else [[6, 15], [15, 20], [25, 22]]
	for s: Variant in spikes:
		var cx: int = int((s as Array)[0])
		var h: int = int((s as Array)[1])
		for y: int in h:
			var row: int = TILE_H - 1 - y
			var half: int = int(floor(float(h - y) / float(h) * 4.5))
			for x: int in range(cx - half - 1, cx + half + 2):
				if x < 0 or x >= TILE_W:
					continue
				var edge: bool = x == cx - half - 1 or x == cx + half + 1
				var c: Color = INK if edge else (ICE_HI if x < cx else (ICE_MID if x == cx else ICE_LO))
				img.set_pixel(x, row, c)
		img.set_pixel(cx, TILE_H - h, TIP)
	for x: int in TILE_W:
		img.set_pixel(x, TILE_H - 1, INK)  # the base row on the pit's floor
	return img


func _draw() -> void:
	if arena == null or not arena.has_method(&"r63_pit_rect"):
		return
	var pr: Rect2 = arena.call(&"r63_pit_rect") as Rect2
	if pr.size.x <= 0.0:
		return
	var rr: Variant = arena.get(&"rect")
	var bottom: float = (rr as Rect2).end.y if rr is Rect2 else pr.end.y + 80.0
	var y: float = roundf(bottom - float(TILE_H) - 2.0)  # the visible bottom of the room: the base row on its last line but one
	var n: int = int(ceil(pr.size.x / float(TILE_W)))
	for i: int in n:
		var t: Texture2D = (_tex[i % _tex.size()] if not _tex.is_empty() else _hand[i % _hand.size()])
		draw_texture(t, Vector2(roundf(pr.position.x) + float(i * TILE_W), y))
	# the ice ledges over the pit (arena46.gd r63_ledges): a slab of ice, an ink edge, a lit top row, icicles under it (hand pixels)
	var ls: Variant = arena.get(&"r63_ledges")
	if ls is Array:
		for v: Variant in (ls as Array):
			var lr: Rect2 = v as Rect2
			var x0: float = roundf(lr.position.x)
			var y0: float = roundf(lr.position.y)
			var w: float = roundf(lr.size.x)
			draw_rect(Rect2(x0 - 1.0, y0 - 1.0, w + 2.0, 12.0), INK)
			draw_rect(Rect2(x0, y0, w, 10.0), ICE_LO)
			draw_rect(Rect2(x0, y0, w, 3.0), ICE_MID)
			draw_rect(Rect2(x0, y0, w, 1.0), ICE_HI)
			for k: int in int(w / 8.0):
				var ix: float = x0 + 3.0 + float(k) * 8.0
				var ih: float = 3.0 + float((k * 5) % 4)
				draw_rect(Rect2(ix - 1.0, y0 + 10.0, 3.0, ih + 1.0), INK)
				draw_rect(Rect2(ix, y0 + 10.0, 1.0, ih), ICE_MID)
