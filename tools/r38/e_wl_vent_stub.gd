extends Node2D
## Run 41 lane E: a stand-in for B's HotVent in the look probe (tools/r38/e_wl_look.gd): a steady column of heat drawn as plain wavering strokes, group hot_vent, state() = BLOW.

var column: Rect2 = Rect2(0.0, 0.0, 48.0, 200.0)
var period: int = 0
var rich: bool = false


func _ready() -> void:
	add_to_group(&"hot_vent")
	z_index = -8


func state() -> int:
	return 2


func _physics_process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var h: int = int(column.size.y)
	for s: int in 5:
		var bx: int = int(column.position.x) + 4 + s * 10
		for k: int in h:
			if (k + s * 7 + int(Engine.get_physics_frames() / 2)) % 40 < 14:
				draw_rect(Rect2(float(bx + int(roundf(sin(float(k) / 7.0) * 2.0))), float(int(column.end.y) - k), 1.0, 1.0), Color("a58983"))
