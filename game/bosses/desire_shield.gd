class_name DesireShield
extends Node2D
## Run 14 (GG, 11 Nov, twice: "why is it just a bubble?", "PLEASE REMOVE GLOWING BUBBLE"): THERE IS NO BUBBLE. She is always seen as her own animated
## sprite. The shield is the same mechanic (blows clink until parries break it), shown only as: a thin ivory arc, a few ticks long, on the side the blow
## came from; the cracks, hanging in the air in front of her after each parry; and a thin gold arc from a gold tell to its strike (gold means parry).
## Nothing here glows: neither this node nor the old bubble sprite is in the glow buffer. The bubble sprite stays as a hidden node (sheet bookkeeping).
## Before Run 14: Desire's phase-1 shield (Run 03 B2): the pixelfx holy/divine-shield bubble (world_desire_shield, gold and ivory, a loop) round her, and
## the CRACKS: drawn stages 1..3, jagged ivory lines with a dark-gold shadow, drawn in whole pixels from the palette (no scale, no
## rotation). A hit on the shield "clinks": the bubble flashes white-hot for a few frames. Breaking it plays a sunburst at her chest and the
## bubble is gone; coming back, it pops in with a two-frame white flash. The node sits at her feet; the bubble's centre is CENTRE.

const SHEET: StringName = &"world_desire_shield"
const CENTRE: Vector2 = Vector2(0.0, -38.0)
const RADIUS: int = 36
const SPRITE_OFFSET: Vector2 = Vector2(0.0, -16.0)  ## the effect's sphere centre is 22 px above its origin
const IVORY: Color = Color("f8f2e0")
const GOLD_HI: Color = Color("fff08a")
const GOLD_DARK: Color = Color("8a4410")
const NIGHT: Color = Color("1a1526")
## Three cracks, each a jagged path from the rim inwards (x, y from the bubble's centre). Stage k draws cracks 0..k-1.
const CRACKS: Array[Array] = [
	[Vector2i(-33, -12), Vector2i(-25, -8), Vector2i(-21, 0), Vector2i(-12, 3), Vector2i(-9, 11)],
	[Vector2i(34, -4), Vector2i(26, -1), Vector2i(23, 8), Vector2i(14, 12), Vector2i(10, 22)],
	[Vector2i(4, -35), Vector2i(-2, -27), Vector2i(7, -19), Vector2i(0, -10), Vector2i(-8, -3), Vector2i(-6, 6)],
]

var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
var up: bool = false
var cracks: int = 0
var _flash_f: int = 0
var _pop_f: int = 0
var _t: int = 0
var _px: Array[Array] = []  ## per crack: the pixels of its path (computed once)


func _init() -> void:
	name = "Shield"


var rest_modulate: Color = Color(1.5, 1.4, 1.1, 1.0)  ## Run 13 A: the bubble's tint at rest (the finale keeps the ivory bubble neutral)
var gold_on: bool = false  ## Run 14: a gold blow is coming (a thin gold arc shows on his side)
var sheet: StringName = SHEET  ## Run 13 A: the finale shows the ivory bubble at rest and this gold one only while a gold blow is coming (use_sheet)


## Run 13 A: switch the bubble's sheet, keeping its frame.
func use_sheet(id: StringName) -> void:
	gold_on = id == SHEET  # the finale asks for the gold sheet only from a gold tell to its strike
	queue_redraw()
	if id == sheet or not FxSpawner.has_fx(id):
		return
	sheet = id
	_apply()
	var fr: int = sprite.frame
	var anim: StringName = FxSpawner.configure(sprite, id, 1, 0.0)
	if anim != &"":
		sprite.play(anim)
		sprite.frame = fr


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.name = "Bubble"
	sprite.show_behind_parent = true  # the cracks (this node's own drawing) are drawn over the bubble
	sprite.visible = false  # Run 14: no bubble, ever
	var anim: StringName = FxSpawner.configure(sprite, sheet, 1, 0.0)
	sprite.position = SPRITE_OFFSET
	add_child(sprite)
	if anim != &"":
		sprite.play(anim)
	for path: Array in CRACKS:
		var pts: Array[Vector2i] = []
		for i: int in path.size() - 1:
			pts.append_array(_line(path[i] as Vector2i, path[i + 1] as Vector2i))
		_px.append(pts)
	z_index = 1
	_apply()


func tick() -> void:
	_t += 1
	if _flash_f > 0:
		_flash_f -= 1
	if _pop_f > 0:
		_pop_f -= 1
	if _flash_f == 0 or _pop_f == 0 or _t % 6 == 0:
		_apply()
	if up and (_t % 4 == 0 or _flash_f > 0 or _pop_f > 0):
		queue_redraw()


func set_up(on: bool, pop: bool = false) -> void:
	up = on
	if on:
		cracks = 0
		if pop:
			_pop_f = 2
	_apply()
	queue_redraw()


func set_cracks(n: int) -> void:
	cracks = clampi(n, 0, CRACKS.size())
	queue_redraw()


## A blow struck the bubble: it flares white-hot for `frames` ticks.
func clink(frames: int = 4) -> void:
	_flash_f = frames
	_apply()


func is_flashing() -> bool:
	return _flash_f > 0 or _pop_f > 0


func _apply() -> void:
	visible = up
	sprite.visible = false
	queue_redraw()
	if _flash_f > 0 or _pop_f > 0:
		sprite.self_modulate = Color(3.2, 3.0, 2.4, 1.0)
	else:
		sprite.self_modulate = rest_modulate


## The side he is on (+1 right, -1 left), from her facing.
func _side() -> int:
	var f: Variant = get_parent().get(&"facing") if get_parent() != null else null
	return -1 if f != null and int(f) < 0 else 1


## A thin arc of the shield on his side: `half_deg` each way, every `step`-th pixel.
func _arc(col: Color, half_deg: int, step: int) -> void:
	var side: int = _side()
	var i: int = 0
	for deg: int in range(-half_deg, half_deg + 1, 2):
		i += 1
		if i % step != 0:
			continue
		var a: float = deg_to_rad(float(deg))
		var at: Vector2 = CENTRE + Vector2(cos(a) * float(RADIUS) * float(side), sin(a) * float(RADIUS))
		draw_rect(Rect2(at.round(), Vector2.ONE), col)


func _draw() -> void:
	if not up:
		return
	if _flash_f > 0 or _pop_f > 0:
		_arc(GOLD_HI if gold_on else IVORY, 56, 1)  # a blow lands on it: the arc shows for those few ticks
	elif gold_on:
		_arc(GOLD_HI, 44, 2)  # a gold blow is coming: parry it
	if cracks <= 0:
		return
	var glint: bool = false
	for k: int in mini(cracks, _px.size()):
		for p: Vector2i in _px[k]:  # a dark outline round the crack (it must read against the gold lattice)
			var at: Vector2i = Vector2i(CENTRE) + p
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1)]:
				draw_rect(Rect2(Vector2(at + o), Vector2.ONE), NIGHT)
		for p2: Vector2i in _px[k]:
			var at2: Vector2i = Vector2i(CENTRE) + p2
			draw_rect(Rect2(Vector2(at2), Vector2.ONE), GOLD_HI if glint and (p2.x + p2.y) % 5 == 0 else IVORY)


## The pixels of a line a -> b (Bresenham).
static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x: int = a.x
	var y: int = a.y
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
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
