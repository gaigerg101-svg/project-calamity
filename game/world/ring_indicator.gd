class_name RingIndicator
extends Node2D
## Run 45 W (GG 22 Nov: "the indicators that show areas you should grapple need to be better"; his screenshot 084926: two rings in the sky, 13 px, almost invisible): ONE overlay for every node in group
## "grapple_ring" (the lab's GrappleRing, the Snow's SnowHook, the Wasteland's WlRing, the Pilgrim's ward): it draws, over the ring's own drawing and in the same whole pixels,
##   far     (inside SEE_PX but out of the hook's reach)  a dim cold outer ring: "something up there is for the hook"
##   locked  (he has no hook yet: the gate seen before the key)  the same dim outer ring and no brackets: it reads as a gate, never as something to press
##   reach   (inside the hook's range, a free line from his chest)  a solid cyan outer ring (r + 4) and four corner brackets that breathe by one pixel every 24 ticks: "you can throw now"
##   aimed   (reach, and the mouse is within AIM_DEG of it)  the brackets close in, the ring's core lights: "this one"
## Cyan / steel only (gold means parry, crimson means danger), no dotted line, no scaling; the overlay draws nothing for a ring more than SEE_PX away. F2 WORLD > R45 POWER TEACH (PowerTeach).

const SEE_PX: float = 420.0
const RANGE_PX: float = 300.0  ## Grapple.TERRARIA_RANGE_PX: the hook's reach
const AIM_DEG: float = 14.0
const CHEST: Vector2 = Vector2(0.0, -30.0)  ## Grapple.PULL_OFFSET
const RING_R: int = 6
const CYAN: Color = Color("7fd8e8")
const CYAN_HI: Color = Color("e8f4f8")
const CYAN_DIM: Color = Color("2c545b")
const CYAN_MID: Color = Color("3f8fa8")

var hero: Hero = null
var _t: int = 0
var _rings: Array[Node2D] = []
var states: Dictionary = {}  ## ring instance id -> &"far" | &"locked" | &"reach" | &"aimed" (tests)
var _clear: Dictionary = {}  ## ring instance id -> a free line from the chest (re-read every 6 ticks)


static func on() -> bool:
	return PowerTeach.on()


## Called by a room's setup (one line): the overlay for this room, once.
static func attach(room: Node2D) -> RingIndicator:
	if not on() or room == null:
		return null
	for c: Node in room.get_children():
		if c is RingIndicator:
			return c as RingIndicator
	var r: RingIndicator = RingIndicator.new()
	r.name = "RingIndicator"
	r.z_index = 6
	room.add_child(r)
	RingHangers.attach(room)  # every ring hangs from something drawn (chain / rope / arm / post)
	return r


## The pure rule (tests): what a ring at distance `dist` from the chest shows. `free` = nothing solid between them; `aim_deg` = the angle between the mouse direction and the ring's.
static func state_of(dist: float, has_hook: bool, free: bool, aim_deg: float) -> StringName:
	if dist > SEE_PX:
		return &""
	if not has_hook:
		return &"locked"
	if dist > RANGE_PX or not free:
		return &"far"
	return &"aimed" if aim_deg <= AIM_DEG else &"reach"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_priority = 10


func _physics_process(_d: float) -> void:
	_t += 1
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group(&"hero") as Hero
		if hero == null:
			return
	var chest: Vector2 = hero.global_position + CHEST
	var has_hook: bool = Kit.has(&"grapple")
	var aim_dir: Vector2 = (hero.get_global_mouse_position() - chest).normalized()
	states.clear()
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not r.is_visible_in_tree():
			continue
		var d: float = r.global_position.distance_to(chest)
		var id: int = r.get_instance_id()
		if d <= RANGE_PX and has_hook and (_t % 6 == 0 or not _clear.has(id)):
			_clear[id] = _line_free(chest, r.global_position)
		var to_ring: Vector2 = (r.global_position - chest).normalized()
		var ang: float = rad_to_deg(aim_dir.angle_to(to_ring)) if aim_dir.is_finite() else 180.0
		var st: StringName = state_of(d, has_hook, bool(_clear.get(id, true)), absf(ang))
		if st != &"":
			states[id] = st
	queue_redraw()


func _line_free(a: Vector2, b: Vector2) -> bool:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(a, b, Actor.L_WORLD)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _draw() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not states.has(r.get_instance_id()):
			continue
		var st: StringName = states[r.get_instance_id()] as StringName
		var c: Vector2 = to_local(r.global_position.round())
		var pulse: int = (_t / 24) % 2
		match st:
			&"far", &"locked":
				_ring(c, RING_R + 4, CYAN_DIM)
			&"reach":
				_ring(c, RING_R + 4, CYAN)
				_brackets(c, RING_R + 8 + pulse, CYAN_MID)
			&"aimed":
				_ring(c, RING_R + 4, CYAN_HI)
				_brackets(c, RING_R + 6, CYAN_HI)
				draw_rect(Rect2(c + Vector2(-1.0, -1.0), Vector2(3, 3)), CYAN_HI)  # the core lit: this one


## A 1 px ring of radius `rad` (the lab ring's midpoint circle: whole pixels).
func _ring(c: Vector2, rad: int, col: Color) -> void:
	for p: Vector2i in GrappleRing._circle(rad):
		draw_rect(Rect2(c + Vector2(p), Vector2.ONE), col)


## Four corner brackets at +-`rad` (an L of 3 px each), pointing in.
func _brackets(c: Vector2, rad: int, col: Color) -> void:
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			var k: Vector2 = c + Vector2(float(sx * rad), float(sy * rad))
			draw_rect(Rect2(k + Vector2(-1.0 if sx > 0 else 0.0, 0.0) + Vector2(0.0, 0.0), Vector2(1, 1)), col)
			for i: int in 3:
				draw_rect(Rect2(k + Vector2(float(-sx * i), 0.0), Vector2.ONE), col)
				draw_rect(Rect2(k + Vector2(0.0, float(-sy * i)), Vector2.ONE), col)
