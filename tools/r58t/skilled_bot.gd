extends RefCounted
## Run 58 T: the SKILLED bot (docs/goal58/TUTORIAL_DESIGN.md v3 section 4): each lesson's solution with no pause, the pressure beat on its
## first window. It is the walk's tutorial player BY PATH (Run 23 lesson 4): rooms/story/tutorial58/tutorial58.gd's bot_tick() loads this
## file (res://tools/r58t/skilled_bot.gd) and calls tick() every physics tick while the lessons run; the inherited spar bot plays the spar.
## It reads the lessons' own state (the lit step, the pieces) and presses keys with Input.action_press, as a player's hands would.
## Timeline: `R58T lesson <n> <id> <s> (+<room to room s>)` printed as each gate opens (and kept in `timeline`).

var scene: Node2D = null
var lessons: R58Lessons = null
var hero: Hero = null
var t: int = 0
var timeline: Array[String] = []
var _held: Dictionary = {}
var _jump_f: int = 0  ## ticks the jump is still held
var _down_f: int = 0
var _last_room: int = -1
var _room_t0: int = 0
var _opened_seen: Dictionary = {}
var _wait: int = 0
var _c2_from_b: bool = false
var _air_pressed: bool = false  ## R59T: the air room's one press this jump


func attach(s: Node2D) -> void:
	scene = s
	lessons = s.get(&"lessons") as R58Lessons
	hero = s.get(&"hero") as Hero


func _hold(a: StringName, on: bool) -> void:
	if on and _held.has(a) and not Input.is_action_pressed(a):
		Input.action_press(a)  # R59T: a window that lost focus released every action (lane F's first10 walk stood still in MOVE): pressed again
	if on and not _held.has(a):
		Input.action_press(a)
		_held[a] = true
	elif not on and _held.has(a):
		Input.action_release(a)
		_held.erase(a)


func release() -> void:
	for a: StringName in _held.keys():
		Input.action_release(a)
	_held.clear()


func _x0(i: int) -> float:
	return 640.0 * float(i)


## Walk toward world x `tx`; true once his centre is within `tol`. Releases a little early so the run's skid stops him on it.
func _go_to(tx: float, tol: float = 4.0) -> bool:
	var dx: float = tx - hero.global_position.x
	var near: bool = absf(dx) <= tol
	var brake: float = 12.0 if hero.is_on_floor() else 0.0
	_hold(&"move_right", dx > tol + brake * 0.0 and not near and dx > brake)
	_hold(&"move_left", dx < -tol and not near and dx < -brake)
	if not near and absf(dx) <= brake and absf(hero.velocity.x) < 30.0:
		_hold(&"move_right", dx > 0.0 and t % 3 == 0)
		_hold(&"move_left", dx < 0.0 and t % 3 == 0)
	if hero.is_on_floor() and hero.is_on_wall() and absf(dx) > tol + 8.0:
		_jump(24)  # a step, a block or a ledge in the way: over it (a held jump: a 95 px ledge needs it)
	return near and absf(hero.velocity.x) < 70.0


func _jump(hold_f: int) -> void:
	if _jump_f <= 0 and hero.is_on_floor():
		_jump_f = hold_f


func tick() -> void:
	t += 1
	if scene == null or lessons == null or hero == null:
		return
	for a: StringName in [&"attack_a", &"attack_b", &"parry", &"dash", &"interact"]:
		_hold(a, false)  # taps: one tick down
	if _jump_f > 0:
		_jump_f -= 1
	_hold(&"jump", _jump_f > 0)
	if _down_f > 0:
		_down_f -= 1
	_hold(&"move_down", _down_f > 0)
	var i: int = int(scene.get(&"cur_room"))
	_timeline(i)
	# the pointer ahead of him by default (a mouse player's cursor sits where he looks): a pointer left on an earlier room's target turned
	# every blow away from the COMBO post in the BEGIN walk (the final walk, 16:05); a handler that aims (a target, a sack, a post) moves it
	hero.input.mouse_override = hero.global_position + Vector2(float(hero.facing) * 60.0, -28.0 - float(t % 2))
	if int(scene.get(&"_restart_f")) >= 0:
		release()  # the restart's lock: a key held through it must be pressed again after it (as a player's would)
		_jump_f = 0
		_down_f = 0
		return
	var gates: Array = scene.get(&"gates") as Array
	if i < 0 or i >= gates.size():
		return
	var g: R58Gate = gates[i] as R58Gate
	if g.is_open():
		_hold(&"move_left", false)
		var exit_x: float = _x0(i) + 700.0
		_hold(&"move_right", true)
		if hero.is_on_floor() and hero.is_on_wall():
			_jump(14)  # a step up at a room's edge (rooms 4-5 sit 24 px lower)
		return
	var cs: Array = lessons.cur_step(i)
	if cs.is_empty():
		return
	var pid: String = String(cs[0])
	if lessons.stepped(i):  # R59T: the R59 table: play the step by its judge
		_tick_step(i, pid, lessons.judge_of(i))
		return
	match lessons.room_id(i):
		"move":
			var m: R58Trainers.Mark = lessons.piece(i, pid) as R58Trainers.Mark
			if pid == "M":
				var bag: R58Trainers.RedBag = lessons.bags[i] as R58Trainers.RedBag
				if bag != null and bag.armed and bag.phase != &"rest" and absf(hero.global_position.x - m.global_position.x) > 20.0:
					_go_to(m.global_position.x - 70.0, 6.0)  # wait beside it for the bag to come to rest
					return
			_go_to(m.global_position.x, 3.0)
		"jump":
			_tick_jump(i, pid)
		"jump_across":
			_tick_across(i, pid)
		"hold_jump":
			_tick_hold(i, pid)
		"drop":
			_tick_drop(i, pid)
		"attack", "weapon":
			_tick_attack(i, pid)
		"combo":
			_tick_combo(i, pid)
		"exam2":
			match pid:
				"T":
					_tick_attack(i, pid)
				"post":
					_tick_combo(i, pid)
				"S":
					_tick_air(i, pid)
				"gold":
					_tick_parry(i, lessons.piece(i, "gold") as R58Trainers.GoldPost, 530.0)
		"air_attack":
			_tick_air(i, pid)
		"dash":
			_tick_dash(i, pid)
		"parry":
			_tick_parry(i, lessons.piece(i, "gold") as R58Trainers.GoldPost, 370.0)
		"exam":
			_tick_exam(i, pid)
		"touch":
			_tick_touch(i, pid)
		"course":
			_tick_course(i, pid)
		"special":
			_tick_special(i)


