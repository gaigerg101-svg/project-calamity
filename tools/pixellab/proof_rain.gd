extends "res://rooms/light/rain_room.gd"
## Run 06 lane A proof scene: the lit rain room (the room GG plays in) with the joypad bindings off for this run (see proof_lab.gd).


func _ready() -> void:
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
	super()
