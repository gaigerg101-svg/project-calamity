extends RefCounted
## Run 59 T (N4, GG: "air attack area is buggy"): a SLOW, person-paced player for the AIR ATTACK room (one command:
## `python tools/r58t/check.py c --bot=res://tools/r59t/person_air.gd --from=<air room> --to=<air room> [--r59=1]`). Like a person: walk
## under the lit sack, stop, wait a second, jump (a medium press), press attack ONCE at a person's moment after takeoff (early 6 / middle 14 /
## late 22 ticks, in turn), land, wait, again. Every attempt prints `R59T AIR try <n> sack <id> press <ticks after takeoff> hit <0|1>
## counted <0|1>`: a hit that did not count, or a natural press that never hits, is the bug a person meets.

var scene: Node2D = null
var lessons: R58Lessons = null
var hero: Hero = null
var t: int = 0
var _held: Dictionary = {}
var _phase: StringName = &"walk"
var _wait: int = 0
var _air_t: int = 0
var _tries: int = 0
var _press_at: int = 6
var _hits0: int = 0
var _lamps0: int = 0
var _sack: String = ""
var _sk: R58Trainers.Sack = null
const PRESS: Array[int] = [6, 14, 22]


func attach(s: Node2D) -> void:
	scene = s
	lessons = s.get(&"lessons") as R58Lessons
	hero = s.get(&"hero") as Hero


func _hold(a: StringName, on: bool) -> void:
	if on:
		Input.action_press(a)  # re-pressed every tick (a window that loses focus releases every action: the lead's 20:42 note)
		_held[a] = true
	elif _held.has(a):
		Input.action_release(a)
		_held.erase(a)


func release() -> void:
	for a: StringName in _held.keys():
		Input.action_release(a)
	_held.clear()


func tick() -> void:
	t += 1
	if scene == null or lessons == null or hero == null:
		return
	_hold(&"attack_a", false)
	var i: int = int(scene.get(&"cur_room"))
	if lessons.room_id(i) != "air_attack" or (lessons.gates[i] as R58Gate).is_open():
		_hold(&"move_right", true)
		return
	var cs: Array = lessons.cur_step(i)
	if cs.is_empty():
		return
	var pid: String = String(cs[0])
	if pid == "S5":
		pid = "S5a"
	var sk: R58Trainers.Sack = lessons.piece(i, pid) as R58Trainers.Sack
	if sk == null:
		return
	hero.input.mouse_override = hero.global_position + Vector2(float(hero.facing) * 60.0, -28.0)  # a keyboard player: the pointer never on the sack
	var sx: float = sk.global_position.x
	match _phase:
		&"walk":
			var spot: float = sx - 22.0 if hero.global_position.x < sx + 30.0 or pid == "S2" else sx + 22.0
			if pid == "S2":
				spot = sx + 22.0
			var dx: float = spot - hero.global_position.x
			_hold(&"move_right", dx > 3.0)
			_hold(&"move_left", dx < -3.0)
			if absf(dx) <= 3.0 and absf(hero.velocity.x) < 10.0:
				var face: int = 1 if sx > hero.global_position.x else -1
				if hero.facing != face:
					_hold(&"move_right", face > 0)
					_hold(&"move_left", face < 0)
					return
				_hold(&"move_right", false)
				_hold(&"move_left", false)
				_phase = &"settle"
				_wait = 60
		&"settle":
			_wait -= 1
			if _wait <= 0:
				_phase = &"jump"
				_air_t = 0
				_press_at = PRESS[_tries % PRESS.size()]
				_hits0 = sk.hits_total
				_sk = sk
				_lamps0 = lessons.reps[i]
				_sack = pid
		&"jump":
			_air_t += 1
			_hold(&"jump", _air_t <= (30 if pid == "S4" else 14))
			if _air_t == _press_at:
				_hold(&"attack_a", true)
			if _air_t > 8 and hero.is_on_floor():
				_hold(&"jump", false)
				_tries += 1
				var hit: int = 1 if _sk.hits_total > _hits0 else 0
				var counted: int = 1 if lessons.reps[i] > _lamps0 else 0
				print("R59T AIR try %d sack %s press %d hit %d counted %d" % [_tries, _sack, _press_at, hit, counted])
				_phase = &"walk"
				_wait = 40
