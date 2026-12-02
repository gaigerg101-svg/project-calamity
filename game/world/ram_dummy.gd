class_name RamDummy
extends StrawDummy
## The lab's bump target for the Rampart Sigil: a straw dummy that gets shoved by a ram (on_ram(dir)) and walks
## back to where it stood. StrawDummy (combat lane) has no on_ram() of its own yet; this subclass lives in the
## movement lane so the ram strip works tonight. Whole pixels only: a fixed push table, no rotation, no scale.

const PUSH: Array[int] = [6, 5, 4, 3, 3, 2, 1]  ## px per tick for the first ticks after a ram (sum 24)
const WALK_BACK_EVERY_F: int = 2  ## then 1 px every 2 ticks back to the home x
const PAUSE_F: int = 40  ## stays where it landed this long

var rams: int = 0
var home_x: float = 0.0

var _push_i: int = -1
var _push_dir: int = 1
var _pause_f: int = 0


func _ready() -> void:
	super._ready()
	add_to_group(&"dummy")
	home_x = position.x


func on_ram(dir: int) -> void:
	rams += 1
	_push_i = 0
	_push_dir = dir
	_pause_f = 0
	on_pogo()  # the rock-back and the 2-frame white flash StrawDummy already has


func _tick() -> void:
	super._tick()
	if _push_i >= 0:
		position.x += float(_push_dir * PUSH[_push_i])
		_push_i += 1
		if _push_i >= PUSH.size():
			_push_i = -1
			_pause_f = PAUSE_F
	elif _pause_f > 0:
		_pause_f -= 1
	elif absf(position.x - home_x) >= 1.0 and state_f % WALK_BACK_EVERY_F == 0:
		position.x += signf(home_x - position.x)
	state_f += 1


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["rams"] = rams
	return d
