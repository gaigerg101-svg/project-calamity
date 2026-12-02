class_name R60Chevron
extends Node2D
## Run 60 O (STORY > R60 OPENING; the baseline's blind readers, 01:37: "which of the tiny figures is ME?"): a small opal chevron over the
## hero's head for the first 3 s of each story scene he controls (the home, the town, the yard) and at the spar's start. Opal (the eye's
## cycle: silver-white, cyan, violet, rose; never gold), whole pixels, alpha 0 or 255, a 1 px bob; it hides itself when its time is up.
## Use: R60Chevron.show_over(hero) (one per hero: a second call restarts it).

const TICKS: int = 180
const CYCLE: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]
const UP_PX: float = 62.0  ## over his head (the body is 48 px; the hair and the eye light sit above 46)
## the chevron's pixels (x, y) around its tip at (0, 0): a 9 px wide "v" with a 1 px dark rim under it
const PIX: Array[Vector2i] = [Vector2i(-4, -4), Vector2i(-3, -3), Vector2i(-2, -2), Vector2i(-1, -1), Vector2i(0, 0), Vector2i(1, -1), Vector2i(2, -2), Vector2i(3, -3), Vector2i(4, -4),
	Vector2i(-3, -4), Vector2i(-2, -3), Vector2i(-1, -2), Vector2i(0, -1), Vector2i(1, -2), Vector2i(2, -3), Vector2i(3, -4)]
const RIM: Color = Color("1a1226")

var hero: Node2D = null
var left: int = TICKS


static func show_over(h: Node2D, ticks: int = TICKS) -> R60Chevron:
	if h == null or not h.is_inside_tree():
		return null
	var old: R60Chevron = h.get_node_or_null(^"R60Chevron") as R60Chevron
	if old != null:
		old.left = ticks
		old.visible = true
		return old
	var c: R60Chevron = R60Chevron.new()
	c.name = "R60Chevron"
	c.hero = h
	c.left = ticks
	c.z_index = 60
	c.z_as_relative = false
	c.top_level = true
	h.add_child(c)
	return c


## Hides it now (the spar: his first blow landed).
static func hide_on(h: Node2D) -> void:
	var c: R60Chevron = h.get_node_or_null(^"R60Chevron") as R60Chevron if h != null else null
	if c != null:
		c.left = 0
		c.visible = false


func _physics_process(_d: float) -> void:
	if hero == null or not is_instance_valid(hero):
		queue_free()
		return
	left -= 1
	visible = left > 0
	if left <= 0:
		return
	var bob: float = 1.0 if (left / 20) % 2 == 0 else 0.0
	global_position = (hero.global_position + Vector2(0.0, -UP_PX - bob)).round()
	queue_redraw()


func _draw() -> void:
	if left <= 0:
		return
	var c: Color = CYCLE[(left / 24) % CYCLE.size()]
	for p: Vector2i in PIX:
		draw_rect(Rect2(Vector2(p.x, p.y + 1), Vector2.ONE), RIM)
	for p: Vector2i in PIX:
		draw_rect(Rect2(Vector2(p), Vector2.ONE), c)
