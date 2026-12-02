extends GdUnitTestSuite
## Run 12 A6 (GG: "chaining things together", "the freedom to really do whatever you want, right off the bat"): the dead-tick probe.
## For each movement transition: put him in the first state with a tape, press the second move on tick P, and find the first tick T on
## which it shows (the first moved pixel, the state change, the facing). Dead ticks = T - P (0 = it acts on the press tick).
## Prints one table line per transition ("R12A chain ...") for the report; asserts 0 for every movement-owned transition. Transitions
## whose timing is the attack's own cancel window (lane C's frame data) are printed, not asserted.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	F2Tunables.end_test()


func _play(spawn: Vector2, length: int, holds: Dictionary, wall: bool = false, extra_box: Rect2 = Rect2(), extra: Dictionary = {}) -> Array[Dictionary]:
	_hero = MoveKit.arena(get_tree(), spawn, "crisp")
	if wall:
		MoveKit.box(_hero.get_parent(), Rect2(40, FLOOR_Y - 400, 64, 400))
	if extra_box.size != Vector2.ZERO:
		MoveKit.box(_hero.get_parent(), extra_box)
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(length, holds, extra))
	MoveKit.drop(_hero)
	_hero = null
	return rows


## The first tick >= p on which `shows` is true for row i (rows[i - 1] is the tick before). -1 = never.
func _first(rows: Array[Dictionary], p: int, shows: Callable) -> int:
	for i: int in range(maxi(p, 1), rows.size()):
		if shows.call(rows[i], rows[i - 1]):
			return i
	return -1


static func _moved_x(r: Dictionary, prev: Dictionary) -> bool:
	return absf(float(r["x"]) - float(prev["x"])) >= 1.0


static func _rose(r: Dictionary, prev: Dictionary) -> bool:
	return float(r["vy"]) < 0.0 and float(r["y"]) < float(prev["y"])


static func _dashing(r: Dictionary, _prev: Dictionary) -> bool:
	return String(r["state"]) == "dash"


static func _attacking(r: Dictionary, _prev: Dictionary) -> bool:
	return String(r["state"]) == "attack"


var _table: Array[String] = []


func _check(label: String, rows: Array[Dictionary], p: int, shows: Callable, owned: bool = true) -> void:
	var t: int = _first(rows, p, shows)
	var dead: int = t - p if t >= 0 else 99
	var line: String = "R12A chain %-28s dead ticks %d%s" % [label, dead, "" if owned else "  (attack cancel window: lane C)"]
	print(line)
	_table.append(line)
	if owned:
		assert_int(dead).override_failure_message("%s: %d dead ticks" % [label, dead]).is_equal(0)


func test_ground_transitions_act_on_the_press_tick() -> void:
	var p: int = 12
	_check("idle -> run", await _play(Vector2(0, FLOOR_Y), 40, {"move_right": [[p, 40]]}), p, _moved_x)
	_check("idle -> jump", await _play(Vector2(0, FLOOR_Y), 40, {"jump": [[p, 30]]}), p, _rose)
	_check("idle -> dash", await _play(Vector2(0, FLOOR_Y), 40, {"dash": [[p, p + 2]]}), p, _dashing)
	_check("idle -> attack", await _play(Vector2(0, FLOOR_Y), 40, {"attack_a": [[p, p + 2]]}), p, _attacking)
	var r: int = 30
	_check("run -> jump", await _play(Vector2(0, FLOOR_Y), 60, {"move_right": [[0, 60]], "jump": [[r, 50]]}), r, _rose)
	_check("run -> dash", await _play(Vector2(0, FLOOR_Y), 60, {"move_right": [[0, 60]], "dash": [[r, r + 2]]}), r, _dashing)
	_check("run -> attack", await _play(Vector2(0, FLOOR_Y), 60, {"move_right": [[0, 60]], "attack_a": [[r, r + 2]]}), r, _attacking)
	var turn: Array[Dictionary] = await _play(Vector2(0, FLOOR_Y), 60, {"move_right": [[0, r]], "move_left": [[r, 60]]})
	_check("run -> turn (facing)", turn, r, func(row: Dictionary, _pv: Dictionary) -> bool: return int(row["facing"]) == -1)


func test_air_transitions_act_on_the_press_tick() -> void:
	var a: int = 22
	_check("air -> dash", await _play(Vector2(0, FLOOR_Y), 60, {"jump": [[10, 40]], "dash": [[a, a + 2]]}), a, _dashing)
	_check("air -> attack", await _play(Vector2(0, FLOOR_Y), 60, {"jump": [[10, 40]], "attack_a": [[a, a + 2]]}), a, _attacking)
	_check("air -> drift", await _play(Vector2(0, FLOOR_Y), 60, {"jump": [[10, 40]], "move_right": [[a, 60]]}), a, _moved_x)
	# landing -> jump: the press on the landing tick
	var base: Array[Dictionary] = await _play(Vector2(0, FLOOR_Y - 120), 70, {})
	var land: int = MoveKit.first(base, 1, func(row: Dictionary) -> bool: return row["floor"])
	_check("land -> jump", await _play(Vector2(0, FLOOR_Y - 120), 70, {"jump": [[land, 60]]}), land,
		func(row: Dictionary, _pv: Dictionary) -> bool: return float(row["vy"]) < 0.0)
	_check("land -> run", await _play(Vector2(0, FLOOR_Y - 120), 70, {"move_right": [[land, 70]]}), land, _moved_x)


