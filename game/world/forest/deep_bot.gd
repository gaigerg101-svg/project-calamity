class_name DeepBot
extends RefCounted
## Run 31 F: the Deep Forest's part of the room's walk bot (ForestRoom.bot_tick calls step() first in the Deep). It knows the three things
## the plain "run right, jump at a wall, climb the listed shelves" bot can't: the river's log (wait on the bank for it, ride it, jump off at
## the far bank) and the canopy's gaps (deep.json "bot_gaps": [lip x, lip y, 1 = a dash-jump]). Returns true when it set the input this tick.

var room: ForestRoom = null
var _gap_f: int = -1
var _gap_dash: bool = false
var _log_phase: int = 0  ## 0 before the river, 1 waiting on the bank, 2 riding, 3 past


func step(p: Vector2) -> bool:
	if _gap_f >= 0 or _gap_start(p):
		return _gap_tick()
	return _log_tick(p)


func _gap_start(p: Vector2) -> bool:
	if not room.hero.is_on_floor():
		return false
	for v: Variant in (room.rd.get("bot_gaps", []) as Array):
		var g: Array = v as Array
		if p.x > float(g[0]) - 30.0 and p.x < float(g[0]) - 4.0 and absf(p.y - float(g[1])) < 8.0:
			_gap_f = 0
			_gap_dash = int(g[2]) == 1
			return true
	return false


func _gap_tick() -> bool:
	_gap_f += 1
	room._bot_hold(&"move_right", true)
	room._bot_hold(&"move_left", false)
	room._bot_hold(&"jump", _gap_f < 14)
	if _gap_dash:
		room._bot_hold(&"dash", _gap_f >= 10 and _gap_f < 13)
	if _gap_f > 16 and room.hero.is_on_floor():
		_gap_f = -1
		room._bot_hold(&"dash", false)
	return true


func _log_tick(p: Vector2) -> bool:
	var logs: Array[Node] = room.get_tree().get_nodes_in_group(&"floating_logs")
	if logs.is_empty():
		return false
	var lg: FloatingLog = logs[0] as FloatingLog
	var lx0: float = lg.get_parent().global_position.x + lg.x_from  # the log's left end at its near bank
	var bank: float = lx0 - 4.0
	var on_log: bool = room.hero.is_on_floor() and p.x > bank + 2.0 and p.x < lg.global_position.x + lg.length_px + 4.0 and absf(p.y - lg.global_position.y) < 6.0
	match _log_phase:
		0:
			if p.x > bank - 60.0 and p.x < bank and room.hero.is_on_floor():
				_log_phase = 1
			else:
				return false
		1:
			room._bot_hold(&"move_left", false)
			var near: bool = absf(lg.global_position.x - lx0) < 3.0 and lg.dir > 0.0  # moored at this bank: walk on (it is level with the bank)
			room._bot_hold(&"move_right", near or p.x < bank - 30.0)
			if on_log:
				_log_phase = 2
				room._bot_hold(&"jump", false)
			return true
		2:
			room._bot_hold(&"jump", false)
			var far_end: float = lg.get_parent().global_position.x + lg.x_to
			var arrived: bool = absf(lg.global_position.x - far_end) < 3.0
			room._bot_hold(&"move_right", arrived)  # ride standing still (B: walking about on it carried him off its back)
			room._bot_hold(&"move_left", false)
			if p.x > far_end + lg.length_px + 6.0 and room.hero.is_on_floor():
				_log_phase = 3
				room._bot_hold(&"jump", false)
			elif not on_log and p.x < bank:
				_log_phase = 1  # fell in: the respawn put him back on the bank (mid-air: no floor check)
			return true
	return false