func _timeline(i: int) -> void:
	if i != _last_room:
		_last_room = i
		_room_t0 = t
	if t - _room_t0 > 1200 and (t - _room_t0) % 300 == 0 and lessons != null:  # a room that holds the bot over 20 s: say what it sees
		var ev: Array[String] = lessons.events.slice(-6)
		print("R58T slow room %d %s step %s pos %s facing %d state %s aim %s string %d events %s" % [i, lessons.room_id(i), lessons.cur_step(i), hero.global_position.round(), hero.facing, hero.state, hero.input.aim_source, lessons._string, ev])
	var gates: Array = scene.get(&"gates") as Array
	for k: int in gates.size():
		if (gates[k] as R58Gate).is_open() and not _opened_seen.has(k):
			_opened_seen[k] = true
			var enter_f: int = int((scene.get(&"room_enter_f") as Array)[k])
			var open_f: int = int((scene.get(&"room_open_f") as Array)[k])
			var line: String = "R58T lesson %d %s %.1f" % [k + 1, lessons.room_id(k), float(open_f - enter_f) / 60.0]
			timeline.append(line)
			print(line)


func _tick_jump(i: int, pid: String) -> void:
	if pid == "log":
		var lg: R58Trainers.Log = lessons.logs[i] as R58Trainers.Log
		var spot: float = _x0(i) + 245.0  # on the floor between blocks A and B
		if not hero.is_on_floor() or absf(hero.global_position.y - lessons.floor_of(i)) > 2.0:
			_go_to(spot, 6.0)
			if hero.is_on_floor() and absf(hero.global_position.x - spot) <= 8.0:
				_go_to(spot + 60.0, 6.0)  # still on a block: step off it
			return
		if not _go_to(spot, 6.0):
			return
		if lg != null and lg.phase == &"roll" and lg.global_position.x - hero.global_position.x < 70.0 and lg.global_position.x > hero.global_position.x:
			_jump(18)
		return
	var m: R58Trainers.Mark = lessons.piece(i, pid) as R58Trainers.Mark
	if pid == "B2":  # block to block, back: from C's top over to B without touching the floor
		var cm: R58Trainers.Mark = lessons.piece(i, "C") as R58Trainers.Mark
		var on_c: bool = hero.is_on_floor() and absf(hero.global_position.y - cm.global_position.y) < 3.0 and cm.contains_x(hero.global_position.x)
		if not hero.is_on_floor():
			if _c2_from_b:
				var dxb: float = m.global_position.x - hero.global_position.x
				_hold(&"move_right", dxb > 4.0)
				_hold(&"move_left", dxb < -4.0)
			return
		_c2_from_b = false
		if on_c:
			_hold(&"move_right", false)
			_hold(&"move_left", true)
			if hero.global_position.x <= cm.global_position.x - 6.0:
				_jump(24)
				_c2_from_b = true
			return
		_go_to(cm.global_position.x, 3.0)  # onto C first
		return
	if pid == "C2":  # block to block: up on B, then from B's right edge over to C without touching the floor
		var bm: R58Trainers.Mark = lessons.piece(i, "B") as R58Trainers.Mark
		var on_b: bool = hero.is_on_floor() and absf(hero.global_position.y - bm.global_position.y) < 3.0 and bm.contains_x(hero.global_position.x)
		if not hero.is_on_floor():
			if _c2_from_b:  # steer onto C's top (it is only 40 px wide)
				var dxc: float = m.global_position.x - hero.global_position.x
				_hold(&"move_right", dxc > 4.0)
				_hold(&"move_left", dxc < -4.0)
			return
		_c2_from_b = false
		if on_b:
			_hold(&"move_left", false)
			_hold(&"move_right", true)
			if hero.global_position.x >= bm.global_position.x + 6.0:
				_jump(24)
				_c2_from_b = true
			return
		_go_to(bm.global_position.x, 3.0)  # onto B (a wall in the way is hopped by _go_to)
		return
	var on_top: bool = hero.is_on_floor() and absf(hero.global_position.y - m.global_position.y) < 3.0
	if on_top:
		_go_to(m.global_position.x, 3.0)
		return
	var side: float = -1.0 if hero.global_position.x < m.global_position.x else 1.0
	var run_from: float = m.global_position.x + side * 46.0
	if hero.is_on_floor() and absf(hero.global_position.y - lessons.floor_of(i)) > 3.0:
		_go_to(m.global_position.x + side * 120.0, 6.0)  # off the other block first
		return
	if absf(hero.global_position.x - run_from) <= 8.0 and hero.is_on_floor():
		_jump(16)
	_go_to(m.global_position.x, 3.0) if not hero.is_on_floor() else _go_to(run_from if absf(hero.global_position.x - run_from) > 8.0 else m.global_position.x, 3.0)


