class_name ContactShadow
extends Node2D
## Run 28 O (docs/goal28/SCALE.md, "the floor line rule"): a 1-2 px dark strip under a standing figure's feet, as wide as its stance
## (+2 px), the palette's darkest ink, alpha 255 only (zero-mixel rule 3). It is a child of the figure (it moves with it), drawn behind it,
## at the figure's origin (= its feet on the floor line). It hides while the figure is off the floor (a jump, a fall).

const INK: Color = Color("0b0912")
const NIGHT: Color = Color("1a1526")

@export var width: int = 16  ## the stance + 2 px
@export var floor_y: float = INF  ## world y of the floor line (INF: the parent's own y is the floor)

var _shown: bool = true


static func attach(figure: Node2D, w: int, at_floor_y: float = INF) -> ContactShadow:
	if figure == null:
		return null
	var old: ContactShadow = figure.get_node_or_null(^"ContactShadow") as ContactShadow
	if old != null:
		return old
	var s: ContactShadow = ContactShadow.new()
	s.name = "ContactShadow"
	s.width = w
	s.floor_y = at_floor_y
	s.show_behind_parent = true
	figure.add_child(s)
	return s


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _physics_process(_d: float) -> void:
	var p: Node2D = get_parent() as Node2D
	if p == null:
		return
	var on: bool = true
	if floor_y != INF:
		on = absf(p.global_position.y - floor_y) <= 1.5
	if p is CharacterBody2D:
		on = on and (p as CharacterBody2D).is_on_floor()
	if on != _shown:
		_shown = on
		visible = on
	if floor_y != INF and on:
		global_position = Vector2(p.global_position.x, floor_y).round()


func _draw() -> void:
	var w: int = maxi(width, 6)
	var x0: int = -w / 2
	draw_rect(Rect2(x0, -1, w, 2), INK)  # the judge (home take 1): a solid 2 px dark strip at the feet, full stance + 2 (was faint)
	draw_rect(Rect2(x0 + 2, 1, w - 4, 1), NIGHT)  # a narrower row under it (an ellipse read at 1x)
