class_name SnowCrumble
extends Node2D
## Run 37 W: a crumbling ledge (S3, the Frozen Falls). Standing on it starts a SHAKE of `r37w.crumble_shake_f` ticks (20: a person sees it, whole-pixel
## shake of the drawing, the collision stays put), then it drops away for `r37w.crumble_gone_f` ticks and comes back. `warn` 0..1 over the shake
## (lane A's group `crumble_ledge`). Origin = the ledge's top-left; the ledge is a one-way plank `size.x` wide, 8 px thick. F2 R37 SNOW HAZARDS OFF = a plain ledge.

const ICE: Color = Color("507a76")
const ICE_HI: Color = Color("7fa3a0")
const ICE_LO: Color = Color("2c545b")

var size: Vector2 = Vector2(64.0, 8.0)
var warn: float = 0.0
var state: int = 0  ## 0 whole, 1 shaking, 2 gone
var gone_n: int = 0  ## times it fell (tests)
var _f: int = 0
var _body: StaticBody2D = null
var _cs: CollisionShape2D = null
var _room: SnowRoom = null
var _off: int = 0


static func make(it: Dictionary) -> SnowCrumble:
	var c: SnowCrumble = SnowCrumble.new()
	c.size = Vector2(float(it.get("w", 64.0)), 8.0)
	return c


func _ready() -> void:
	add_to_group(&"crumble_ledge")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p: Node = get_parent()
	while p != null and not (p is SnowRoom):
		p = p.get_parent()
	_room = p as SnowRoom
	_body = StaticBody2D.new()
	_body.collision_layer = Actor.L_ONEWAY
	_body.add_to_group(&"oneway")
	_cs = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = size
	_cs.shape = shape
	_cs.one_way_collision = true
	_cs.position = size * 0.5
	_body.add_child(_cs)
	add_child(_body)


func _physics_process(_d: float) -> void:
	if _room == null or _room.hero == null:
		return
	var shake_f: int = SnowRoom.num_i("crumble_shake_f", 20)
	var gone_f: int = SnowRoom.num_i("crumble_gone_f", 150)
	if not SnowRoom.hazards_on():
		return
	match state:
		0:
			if _hero_on():
				state = 1
				_f = 0
		1:
			_f += 1
			warn = clampf(float(_f) / float(shake_f), 0.0, 1.0)
			var o: int = 1 if (_f >> 1) % 2 == 0 else -1
			if o != _off:
				_off = o
				queue_redraw()
			if _f >= shake_f:
				state = 2
				_f = 0
				gone_n += 1
				_cs.set_deferred(&"disabled", true)
				visible = false
		_:
			_f += 1
			if _f >= gone_f and not _hero_inside():
				state = 0
				warn = 0.0
				_off = 0
				_cs.set_deferred(&"disabled", false)
				visible = true
				queue_redraw()


func _hero_on() -> bool:
	var hp: Vector2 = _room.hero.global_position - global_position
	return _room.hero.is_on_floor() and hp.x >= -4.0 and hp.x <= size.x + 4.0 and hp.y >= -4.0 and hp.y <= 3.0


func _hero_inside() -> bool:
	var hp: Vector2 = _room.hero.global_position - global_position
	return hp.x >= -6.0 and hp.x <= size.x + 6.0 and hp.y >= -30.0 and hp.y <= 12.0


func _col_h(x: int) -> int:
	return int(hash(Vector2i(roundi(global_position.x) + x, 7)) & 0xff) % 8


## Run 41 A (the lead: the plates read as flat teal bars like a UI bar; the crumbles are the same bar): the same colours, a broken front edge: the lit rim chips, both ends are chamfered in steps,
## the underside is ragged with a few 2 px shards, and a 3 px darker lip. The collision rect is unchanged (8 px).
func _draw() -> void:
	var w: int = int(size.x)
	for x: int in w:
		var h: int = _col_h(x)
		var e: int = mini(x, w - 1 - x)
		var dip: int = 1 if (h == 0 and x % 3 != 0) else 0
		var bottom: int = 8 - (1 if h < 2 else 0) - maxi(0, 3 - e)
		draw_rect(Rect2(_off + x, dip, 1, bottom - dip), ICE)
		if h != 1 or x % 2 == 0:
			draw_rect(Rect2(_off + x, dip, 1, 1), ICE_HI)
		if h > 3:
			draw_rect(Rect2(_off + x, dip + 1, 1, 1), ICE_HI)
		draw_rect(Rect2(_off + x, bottom - 2, 1, 2), ICE_LO)
		if h == 7 and e > 3:
			draw_rect(Rect2(_off + x, bottom, 1, 2), ICE_LO)
	for x: int in range(10, w - 6, 18):  # cracks that tell it will not hold
		draw_rect(Rect2(_off + x, 2, 1, 4), ICE_LO)