func _tick_across(i: int, pid: String) -> void:
	var m: R58Trainers.Piece = lessons.piece(i, pid)
	var pit: Array = m.get_meta(&"pit") as Array
	var dir: int = int(m.get_meta(&"dir"))
	var a: float = _x0(i) + float(pit[0])
	var b: float = _x0(i) + float(pit[1])
	var near_lip: float = a if dir > 0 else b
	var start: float = near_lip - float(dir) * 50.0
	for q: Variant in (lessons.rooms[i] as Dictionary).get("pits", []) as Array:  # never a run-up spot inside another pit
		var qa: Array = q as Array
		if start >= _x0(i) + float(qa[0]) - 6.0 and start <= _x0(i) + float(qa[1]) + 6.0:
			start = (_x0(i) + float(qa[1]) + 10.0) if dir > 0 else (_x0(i) + float(qa[0]) - 10.0)
	var hx: float = hero.global_position.x
	var on_near: bool = (hx < a) if dir > 0 else (hx > b)
	if not hero.is_on_floor():
		_hold(&"move_right", dir > 0)
		_hold(&"move_left", dir < 0)
		return
	if not on_near:
		_go_to(start, 8.0)
		return
	var bag: R58Trainers.RedBag = lessons.bags[i] as R58Trainers.RedBag
	if bag != null and bag.armed and pid == "P3R" and bag.phase != &"rest":
		_go_to(start, 8.0)
		return
	_hold(&"move_right", dir > 0)
	_hold(&"move_left", dir < 0)
	if absf(hx - near_lip) <= 14.0:
		_jump(20)


func _tick_hold(i: int, pid: String) -> void:
	# R63W begin: WORLD > R63 YARD: JUMP's third lamp, the pale terrace (T1 a held jump from the floor, T2 the lamp, the gate at T2's top)
	if pid == "HJ":
		_r63_terrace(i)
		return
	# R63W end
	if pid == "H0":
		var hm0: R58Trainers.Piece = lessons.piece(i, "H0")
		if hero.is_on_floor() and _go_to(hm0.global_position.x, 4.0):
			_jump(30)
		return
	var m: R58Trainers.Piece = lessons.piece(i, pid)
	var lx0: float = _x0(i) + float(m.get_meta(&"x0"))
	var lx1: float = _x0(i) + float(m.get_meta(&"x1"))
	var spot: float = 0.0
	var toward: int = 1
	if pid == "H0":
		var hm: R58Trainers.Piece = lessons.piece(i, "H0")
		if hero.is_on_floor() and _go_to(hm.global_position.x, 4.0):
			_jump(30)
		return
	match pid:
		"C0":
			spot = lx0 - 8.0
			toward = 1
			if hero.global_position.x > lx1:
				spot = lx1 + 8.0  # came round it: climb from its right side
				toward = -1
		"L1":
			spot = lx0 - 8.0  # in the 20 px between L2's end and L1's face: not under L2
			toward = 1
		"L2":
			var l1: R58Trainers.Piece = lessons.piece(i, "L1")
			spot = _x0(i) + float(l1.get_meta(&"x0")) + 6.0  # L1's left end: L2's face is 20 px to the left, over the gap
			toward = -1
		_:
			spot = lx1_of(i, "L2") - 6.0  # L2's right end: L3's face is 20 px to the right
			toward = 1
	if not hero.is_on_floor():
		_hold(&"move_right", toward > 0)
		_hold(&"move_left", toward < 0)
		return
	if pid == "L3":
		var bag: R58Trainers.RedBag = lessons.bags[i] as R58Trainers.RedBag
		if bag != null and bag.armed and bag.phase != &"rest":
			_go_to(spot - 30.0, 6.0)
			return
	if _go_to(spot, 5.0):
		_jump(24)
		_hold(&"move_right", toward > 0)
		_hold(&"move_left", toward < 0)


