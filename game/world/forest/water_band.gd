class_name WaterBand
extends Node2D
## Run 31 F (the Deep Forest's river, W's thread): a strip of dark water in a floor gap, from x_from to x_to (local), its surface at
## surface_y: two flat tones and a lighter lip with ripples stepping right (the current runs toward the Greatwood). Whole pixels, alpha
## 255; drawn behind the hero. A fall in is the gap's hazard respawn (the bank, a few steps back).

@export var x_from: float = 200.0
@export var x_to: float = 760.0
@export var surface_y: float = 334.0
@export var depth: float = 48.0
@export var deep_color: Color = Color("102631")
@export var mid_color: Color = Color("1d4450")
@export var lip_color: Color = Color("6fa6a4")
@export var far_bank: bool = true  ## the far bank behind the water: a dark mossy earth line with reed tufts (the lead's look note)
@export var bank_color: Color = Color("0c1a20")
@export var reed_color: Color = Color("2e4a44")
@export var glint_color: Color = Color("c8e4e0")  ## the moon on the water (the shafts' light), a few whole-pixel dashes

@export var guard_respawn: bool = true  ## a river (a gap under it): never let his "safe" respawn spot sit half over it (see _physics_process)

var _t: int = 0


func _ready() -> void:
	z_index = -3


func _physics_process(_d: float) -> void:
	_t += 1
	if guard_respawn:
		_guard_safe_spot()
	if _t % 6 == 0:
		queue_redraw()


## Run 31 F (B's person-pace find): the hero records a respawn spot where both feet stand on something solid; at the bank one foot on
## the moored log counted, so the spot sat half over the water and every respawn dropped him back in. A spot within half a body of
## the river moves 12 px back onto the bank it is nearest.
func _guard_safe_spot() -> void:
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null:
		return
	var x0: float = global_position.x + x_from
	var x1: float = global_position.x + x_to
	var s: Vector2 = h.last_safe_pos
	if s.x > x0 - 10.0 and s.x < x1 + 10.0 and absf(s.y - (global_position.y + surface_y)) < 40.0:
		h.last_safe_pos = Vector2(x0 - 12.0 if s.x - x0 < x1 - s.x else x1 + 12.0, s.y)


func _draw() -> void:
	var w: float = x_to - x_from
	if far_bank:  # the far bank: a dark band just above the surface (behind the water's lip), reeds every few px, a moss line on top
		var bx: float = x_from
		var k: int = 0
		while bx < x_to:
			var hh: float = 3.0 + float((k * 7) % 5)
			draw_rect(Rect2(bx, surface_y - hh, 6.0, hh), bank_color)
			draw_rect(Rect2(bx, surface_y - hh, 6.0, 1.0), reed_color)
			if k % 3 == 0:
				draw_rect(Rect2(bx + 2.0, surface_y - hh - 4.0 - float(k % 4), 1.0, 4.0 + float(k % 4)), reed_color)
			bx += 6.0
			k += 1
	draw_rect(Rect2(x_from, surface_y, w, depth), deep_color)
	draw_rect(Rect2(x_from, surface_y, w, 4.0), mid_color)
	draw_rect(Rect2(x_from, surface_y, w, 1.0), lip_color)
	draw_rect(Rect2(x_from, surface_y + 4.0, w, 3.0), Color(mid_color.r * 0.8, mid_color.g * 0.8, mid_color.b * 0.8))
	var off: int = (_t / 6) % 24
	var x: float = x_from + float(off)
	while x < x_to - 6.0:
		draw_rect(Rect2(x, surface_y + 2.0, 6.0, 1.0), lip_color)
		x += 24.0
	var sy: float = surface_y + 6.0  # moonlit streaks on the surface under the shafts: short pale dashes, staggered rows, drifting
	for row: int in 3:
		var sx: float = x_from + float(((_t / 8) + row * 11) % 40)
		while sx < x_to - 10.0:
			draw_rect(Rect2(sx, sy + float(row) * 3.0, 8.0 - float(row) * 2.0, 1.0), lip_color)
			sx += 52.0 + float(row) * 9.0
	var g: int = (_t / 10) % 32  # moon glints drifting with the current
	x = x_from + 12.0 + float(g)
	var k: int = 0
	while x < x_to - 4.0:
		draw_rect(Rect2(x, surface_y + 1.0 + float(k % 3) * 2.0, 3.0 if k % 2 == 0 else 2.0, 1.0), glint_color)
		x += 46.0 + float((k * 13) % 17)
		k += 1
