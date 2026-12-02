class_name MovingDummy
extends StrawDummy
## Lab target that walks back and forth between two x positions on whole pixels (1 px per frame by default).
## It is a straw dummy otherwise: pogo-able, rocks on hits, never dies. Passes through the hero (no body).

@export var patrol_from_x: float = 0.0
@export var patrol_to_x: float = 0.0
@export var speed_px_f: int = 1
var dir: int = 1


func _ready() -> void:
	super._ready()
	knockable = false  # it walks its patrol; a push would fight it


func _tick() -> void:
	super._tick()
	if patrol_to_x <= patrol_from_x:
		return
	position.x += float(dir * speed_px_f)
	if position.x >= patrol_to_x:
		position.x = patrol_to_x
		dir = -1
	elif position.x <= patrol_from_x:
		position.x = patrol_from_x
		dir = 1
