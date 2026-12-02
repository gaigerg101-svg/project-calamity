extends "res://tools/r58t/novice_bot.gd"
## Run 61 O (N4: "EVERY gate in the yard passes for 3 different input orders"): the third player beside the skilled and the novice bots: the
## novice's pace and plates, but a NERVOUS hand: every attack, special, parry and dash press is pressed AGAIN DOUBLE_F ticks later (a double
## tap a person makes when nothing seems to happen). The judges that refuse a mash (the air room's one deliberate press, the parry room's at
## most two presses a shot) meet it, so a gate that would hold him for good shows here, and the 20 s fail-safe is what lets him through.
## `python tools/r61o/repro.py yard --who=res://tools/r61o/person_double.gd [--yard=1]`.

const DOUBLE_F: int = 10
const TAPS: Array[StringName] = [&"attack_a", &"attack_b", &"parry", &"dash"]
var _again: Dictionary = {}  ## action -> the tick to press it again
var doubles: int = 0


func tick() -> void:
	var before: Dictionary = {}
	for a: StringName in TAPS:
		before[a] = Input.is_action_pressed(a)
	super()
	for a: StringName in TAPS:
		if Input.is_action_pressed(a) and not bool(before[a]) and not _again.has(a):
			_again[a] = t + DOUBLE_F
	for a: StringName in _again.keys():
		if t >= int(_again[a]):
			_again.erase(a)
			if not Input.is_action_pressed(a):
				Input.action_press(a)
				_held[a] = true  # the next tick's tap release lets go of it
				doubles += 1


var _said: int = -1


func release() -> void:
	if doubles != _said:
		_said = doubles
		print("R61O DOUBLE presses doubled %d (tick %d)" % [doubles, t])
	super()
