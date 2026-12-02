class_name Brazier46
extends Node2D
## Run 46 lane R: a brazier on the shaft's footing: a big iron fire-bowl (as tall as he is with its flame) on a tripod, coals, a 3-drawing flame
## that flickers every 7 ticks (ember amber and a pale warm core: the Snow's belltower step, never the parry gold). The warmth is the drawing itself:
## no light pool (the lead, 01:50: a banded pool showed as a round disc on the dark wall). Whole pixels at 1 px = 1 px, its feet on the walk line
## (position = the footing point), z just in front of the wall. Hidden = out (its footing fell); `lit` false = cold coals (the entrance's dark).

const IRON_LO: Color = Color("15151f")
const IRON: Color = Color("2a2d3c")
const IRON_MID: Color = Color("3c4054")
const IRON_HI: Color = Color("5a5e74")
const COAL: Color = Color("3b221f")
const COAL_HI: Color = Color("5c3424")
const EMBER: Color = Color("8a4410")
const FLAME: Color = Color("e08a14")
const CORE: Color = Color("cf9d68")
const FLICKER_F: int = 7

var breaks: String = ""  ## the collapse that takes it away (its footing falls)
var lit: bool = true  ## the entrance puts them out in the dark and lights them one by one at the reveal
## Named as every light source names its light (LANE_RULES); it carries no light node (no disc) and is not in group light_sources.
var light_color: Color = FLAME
var light_energy: float = 0.0
var light_radius_px: int = 0
var _ignite_in: int = -1
var _t: int = 0


func _ready() -> void:
	z_index = -5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()


func set_lit(on: bool) -> void:
	lit = on
	_ignite_in = -1
	queue_redraw()


## Light it after `f` ticks (the reveal's sequence).
func ignite_in(f: int) -> void:
	_ignite_in = maxi(f, 0)


func _physics_process(_d: float) -> void:
	_t += 1
	if _ignite_in >= 0:
		_ignite_in -= 1
		if _ignite_in < 0:
			set_lit(true)
	if _t % FLICKER_F == 0 and lit:
		queue_redraw()


func _draw() -> void:
	# the tripod: two splayed outer legs and a straight middle one, feet on the walk line (y 0), a cross-ring at mid height
	for k: int in 22:
		var y: int = -1 - k
		draw_rect(Rect2(-16 + k / 4, y, 3, 1), IRON)
		draw_rect(Rect2(-16 + k / 4, y, 1, 1), IRON_HI)
		draw_rect(Rect2(13 - k / 4, y, 3, 1), IRON)
		draw_rect(Rect2(15 - k / 4, y, 1, 1), IRON_LO)
	draw_rect(Rect2(-1, -22, 3, 22), IRON_LO)
	draw_rect(Rect2(-12, -12, 25, 2), IRON)
	draw_rect(Rect2(-12, -12, 25, 1), IRON_MID)
	for fx: int in [-17, 13]:
		draw_rect(Rect2(fx, -2, 5, 2), IRON_LO)  # the feet
	# the bowl: a wide iron basin with a rolled lip, rivets and a darker belly
	var rows: Array[int] = [44, 44, 42, 40, 38, 34, 30, 24]
	for i: int in rows.size():
		var w: int = rows[i]
		var y2: int = -38 + i * 2
		draw_rect(Rect2(-w / 2, y2, w, 2), IRON if i > 1 else IRON_MID)
		draw_rect(Rect2(-w / 2, y2, 2, 2), IRON_HI if i > 1 else IRON_HI)
		draw_rect(Rect2(w / 2 - 2, y2, 2, 2), IRON_LO)
	draw_rect(Rect2(-22, -39, 44, 1), IRON_HI)  # the lit lip
	for k2: int in 7:
		draw_rect(Rect2(-18 + k2 * 6, -33, 2, 2), IRON_LO)  # rivets
		draw_rect(Rect2(-18 + k2 * 6, -33, 1, 1), IRON_HI)
	draw_rect(Rect2(-12, -24, 24, 2), IRON_LO)  # the belly's shadow
	# the coals heaped above the lip
	for k3: int in 40:
		var cx: int = -20 + k3
		var hh: int = 3 + int(2.0 * sin(float(k3) * 0.7)) + (2 if absi(cx) < 8 else 0)
		draw_rect(Rect2(cx, -39 - hh, 1, hh), COAL if (k3 % 3) != 0 else COAL_HI)
		if lit and k3 % 5 == 2:
			draw_rect(Rect2(cx, -40 - hh + 1, 1, 1), EMBER)
	if not lit:
		return  # cold coals: no flame
	# the flame: three tongues from the coals, tapered row by row (wide and hot at the root, narrow and dark at the tip), leaning with the draught
	var f: int = (_t / FLICKER_F) % 3
	var lean: float = [0.0, -3.0, 3.0][f]
	var tongues: Array[Vector3i] = [Vector3i(0, 30 + [0, -4, 3][f], 11), Vector3i(-11, 18 + [2, 0, -3][f], 6), Vector3i(10, 20 + [-3, 3, 0][f], 6)]
	for tg: Vector3i in tongues:
		var h: int = tg.y
		for r: int in h:
			var u: float = float(r) / float(h)
			var half: int = maxi(1, roundi(float(tg.z) * pow(1.0 - u, 0.75)))
			var cx2: int = tg.x + roundi(lean * u * u)
			var y3: int = -42 - r
			draw_rect(Rect2(cx2 - half, y3, half * 2, 1), EMBER)
			if half > 2 and u < 0.82:
				draw_rect(Rect2(cx2 - half + 1, y3, half * 2 - 2, 1), FLAME)
			if half > 4 and u < 0.5:
				draw_rect(Rect2(cx2 - half + 3, y3, maxi(half * 2 - 6, 1), 1), CORE)
	var sp: int = (_t / FLICKER_F) % 4
	draw_rect(Rect2(-6 + sp * 4, -76 - sp * 2, 1, 1), FLAME)  # sparks above the tips
	draw_rect(Rect2(5 - sp * 3, -70 - sp, 1, 1), EMBER)
