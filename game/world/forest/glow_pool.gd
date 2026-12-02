class_name GlowPool
extends Node2D
## Run 31 F (the lead's look note on the Glowcap Hollow): the light a glowcap mound throws on the ground round it: an ordered-dither pool
## of whole pixels in two pale-green steps on the walk line's top rows (densest at the mound, thinning out), drawn over the ground band and
## behind the mound. No alpha blending: each pixel is drawn or not (zero-mixel rule 3).

@export var radius_px: float = 56.0
@export var rows: int = 6
@export var near: Color = Color("6e9a7e")
@export var far: Color = Color("3f6458")

const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


func _ready() -> void:
	z_index = -9


func _draw() -> void:
	var r: int = int(radius_px)
	for y: int in rows:
		for x: int in range(-r, r + 1):
			var d: float = absf(float(x)) / radius_px + float(y) / float(rows) * 0.6
			if d >= 1.0:
				continue
			var t: float = (float(BAYER[(x & 3) + (y & 3) * 4]) + 0.5) / 16.0
			if t < (1.0 - d) * 0.7:
				draw_rect(Rect2(float(x), float(y) - 2.0, 1.0, 1.0), near if d < 0.45 else far)
