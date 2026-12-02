class_name GrappleRing
extends Node2D
## A lab anchor for the Leviathan Line: a free-floating ring the hook can latch (group "grapple_ring"). The hook latches when its path
## passes within `anchor_radius` of the centre; the pull then brings the hero's chest exactly onto the centre. Drawn in native pixels from
## the master palette (a 13 px steel ring, four Ichor studs that step through two golds every 30 frames), no scale, no rotation.

const RADIUS: int = 6  ## the ring's pixel radius (13 px across)
const STEEL_HI: Color = Color("b5b4d0")
const STEEL_MID: Color = Color("766c98")
const STEEL_LO: Color = Color("4a4166")
const GOLD_A: Color = Color("ffc934")
const GOLD_B: Color = Color("e08a14")
const PULSE_F: int = 30

@export var anchor_radius: float = 8.0

var _t: int = 0
var _px: Array[Vector2i] = []


func _ready() -> void:
	add_to_group(&"grapple_ring")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_px = _circle(RADIUS)
	global_position = global_position.round()


func _physics_process(_delta: float) -> void:
	_t += 1
	if _t % PULSE_F == 0:
		queue_redraw()


func _draw() -> void:
	for p: Vector2i in _px:
		var lit: float = -0.6 * float(p.x) - 0.8 * float(p.y)  # light from the top left
		draw_rect(Rect2(Vector2(p), Vector2.ONE), STEEL_HI if lit > 2.0 else (STEEL_MID if lit > -2.5 else STEEL_LO))
	var gold: Color = GOLD_A if (_t / PULSE_F) % 2 == 0 else GOLD_B
	for p: Vector2i in [Vector2i(0, -RADIUS), Vector2i(0, RADIUS), Vector2i(-RADIUS, 0), Vector2i(RADIUS, 0)]:
		draw_rect(Rect2(Vector2(p), Vector2.ONE), gold)
	draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 2)), gold)  # the anchor point itself


## Midpoint circle: the pixels of a 1 px ring of radius r around (0, 0).
static func _circle(r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary[Vector2i, bool] = {}
	var x: int = r
	var y: int = 0
	var err: int = 1 - r
	while x >= y:
		for p: Vector2i in [Vector2i(x, y), Vector2i(y, x), Vector2i(-y, x), Vector2i(-x, y), Vector2i(-x, -y), Vector2i(-y, -x), Vector2i(y, -x), Vector2i(x, -y)]:
			if not seen.has(p):
				seen[p] = true
				out.append(p)
		y += 1
		if err < 0:
			err += 2 * y + 1
		else:
			x -= 1
			err += 2 * (y - x) + 1
	return out
