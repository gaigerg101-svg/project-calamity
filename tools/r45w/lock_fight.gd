extends "res://tools/r38/e_room.gd"
## Run 45 W (the lead 16:40: "Snow lock fight check at REAL damage: reuse a lane bot by path"): tools/r38/e_room.gd (the Snow fight bot of Runs 39-41: the SnowBot walks the route, the Run 37 first-timer helper fights
## what is in reach) played on the Snow lock. Two changes, both after the parent's own tick: while a lock is RUNNING the route bot stays put (it would walk into the closed gate, and its stuck watchdog would teleport
## it through: the first run of this check showed 8 assists and no fight), and the run ends "left" (cleared) the tick the lock opens; the clear time is in the result's events.
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r45w/lock_fight.tscn -- --scene=trail --sub=s2 --x=9800 --y=-45 --runs=6 --secs=150 --warm=1 --f2.r45w_locks=true
## Prints the parent's "R39E ROOM ..." per run (result left = cleared, died, timeout) and "R45W LOCK run=i cleared=... clear_s=... deaths=... hits=...".

var _lock_t0: int = -1
var _deaths: int = 0
var _died_prev: bool = false


func _tick() -> void:
	super._tick()
	if _room == null or not is_instance_valid(_room):
		return
	var lk: SnowLock = _room.get_node_or_null(^"SnowLock") as SnowLock
	if lk == null or lk.locks.is_empty():
		return
	var L: Dictionary = lk.locks[0]
	var running: bool = int(L["wave"]) >= 0 and not bool(L["done"])
	if running and _lock_t0 < 0:
		_lock_t0 = _t
	if _died and not _died_prev:
		_deaths += 1
	_died_prev = _died
	if running and _bot != null and _bot.is_physics_processing():
		_bot.set_physics_process(false)  # the route bot waits while the arena is shut
		for act: StringName in SnowBot.ACTIONS:
			_bot._hold(act, false)
	if bool(L["done"]) and lk.log.has("open:" + String(L.get("id", ""))) and _result == "":
		_events["lock_open"] = 1
		_events["lock_clear_s"] = int(round(float(_t - maxi(0, _lock_t0)) / 60.0))
		_events["lock_waves"] = int(L["wave"]) + 1
		_result = "left"