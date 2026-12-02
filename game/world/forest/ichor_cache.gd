class_name IchorCache
extends Node2D
## Run 31 F (the lead: "one optional find per Deep room"): a small cluster of Ichor crystals grown on a ledge or a nest, off the main
## path; touched, it breaks into `ichor` Ichor (IchorDrop) and is gone. Drawn in code: 3 whole-pixel amber crystals on a dark root
## knot, the brightest step pulsing every 30 ticks (its own light). Taken stays taken for the Deep's life (static `taken`).

@export var cache_id: String = ""
@export var ichor: int = 6

static var taken: Dictionary = {}
const AMBER: Array[Color] = [Color("5a2a12"), Color("c87a2a"), Color("ffb048")]
var _t: int = 0


func _ready() -> void:
	z_index = -5
	if taken.has(cache_id):
		queue_free()


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % 10 == 0:
		queue_redraw()
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null:
		return
	var p: Vector2 = h.global_position
	if absf(p.x - global_position.x) < 14.0 and p.y > global_position.y - 30.0 and p.y < global_position.y + 10.0:
		taken[cache_id] = true
		# R63G begin
		R63Grades.found(cache_id)  # Run 63 G (G1): a FIND pays (a no-op with STORY > R63 GRADES OFF)
		# R63G end
		IchorDrop.spawn(get_tree(), global_position + Vector2(0.0, -8.0), ichor)
		queue_free()


func _draw() -> void:
	draw_rect(Rect2(-6, -2, 12, 2), Color("1a1410"))
	for c: Vector3 in [Vector3(-4, 6, 2), Vector3(0, 9, 3), Vector3(3, 5, 2)]:  # x, height, width
		draw_rect(Rect2(c.x, -2.0 - c.y, c.z, c.y), AMBER[1])
		draw_rect(Rect2(c.x, -2.0 - c.y, 1.0, c.y), AMBER[2] if (_t / 30) % 2 == 0 else AMBER[1])
		draw_rect(Rect2(c.x, -2.0 - c.y, c.z, 1.0), AMBER[2])
		draw_rect(Rect2(c.x + c.z - 1.0, -2.0 - c.y + 2.0, 1.0, c.y - 2.0), AMBER[0])
