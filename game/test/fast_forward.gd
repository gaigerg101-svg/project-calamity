class_name FastForward
extends RefCounted
## Run 34 lane T: the 3x hold (hold ` in TEST MODE). The decision and the time scale, apart from the key, so a test can drive them.
## The game keeps its 60 Hz tick: Engine.time_scale 3 runs three ticks per real tick's worth of time, so a take or a tape stays valid.

const SCALE: float = 3.0


## The speed-up is on: the key down, test mode on, the game not paused (a menu, the frame step).
static func wants(held: bool, test_mode: bool, paused: bool) -> bool:
	return held and test_mode and not paused


## Puts the time scale to 3x (want) or back to 1x; it never touches a time scale somebody else set (a slow beat), it only undoes its own 3x.
static func apply(want: bool) -> void:
	if want:
		Engine.time_scale = SCALE
	elif is_equal_approx(Engine.time_scale, SCALE):
		Engine.time_scale = 1.0
