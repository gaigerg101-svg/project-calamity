class_name MovingPlatform
extends AnimatableBody2D
## Ping-pong platform that moves by whole pixels each physics tick, so the
## hero it carries stays on integer positions (kickoff 5.1).

@export var travel_px: Vector2i = Vector2i(96, 0)
@export var step_px: int = 1  ## pixels per tick
@export var wait_f: int = 30  ## pause at each end
@export var size_px: Vector2i = Vector2i(48, 8)
@export var color: Color = Color(0.55, 0.47, 0.36)
## Lift mode: wait at the start until a hero stands on top, then do one round trip.
@export var wait_for_rider: bool = false

var _origin: Vector2i = Vector2i.ZERO
var _t: int = 0  ## pixels travelled along the path
var _dir: int = 1
var _wait: int = 0


func _ready() -> void:
	sync_to_physics = true
	collision_layer = Actor.L_WORLD
	collision_mask = 0
	_origin = Vector2i(position.round())
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(size_px)
	shape.shape = rect
	shape.position = Vector2(size_px) * 0.5
	add_child(shape)
	add_to_group(&"moving_platform")
	queue_redraw()


func _physics_process(_delta: float) -> void:
	var length: int = maxi(absi(travel_px.x), absi(travel_px.y))
	if length == 0:
		return
	if _wait > 0:
		_wait -= 1
		return
	if wait_for_rider and _t == 0 and _dir == 1 and not _has_rider():
		return
	_t += _dir * step_px
	if _t >= length or _t <= 0:
		_t = clampi(_t, 0, length)
		_dir = -_dir
		_wait = wait_f
	var k: Vector2 = Vector2(travel_px) * (float(_t) / float(length))
	position = Vector2(_origin) + k.round()


func _has_rider() -> bool:
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(size_px.x, 4)
	q.shape = r
	q.transform = Transform2D(0.0, global_position + Vector2(size_px.x * 0.5, -2.0))
	q.collision_mask = Actor.L_HERO
	return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(size_px)), color.darkened(0.55))
	draw_rect(Rect2(Vector2(1, 1), Vector2(size_px) - Vector2(2, 2)), color)
	draw_rect(Rect2(Vector2(1, 1), Vector2(size_px.x - 2, 1)), color.lightened(0.25))
