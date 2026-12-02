extends Node
## Run 57 lane W: the walk's fight bot for the new Wasteland boss (R57Arena.r57_bot_tick calls tick() once a walk tick; loaded BY PATH: Run 23 lesson 4).
## It plays like a plain person and reads the SCREEN only (the boss's drawn pose and danger_marks(), never the move id): out of every warn / live mark that
## covers him (a low one is jumped, the ram's stripe is left away from the beast, the belly's bracket is left to the nearer side), otherwise in to ~70 px of
## the hull and strike; it hops a pile it walks into, jumps at the turret now and then (a part break), answers the plea with ATTACK (kill), then walks out east.
## The walk is god mode at DAMAGE x10: the fight is the coverage; an ASSIST is never needed (assists stays 0, printed by the arena's notes).

var hero: Hero = null
var boss: R57Boss = null
var arena: Node = null
var hold: Dictionary[StringName, int] = {}
var assists: int = 0
var _t: int = 0
var _jump_cd: int = 0
var _last_x: float = 0.0
var _stuck_f: int = 0


func setup(h: Hero, b: R57Boss, a: Node) -> void:
	hero = h
	boss = b
	arena = a


func _press(a: StringName, frames: int = 1) -> void:
	hold[a] = maxi(int(hold.get(a, 0)), frames)


func _apply() -> void:
	for a: StringName in hold.keys():
		var left: int = hold[a]
		if left > 0:
			Input.action_press(a)
			hold[a] = left - 1
		else:
			Input.action_release(a)


func release_all() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"interact"]:
		Input.action_release(a)
	hold.clear()


func _walk_to(x: float, tol: float = 6.0) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > tol:
		_press(&"move_right" if dx > 0.0 else &"move_left", 2)
		if absf(hero.global_position.x - _last_x) < 0.4 and hero.is_on_floor():
			_stuck_f += 1
			if _stuck_f >= 10 and _jump_cd == 0:  # a pile in the way: hop it (a person does)
				_press(&"jump", 14)
				_jump_cd = 30
				_stuck_f = 0
		else:
			_stuck_f = 0
	_last_x = hero.global_position.x


func tick() -> void:
	if hero == null or not is_instance_valid(hero) or boss == null or not is_instance_valid(boss):
		return
	_t += 1
	_jump_cd = maxi(0, _jump_cd - 1)
	if not boss.started:
		_walk_to(320.0)  # into the trench: the entrance plays at x 260
	elif boss.state in [&"kill", &"spare", &"done"]:
		if bool(arena.get(&"east_open")):
			_walk_to(1910.0)
	elif boss.state == &"plea":
		# the plea: walk in to within reach of the kneeling hull (its hurtbox is 148 px wide: 80 px from its centre is in reach) and strike; never hop
		# (the 03:13 room step stood 135 s at the plea: the stuck-hop put him on the roof, the roof threw him off, again and again)
		var at: Vector2 = boss.plea_pos()
		if absf(at.x - hero.global_position.x) > 80.0:
			var dx: float = at.x - hero.global_position.x
			_press(&"move_right" if dx > 0.0 else &"move_left", 2)
		if _t % 20 == 0 and absf(at.x - hero.global_position.x) <= 110.0:
			hero.input.mouse_override = at
			_press(&"attack_a", 3)
	else:
		_fight()
	_apply()


func _fight() -> void:
	var body: Rect2 = Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))
	var threat: Dictionary = {}
	for m: Dictionary in boss.danger_marks():
		if (m["rect"] as Rect2).grow(12.0).intersects(body):
			threat = m
			break
	var bx: float = boss.global_position.x
	if not threat.is_empty():
		var r: Rect2 = threat["rect"] as Rect2
		var shape: StringName = threat["shape"] as StringName
		var low: bool = r.position.y >= 296.0 - 30.0 and shape not in [&"belly", &"rings", &"stripe", &"landing", &"fan_spot"]
		if low and hero.is_on_floor() and _jump_cd == 0:
			_press(&"jump", 14)
			_jump_cd = 30
			return
		var away: float = signf(hero.global_position.x - r.get_center().x)
		if shape in [&"stripe", &"plate"]:
			away = signf(hero.global_position.x - bx)
		if away == 0.0:
			away = 1.0 if hero.global_position.x < 872.0 else -1.0
		if (away < 0.0 and hero.global_position.x < 260.0) or (away > 0.0 and hero.global_position.x > 1484.0):
			away = -away  # a seal behind him: the other way (past the mark)
		_walk_to(hero.global_position.x + away * 80.0)
		return
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = -1.0
	_walk_to(bx + side * 70.0, 10.0)
	var turret: bool = not boss.broken_parts().has(&"turret") and (_t / 240) % 2 == 1
	if turret and hero.is_on_floor() and _jump_cd == 0 and absf(hero.global_position.x - bx) < 110.0:
		_press(&"jump", 14)  # up at the turret: a part break is the walk's coverage
		_jump_cd = 40
	hero.input.mouse_override = boss.global_position + Vector2(36.0 * float(boss.facing), -128.0) if turret else boss.global_position + Vector2(0.0, -80.0)
	if _t % 18 == 0:
		_press(&"attack_a", 3)