func test_move_to_move_transitions() -> void:
	var d: int = 10
	_check("dash -> jump", await _play(Vector2(0, FLOOR_Y), 50, {"dash": [[d, d + 2]], "jump": [[d + 3, 40]]}), d + 3, _rose)
	_check("dash -> attack", await _play(Vector2(0, FLOOR_Y), 50, {"dash": [[d, d + 2]], "attack_a": [[d + 3, d + 5]]}), d + 3, _attacking)
	_check("attack -> jump", await _play(Vector2(0, FLOOR_Y), 50, {"attack_a": [[d, d + 2]], "jump": [[d + 3, 40]]}), d + 3, _rose)
	_check("attack -> run", await _play(Vector2(0, FLOOR_Y), 50, {"attack_a": [[d, d + 2]], "move_right": [[d + 3, 50]]}), d + 3, _moved_x)
	_check("attack -> dash", await _play(Vector2(0, FLOOR_Y), 50, {"attack_a": [[d, d + 2]], "dash": [[d + 3, d + 5]]}), d + 3, _dashing, false)
	# the wall: slide, then jump off
	var w: int = 34
	_check("wall slide -> wall jump", await _play(Vector2(20, FLOOR_Y - 220), 60, {"move_right": [[0, 60]], "jump": [[w, 50]]}, true), w, _rose)
	_check("wall slide -> dash", await _play(Vector2(20, FLOOR_Y - 220), 60, {"move_right": [[0, 60]], "dash": [[w, w + 2]]}, true), w, _dashing)
	_check("wall slide -> attack", await _play(Vector2(20, FLOOR_Y - 220), 60, {"move_right": [[0, 60]], "attack_a": [[w, w + 2]]}, true), w, _attacking)


func test_climb_rope_float_transitions() -> void:
	# the climb onto a ledge: a 120 px step to the right (just out of a jump's reach, the hands catch it)
	var step: Rect2 = Rect2(40, FLOOR_Y - 120, 300, 120)
	var climb: Dictionary = {"move_right": [[0, 90]], "jump": [[5, 30]]}
	var base: Array[Dictionary] = await _play(Vector2(0, FLOOR_Y), 90, climb, false, step)
	var m: int = MoveKit.first(base, 1, func(r: Dictionary) -> bool: return String(r["state"]) == "mantle")
	assert_int(m).is_greater(0)
	var p: int = m + 2
	_check("climb -> jump", await _play(Vector2(0, FLOOR_Y), 90, {"move_right": [[0, 90]], "jump": [[5, m + 1], [p, p + 10]]}, false, step), p,
		func(r: Dictionary, _pv: Dictionary) -> bool: return String(r["state"]) == "air" and float(r["vy"]) < -100.0)
	_check("climb -> attack", await _play(Vector2(0, FLOOR_Y), 90, {"move_right": [[0, 90]], "jump": [[5, 30]], "attack_a": [[p, p + 2]]}, false, step), p, _attacking)
	_check("climb -> dash away", await _play(Vector2(0, FLOOR_Y), 90, {"move_right": [[0, p]], "move_left": [[p, 90]], "jump": [[5, 30]], "dash": [[p, p + 2]]}, false, step), p, _dashing)
	# the rope: hold on a wall, then each way out
	var wall: Rect2 = Rect2(120, FLOOR_Y - 300, 60, 290)
	var rope: Dictionary = {"relics": ["line"], "aim": [[0, 110, 120, FLOOR_Y - 90]]}
	var g: int = 60
	_check("hang -> jump", await _play(Vector2(0, FLOOR_Y), 90, {"grapple": [[8, 10]], "jump": [[g, g + 6]]}, false, wall, rope), g, _rose)
	_check("hang -> dash", await _play(Vector2(0, FLOOR_Y), 90, {"grapple": [[8, 10]], "dash": [[g, g + 2]]}, false, wall, rope), g, _dashing)
	_check("hang -> attack (on the rope)", await _play(Vector2(0, FLOOR_Y), 90, {"grapple": [[8, 10]], "attack_a": [[g, g + 2]]}, false, wall, rope), g,
		func(r: Dictionary, _pv: Dictionary) -> bool: return bool(r["busy"]))
	# the float
	var f: int = 40
	_check("float -> dash", await _play(Vector2(0, FLOOR_Y - 300), 70, {"jump": [[10, 70]], "dash": [[f, f + 2]]}), f, _dashing)
	_check("float -> attack", await _play(Vector2(0, FLOOR_Y - 300), 70, {"jump": [[10, 70]], "attack_a": [[f, f + 2]]}), f, _attacking)
	_check("float -> drift", await _play(Vector2(0, FLOOR_Y - 300), 70, {"jump": [[10, 70]], "move_right": [[f, 70]]}), f, _moved_x)

