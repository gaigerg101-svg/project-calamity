extends Node
## Run 60 lane M (tests only): a stand-in boss with the fields the music reads (group "bosses", `started`, `state`, `fight_over`).

signal fight_over(result: StringName)

var started: bool = false
var state: StringName = &"idle"


func _ready() -> void:
	add_to_group(&"bosses")
