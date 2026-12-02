class_name WlLantern
extends Node2D
## Run 41 B: the Wasteland's rest lamp (the Snow's lantern rules: standing at it refills his health once per visit and makes it the checkpoint; nothing else heals, Run 24). The origin is
## the lamp's foot on the walk line. The post and the lamp are painted into the chunk's play picture (the kit's lantern); this node is the logic and a short flash of the lit rows.

const REACH_X: float = 26.0
const REACH_Y: float = 40.0
const LEAVE_PX: float = 320.0  ## farther than this: the next visit heals again
const GLOW_F: int = 45  ## ticks the lamp flashes after it gave
const FLASH: Color = Color("cf9d68")  ## warm lamp light, never gold

@export var lantern_id: String = ""

var used: bool = false
var gave: int = 0  ## times it refilled him (tests)
var _glow: int = 0
var _room: WastelandRoom = null


func _ready() -> void:
	add_to_group(&"wl_lantern")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is WastelandRoom):
		p = p.get_parent()
	_room = p as WastelandRoom


func _physics_process(_d: float) -> void:
	if _room == null or _room.hero == null:
		return
	var h: Hero = _room.hero
	var d: Vector2 = h.global_position - global_position
	if _glow > 0:
		_glow -= 1
		if _glow == 0:
			queue_redraw()
	if used and d.length() > LEAVE_PX:
		used = false
	if not used and absf(d.x) <= REACH_X and absf(d.y) <= REACH_Y and h.is_on_floor():
		used = true
		gave += 1
		h.hp = h.max_hp
		_glow = GLOW_F
		_room.set_checkpoint(global_position, "lantern:" + lantern_id)
		queue_redraw()


## The flash: the lamp's cage rows a step lighter for a moment (the lamp itself is in the picture: 53x98 kit piece, its lit cage about 40-30 px above the foot).
func _draw() -> void:
	if _glow > 0:
		draw_rect(Rect2(-3, -64, 6, 7), FLASH)
		draw_rect(Rect2(-1, -62, 2, 3), Color("e6cdaa"))
