class_name Trickle
extends Node2D
## Run 31 F (the Deep's root shaft, W's river thread): a thin stream of water falling from y_top to y_bottom at x (local): a 2 px column
## in two blues with light dashes running down it, and a splash of whole pixels where it lands. Alpha 255; behind the hero.

@export var y_top: float = -20.0
@export var y_bottom: float = 320.0
@export var col: Color = Color("3f6e70")
@export var hi: Color = Color("9fd0d0")

var _t: int = 0


func _ready() -> void:
	z_index = -6


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % 3 == 0:
		queue_redraw()


func _draw() -> void:
	var h: float = y_bottom - y_top
	draw_rect(Rect2(0.0, y_top, 2.0, h), col)
	var off: float = float((_t * 2) % 22)
	var y: float = y_top + off
	while y < y_bottom - 4.0:
		draw_rect(Rect2(0.0 if int(y) % 2 == 0 else 1.0, y, 1.0, 4.0), hi)
		y += 22.0
	var s: int = (_t / 6) % 3
	draw_rect(Rect2(-3.0 - float(s), y_bottom - 2.0, 2.0, 1.0), hi)
	draw_rect(Rect2(3.0 + float(s), y_bottom - 2.0, 2.0, 1.0), hi)
	draw_rect(Rect2(-1.0, y_bottom - 1.0, 4.0, 1.0), col)
