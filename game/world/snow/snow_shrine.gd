class_name SnowShrine
extends Node2D
## Run 37 W: the hook shrine (S2, screen 3): where the grapple is given and taught (BEGIN reaches the Snow without it; docs/goal30/BEATS.md: show,
## try safely, use under pressure). SHOW: an altar with a hook ring hung over the gap beside it; the ring stays dark until he is within SHOW_PX,
## then it lights. TAKE: standing at the altar gives the grapple (Kit.unlock: the same moment the chain's other gifts play), the shrine is also
## the checkpoint. TRY: the data puts a pit with a floor and a way out one screen down beside it. USE: the gap over the Ichor ice (screen 5).
## The origin is the altar's foot on the walk line. Whole pixels, palette stand-in until lane A's kit.

const SHOW_PX: float = 300.0
const TAKE_X: float = 22.0
const STONE: Color = Color("363e66")
const STONE_HI: Color = Color("5f6a96")
const STONE_LO: Color = Color("232a48")
const GLYPH_ON: Color = Color("7fd8e8")
const GLYPH_OFF: Color = Color("2c545b")
const STEEL_TAIL: Color = Color("9aa4c8")
const RING_AT: Vector2 = Vector2(86.0, -78.0)  ## the hung ring, beside the altar toward the gap

@export var shrine_id: String = "shrine"

const ROPE_FROM: Vector2i = Vector2i(0, -34)  ## the stele's top: where the cord leaves
const SHOW_F: int = 50  ## ticks the ghost hook takes to fly the cord once (the "show": the hook's arc to the ring, no words)

var taken: bool = false
var ring: SnowHook = null
var show_f: int = -1  ## -1 not yet shown, 0..SHOW_F flying, SHOW_F+ shown (tests)
var _room: SnowRoom = null
var _lit: bool = false
var _rope: Array[Vector2i] = []


func _ready() -> void:
	add_to_group(&"snow_shrine")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom
	_rope = _line(ROPE_FROM, Vector2i(int(RING_AT.x) - 6, int(RING_AT.y) + 5))
	ring = SnowHook.new()
	ring.name = "ShrineRing"
	ring.position = RING_AT
	ring.lit = false
	add_child(ring)
	taken = Kit.has(&"grapple")


## Run 45 W (GG 22 Nov: "I haven't unlocked the grapple yet"; his screenshot shows him past the altar, the ring lit, no hook): where standing gives the hook. OFF = Run 44: within TAKE_X of the
## altar. ON (F2 WORLD > R45 POWER TEACH): any step on the ledge from just behind the altar to the gap's lip (AHEAD_PX), so the only way on crosses it; `d` = hero minus altar foot.
const AHEAD_PX: float = 150.0  ## the plateau's lip: trail chunk 12's floor ends 150 px past the altar (x 80 -> 230)


static func in_take_zone(d: Vector2, on_floor: bool) -> bool:
	if not on_floor or absf(d.y) > 40.0:
		return false
	if not PowerTeach.on():
		return absf(d.x) <= TAKE_X
	return d.x >= -TAKE_X and d.x <= AHEAD_PX


func _physics_process(_d: float) -> void:
	if _room == null or _room.hero == null:
		return
	var h: Hero = _room.hero
	var d: Vector2 = h.global_position - global_position
	var near: bool = d.length() <= SHOW_PX
	if near != _lit:
		_lit = near
		ring.lit = near or taken
		if near and show_f < 0:
			show_f = 0  # the first time he is near: the ghost hook flies from the stele to the ring along its cord, once
		queue_redraw()
	if show_f >= 0 and show_f < SHOW_F + 6:
		show_f += 1
		queue_redraw()
	if not taken and in_take_zone(d, h.is_on_floor()):
		taken = true
		ring.lit = true
		Kit.unlock(&"grapple", global_position + Vector2(0.0, -30.0))
		# R54 begin
		if R54Scope.fixes() and Chain.gates():  # Run 54 Q (C1, M's finding): the chain's step too, as SnowJump does for a beat past the shrine: else Grapple.enabled() asks Chain.owns(&"grapple") = false and E does nothing in the whole Snow (quiet: Kit.unlock above already played the moment)
			Chain.grant(&"grapple")
		# R54 end
		_room.set_checkpoint(global_position, "shrine:" + shrine_id)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-14, -16, 28, 16), STONE)  # the altar block
	draw_rect(Rect2(-14, -16, 28, 2), STONE_HI)
	draw_rect(Rect2(-14, -2, 28, 2), STONE_LO)
	draw_rect(Rect2(-9, -34, 18, 18), STONE)  # the stele above it
	draw_rect(Rect2(-9, -34, 18, 2), STONE_HI)
	draw_rect(Rect2(-9, -34, 2, 18), STONE_HI)
	var rc: Color = GLYPH_ON if (_lit or taken) else GLYPH_OFF
	for q: Vector2i in _rope:  # the cord from the stele to the ring: one pixel wide, unbroken, steel; cold cyan once lit
		draw_rect(Rect2(Vector2(q), Vector2.ONE), rc if (_lit or taken) else STONE_HI)
	if show_f >= 0 and show_f < SHOW_F and not _rope.is_empty():  # the ghost hook: a 3 px head and a 2 px tail riding the cord to the ring
		var k: int = mini(_rope.size() - 1, int(float(show_f) / float(SHOW_F) * float(_rope.size())))
		var hd: Vector2i = _rope[k]
		draw_rect(Rect2(Vector2(hd) - Vector2(1, 1), Vector2(3, 3)), GLYPH_ON)
		if k > 3:
			draw_rect(Rect2(Vector2(_rope[k - 3]), Vector2(2, 2)), STEEL_TAIL)
	var c: Color = GLYPH_ON if (_lit or taken) else GLYPH_OFF
	draw_rect(Rect2(-1, -30, 2, 10), c)  # the hook glyph: a stem and a curve
	draw_rect(Rect2(-1, -22, 6, 2), c)
	draw_rect(Rect2(3, -26, 2, 6), c)


## The pixels of a straight 1 px line (Bresenham): the cord.
static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var x: int = a.x
	var y: int = a.y
	while true:
		out.append(Vector2i(x, y))
		if x == b.x and y == b.y:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return out
