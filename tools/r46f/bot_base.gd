extends Node
## Run 46 lane F: what every fight bot shares: it plays ONLY through the input seam a person uses (Input.action_press / release, hero.input.mouse_override for the aim,
## hero.grapple.aim_point for the hook's aim) and releases every action it touched on exit (Run 45 LEARNED 1).

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"grapple", &"interact"]

var hero: Hero = null
var boss: RimefangR46 = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var debug: bool = false
var _hold: Dictionary[StringName, int] = {}
var counts: Dictionary = {}  ## what it did (report)


func setup(h: Hero, b: RimefangR46, seed_v: int) -> void:
	hero = h
	boss = b
	rng.seed = seed_v * 7 + 3
	process_physics_priority = -100


func _exit_tree() -> void:
	release_all()


func release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_hold.clear()
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null
		if hero.grapple != null:
			hero.grapple.aim_point = null


func press(a: StringName, frames: int = 1) -> void:
	_hold[a] = maxi(int(_hold.get(a, 0)), frames)
	counts[String(a)] = int(counts.get(String(a), 0)) + 1


func release(a: StringName) -> void:
	_hold[a] = 0
	if InputMap.has_action(a):
		Input.action_release(a)


func walk_to(x: float, tol: float = 6.0) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > tol:
		press(&"move_right" if dx > 0.0 else &"move_left", 2)


func apply_input() -> void:
	for a: StringName in _hold.keys():
		var left: int = _hold[a]
		if not InputMap.has_action(a):
			continue
		if left > 0:
			Input.action_press(a)
			_hold[a] = left - 1
		else:
			Input.action_release(a)


func alive() -> bool:
	return hero != null and is_instance_valid(hero) and boss != null and is_instance_valid(boss)


func report() -> Dictionary:
	return counts.duplicate()
