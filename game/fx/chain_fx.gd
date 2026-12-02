class_name ChainFx
extends Node2D
## Run 06 lane B (B0, the Hook dash): a short chain from the hero's hand to the hook's latch point. Pure 1 px pixel art: every link is a whole-pixel
## rect on a Bresenham line (alternating light and dark, a 3 px link and a 1 px gap), no scale, no rotation, no antialiasing, no alpha (solid colours).
## It lives in the Effects layer, is moved by DashLook.tick() (so hit-stop freezes it with the hero) and thins out by ordered dither at the end of its life.
## Visual only.

const LINK: int = 3  ## pixels per link
const THICK: float = 2.0  ## each chain pixel is 1 wide and 2 tall so a flat chain still reads
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var from_pos: Vector2 = Vector2.ZERO  ## global, the hero's hand
var to_pos: Vector2 = Vector2.ZERO  ## global, the latch
var light: Color = Color("b5b4d0")
var dark: Color = Color("766c98")
var age: int = 0
var life: int = 12
var fade_from: int = 7  ## the dither starts eating the links from this age


func _init() -> void:
	name = "ChainFx"
	z_index = -1


func set_ends(a: Vector2, b: Vector2) -> void:
	from_pos = a.round()
	to_pos = b.round()
	queue_redraw()


func tick() -> void:
	age += 1
	queue_redraw()


func done() -> bool:
	return age >= life


## 0 = the whole chain, 1 = gone (the share of pixels the dither drops).
func fade() -> float:
	return clampf(float(age - fade_from + 1) / float(maxi(life - fade_from + 1, 1)), 0.0, 1.0)


## The pixels of the chain right now, in global coordinates: [{p: Vector2i, c: Color}] (tests read it).
func pixels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a: Vector2i = Vector2i(from_pos)
	var b: Vector2i = Vector2i(to_pos)
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var p: Vector2i = a
	var i: int = 0
	var f: float = fade()
	var guard: int = 0
	while guard < 4096:
		guard += 1
		var gap: bool = (i % (LINK + 1)) == LINK  # one pixel of gap after every link
		if not gap:
			var thr: float = (float(BAYER[((p.y & 3) << 2) | (p.x & 3)]) + 0.5) / 16.0
			if thr >= f:
				out.append({"p": p, "c": light if ((i / (LINK + 1)) % 2) == 0 else dark})
		if p == b:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
		i += 1
	return out


func _draw() -> void:
	for px: Dictionary in pixels():
		var p: Vector2i = px["p"]
		draw_rect(Rect2(to_local(Vector2(p)), Vector2(1.0, THICK)), px["c"] as Color)
