class_name AimOverlay
extends Node2D
## Playtest cheat "aim debug" (F2 menu, Cheats tab, off by default): a 1 px solid line from the hero's chest to where the aim points,
## in world space on whole pixels, so GG can SEE what the InputSampler sees in real play. The mouse draws its line to the pointer
## itself (violet, with a small box on the pointer); the stick, the held keys and the facing draw a short fixed line in other colours.
## The text half (index 0..15, source, facing) is drawn by the PlaytestMenu HUD in the pixel font (see PlaytestMenu._draw_hud).
## Solid pixels only (draw_rect 1x1), no antialiasing, no scale, no rotation. Redraws every rendered frame, also while paused.

const MOUSE_C: Color = Color("8f80f0")  ## palette arcanum_3
const STICK_C: Color = Color("ffc934")  ## palette ichor_3
const KEYS_C: Color = Color("b5b4d0")  ## palette steel
const FACING_C: Color = Color("766c98")  ## palette lavender
const SHORT_PX: float = 24.0  ## the line length when there is no pointer (keys, facing)
const MAX_PX: int = 700  ## never plot more than this many pixels of line

var hero: Hero = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4000
	z_as_relative = false
	top_level = true


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var s: InputSampler = hero.input
	var from: Vector2 = (hero.global_position + InputSampler.CHEST).round()
	var to: Vector2
	var c: Color
	match s.aim_source:
		&"mouse":
			to = from + s.aim_offset
			c = MOUSE_C
		&"stick":
			to = from + s.aim * SHORT_PX
			c = STICK_C
		&"keys":
			to = from + s.aim * SHORT_PX
			c = KEYS_C
		_:
			to = from + s.aim * SHORT_PX
			c = FACING_C
	plot_line(from, to.round(), c)
	if s.aim_source == &"mouse":  # a 3x3 hollow box on the pointer
		var p: Vector2 = to.round()
		for d: Vector2 in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1),
				Vector2(0, 1), Vector2(1, 1)]:
			draw_rect(Rect2(p + d, Vector2.ONE), c)


## Bresenham: every pixel from a to b (whole-pixel positions) as a 1x1 solid rect.
func plot_line(a: Vector2, b: Vector2, c: Color) -> void:
	for p: Vector2i in line_pixels(Vector2i(a), Vector2i(b)):
		draw_rect(Rect2(Vector2(p), Vector2.ONE), c)


static func line_pixels(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var p: Vector2i = a
	for i: int in MAX_PX:
		out.append(p)
		if p == b:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
	return out
