class_name SnowThinIce
extends Node2D
## Run 37 W: thin ice over Ichor (S5). A plate he can stand on: an amber glow under it grows while he stands (`warn` 0..1 over
## `r37w.thin_ice_crack_f` = 40 ticks of standing; stepping off cools it at 2 a tick), then it cracks and drops away for `r37w.thin_ice_gone_f` ticks:
## a one-screen drop to the lower path, never a pit death. Origin = the plate's top-left. Group `thin_ice` (lane A reads `warn` and `rect`).
## F2 R37 SNOW HAZARDS OFF = a plain plate.

const ICE: Color = Color("3b666a")
const ICE_HI: Color = Color("7fa3a0")
const ICE_LO: Color = Color("2c545b")
const AMBER_DIM: Color = Color("8a4410")
const AMBER_HOT: Color = Color("e08a14")

var size: Vector2 = Vector2(96.0, 10.0)
var warn: float = 0.0
var rect: Rect2 = Rect2()  ## world rect (set at _ready)
var state: int = 0  ## 0 whole, 1 broken
var breaks: int = 0  ## tests
var _stand: int = 0
var _f: int = 0
var _cs: CollisionShape2D = null
var _room: SnowRoom = null


static func make(it: Dictionary) -> SnowThinIce:
	var c: SnowThinIce = SnowThinIce.new()
	c.size = Vector2(float(it.get("w", 96.0)), 10.0)
	return c


func _ready() -> void:
	add_to_group(&"thin_ice")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect = Rect2(global_position, size)
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY  # a plate he can jump up through from the stair below and stand on from above
	body.add_to_group(&"oneway")
	_cs = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = size
	_cs.shape = shape
	_cs.one_way_collision = true
	_cs.position = size * 0.5
	body.add_child(_cs)
	add_child(body)


func _physics_process(_d: float) -> void:
	if _room == null or _room.hero == null or not SnowRoom.hazards_on():
		return
	var crack_f: int = SnowRoom.num_i("thin_ice_crack_f", 40)
	if state == 1:
		_f += 1
		if _f >= SnowRoom.num_i("thin_ice_gone_f", 240) and not _hero_near():
			state = 0
			_stand = 0
			warn = 0.0
			_cs.set_deferred(&"disabled", false)
			visible = true
			queue_redraw()
		return
	var hp: Vector2 = _room.hero.global_position - global_position
	var on: bool = _room.hero.is_on_floor() and hp.x >= -4.0 and hp.x <= size.x + 4.0 and hp.y >= -4.0 and hp.y <= 3.0
	var was: float = warn
	_stand = _stand + 1 if on else maxi(0, _stand - 2)
	warn = clampf(float(_stand) / float(crack_f), 0.0, 1.0)
	if _stand >= crack_f:
		state = 1
		_f = 0
		breaks += 1
		_cs.set_deferred(&"disabled", true)
		visible = false
	elif absf(warn - was) > 0.001 and int(warn * 8.0) != int(was * 8.0):
		queue_redraw()


func _hero_near() -> bool:
	var hp: Vector2 = _room.hero.global_position - global_position
	return hp.x >= -10.0 and hp.x <= size.x + 10.0 and hp.y >= -40.0 and hp.y <= 20.0


func _col_h(x: int) -> int:
	return int(hash(Vector2i(roundi(global_position.x) + x, 3)) & 0xff) % 8


## Run 41 A (the lead, Run 40 walk: "the plates read as flat teal bars with a 1 px top line, the same shape as a UI bar"): the same colours, a broken front edge: the lit rim chips (a column dips 1 px, a
## glint skips a pixel), both ends are chamfered in steps, the underside is ragged (columns 1 px short, a few 2 px shards) and ends in a 3 px darker lip. The collision rect is unchanged (10 px).
func _draw() -> void:
	var w: int = int(size.x)
	var glow: int = int(round(warn * 3.0))
	if glow > 0:  # Ichor under the ice: a dim amber bar that grows, a hot core late
		draw_rect(Rect2(0, 10, w, glow), AMBER_DIM)
		if warn > 0.6:
			draw_rect(Rect2(4, 10, w - 8, 1), AMBER_HOT)
	for x: int in w:
		var h: int = _col_h(x)
		var e: int = mini(x, w - 1 - x)
		var dip: int = 1 if (h == 0 and x % 3 != 0) else 0
		var bottom: int = 10 - (1 if h < 2 else 0) - maxi(0, 3 - e)
		draw_rect(Rect2(x, dip, 1, bottom - dip), ICE)
		if h != 1 or x % 2 == 0:
			draw_rect(Rect2(x, dip, 1, 1), ICE_HI)
		if h > 3:
			draw_rect(Rect2(x, dip + 1, 1, 1), ICE_HI)
		draw_rect(Rect2(x, bottom - 3, 1, 3), ICE_LO)
		if h == 7 and e > 3:  # a shard hanging under the plate
			draw_rect(Rect2(x, bottom, 1, 2), ICE_LO)
	if warn > 0.3:  # the cracks
		for x: int in range(8, w - 6, 16):
			draw_rect(Rect2(x, 2, 1, 6), ICE_LO)
