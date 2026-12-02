class_name EyePile
extends Node2D
## Run 42 A: one sandbag cover pile of the Warden's Eye arena (docs/goal28/BOSSES.md section 4: "Cover Breaker: the pile's top sags and smokes; a heavy shot destroys it"). Three drawn states
## (art/arenas/wasteland/eye42/pile_<state>.png, 64 x 72): 0 intact, 1 sagging and smoking, 2 rubble. The pile is a solid body (the hero stands behind it and jumps onto it: it is also the step up to the
## gantry); the collider follows the state: intact 66 px, sagging 66 on the left half and 44 on the right, rubble 26 (a step still: a double jump from 26 reaches the gantry's 152). Lane E calls
## `EyeArena.set_pile_state(id, state)` (or the arena polls `WardenEye.pile_state(id)`); a re-entry after a kill keeps the rubble.

const TEX: String = "res://art/arenas/wasteland/eye42/pile_%d.png"
const HEIGHTS: Array[float] = [66.0, 66.0, 26.0]
const ART_H: float = 72.0

var pile_id: String = ""
var x0: float = 0.0
var x1: float = 64.0
var floor_y: float = 336.0
var state: int = 0
var flip: bool = false
var body: StaticBody2D = null
var sprite: Sprite2D = null
var rects: Array[Rect2] = []  ## the collider rects now (tests)


func setup(id: String, left: float, right: float, floor_at: float, flipped: bool) -> void:
	pile_id = id
	x0 = left
	x1 = right
	floor_y = floor_at
	flip = flipped
	name = "Pile_" + id
	add_to_group(&"eye_piles")
	body = StaticBody2D.new()
	body.name = "Body"
	body.collision_layer = Actor.L_WORLD
	add_child(body)
	sprite = Sprite2D.new()
	sprite.name = "Art"
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.flip_h = flip  # flip_h only (zero-mixel rule 2): the four piles are not four copies
	sprite.z_index = -4
	add_child(sprite)
	set_state(0)


func set_state(s: int) -> void:
	state = clampi(s, 0, 2)
	var path: String = TEX % state
	if ResourceLoader.exists(path):
		sprite.texture = load(path) as Texture2D
	sprite.position = Vector2(x0, floor_y - ART_H)
	for c: Node in body.get_children():
		c.queue_free()
	rects.clear()
	var w: float = x1 - x0
	if state == 1:
		rects.append(Rect2(x0 if not flip else x0 + w * 0.6, floor_y - HEIGHTS[1], w * 0.4, HEIGHTS[1]))  # the tall part (the art's left 26 px; mirrored with the sprite)
		rects.append(Rect2(x0 + w * 0.4 if not flip else x0, floor_y - 44.0, w * 0.6, 44.0))
	else:
		rects.append(Rect2(x0, floor_y - HEIGHTS[state], w, HEIGHTS[state]))
	for r: Rect2 in rects:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var sh: RectangleShape2D = RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.position + r.size * 0.5
		body.add_child(cs)


func top_y() -> float:
	var t: float = floor_y
	for r: Rect2 in rects:
		t = minf(t, r.position.y)
	return t