# R63W begin
func _r63_terrace(i: int) -> void:
	if not hero.is_on_floor():
		_hold(&"move_right", true)
		_hold(&"move_left", false)
		return
	var y: float = hero.global_position.y
	var face: float = _x0(i) + float(R63Yard.T1[0]) if y > float(R63Yard.T1[1]) + 3.0 else _x0(i) + float(R63Yard.T2[0])
	if y <= R63Yard.T2_TOP + 3.0:
		_hold(&"move_right", true)  # on top: the gate
		return
	if _go_to(face - 10.0, 5.0):
		_jump(26)
		_hold(&"move_right", true)


# R63W end
func lx1_of(i: int, pid: String) -> float:
	return _x0(i) + float(lessons.piece(i, pid).get_meta(&"x1"))


func _tick_drop(i: int, pid: String) -> void:
	var m: R58Trainers.Piece = lessons.piece(i, pid)
	if not hero.is_on_floor():
		return
	if absf(hero.global_position.y - m.global_position.y) > 3.0:
		return
	if pid == "D2":
		var bag: R58Trainers.RedBag = lessons.bags[i] as R58Trainers.RedBag
		if bag != null and bag.armed and bag.phase == &"rest":
			pass
	if _go_to(m.global_position.x, 6.0):
		_down_f = 10


func _tick_attack(i: int, pid: String) -> void:
	var p: R58Trainers.Struck = lessons.piece(i, pid) as R58Trainers.Struck
	if p != null:  # the pointer on the target (a 1 px wobble: the sampler counts a pointer that moved), as a mouse player aims
		hero.input.mouse_override = p.global_position + Vector2(0.0, -20.0 - float(t % 2))
	if lessons.pressure(i) and not _bag_resting(i) and absf(hero.global_position.x - p.global_position.x) > 60.0:
		_go_to(p.global_position.x - 90.0, 6.0)
		return
	var px: float = p.global_position.x
	var side: float = -1.0 if hero.global_position.x < px else 1.0
	var spot: float = px + side * 20.0
	if hero.global_position.x > px and pid == "T2":
		spot = px + 20.0
	if _go_to(spot, 5.0):
		var face: int = 1 if px > hero.global_position.x else -1
		if hero.facing != face:
			_hold(&"move_right", face > 0)
			_hold(&"move_left", face < 0)
			return
		if p is R58Trainers.Pulley and (p as R58Trainers.Pulley).base_y - p.position.y > 14.0:
			return
		if t % 10 == 0:
			_hold(&"attack_a", true)


func _face(face: int) -> bool:
	if hero.facing != face:
		_hold(&"move_right", face > 0)
		_hold(&"move_left", face < 0)
		return false
	return true


func _bag_resting(i: int) -> bool:
	var bag: R58Trainers.RedBag = lessons.bags[i] as R58Trainers.RedBag
	return bag == null or not bag.armed or bag.phase == &"rest" or (bag.phase == &"tell" and bag.phase_f < 6)


func _tick_combo(i: int, pid: String = "post") -> void:
	var post: R58Trainers.Piece = lessons.piece(i, pid)
	var px: float = post.global_position.x
	hero.input.mouse_override = post.global_position + Vector2(0.0, -30.0 - float(t % 2))  # the pointer on the post
	var side: float = -1.0 if hero.global_position.x < px else 1.0
	if not _go_to(px + side * 22.0, 4.0):
		return
	if not _face(-int(side)):
		return
	if lessons.pressure(i) and not _bag_resting(i) and lessons._string == 0:
		return
	if t % 12 == 0:
		_hold(&"attack_a", true)


func _tick_air(i: int, pid: String) -> void:
	if pid == "S5":
		pid = "S5a"  # the pair: jump just before the first, kick through both
	var sk: R58Trainers.Sack = lessons.piece(i, pid) as R58Trainers.Sack
	var sx: float = sk.global_position.x + sk._dx
	hero.input.mouse_override = Vector2(sx, sk.bottom_y() - 12.0 - float(t % 2))  # the pointer on the sack
	var side: float = -1.0 if hero.global_position.x < sx else 1.0
	var spot: float = sx + side * 14.0
	if hero.is_on_floor():
		_air_pressed = false
		if pid == "S3":  # meet the swinging sack at the middle of its pass: jump ~20 ticks before it crosses its rest point
			if _go_to(sk.global_position.x - 14.0, 5.0) and _face(1) and sk.tick % (sk.period / 2) == sk.period / 2 - 20:
				_jump(22)
			return
		if _go_to(spot, 5.0) and _face(-int(side)):
			_jump(26)
		return
	if lessons.stepped(i):  # R59T: one deliberate press a jump (the R59 air judge never counts a mash)
		if hero.velocity.y > -120.0 and not _air_pressed:
			_air_pressed = true
			_hold(&"attack_a", true)
		return
	if hero.velocity.y > -120.0 and t % 3 == 0:
		_hold(&"attack_a", true)


