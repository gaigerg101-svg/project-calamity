class_name SnowBrazier
extends Node2D
## Run 37 W: a brazier in the Hollow Mountain: dark until he strikes it (an attack within REACH_PX), then lit for good: a light the painting does not have
## (lane A's SnowLook reads group "brazier" and `lit`; data "lights" kind brazier lists the spots). The origin is the bowl's foot on the ledge. Whole pixels, the
## flame is two stepped warm tones (belltower 12/13, never gold), no glow drawn here (the light is A's).

const REACH_PX: float = 56.0
const IRON: Color = Color("2b2f4a")
const IRON_HI: Color = Color("4a5280")
const FLAME: Color = Color("cf9d68")
const FLAME_HI: Color = Color("e3b98a")
const EMBER: Color = Color("8a4410")

var lit: bool = false
var brazier_id: String = ""
var _t: int = 0
var _room: SnowRoom = null


func _ready() -> void:
	add_to_group(&"brazier")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom
	lit = SnowRoom.lit_braziers.has(brazier_id)


func _physics_process(_d: float) -> void:
	_t += 1
	if not lit and _room != null and _room.hero != null:
		var h: Hero = _room.hero
		if h.state == &"attack" and h.global_position.distance_to(global_position + Vector2(0.0, -14.0)) <= REACH_PX:
			lit = true
			SnowRoom.lit_braziers[brazier_id] = true
			queue_redraw()
	if lit and _t % 8 == 0:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-2, -10, 4, 10), IRON)  # the stem
	draw_rect(Rect2(-8, -16, 16, 6), IRON)  # the bowl
	draw_rect(Rect2(-8, -16, 16, 1), IRON_HI)
	draw_rect(Rect2(-5, -2, 10, 2), IRON)  # the foot
	if lit and has_meta(&"live_drawn"):
		pass  # Run 44 A: LivePlace's drawn brazier fire burns in the bowl (F2 LIFE > R44 LIVING WORLD); the block flame is not drawn under it
	elif lit:
		var k: int = (_t / 8) % 3
		draw_rect(Rect2(-4, -24 - k, 8, 8 + k), FLAME)
		draw_rect(Rect2(-2, -28 - k, 4, 6), FLAME_HI)
	else:
		draw_rect(Rect2(-5, -18, 10, 2), EMBER)
