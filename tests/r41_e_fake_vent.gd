extends Node2D
## Run 41 lane E: a stand-in for B's HotVent in the tests of lane E's Wasteland moves (group hot_vent, column, period, rich, state() = BLOW).

var column: Rect2 = Rect2(0.0, 0.0, 48.0, 200.0)
var period: int = 0
var rich: bool = false


func _ready() -> void:
	add_to_group(&"hot_vent")


func state() -> int:
	return 2