func _tick_dash(i: int, pid: String) -> void:
	var m: R58Trainers.Piece = lessons.piece(i, pid)
	if pid == "DB":  # a ground dash past the swinging bag: wait left of it, dash right as its swing starts
		var bag2: R58Trainers.RedBag = lessons.piece(i, "bag2") as R58Trainers.RedBag
		var start_x: float = m.global_position.x - 70.0  # out of the bag's sweep, on the floor past the pit
		if hero.global_position.x < _x0(i) + 430.0:
			_tick_dash(i, "DR")  # on the near side of the pit: across it first (a jump and an air dash)
			return
		if hero.global_position.x > m.global_position.x + 10.0 or not hero.is_on_floor():
			_go_to(start_x, 6.0)
			return
		if not _go_to(start_x, 6.0):
			return
		if bag2 != null and bag2.phase == &"swing" and bag2.phase_f <= 3:
			_hold(&"move_right", true)
			_hold(&"dash", true)
		return
	var pit: Array = m.get_meta(&"pit") as Array
	var dir: int = int(m.get_meta(&"dir"))
	var a: float = _x0(i) + float(pit[0])
	var b: float = _x0(i) + float(pit[1])
	var near_lip: float = a if dir > 0 else b
	var hx: float = hero.global_position.x
	var on_near: bool = (hx < a) if dir > 0 else (hx > b)
	if not hero.is_on_floor():
		_hold(&"move_right", dir > 0)
		_hold(&"move_left", dir < 0)
		if hero.velocity.y > -60.0 and hero.state != &"dash" and not lessons._dashed:
			_hold(&"dash", true)
		return
	if not on_near:
		_go_to(near_lip - float(dir) * 60.0, 8.0)
		return
	if pid in ["DR2", "DL2"] and not _bag_resting(i):
		_go_to(near_lip - float(dir) * 60.0, 8.0)
		return
	_hold(&"move_right", dir > 0)
	_hold(&"move_left", dir < 0)
	if absf(hx - near_lip) <= 12.0:
		_jump(22)


## Stand at `spot_x` (room-local) facing the post; dodge its RED sweep by stepping back; parry its GOLD swing 8 ticks before it lands.
func _tick_parry(i: int, gp: R58Trainers.GoldPost, spot_x: float) -> void:
	if gp == null:
		return
	hero.input.mouse_override = gp.global_position + Vector2(0.0, -30.0 - float(t % 2))
	var spot: float = _x0(i) + spot_x
	if gp.phase in [&"red_tell", &"red_swing"]:
		_go_to(gp.global_position.x - gp.reach - 40.0, 4.0)
		return
	if not _go_to(spot, 4.0):
		return
	if not _face(1 if gp.global_position.x > hero.global_position.x else -1):
		return
	if gp.phase == &"tell" and gp.phase_f == gp.tell_f - 3:  # the perfect window is the guard's first 6 ticks
		_hold(&"parry", true)


func _tick_exam(i: int, pid: String) -> void:
	var gp: R58Trainers.GoldPost = lessons.piece(i, "gold") as R58Trainers.GoldPost
	var hx: float = hero.global_position.x - _x0(i)
	match pid:
		"S":
			var sk: R58Trainers.Sack = lessons.piece(i, "S") as R58Trainers.Sack
			if hero.is_on_floor():
				if hx > 300.0:
					_go_to(_x0(i) + 60.0, 8.0)  # back to the near side (over the pit is the only way to the sack)
					return
				_hold(&"move_right", true)
				if hx >= 100.0:
					_jump(24)
				return
			_hold(&"move_right", true)
			if absf(hero.global_position.x - sk.global_position.x) < 30.0 and t % 3 == 0:
				_hold(&"attack_a", true)
			if hero.velocity.y > -40.0 and hx > 200.0 and hero.state != &"dash":
				_hold(&"dash", true)
		"drop":
			if hero.is_on_floor() and hx < 300.0 and absf(hero.global_position.y - 320.0) < 3.0:
				_hold(&"move_right", true)  # on the near floor after a restart: across again
				if hx >= 100.0:
					_jump(24)
				return
			if not hero.is_on_floor():
				_hold(&"move_right", hx < 330.0)
				if hero.velocity.y > -40.0 and hx < 300.0 and hero.state != &"dash":
					_hold(&"dash", true)
				return
			if hero.global_position.y > 300.0 and hx > 340.0:
				return  # already in the pocket below the layer (the lamp is the lessons' to light)
			if _go_to(_x0(i) + 444.0, 4.0):
				_down_f = 10
		"gold":
			_tick_parry(i, gp, 500.0)


func _tick_special(i: int) -> void:
	var ip: R58Trainers.IronPost = lessons.piece(i, "iron") as R58Trainers.IronPost
	var ho: R58Hollow = lessons.hollows[i] as R58Hollow
	var gp: R58Trainers.GoldPost = lessons.piece(i, "gold") as R58Trainers.GoldPost
	var mm: ManaMomentum = hero.combat.momentum
	var earned: int = lessons.earned_since(i)
	var cost: float = hero.combat.special_cost() if hero.combat.has_method(&"special_cost") else 25.0
	var ranged: bool = Story.picked in [&"magic", &"bow"]
	if lessons.reps[i] == 0 or (earned >= lessons.EARN_MIN and hero.combat.mana >= cost):
		hero.input.mouse_override = ip.global_position + Vector2(0.0, -30.0 - float(t % 2))  # the pointer on the post (the special faces it)
		var side: float = -1.0 if hero.global_position.x < ip.global_position.x else 1.0
		var stand: float = ip.global_position.x + side * (160.0 if ranged else 70.0)  # the sword's special is a DASH and a cut: it needs room to land the cut on the post
		if not _go_to(stand, 6.0) or not _face(-int(side)):
			return
		if lessons.pressure(i) and not _bag_resting(i):
			return
		if t % 30 == 0:
			_hold(&"attack_b", true)
		return
	if Story.picked == &"magic" and gp != null:
		_tick_parry(i, gp, 500.0)  # magic's bolt only pays itself back: the gold beat's +10 refills
		return
	if ho != null:
		hero.input.mouse_override = ho.global_position + Vector2(0.0, -24.0 - float(t % 2))
		var hx: float = ho.global_position.x
		var hs: float = -1.0 if hero.global_position.x < hx else 1.0
		if _go_to(hx + hs * (120.0 if ranged else 22.0), 6.0) and _face(-int(hs)) and t % 12 == 0:
			_hold(&"attack_a", true)


