class_name TalkSpeed
extends RefCounted
## Run 34 lane T (GG: "past the dialogue scenes"): how fast story lines go, in TEST MODE only (Esc > CHEATS > TALK). Timing only, never text:
## StoryLines asks three questions of this class (how fast a letter types, how long a line holds, how long a reader needs) and nothing else
## about a line changes: every line is still said, in order, so every flag a scene sets on a line's end is still set.
##   NORMAL   today's: a letter every 2 ticks, a hold by its words
##   FAST     a letter every tick, half the hold
##   INSTANT  the whole line at once, half the hold
##   AUTO     the whole line at once, then it moves on by itself 0.4 s later
## A player's build (test mode off) is always NORMAL. The mode is not saved: every launch starts at NORMAL (no F2 row, no settings key).

const MODES: Array[StringName] = [&"normal", &"fast", &"instant", &"auto"]
const AUTO_HOLD_S: float = 0.4
const NORMAL_TYPE_F: int = 2  ## StoryLines.TYPE_F

static var mode: StringName = &"normal"


## The mode in force: the chosen one in test mode, NORMAL otherwise.
static func effective() -> StringName:
	return mode if Loadout.test_mode else &"normal"


static func cycle(dir: int = 1) -> StringName:
	mode = MODES[posmod(MODES.find(mode) + dir, MODES.size())]
	return mode


static func label() -> String:
	return String(mode).to_upper()


## Ticks per typed letter (1 = a letter every tick).
static func type_f() -> int:
	return 1 if effective() == &"fast" else NORMAL_TYPE_F


## The whole line shows on its first tick.
static func instant() -> bool:
	var m: StringName = effective()
	return m == &"instant" or m == &"auto"


## A line's hold (ticks after its last letter) under the mode.
static func hold_f(normal_f: int) -> int:
	match effective():
		&"fast", &"instant":
			return maxi(1, normal_f / 2)
		&"auto":
			return int(AUTO_HOLD_S * 60.0)
	return normal_f


## The least look a reader needs before the next line may replace this one.
static func read_f(normal_f: int) -> int:
	match effective():
		&"fast", &"instant":
			return maxi(1, normal_f / 2)
		&"auto":
			return int(AUTO_HOLD_S * 60.0)
	return normal_f


static func reset_for_test() -> void:
	mode = &"normal"
