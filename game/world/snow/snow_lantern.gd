class_name SnowLantern
extends Node2D
## Run 37 W: the rest lantern (one per sub-area, at a break): standing at it refills his health once per visit and makes it the checkpoint.
## Nothing heals in a room otherwise (Run 24). The origin is the lantern's foot on the walk line. A cold lamp on a post, whole pixels; its LIGHT
## is lane A's (data `lights` kind "lantern", SnowLook), this draws the lamp itself.

const REACH_X: float = 26.0
const REACH_Y: float = 40.0
const LEAVE_PX: float = 320.0  ## farther than this: the next visit heals again
const GLOW_F: int = 45  ## ticks the lamp stays bright after it gave
const POST: Color = Color("2b2f4a")
const POST_HI: Color = Color("4a5280")
const LAMP: Color = Color("b8957e")  ## warm in the cold (belltower 12; never gold): lane A's light takes its host's colour
const LAMP_CORE: Color = Color("cf9d68")
const LAMP_DIM: Color = Color("a58983")
const CAGE: Color = Color("363e66")

@export var lantern_id: String = ""

var used: bool = false
var gave: int = 0  ## times it refilled him (tests)
var _glow: int = 0
var _room: SnowRoom = null


func _ready() -> void:
	add_to_group(&"snow_lantern")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom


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


func _draw() -> void:
	# R53 begin
	if has_meta(&"r53_swing_dx"):
		_draw_r53(int(get_meta(&"r53_swing_dx")))  # Run 53 lane A (F2 WORLD > R53 WORLD ANIM, R53Life): the struck cage swings on whole pixels
		return
	# R53 end
	draw_rect(Rect2(-1, -30, 2, 30), POST)
	draw_rect(Rect2(-1, -30, 1, 30), POST_HI)
	draw_rect(Rect2(-5, -34, 10, 1), CAGE)
	draw_rect(Rect2(-5, -35, 10, 1), POST_HI)
	draw_rect(Rect2(-4, -43, 8, 9), CAGE)  # the cage
	var bright: bool = _glow > 0 or not used
	draw_rect(Rect2(-3, -42, 6, 7), LAMP if bright else LAMP_DIM)
	draw_rect(Rect2(-1, -40, 2, 3), LAMP_CORE if bright else LAMP)
	draw_rect(Rect2(-5, -44, 10, 1), CAGE)


# R53 begin
## Run 53 lane A: the lamp drawn with its cage `sx` whole pixels off the post (R53Life sets the meta while a struck lantern swings; no meta = the drawing above).
func _draw_r53(sx: int) -> void:
	draw_rect(Rect2(-1, -30, 2, 30), POST)
	draw_rect(Rect2(-1, -30, 1, 30), POST_HI)
	draw_rect(Rect2(-5, -34, 10, 1), CAGE)
	draw_rect(Rect2(-5, -35, 10, 1), POST_HI)
	draw_rect(Rect2(-4 + sx, -43, 8, 9), CAGE)
	var bright: bool = _glow > 0 or not used
	draw_rect(Rect2(-3 + sx, -42, 6, 7), LAMP if bright else LAMP_DIM)
	draw_rect(Rect2(-1 + sx, -40, 2, 3), LAMP_CORE if bright else LAMP)
	draw_rect(Rect2(-5 + sx, -44, 10, 1), CAGE)
# R53 end
