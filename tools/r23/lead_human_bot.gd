extends "res://tools/r22/c_trials_bot.gd"
## Run 23 lead (leftover 2, Run 21's lesson 2): lane C's Trials bot with a PERSON's input rhythm instead of a held key. A person taps the attack
## about 6 times a second (down 4 ticks, up 6) and looks up after every 4 taps (18 ticks with no swing); the rest (reaction 11 ticks, parry on
## gold tells, dash from red ones, the flank) is C's bot unchanged. Deterministic: no randomness here, C's seed for the rest.

const TAP_DOWN: int = 4
const TAP_PERIOD: int = 10
const TAPS_PER_BURST: int = 4
const LOOK_F: int = 18

var _tap_f: int = 0
var _taps: int = 0
var _look: int = 0


func _apply() -> void:
	if bool(_want.get(&"attack_a", false)):
		if _look > 0:
			_look -= 1
			_want[&"attack_a"] = false
		else:
			var ph: int = _tap_f % TAP_PERIOD
			_want[&"attack_a"] = ph < TAP_DOWN
			if ph == TAP_DOWN - 1:
				_taps += 1
				if _taps % TAPS_PER_BURST == 0:
					_look = LOOK_F
			_tap_f += 1
	else:
		_tap_f = 0
	super._apply()
