class_name Actor
extends CharacterBody2D
## Base for the hero, enemies and bosses. Owns per-entity hit-stop: while
## hitstop_f > 0 the actor skips its whole tick (its MoveRunner pauses too).
## Never Engine.time_scale = 0.

const DT: float = 1.0 / 60.0

## Physics layer bits (project.godot layer_names/2d_physics).
const L_WORLD: int = 1
const L_ONEWAY: int = 2
const L_HERO: int = 4
const L_ENEMY: int = 8
const L_HERO_HURT: int = 16
const L_ENEMY_HURT: int = 32
const L_HITBOX: int = 64
const L_POGO: int = 128

var facing: int = 1
var hitstop_f: int = 0
var tick: int = 0
var state: StringName = &"idle"
var state_f: int = 0  ## ticks spent in the current state (0 on entry)


func _physics_process(_delta: float) -> void:
	if hitstop_f > 0:
		hitstop_f -= 1
		return
	tick += 1
	_tick()


## Override: one fixed 60 Hz step.
func _tick() -> void:
	pass


func add_hitstop(frames: int) -> void:
	hitstop_f = maxi(hitstop_f, frames)


func set_state(s: StringName) -> void:
	state = s
	state_f = 0


func log_state() -> Dictionary:
	return {
		"x": snappedf(global_position.x, 0.001), "y": snappedf(global_position.y, 0.001),
		"vx": snappedf(velocity.x, 0.001), "vy": snappedf(velocity.y, 0.001),
		"state": String(state), "sf": state_f, "floor": is_on_floor(), "facing": facing,
		"hitstop": hitstop_f,
	}
