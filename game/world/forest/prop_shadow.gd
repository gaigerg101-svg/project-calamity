@tool
class_name PropShadow
extends Node2D
## Run 32 L (GG: "every prop on its ground"; LEVEL_DESIGN.md rule 7): a prop's contact shadow on the walk line. Its position is the
## middle of the prop's foot on the floor; it draws `width` px of dark ground under it, solid in the middle and broken by an ordered
## dither toward the ends (whole pixels, alpha 0/255), `rows` px deep (the first row above the line, the rest on the ground band).

@export var width: float = 60.0
@export var rows: int = 3
@export var color: Color = Color("04080c")


func _ready() -> void:
	z_index = -9
	queue_redraw()


func _draw() -> void:
	var half: int = int(width * 0.5)
	for r: int in rows:
		var y: int = r - 1
		for x: int in range(-half, half):
			var t: float = absf(float(x) + 0.5) / float(half)  # 0 at the middle, 1 at the ends
			var keep: float = 1.0 - t * t - float(r) * 0.22
			var bayer: float = float([0, 2, 3, 1][(x & 1) + (r & 1) * 2]) / 4.0 + 0.125
			if keep > bayer:
				draw_rect(Rect2(float(x), float(y), 1.0, 1.0), color)
