class_name GrappleRope
extends Node2D
## The Leviathan Line's rope and hook head (night doc section 3 and 4.1: runtime lines are 1 px Bresenham lines in palette colours,
## recomputed every frame, never a rotated sprite). It lives in /World/Effects (never on the hero), is `top_level` so it draws in world
## pixels, draws one pixel per Bresenham step (steel highlight / steel mid in 2 px pieces, like twisted cord), and puts the hook head on
## the far end: one of 16 pre-rendered angle drawings (assets/approved/fx/relic_hook/relic_hook.png, 16 cells of 11 x 11, index 0 =
## pointing right, clockwise). No Line2D, no scale, no rotation: `pixels` is exactly what is on screen.

const SHEET_PATH: String = "res://assets/approved/fx/relic_hook/relic_hook.png"
const CELL: int = 11
const COLOR_A: Color = Color("b5b4d0")  ## steel highlight (art/palette.json ramp steel)
const COLOR_B: Color = Color("766c98")  ## steel mid
const HEAD_BACK: float = 3.0  ## the head is centred this far behind the hook point so its tip touches the wall, not inside it

var grapple: Grapple
var hero: Hero
var pixels: PackedVector2Array = PackedVector2Array()  ## the rope as drawn: whole pixels, 8-connected, 1 px wide
var head_center: Vector2i = Vector2i.ZERO
var head_index: int = 0
var shown: bool = false

var _sheet: Texture2D


func _init() -> void:
	top_level = true
	process_physics_priority = 100  # after the hero (default 0): the rope follows the hero's final position of the tick
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2
	var m: ShaderMaterial = ShaderMaterial.new()  # Run 13 lane D (gold audit, critic b3): the hook head's sheet bakes gold; an exact swap to steel, unshaded
	m.shader = load("res://game/shaders/ungold.gdshader") as Shader
	material = m


func setup(g: Grapple, h: Hero) -> void:
	grapple = g
	hero = h


func _ready() -> void:
	position = Vector2.ZERO
	if ResourceLoader.exists(SHEET_PATH):
		_sheet = load(SHEET_PATH) as Texture2D


func _physics_process(_delta: float) -> void:
	if grapple == null or not is_instance_valid(hero):
		return
	var live: bool = grapple.phase == Grapple.PHASE_THROW or grapple.phase == Grapple.PHASE_PULL \
			or grapple.phase == Grapple.PHASE_HOLD or grapple.phase == Grapple.PHASE_RETRACT
	if not live:
		if shown:
			shown = false
			pixels = PackedVector2Array()
			queue_redraw()
		return
	shown = true
	var tip: Vector2 = grapple.anchor if grapple.attached() else grapple.hook_pos
	head_center = Vector2i((tip - grapple.hook_dir * HEAD_BACK).round())
	head_index = Grapple.angle_index(grapple.hook_dir)
	pixels = line_pixels(hand_pixel(), head_center)
	queue_redraw()


## The hand socket of the current drawing (whole pixel), else the chest.
func hand_pixel() -> Vector2i:
	var p: Vector2 = hero.global_position + Grapple.PULL_OFFSET
	if hero.visual != null:
		p = hero.visual.socket(&"hand_r")
		# Run 16 D (session 4, the lead: the rope started off his hand in the throw pose). `hand_r` is one fixed point (16, -28: the hand at his
		# side), but lane B's throw drawings hold the hand out (forward: 23, -36; 7 px further, 8 px higher). While a throw pose is on him the rope
		# leaves the drawing's own hand socket (the paper doll's `hand`), when that hand is in front of him.
		if hero.visual.has_method(&"hook_throw_clip") and StringName(hero.visual.call(&"hook_throw_clip")) != &"":
			var g: Vector2 = hero.visual.gear_socket(&"hand")
			if g != Vector2.INF and g.x * float(hero.facing) > 0.0:
				p = hero.global_position + g
	return Vector2i(p.round())


func _draw() -> void:
	if not shown:
		return
	for i: int in pixels.size():
		# Run 16 D (the polish sweep: "the long dotted line in the lab looks like debug"): it was bright and dim steel in 2 px pieces, and on a dark
		# room the dim half fell away: a dotted line. A cord now: bright steel, one dim pixel every 6 (the twist).
		draw_rect(Rect2(pixels[i], Vector2.ONE), COLOR_B if i % 6 == 5 else COLOR_A)
	if _sheet != null:
		var half: int = CELL / 2
		draw_texture_rect_region(_sheet, Rect2(Vector2(head_center - Vector2i(half, half)), Vector2(CELL, CELL)),
				Rect2(Vector2(head_index * CELL, 0), Vector2(CELL, CELL)))
	else:
		draw_rect(Rect2(Vector2(head_center) - Vector2(1, 1), Vector2(3, 3)), COLOR_A)


## Bresenham: every pixel from a to b, both ends included, each step one pixel sideways and/or up/down (a 1 px wide, 8-connected line).
static func line_pixels(a: Vector2i, b: Vector2i) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var x: int = a.x
	var y: int = a.y
	for _i: int in range(4096):
		out.append(Vector2(x, y))
		if x == b.x and y == b.y:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return out
