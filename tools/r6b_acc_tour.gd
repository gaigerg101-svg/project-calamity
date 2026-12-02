extends Node
## Run 06 lane B proof scene (B2): Ember Greaves and Veil of the Hollow worn, the hero runs right along the combat lab floor and back. Ember flames trail at his
## heel, dark wisps lift off his shoulders. capture.py --scene res://tools/r6b_acc_tour.tscn --tape tests/tapes/r6/acc_tour.json

const LAB: String = "res://rooms/combat/combat_lab.tscn"


func _ready() -> void:
	for a: StringName in InputMap.get_actions():  # a plugged-in Switch Pro Controller drops a tape's held key (see tools/pixellab/proof_lab.gd); this run only
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
	Loadout.persist = false
	Loadout.set_value("accessory:0", &"ember_greaves")
	Loadout.set_value("accessory:1", &"veil_hollow")
	add_child((load(LAB) as PackedScene).instantiate())
