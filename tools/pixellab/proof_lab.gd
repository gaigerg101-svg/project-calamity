extends "res://rooms/combat/combat_lab.gd"
## Run 06 lane A proof scene: the combat lab with the joypad bindings taken off the actions for this run (a plugged-in Switch Pro Controller sends at-rest
## events every frame, and Godot then releases a tape's held move_right after one tick; main found it on 8 Nov). The game and its InputMap on disk are untouched.


func _ready() -> void:
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
	super()
