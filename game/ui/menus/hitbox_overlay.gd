class_name HitboxOverlay
extends Node2D
## Playtest cheat "show hitboxes": 1 px outlines of every live hit rect (crimson) and hurt rect (teal; the hero's own
## hurt rect gold) in world space, on whole pixels. Drawn from the same global_rect() the combat code tests with, so
## what you see is what hits. Redraws every rendered frame, also while the game is paused (frame step).

const HIT: Color = Color("e0314a")  ## palette ferrum_3
const HURT: Color = Color("2ed0be")  ## palette sagitta_3
const HERO_HURT: Color = Color("ffc934")  ## palette ichor gold

var root: Node = null  ## where to look for Hitbox nodes (the room); the hurtboxes come from their group


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4000
	z_as_relative = false
	top_level = true


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or not hb.is_inside_tree():
			continue
		_outline(hb.global_rect(), HERO_HURT if hb.team == &"hero" else HURT)
	for hit: Hitbox in hitboxes():
		if hit.active:
			_outline(hit.global_rect(), HIT)


func hitboxes() -> Array[Hitbox]:
	var out: Array[Hitbox] = []
	var start: Node = root if is_instance_valid(root) else get_tree().current_scene
	if start != null:
		_collect(start, out)
	return out


func _collect(n: Node, out: Array[Hitbox]) -> void:
	if n is Hitbox:
		out.append(n as Hitbox)
	for c: Node in n.get_children():
		_collect(c, out)


## Four 1 px filled rects on whole pixels (draw_rect outlines can land on half pixels).
func _outline(r: Rect2, c: Color) -> void:
	var p: Vector2 = r.position.round()
	var s: Vector2 = r.size.round()
	if s.x < 1.0 or s.y < 1.0:
		return
	draw_rect(Rect2(p.x, p.y, s.x, 1.0), c)
	draw_rect(Rect2(p.x, p.y + s.y - 1.0, s.x, 1.0), c)
	draw_rect(Rect2(p.x, p.y, 1.0, s.y), c)
	draw_rect(Rect2(p.x + s.x - 1.0, p.y, 1.0, s.y), c)
