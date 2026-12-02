class_name SnowPole
extends Node2D
## Run 37 W: a wind pole with a faded prayer flag (never crimson). Slack in the clear; the flag goes TAUT SNOW_FLAG_TICKS (120) before a whiteout
## gust (SnowRoom.gust_warn 0..1) and stays out, streaming with the wind, while it blows. Drawn in whole pixels: the pole's foot is the origin.

const POLE: Color = Color("2b2f4a")
const POLE_HI: Color = Color("4a5280")
const FLAG: Color = Color("6a5f8a")
const FLAG_LO: Color = Color("463f66")
const HEIGHT: int = 46

var _room: SnowRoom = null
var _state: int = -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom


func _physics_process(_d: float) -> void:
	var s: int = 0
	var dir: int = 1
	if _room != null:
		dir = 1 if _room.wind >= 0.0 else -1
		if _room.gust >= 0.2 or _room.gust_warn >= 0.5:
			s = dir * 2  # streaming
		elif _room.gust_warn > 0.0:
			s = dir  # lifting
	if s != _state:
		_state = s
		queue_redraw()


func _draw() -> void:
	# R53 begin
	if has_meta(&"r53_rip"):
		_draw_r53(int(get_meta(&"r53_rip")), int(get_meta(&"r53_lift", 0)))  # Run 53 lane A (F2 WORLD > R53 WORLD ANIM, R53Life): the flag ripples and lifts as he runs by
		return
	# R53 end
	draw_rect(Rect2(-1, -HEIGHT, 2, HEIGHT), POLE)
	draw_rect(Rect2(-1, -HEIGHT, 1, HEIGHT), POLE_HI)
	var top: int = -HEIGHT + 2
	match absi(_state):
		0:  # slack: a flag hanging down the pole
			draw_rect(Rect2(1, top, 4, 10), FLAG)
			draw_rect(Rect2(1, top + 8, 4, 2), FLAG_LO)
		1:  # lifting
			draw_rect(Rect2(1 if _state > 0 else -9, top, 8, 5), FLAG)
			draw_rect(Rect2(1 if _state > 0 else -9, top + 4, 8, 1), FLAG_LO)
		_:  # taut, streaming
			draw_rect(Rect2(1 if _state > 0 else -15, top, 14, 5), FLAG)
			draw_rect(Rect2(1 if _state > 0 else -15, top + 4, 14, 1), FLAG_LO)


# R53 begin
## Run 53 lane A: the same flag with life (R53Life sets the metas; none = the drawing above). rip 0/1: the free end one pixel down (taut, lifting)
## or the hem one pixel out (slack); lift -1/0/1: a slack flag lifted toward that side for a moment (he ran by).
func _draw_r53(rip: int, lift: int) -> void:
	draw_rect(Rect2(-1, -HEIGHT, 2, HEIGHT), POLE)
	draw_rect(Rect2(-1, -HEIGHT, 1, HEIGHT), POLE_HI)
	var top: int = -HEIGHT + 2
	var st: int = _state if _state != 0 or lift == 0 else lift
	match absi(st):
		0:  # slack: the hem (its last 2 rows) steps 1 px out on a breath
			draw_rect(Rect2(1, top, 4, 8), FLAG)
			draw_rect(Rect2(1 + rip, top + 8, 4, 2), FLAG_LO)
		1:  # lifting: the free end (the outer 3 px) one row lower on the ripple
			_flag_r53(1 if st > 0 else -9, top, 8, 3, rip, st > 0)
		_:  # taut: the free end (the outer 4 px) ripples
			_flag_r53(1 if st > 0 else -15, top, 14, 4, rip, st > 0)


## A flag w px long from x0, its free end `ew` px (the side away from the pole) drawn one row lower when rip is 1.
func _flag_r53(x0: int, top: int, w: int, ew: int, rip: int, right: bool) -> void:
	var bx: int = x0 if right else x0 + ew
	var ex: int = x0 + w - ew if right else x0
	draw_rect(Rect2(bx, top, w - ew, 4), FLAG)
	draw_rect(Rect2(bx, top + 4, w - ew, 1), FLAG_LO)
	draw_rect(Rect2(ex, top + rip, ew, 4), FLAG)
	draw_rect(Rect2(ex, top + 4 + rip, ew, 1), FLAG_LO)
# R53 end
