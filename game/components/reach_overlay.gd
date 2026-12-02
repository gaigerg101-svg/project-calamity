class_name ReachOverlay
extends Node2D
## Run 03 A2 (F2 REACH > SHOW REACH): 1 px outline of the hero's melee hit rect in the world, the same Rect2 the combat code tests with
## (Hitbox.global_rect), so what the outline shows is what hits. A swing is only live for a few frames, so the last rect stays on screen for
## `LINGER_F` ticks, dimmer once the hitbox is off. Whole pixels, palette colours, no scaling.

const LIVE: Color = Color("e0314a")  ## palette ferrum_3
const FADED: Color = Color("9a1d3c")  ## palette ferrum_2
const LINGER_F: int = 24

var hitbox: Hitbox = null
var last_rect: Rect2 = Rect2()
var age: int = 999
var live: bool = false


func _ready() -> void:
	z_index = 4000
	z_as_relative = false
	top_level = true


func _physics_process(_delta: float) -> void:
	if hitbox != null and is_instance_valid(hitbox) and hitbox.active:
		last_rect = hitbox.global_rect()
		age = 0
		live = true
	else:
		age += 1
		live = false
	queue_redraw()


func _draw() -> void:
	if age > LINGER_F or not last_rect.has_area():
		return
	var c: Color = LIVE if live else FADED
	var p: Vector2 = last_rect.position.round()
	var s: Vector2 = last_rect.size.round()
	if s.x < 1.0 or s.y < 1.0:
		return
	draw_rect(Rect2(p.x, p.y, s.x, 1.0), c)
	draw_rect(Rect2(p.x, p.y + s.y - 1.0, s.x, 1.0), c)
	draw_rect(Rect2(p.x, p.y, 1.0, s.y), c)
	draw_rect(Rect2(p.x + s.x - 1.0, p.y, 1.0, s.y), c)
