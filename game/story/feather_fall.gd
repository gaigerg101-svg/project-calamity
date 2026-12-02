class_name FeatherFall
extends Node2D
## Run 19 lane B (the entrance, storyboard line 4: "a light sound or a feather falls"): one small ivory feather drifting down through a
## moonlight shaft, rocking side to side: three drawings (tilted one way, level, the other way), whole pixels, a slow sway; it lands and
## lies on the floor. It frees itself after `life` ticks.

const DRAWINGS: Array = [  # x, y, colour index (0 quill, 1 vane, 2 vane light) on a 9 x 5 grid; the quill end at the left
	[[0, 3, 0], [1, 3, 0], [2, 2, 1], [3, 2, 1], [4, 1, 2], [5, 1, 2], [6, 1, 1], [7, 0, 1], [3, 3, 1], [4, 2, 1], [5, 2, 1], [6, 2, 1]],
	[[0, 2, 0], [1, 2, 0], [2, 2, 1], [3, 1, 2], [4, 1, 2], [5, 1, 2], [6, 1, 1], [7, 2, 1], [3, 2, 1], [4, 2, 1], [5, 2, 1], [6, 2, 1]],
	[[0, 1, 0], [1, 1, 0], [2, 2, 1], [3, 2, 1], [4, 3, 2], [5, 3, 2], [6, 3, 1], [7, 4, 1], [3, 1, 1], [4, 2, 1], [5, 2, 1], [6, 2, 1]],
]
const COLS: Array[Color] = [Color("b8a58a"), Color("d9cbb0"), Color("f4eee0")]
const SWAY_PX: float = 7.0
const PERIOD: float = 96.0

var floor_y: float = 0.0
var life: int = 600
var t: int = 0
var landed: bool = false
var _from: Vector2 = Vector2.ZERO
var _fall_f: int = 240


static func drop(parent: Node, at: Vector2, floor_at: float, fall_f: int = 240) -> FeatherFall:
	var f: FeatherFall = FeatherFall.new()
	f._from = at
	f.floor_y = floor_at
	f._fall_f = fall_f
	f.position = at.round()
	f.z_index = 5
	parent.add_child(f)
	return f


func _physics_process(_delta: float) -> void:
	t += 1
	var k: float = clampf(float(t) / float(_fall_f), 0.0, 1.0)
	var sway: float = sin(float(t) * TAU / PERIOD)
	var y: float = lerpf(_from.y, floor_y, k)
	position = Vector2(_from.x + roundf(sway * SWAY_PX * (1.0 - k * 0.6)), roundf(y))
	landed = k >= 1.0
	queue_redraw()
	if t >= life:
		queue_free()


func _draw() -> void:
	var sway: float = sin(float(t) * TAU / PERIOD)
	var d: int = 1 if landed or absf(sway) < 0.35 else (0 if sway > 0.0 else 2)
	for p: Variant in DRAWINGS[d]:
		var a: Array = p as Array
		draw_rect(Rect2(float(int(a[0]) - 4), float(int(a[1]) - 4), 1.0, 1.0), COLS[int(a[2])])