func _tick_touch(i: int, pid: String) -> void:
	var u: R58Trainers.Piece = lessons.piece(i, pid)
	if u == null:
		return
	if pid == "bell" and not _bag_resting(i) and absf(hero.global_position.x - u.global_position.x) > 24.0:
		_go_to(u.global_position.x - 60.0, 6.0)
		return
	if _go_to(u.global_position.x, 6.0) and hero.is_on_floor() and absf(hero.global_position.y - u.global_position.y) <= 4.0 and t % 10 == 0:
		_hold(&"interact", true)


func _tick_course(i: int, pid: String) -> void:
	match pid:
		"H":
			var hm: R58Trainers.Piece = lessons.piece(i, "H")
			if hero.is_on_floor() and _go_to(hm.global_position.x, 4.0):
				_jump(30)
		"K":
			var m: R58Trainers.Piece = lessons.piece(i, "K")
			var lx0: float = _x0(i) + float(m.get_meta(&"x0"))
			if not hero.is_on_floor():
				_hold(&"move_right", true)
				return
			if hero.global_position.x > lx0 + 4.0 and absf(hero.global_position.y - lessons.floor_of(i)) < 3.0:
				_go_to(lx0 - 40.0, 6.0)  # past it on the floor: back to its face
				return
			if _go_to(lx0 - 8.0, 5.0):
				_jump(26)
				_hold(&"move_right", true)
		"D":
			var dm: R58Trainers.Piece = lessons.piece(i, "D")
			if hero.is_on_floor() and absf(hero.global_position.y - dm.global_position.y) < 3.0:
				if _go_to(dm.global_position.x, 6.0):
					_down_f = 10
			elif hero.is_on_floor():
				_go_to(_x0(i) + 150.0, 6.0)  # down on the floor too early: back to the block (the bot climbs again)
		"P":
			var hx: float = hero.global_position.x - _x0(i)
			if not hero.is_on_floor():
				_hold(&"move_right", true)
				if hero.velocity.y > -60.0 and hero.state != &"dash" and not lessons._dashed:
					_hold(&"dash", true)
				return
			if hx > 580.0:
				return
			if not _bag_resting(i):
				_go_to(_x0(i) + 340.0, 8.0)
				return
			_hold(&"move_right", true)
			if hx >= 388.0:
				_jump(22)


# R59T begin: the R59 table (docs/goal59/TUTORIAL_PASS.md): each step played by its judge, the Run 58 handlers reused.
func _tick_step(i: int, pid: String, judge: String) -> void:
	match judge:
		"stand":
			var m: R58Trainers.Mark = lessons.piece(i, pid) as R58Trainers.Mark
			if pressure_wait(i, m.global_position.x):
				return
			_go_to(m.global_position.x, 3.0)
		"land":
			_tick_jump(i, pid)
		"log":
			var lg: R58Trainers.Log = lessons.logs[i] as R58Trainers.Log
			var spot: float = lg.x_end + 60.0
			if not hero.is_on_floor() or not _go_to(spot, 6.0):
				return
			if lg.phase == &"roll" and lg.global_position.x - hero.global_position.x < 70.0 and lg.global_position.x > hero.global_position.x:
				_jump(18)
		"cross":
			_tick_across(i, pid)
		"rise":
			_tick_hold(i, pid)
		"drop":
			_tick_drop(i, pid)
		"strike":
			_tick_attack(i, pid)
		"string":
			_tick_combo(i, pid)
		"air":
			_tick_air(i, pid)
		"dash":
			_tick_dash(i, pid)
		"parry":
			_tick_thrower(i, lessons.piece(i, pid) as R58Trainers.Thrower, 340.0)
		"use":
			_tick_touch(i, pid)
		"special":
			_tick_special59(i)
		# R60O begin
		"felled":
			_tick_thrall(i, pid)
		# R60O end
		# R61O begin
		"tab":
			tab_step()
		# R61O end


## The pressure beat's bag: wait 70 px short of the spot while it swings.
func pressure_wait(i: int, x: float) -> bool:
	var bag: R58Trainers.RedBag = lessons.bags[i] as R58Trainers.RedBag
	if bag != null and bag.armed and bag.phase != &"rest" and absf(hero.global_position.x - x) > 20.0:
		_go_to(x - 70.0, 6.0)
		return true
	return false


