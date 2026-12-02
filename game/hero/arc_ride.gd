class_name ArcRide
extends Node
## Run 22 lane A (the lead's note: the Run 21 critic's "dotted red-white slash trail hanging in mid-air" in the landing room, 0020_landing.jpg): the hero's slash arc is a world
## effect spawned once at the smear drawing, so a hero who runs or dashes on leaves the whole arc behind him (a sloped, dither-translucent crescent about 60 px back) while the
## hit box (ArcRects, computed from his origin every tick) goes with him. The arc now rides with him for its whole life: it is moved by the hero's own displacement, in whole
## pixels. A child of the arc sprite, freed with it. F2 FX > R22 ARC RIDES WITH HIM (ON); OFF = Run 21 (the arc stays where it spawned).

const ROW: StringName = &"r22a_arc_ride"

var actor: Node2D = null
var _base: Vector2 = Vector2.ZERO
var _a0: Vector2 = Vector2.ZERO
static var rides: int = 0  ## tests: arcs that rode


static func register_f2() -> void:
	if F2Tunables.has(ROW):
		return
	F2Tunables.add_toggle("FX", ROW, "R22 ARC RIDES WITH HIM", "ON (Run 22): the sword's slash arc moves with you while it plays (run on and it stays on your blade instead of hanging in mid-air behind you, the dotted slash in the landing room). OFF: Run 21 (the arc stays where it spawned)", true)


static func attach(arc: Node, who: Node2D) -> void:
	if not (arc is Node2D) or who == null or not F2Tunables.get_b(ROW, true):
		return
	var r: ArcRide = ArcRide.new()
	r.name = "ArcRide"
	r.actor = who
	r._base = (arc as Node2D).global_position
	r._a0 = who.global_position
	arc.add_child(r)
	rides += 1


func _physics_process(_delta: float) -> void:
	var p: Node2D = get_parent() as Node2D
	if p == null or not is_instance_valid(actor):
		queue_free()
		return
	p.global_position = (_base + (actor.global_position - _a0)).round()
