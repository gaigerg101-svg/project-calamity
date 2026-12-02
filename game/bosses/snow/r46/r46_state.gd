class_name R46State
extends RefCounted
## Run 46 lane F: one state of Rimefang's brain (R46Fsm; the shape of CodingQuests/godot-state-machine's State.gd, MIT, (c) 2026 CodingQuests).
## Override what you need. Leave by `fsm.go(&"next")`; never hold another state.

var name: StringName = &""
var fsm: R46Fsm = null
var t: int = 0  ## ticks in this state (0 in enter, 1 on the first tick)


## Called once when the state becomes active.
func enter() -> void:
	pass


## Called once when the state stops being active.
func exit() -> void:
	pass


## Called every boss tick (60 Hz, skipped during the boss's hit-stop).
func tick() -> void:
	pass