## The thrower: stand at spot_x facing it; jump its red floor shot; parry the gold shot PARRY_LEAD ticks before it reaches him.
var parry_lead: int = 4
# R60O begin
const PARRY_EDGE_TICKS: int = 3  ## Run 60 O: the press this many ticks before the shot's edge meets his hurtbox
# R60O end
func _tick_thrower(i: int, th: R58Trainers.Thrower, spot_x: float) -> void:
	if th == null:
		return
	hero.input.mouse_override = th.global_position + Vector2(0.0, -30.0 - float(t % 2))
	if not _go_to(_x0(i) + spot_x, 4.0) and hero.is_on_floor():
		return
	if not _face(1 if th.global_position.x > hero.global_position.x else -1):
		return
	if th.red_shot != null and is_instance_valid(th.red_shot) and not th.red_shot.gone:
		var rdx: float = th.red_shot.global_position.x - hero.global_position.x
		if rdx > 0.0 and rdx < 40.0:
			_jump(18)
	var sh: R58Trainers.Shot = th.shot
	if sh != null and is_instance_valid(sh) and not sh.gone and not sh.returned:
		var dx: float = sh.global_position.x - (hero.global_position.x + 6.0)
		var spd: float = maxf(absf(sh.vel.x), 0.5)
		# R60O begin
		# Run 60 O (BUGS_O O1): the lead was measured from the shot's CENTRE, so with him at x .888 the shot's edge met his hurtbox ONE tick
		# after the press (the guard not out yet; under the walk's god the shot passed through and the room never opened). Edge to edge,
		# PARRY_EDGE_TICKS before contact: inside the perfect window (6) wherever he stands.
		var hb: Hurtbox = hero.get_node_or_null(^"Hurtbox") as Hurtbox
		if hb != null:
			var gap: float = sh.rect().position.x - hb.global_rect().end.x
			if int(ceil(gap / spd)) == PARRY_EDGE_TICKS:
				_hold(&"parry", true)
			return
		# R60O end
		if int(ceil(dx / spd)) == parry_lead:
			_hold(&"parry", true)


func _tick_special59(i: int) -> void:
	var ip: R58Trainers.IronPost = lessons.piece(i, "iron") as R58Trainers.IronPost
	var ho: R58Hollow = lessons.hollows[i] as R58Hollow
	var earned: int = lessons.earned_since(i)
	var cost: float = hero.combat.special_cost() if hero.combat.has_method(&"special_cost") else 25.0
	var ranged: bool = Story.picked in [&"magic", &"bow"]
	var free_first: bool = lessons._specials_before(i) == 0
	# R63W begin: C4: the lit iron is the step's own; switch to its weapon first (keys 1 / 2 / 3), the bar is full for each
	var cs63: Array = lessons.cur_step(i)
	if not cs63.is_empty() and String(cs63[0]).begins_with("iron_"):
		ip = lessons.piece(i, String(cs63[0])) as R58Trainers.IronPost
		free_first = true
		if ip != null and ip.has_meta(&"weapon"):
			var want: StringName = StringName(ip.get_meta(&"weapon"))
			ranged = want != &"ferrum"
			if hero.combat.weapon != want:
				_hold(&"weapon_%d" % (["ferrum", "arcanum", "sagitta"].find(String(want)) + 1), t % 20 < 4)
				return
	elif bool((lessons.rooms[i] as Dictionary).get("r63_rmb", false)):
		free_first = true  # the bar is full on entry and after each special
	# R63W end
	if free_first or (earned >= lessons.EARN_MIN and hero.combat.mana >= cost):
		hero.input.mouse_override = ip.global_position + Vector2(0.0, -30.0 - float(t % 2))
		var side: float = -1.0 if hero.global_position.x < ip.global_position.x else 1.0
		var stand: float = ip.global_position.x + side * (160.0 if ranged else 70.0)
		if not _go_to(stand, 6.0) or not _face(-int(side)):
			return
		if lessons.pressure(i) and not _bag_resting(i):
			return
		if t % 30 == 0:
			_hold(&"attack_b", true)
		return
	var th: R58Trainers.Thrower = lessons.piece(i, "thrower") as R58Trainers.Thrower
	if Story.picked == &"magic" and th != null and th.active:
		_tick_thrower(i, th, 480.0)  # magic's bolt only pays itself back: the gold shot's +10 refills
		return
	if ho != null:
		hero.input.mouse_override = ho.global_position + Vector2(0.0, -24.0 - float(t % 2))
		var hx: float = ho.global_position.x
		var hs: float = -1.0 if hero.global_position.x < hx else 1.0
		if _go_to(hx + hs * (120.0 if ranged else 22.0), 6.0) and _face(-int(hs)) and t % 12 == 0:
			_hold(&"attack_a", true)
# R59T end


# R59T begin: the R59 spar (N14): a skilled fencer: back off her red tell a few ticks after it shows, step in while she recovers and land
# three blows, never poke her guard. The yard calls it while she spars (tutorial58.gd bot_tick).
var _sp_tell: int = -1
var _sp_press: int = -1000
var _sp_n: int = 0


var _sp_t0: int = -1


