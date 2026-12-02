class_name CrackedWall
extends StaticBody2D
## A cracked wall (night doc 9.1.1, lab prop): SOLID like any tile until a Rampart dash rams it, then it breaks
## into a pixelfx debris burst and its collision is gone. Origin = bottom centre (feet on the floor), like an actor.
## It builds itself again once it has been broken for RESPAWN_F ticks and the hero is on the west side of it
## (never on top of someone, never behind them). Stand-in art is drawn in code at native size from master-palette
## colours (stone + faint gold cracks, NOT emissive: the Ichor glow stays for real Ichor).
## Hero.rampart finds it by group "cracked_walls" and calls ram_rect() / break_wall(dir).

const DEBRIS_FX: StringName = &"relic_wall_debris"
const RESPAWN_F: int = 240
const STONE: Array[Color] = [Color("766c98"), Color("4a4166"), Color("2e2742")]  ## light, mid, dark
const INK: Color = Color("0b0912")
const CRACK: Color = Color("e08a14")  ## ichor_2 (lower steps only: cloth and stone never glow)

@export var size_px: Vector2i = Vector2i(32, 96)

var is_broken: bool = false
var broken_f: int = 0
var times_broken: int = 0

var _shape: CollisionShape2D = CollisionShape2D.new()


func _ready() -> void:
	add_to_group(&"cracked_walls")
	collision_layer = Actor.L_WORLD
	collision_mask = 0
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = Vector2(size_px)
	_shape.shape = rs
	_shape.position = Vector2(0.0, -float(size_px.y) * 0.5)
	add_child(_shape)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func ram_rect() -> Rect2:
	return Rect2(global_position + Vector2(-float(size_px.x) * 0.5, -float(size_px.y)), Vector2(size_px))


## A Rampart dash rammed it. `dir` is the dash direction (+1 right, -1 left).
func break_wall(dir: int) -> void:
	if is_broken:
		return
	is_broken = true
	broken_f = 0
	times_broken += 1
	_shape.disabled = true  # at once (not deferred): the ram moves on through the gap in this very tick
	visible = false
	if FxSpawner.has_fx(DEBRIS_FX):
		FxSpawner.spawn_in(get_tree(), DEBRIS_FX, global_position + Vector2(0.0, -float(size_px.y) * 0.5), dir, 0.0)
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("event", &"wall_broken", {"x": global_position.x, "dir": dir})


func restore() -> void:
	if not is_broken:
		return
	is_broken = false
	_shape.disabled = false
	visible = true


func _physics_process(_delta: float) -> void:
	if not is_broken:
		return
	broken_f += 1
	if broken_f < RESPAWN_F:
		return
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	if h != null and h.global_position.x < global_position.x - float(size_px.x):
		restore()


func _draw() -> void:
	var w: int = size_px.x
	var h: int = size_px.y
	var x0: int = -w / 2
	var y0: int = -h
	draw_rect(Rect2(x0, y0, w, h), INK)
	draw_rect(Rect2(x0 + 1, y0 + 1, w - 2, h - 2), STONE[1])
	# bricks: rows 12 px tall, joints in the dark tone, every other row shifted
	var row: int = 0
	var y: int = y0 + 1
	while y < y0 + h - 1:
		var bh: int = mini(12, y0 + h - 1 - y)
		draw_rect(Rect2(x0 + 1, y, w - 2, 1), STONE[0])
		draw_rect(Rect2(x0 + 1, y + bh - 1, w - 2, 1), STONE[2])
		var off: int = 8 if row % 2 == 0 else 0
		var x: int = x0 + 1 + off
		while x < x0 + w - 1:
			draw_rect(Rect2(x, y + 1, 1, bh - 2), STONE[2])
			x += 16
		y += bh
		row += 1
	# the crack: a jagged line down the middle, gold in the lower steps of Ichor
	var cx: int = 0
	for cy: int in range(y0 + 2, y0 + h - 2):
		cx += 1 if (cy / 5) % 2 == 0 else -1
		cx = clampi(cx, -5, 5)
		draw_rect(Rect2(cx, cy, 1, 1), INK)
		draw_rect(Rect2(cx + 1, cy, 1, 1), CRACK if cy % 7 < 3 else STONE[2])
