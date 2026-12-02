class_name Hitbox
extends Node2D
## One melee hitbox per actor, switched on/off by the MoveRunner ONLY (nothing else calls activate/deactivate).
## While active, scan() returns every enemy-team Hurtbox the rect touches and that this activation has not hit yet
## (multi_hit = false). `lingering_frames` counts ticks the box stayed on after the runner said stop: it must
## stay 0 (tests/move_runner_test.gd interrupts every frame of every attack and checks it).

var team: StringName = &"hero"  ## the owner's team: it hits hurtboxes of the other team
var active: bool = false
var rect_local: Rect2 = Rect2()  ## facing right, local to the owner's origin
var facing: int = 1
var activations: int = 0
var active_ticks: int = 0
var lingering_frames: int = 0

var _hit: Array[Hurtbox] = []
var _owner_running: bool = true


func activate(r: Rect2, face: int) -> void:
	if not active:
		_hit.clear()
		activations += 1
	active = true
	rect_local = r
	facing = face


func deactivate() -> void:
	active = false
	_hit.clear()


## Called by the runner once per tick it considers the move running/not running: counts a box left on.
func audit(runner_running: bool) -> void:
	if active:
		active_ticks += 1
		if not runner_running:
			lingering_frames += 1


func global_rect() -> Rect2:
	var r: Rect2 = rect_local
	if facing < 0:
		r = Rect2(-(r.position.x + r.size.x), r.position.y, r.size.x, r.size.y)
	return Rect2(global_position + r.position, r.size)


## Enemy-team hurtboxes touched this tick and not hit yet by this activation.
func scan(multi_hit: bool = false) -> Array[Hurtbox]:
	var out: Array[Hurtbox] = []
	if not active:
		return out
	var gr: Rect2 = global_rect()
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team == team or not hb.is_inside_tree():
			continue
		if not multi_hit and _hit.has(hb):
			continue
		if gr.intersects(hb.global_rect()):
			out.append(hb)
	return out


func mark_hit(hb: Hurtbox) -> void:
	if not _hit.has(hb):
		_hit.append(hb)


## Centre of the overlap between the box and a hurtbox: where the impact effect goes.
func contact_point(hb: Hurtbox) -> Vector2:
	var o: Rect2 = global_rect().intersection(hb.global_rect())
	return (o.position + o.size * 0.5).round() if o.has_area() else hb.global_rect().get_center().round()