func spar_tick() -> void:
	t += 1
	_hold(&"attack_a", false)
	var seren: SerenSpar = scene.get(&"seren") as SerenSpar
	if _sp_t0 < 0:
		_sp_t0 = t
	if seren == null or seren.r59_done():
		if seren != null and _sp_t0 >= 0:
			print("R59T SPAR SKILLED END %.1f s attacks %d blows %d/%d" % [float(t - _sp_t0) / 60.0, seren.r59_attacks, seren.r59_open_blows, seren.r59_guard_blows])
			_sp_t0 = -2
		release()
		return
	var dx: float = seren.global_position.x - hero.global_position.x
	var dist: float = absf(dx)
	var toward: int = 1 if dx > 0.0 else -1
	hero.input.mouse_override = seren.global_position + Vector2(0.0, -28.0 - float(t % 2))
	if seren.state in [&"tell", &"attack"]:
		if _sp_tell < 0:
			_sp_tell = t
		var away: bool = t - _sp_tell >= 6 and dist < 96.0
		_hold(&"move_right", away and toward < 0)
		_hold(&"move_left", away and toward > 0)
		return
	_sp_tell = -1
	var open: bool = seren.state in [&"recover", &"stagger"] or int(seren.get(&"_open_f")) > 0
	if not open:
		_sp_n = 0
		var want: float = 76.0
		_hold(&"move_right", (dist > want + 6.0 and toward > 0) or (dist < want - 10.0 and toward < 0))
		_hold(&"move_left", (dist > want + 6.0 and toward < 0) or (dist < want - 10.0 and toward > 0))
		return
	if dist > 30.0:
		_hold(&"move_right", toward > 0)
		_hold(&"move_left", toward < 0)
		return
	_hold(&"move_right", false)
	_hold(&"move_left", false)
	if hero.facing != toward:
		_hold(&"move_right", toward > 0)
		_hold(&"move_left", toward < 0)
		return
	if t - _sp_press >= 12 and _sp_n < 3:
		_sp_press = t
		_sp_n += 1
		_hold(&"attack_a", true)
# R59T end


# R60O begin
## Run 60 O: the R60 table's living foe (a Root Thrall): close to ~90 px and wait; jump on the coil's last 14 ticks (the low blade passes under);
## strike it while it stands in its lunge (the 54-tick recovery); never strike into the coil (it is braced). The novice inherits it (late once).
func _tick_thrall(i: int, pid: String) -> void:
	var ts: R60ThrallStep = lessons.piece(i, pid) as R60ThrallStep
	if ts == null or ts.enemy == null or not is_instance_valid(ts.enemy) or ts.enemy.dead:
		release()
		return
	# R61O begin: NEXT 1: the Thrall across the DASH room's pit: across it first (the room's own dash)
	if lessons.room_id(i) == "dash" and hero.global_position.x < _x0(i) + 430.0:
		_tick_dash(i, "DR")
		return
	# R61O end
	var e: IchorEnemy = ts.enemy
	var ex: float = e.global_position.x
	hero.input.mouse_override = e.global_position + Vector2(0.0, -24.0 - float(t % 2))  # the pointer on it, as a mouse player aims
	match e.state:
		&"tell":
			_hold(&"move_right", false)
			_hold(&"move_left", false)
			var tell_f: int = maxi(int(e.atk.get("tell_f", 36)), e.min_tell())
			if e.state_f >= tell_f - 14 and hero.is_on_floor():
				_jump(18)
		&"attack":
			pass
		&"recover":
			if _go_to(ex + (-22.0 if hero.global_position.x < ex else 22.0), 8.0) or absf(hero.global_position.x - ex) <= 34.0:
				var face: int = 1 if ex > hero.global_position.x else -1
				if _face(face) and t % 10 == 0:
					_hold(&"attack_a", true)
		_:
			_go_to(ex + (-90.0 if hero.global_position.x < ex else 90.0), 8.0)
# R60O end


# R61O begin
## N18: the Tab step (STORY > R61 YARD): Tab pressed as a key (an InputEventKey, so the book's own input reads it), the book read
## TAB_READ_S seconds, then Tab again. The book PAUSES the game (this bot's tick stops), so the closing press rides a timer that runs
## through the pause (process_always), as a player's hand does.
const TAB_READ_S: float = 1.5
var _tab_press_t: int = -100000
var tab_read_s: float = TAB_READ_S  ## how long the book stays open (a person probe sets a quick double tap)


func tab_step() -> void:
	if t - _tab_press_t < 240 or scene == null:
		return
	_tab_press_t = t
	_tab_key()
	scene.get_tree().create_timer(tab_read_s, true, false, true).timeout.connect(_tab_key)


func _tab_key() -> void:
	if scene == null or not is_instance_valid(scene) or not scene.is_inside_tree():
		return
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_TAB
	e.physical_keycode = KEY_TAB
	e.pressed = true
	Input.parse_input_event(e)
	scene.get_tree().create_timer(0.05, true, false, true).timeout.connect(_tab_key_up)


func _tab_key_up() -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_TAB
	e.physical_keycode = KEY_TAB
	e.pressed = false
	Input.parse_input_event(e)
# R61O end
