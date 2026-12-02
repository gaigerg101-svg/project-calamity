class_name SnowHook
extends Node2D
## Run 37 W: a hook ring set in a cairn's top (group "grapple_ring", the same latch the Leviathan Line already reads: `anchor_radius`). Not
## GrappleRing: that draws four Ichor-gold studs and gold means parry only, so the Snow's ring is steel with cold cyan studs. In a whiteout gust
## only the near ring shows (an invisible ring is not a hook target: Grapple._fly skips it), so the way is ring to ring.

const RADIUS: int = 6
const STEEL_HI: Color = Color("9aa4c8")
const STEEL_MID: Color = Color("5f6a96")
const STEEL_LO: Color = Color("363e66")
const STUD_A: Color = Color("7fd8e8")
const STUD_B: Color = Color("3f8fa8")
const STUD_DARK: Color = Color("2c545b")
const PULSE_F: int = 30

@export var anchor_radius: float = 8.0

var lit: bool = true  ## the hook shrine's "show": its ring is dark until he comes near (SnowShrine)
var _t: int = 0
var _px: Array[Vector2i] = []
var _room: SnowRoom = null
var _was_lit: bool = true


func _ready() -> void:
	add_to_group(&"grapple_ring")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_px = GrappleRing._circle(RADIUS)
	global_position = global_position.round()
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom


# R61B begin
const R61B_LIT_PATH: String = "res://art/ui/r61/hook_ring_lit.png"
const R61B_DIM_PATH: String = "res://art/ui/r61/hook_ring_dim.png"


static var _r61b_px: Dictionary = {}  ## lit (bool) -> Array of [Vector2i, Color]: D's picture as drawn pixels (a texture drawn here came out as a
## white square: the Snow's play-layer material ignores a texture; drawn rects take the same path as today's ring)


static func _r61b_pixels(lit_: bool) -> Array:
	if _r61b_px.has(lit_):
		return _r61b_px[lit_] as Array
	var out: Array = []
	var p: String = R61B_LIT_PATH if lit_ else R61B_DIM_PATH
	if ResourceLoader.exists(p):
		var img: Image = (load(p) as Texture2D).get_image()
		if img != null:
			img.decompress()
			for y: int in img.get_height():
				for x: int in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.5:
						out.append([Vector2i(x - img.get_width() / 2, y - img.get_height() / 2), Color(c.r, c.g, c.b, 1.0)])
	_r61b_px[lit_] = out
	return out  # empty (no picture): today's drawn ring
# R61B end


func _physics_process(_d: float) -> void:
	_t += 1
	if _room != null and _room.hero != null:
		var far: bool = global_position.distance_to(_room.hero.global_position) > SnowRoom.RING_SHOW_PX
		visible = not (_room.gust >= SnowRoom.WHITEOUT_AT and far)
	if _t % PULSE_F == 0 or lit != _was_lit:
		_was_lit = lit
		queue_redraw()


func _draw() -> void:
	# R61B begin
	if R61Scope.feel():  # GG 13:36 ("the ring should be bigger"): D's 25 px ring (opal rim, dark outline, steel band, cyan studs; never gold), native size, centred
		var big: Array = _r61b_pixels(lit)
		if not big.is_empty():
			for e: Array in big:
				draw_rect(Rect2(Vector2(e[0] as Vector2i), Vector2.ONE), e[1] as Color)
			return
	# R61B end
	for p: Vector2i in _px:
		var shade: float = -0.6 * float(p.x) - 0.8 * float(p.y)  # light from the top left
		draw_rect(Rect2(Vector2(p), Vector2.ONE), STEEL_HI if shade > 2.0 else (STEEL_MID if shade > -2.5 else STEEL_LO))
	var stud: Color = (STUD_A if (_t / PULSE_F) % 2 == 0 else STUD_B) if lit else STUD_DARK
	for p: Vector2i in [Vector2i(0, -RADIUS), Vector2i(0, RADIUS), Vector2i(-RADIUS, 0), Vector2i(RADIUS, 0)]:
		draw_rect(Rect2(Vector2(p), Vector2.ONE), stud)
	draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 2)), stud)  # the anchor point itself
