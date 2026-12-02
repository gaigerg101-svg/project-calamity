class_name WlRing
extends Node2D
## Run 41 B: a hook ring on the Wasteland's trestles (group "grapple_ring", the same latch the Snow's rings use: `anchor_radius`). Not GrappleRing (its four studs are Ichor gold and
## gold means parry only) and not SnowHook (steel with cold cyan studs): this one is rust iron with dim amber studs, the pipeline's own colour. The origin is the anchor point.

const RADIUS: int = 6
const IRON_HI: Color = Color("bd9d8a")
const IRON_MID: Color = Color("8d7578")
const IRON_LO: Color = Color("4b4357")
const STUD_A: Color = Color("8a4410")
const STUD_B: Color = Color("6b4230")
const PULSE_F: int = 30

@export var anchor_radius: float = 8.0

var _t: int = 0
var _px: Array[Vector2i] = []


func _ready() -> void:
	add_to_group(&"grapple_ring")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_px = GrappleRing._circle(RADIUS)
	global_position = global_position.round()


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % PULSE_F == 0:
		queue_redraw()


func _draw() -> void:
	for p: Vector2i in _px:
		var shade: float = -0.6 * float(p.x) - 0.8 * float(p.y)  # light from the top left
		draw_rect(Rect2(Vector2(p), Vector2.ONE), IRON_HI if shade > 2.0 else (IRON_MID if shade > -2.5 else IRON_LO))
	var stud: Color = STUD_A if (_t / PULSE_F) % 2 == 0 else STUD_B
	for p: Vector2i in [Vector2i(0, -RADIUS), Vector2i(0, RADIUS), Vector2i(-RADIUS, 0), Vector2i(RADIUS, 0)]:
		draw_rect(Rect2(Vector2(p), Vector2.ONE), stud)
	draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 2)), stud)  # the anchor point itself
