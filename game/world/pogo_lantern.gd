class_name PogoLantern
extends Node2D
## A hanging lantern the hero can pogo off (down + attack in the air).
## Glows above 1.0 so the HDR glow picks it up; flashes when struck.

const SIZE: Vector2 = Vector2(10, 14)

var _flash_f: int = 0


func _ready() -> void:
	add_to_group(&"pogo")
	queue_redraw()


func pogo_rect() -> Rect2:
	return Rect2(global_position - SIZE * 0.5 - Vector2(2, 2), SIZE + Vector2(4, 4))


func on_pogo() -> void:
	_flash_f = 6
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _flash_f > 0:
		_flash_f -= 1
		if _flash_f == 0:
			queue_redraw()


func _draw() -> void:
	var r: Rect2 = Rect2(-SIZE * 0.5, SIZE)
	draw_line(Vector2(0, -SIZE.y * 0.5 - 24), Vector2(0, -SIZE.y * 0.5), Color(0.25, 0.22, 0.28), 1.0)
	draw_rect(r.grow(1.0), Color(0.08, 0.07, 0.1))
	draw_rect(r, Color(0.45, 0.3, 0.12))
	var glow: Color = Color(3.0, 2.6, 2.0) if _flash_f > 0 else Color(1.6, 1.05, 0.4)
	draw_rect(Rect2(-SIZE * 0.5 + Vector2(2, 3), SIZE - Vector2(4, 6)), glow)
