class_name Ring46
extends SnowChainRing
## Run 46 lane R: the shaft's grapple rings. The Snow's chain ring (one look for every anchor: steel, a cold blue and a dim amber stud; never crimson, never gold), plus:
##   frost in  (`frost_f` ticks, 20-30): ring and chain appear pixel by pixel by a 4x4 ordered-dither threshold (no alpha); hookable from the last tick;
##   crack out (`crack_f` ticks, >= 20): still hookable, the studs flicker dark, the pixels go by the same threshold in reverse; then hidden and out of the hook's group;
##   a chain that hangs toward `pivot` at an angle (the swing), drawn as a whole-pixel line. Nothing scaled, nothing rotated.

const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const CRACK: Color = Color("1c1f33")

var ring_id: String = ""
var pivot: Vector2 = Vector2.INF  ## the world point the chain hangs from; INF = straight up to top_y
var state: StringName = &"live"  ## hidden | frost | live | crack
var frost_f: int = 24
var crack_f: int = 20
var _sf: int = 0


func _ready() -> void:
	super._ready()
	if state == &"hidden":
		_hide()


## Appear: `f` ticks of dither, hookable at the end.
func frost_in(f: int) -> void:
	if state == &"live" or state == &"frost":
		return
	frost_f = maxi(f, 1)
	state = &"frost"
	_sf = 0
	visible = true
	queue_redraw()


## Go: `f` ticks of warning (still hookable), then gone.
func crack_out(f: int) -> void:
	if state == &"hidden" or state == &"crack":
		return
	crack_f = maxi(f, 20)
	if state == &"frost":
		_join()
	state = &"crack"
	_sf = 0
	queue_redraw()


func live() -> bool:
	return state == &"live" or state == &"crack"


func set_instant(on: bool) -> void:
	if on:
		state = &"live"
		visible = true
		_join()
	else:
		_hide()
	queue_redraw()


func _hide() -> void:
	state = &"hidden"
	visible = false
	if is_in_group(&"grapple_ring"):
		remove_from_group(&"grapple_ring")


func _join() -> void:
	if not is_in_group(&"grapple_ring"):
		add_to_group(&"grapple_ring")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == &"frost":
		_sf += 1
		if _sf >= frost_f:
			state = &"live"
			_join()
		queue_redraw()
	elif state == &"crack":
		_sf += 1
		if _sf >= crack_f:
			_hide()
		queue_redraw()
	elif pivot != Vector2.INF:
		queue_redraw()


## 0..16: how many of the 16 dither cells show.
func _level() -> int:
	if state == &"frost":
		return clampi(roundi(16.0 * float(_sf + 1) / float(frost_f)), 1, 16)
	if state == &"crack":
		return clampi(16 - roundi(16.0 * float(_sf) / float(crack_f)), 0, 16)
	return 16


func _shown(p: Vector2i, lv: int) -> bool:
	return lv >= 16 or BAYER[(p.x & 3) + (p.y & 3) * 4] < lv


func _draw() -> void:
	if state == &"hidden":
		return
	var lv: int = _level()
	var top: Vector2i = Vector2i(0, int(top_y - global_position.y))
	if pivot != Vector2.INF:
		top = Vector2i((pivot - global_position).round())
	var from: Vector2i = Vector2i(0, -RADIUS - 1)
	var pts: Array[Vector2i] = _line(from, top)
	for i: int in pts.size():
		var p: Vector2i = pts[i]
		if not _shown(p, lv):
			continue
		var link: bool = (i / 3) % 2 == 0
		draw_rect(Rect2(Vector2(p.x - 1, p.y), Vector2(2 if link else 1, 1)), LINK_A if link else LINK_B)
		if link:
			draw_rect(Rect2(Vector2(p.x - 1, p.y), Vector2.ONE), LINK_HI)
	for p2: Vector2i in _px:
		if not _shown(p2, lv):
			continue
		var lit: float = -0.6 * float(p2.x) - 0.8 * float(p2.y)
		draw_rect(Rect2(Vector2(p2), Vector2.ONE), STEEL_HI if lit > 2.0 else (STEEL_MID if lit > -2.5 else STEEL_LO))
	var stud: Color = STUD_A if (_t / PULSE_F) % 2 == 0 else STUD_B
	if state == &"crack":
		stud = CRACK if (_sf / 3) % 2 == 0 else STUD_B  # the warning: the studs flicker dark, 3 ticks a step
	for p3: Vector2i in [Vector2i(0, -RADIUS), Vector2i(0, RADIUS), Vector2i(-RADIUS, 0), Vector2i(RADIUS, 0)]:
		if _shown(p3, lv):
			draw_rect(Rect2(Vector2(p3), Vector2.ONE), stud)
	if lv >= 8:
		draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 2)), STUD_B)


## The whole pixels of a line from a to b (Bresenham), a first.
static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var p: Vector2i = a
	for _i: int in 4096:
		out.append(p)
		if p == b:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
	return out
