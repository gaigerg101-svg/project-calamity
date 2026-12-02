extends Node
## Run 59 lane H: the soak's fight bot for the grey box at Cairnspire (loaded BY PATH: Run 23 lesson 4). It reads the SCREEN only (the boss's
## danger_marks(), never the move id): a low mark or a shot near him is jumped, a mark in front of him is left behind him; otherwise in to
## ~40 px and strike. At the plea it KILLS (attack) or SPARES (holds INTERACT) as told; after the end it walks east to the far edge.
## Never named as a class (the soak is a scene that loads it by path).

var hero: Hero = null
var boss: Node2D = null
var arena: Node = null
var spare: bool = false
var far_f: int = 0  ## the soak: for this many ticks he keeps ~200 px away (the lantern's moves and the gold seed come at range)
var hold: Dictionary[StringName, int] = {}
var _t: int = 0
var _jump_cd: int = 0


func setup(h: Hero, b: Node2D, a: Node, spare_it: bool) -> void:
	hero = h
	boss = b
	arena = a
	spare = spare_it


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


func tick() -> void:
	if hero == null or not is_instance_valid(hero) or boss == null or not is_instance_valid(boss):
		return
	_t += 1
	_jump_cd = maxi(0, _jump_cd - 1)
	var st: StringName = boss.get(&"state") as StringName
	if not bool(boss.get(&"started")):
		_walk_to(340.0)
	elif st in [&"kill", &"spare", &"done"]:
		if bool(arena.get(&"east_open")):
			_walk_to(2550.0)
	elif st == &"plea":
		var at: Vector2 = boss.call(&"plea_pos") as Vector2
		if absf(at.x - hero.global_position.x) > 60.0:
			_walk_to(at.x - 40.0 * signf(at.x - hero.global_position.x), 4.0)
		elif spare:
			_press(&"interact", 2)
		elif _t % 20 == 0:
			hero.input.mouse_override = at
			_press(&"attack_a", 3)
	else:
		_fight()
	_apply()


func _fight() -> void:
	var body: Rect2 = Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))
	var bx: float = boss.global_position.x
	for m: Dictionary in boss.call(&"danger_marks") as Array:
		var r: Rect2 = m["rect"] as Rect2
		if not r.grow(14.0).intersects(body):
			continue
		if m["kind"] == &"gold" and m["shape"] == &"shot" and r.get_center().distance_to(body.get_center()) < 22.0:
			_press(&"parry", 3)  # the gold seed: parry it home
			return
		if hero.is_on_floor() and _jump_cd == 0:
			_press(&"jump", 14)
			_jump_cd = 30
		return
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = -1.0
	if _t < far_f:
		var want: float = bx + side * 200.0
		if want < 300.0 or want > 2080.0:
			want = bx - side * 200.0
		_walk_to(want, 12.0)
		return
	_walk_to(bx + side * 40.0, 10.0)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -30.0)
	if _t % 18 == 0 and absf(hero.global_position.x - bx) < 70.0:
		_press(&"attack_a", 3)
