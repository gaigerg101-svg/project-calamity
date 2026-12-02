extends Node
## Run 36 lane B: a rough human bot for the rot-root serpent (balance at real damage, never god mode), the Run 28 bot's shape: it plays through the input seam only
## (Input.action_press / release, hero.input.mouse_override) and reads what a player sees: the crack in the floor, the crimson line, the glow where a glob will land, the
## row of cracks, the two holes. A first-timer's pace: a 22-32 tick reaction, a misread 35 % the first time a move is met and 12 % after, it hesitates on 1 of 3 presses.
## Between moves it stands near where the worm last was and hits what is above the floor: the reared head (a jump attack), a lit wound, a bead.

var person: bool = true
var hero: Hero = null
var boss: RotSerpent = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hurt_by: Dictionary[String, int] = {}
var moves_seen: Dictionary[String, int] = {}
var died: bool = false
var plan: StringName = &""
var plan_at: int = -1
var plan_wrong: bool = false
var move_t0: int = 0
var _hold: Dictionary[StringName, int] = {}
var _jump_cd: int = 0
var _dash_cd: int = 0
var _last_x: float = 320.0


func setup(h: Hero, b: Sapheart, seed_v: int) -> void:
	hero = h
	boss = b as RotSerpent
	rng.seed = seed_v
	boss.move_started.connect(_on_move)
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(func(_p: Vector2) -> void: died = true)
	process_physics_priority = -100


func _exit_tree() -> void:
	release_all()
	if Events.hero_hurt.is_connected(_on_hurt):
		Events.hero_hurt.disconnect(_on_hurt)


func release_all() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down"]:
		Input.action_release(a)
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func _on_move(id: StringName) -> void:
	var seen: int = int(moves_seen.get(String(id), 0))
	moves_seen[String(id)] = seen + 1
	plan = id
	move_t0 = boss.tick
	plan_at = boss.tick + rng.randi_range(22, 32)
	plan_wrong = rng.randf() < (0.35 if seen == 0 else 0.12)


func _on_hurt(_p: Vector2, _d: int) -> void:
	var key: String = String(boss.attack_id) if boss.state == &"attack" else "after_" + String(boss.last_attack)
	hurt_by[key] = int(hurt_by.get(key, 0)) + 1


func _press(a: StringName, frames: int = 1) -> void:
	if person and a == &"attack_a" and rng.randi() % 3 == 0:
		return
	_hold[a] = maxi(int(_hold.get(a, 0)), frames)


func _walk_to(x: float) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > 6.0:
		_press(&"move_right" if dx > 0.0 else &"move_left", 2)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero) or boss == null:
		return
	_jump_cd = maxi(0, _jump_cd - 1)
	_dash_cd = maxi(0, _dash_cd - 1)
	var aim: Vector2 = boss.global_position
	if boss.head.y < boss.floor_y:
		aim = boss.head + boss.hdir * RotSerpent.HEAD_AHEAD
	hero.input.mouse_override = aim
	var busy: bool = false
	if boss.state == &"plea":
		_walk_to(boss.head.x - 40.0)
		_press(&"attack_a", 2)
		busy = true
	elif boss.state == &"attack" and boss.tick >= plan_at and not plan_wrong:
		busy = _answer(plan, boss.tick - move_t0)
	if not busy:
		_dodge_globs()
		_fight()
	for a: StringName in _hold.keys():
		var left: int = _hold[a]
		if left > 0:
			Input.action_press(a)
			_hold[a] = left - 1
		else:
			Input.action_release(a)


func _answer(id: StringName, t: int) -> bool:
	var j: Dictionary = RotSerpent.mv(id)
	match id:
		&"erupt":
			# the crack: step off it (its mark x is where the worm stopped) and stand a body-width away
			if boss.sub == 2 or (boss.sub == 3 and t < int(j["tell_f"]) + 60):
				var away: float = -boss.arc_s  # the arch leans one way: a player steps to the other side of the crack
				if absf(hero.global_position.x - boss.mark_x) < 64.0 or hero.global_position.x * boss.arc_s > boss.mark_x * boss.arc_s:
					_walk_to(boss.mark_x + away * 70.0)
					return true
		&"lunge":
			if boss.sub == 3 and boss.line_locked:
				# the locked line: jump it as the bite comes, or step off it
				return _jump_the_line()
			if boss.sub == 4:
				return _jump_the_line()
		&"burst":
			return false
		&"spears":
			# the cracks: find the gap between two spears nearest him and stand in it
			var step: float = float(j.get("step_px", 46))
			if boss.sub >= 1 and t < int(j["tell_f"]) + 40:
				var cx: float = boss.mark_x
				var best: float = hero.global_position.x
				var best_d: float = INF
				for k: int in range(-4, 5):
					var gx: float = cx + (float(k) + 0.5) * step
					var d: float = absf(gx - hero.global_position.x)
					if d < best_d:
						best_d = d
						best = gx
				_walk_to(best)
				return true
		&"arch":
			if boss.sub >= 2 and boss.sub <= 3:
				_walk_to((boss.mark_x + boss.mark_x2) * 0.5)
				return true
	return false


func _jump_the_line() -> bool:
	var hx: float = boss.head.x + boss.hdir.x * RotSerpent.HEAD_AHEAD
	var d: float = absf(hx - hero.global_position.x)
	if boss.sub == 4 and d < 90.0 and _jump_cd == 0 and hero.is_on_floor():
		_press(&"jump", 16)
		_jump_cd = 40
	elif boss.sub == 3:
		_walk_to(hero.global_position.x + (60.0 if boss.head.x < hero.global_position.x else -60.0)) if d < 200.0 else null
	return true


## A glob that will land under him: step away from its glow.
func _dodge_globs() -> void:
	for n: Node in get_tree().get_nodes_in_group(WarnedShot.GROUP):
		var s: WarnedShot = n as WarnedShot
		if s == null or s.impact == Vector2.ZERO:
			continue
		var dx: float = hero.global_position.x - s.impact.x
		if absf(dx) < 30.0:
			_press(&"move_right" if dx >= 0.0 else &"move_left", 4)
			return


## Between moves: hit what is above the floor; else wait near where the worm was.
func _fight() -> void:
	var target: Vector2 = Vector2.ZERO
	var have: bool = false
	if boss.head.y < boss.floor_y - 8.0 and boss.state in [&"idle", &"attack"]:
		target = boss.head + boss.hdir * RotSerpent.HEAD_AHEAD
		have = true
	else:
		for i: int in boss.n_seg:
			if boss.has_wound[i] and boss.wounds_lit and boss.seg_pos[i].y < boss.floor_y - 10.0:
				target = boss.seg_pos[i]
				have = true
				break
		if not have:
			for i: int in boss.n_seg:
				if boss.seg_pos[i].y < boss.floor_y - 14.0:
					target = boss.seg_pos[i]
					have = true
					break
	if not have:
		# nothing above the floor: wait where the dust mound is going (or the middle)
		_walk_to(clampf(boss.head.x, boss.bounds.x + 80.0, boss.bounds.y - 80.0) + (60.0 if hero.global_position.x < boss.head.x else -60.0) if boss.is_under() else (boss.bounds.x + boss.bounds.y) * 0.5)
		return
	_last_x = target.x
	hero.input.mouse_override = target
	var stand: float = target.x - 34.0 * signf(target.x - hero.global_position.x + 0.01)
	_walk_to(stand)
	if absf(hero.global_position.x - target.x) < 70.0:
		if target.y < hero.global_position.y - 40.0 and _jump_cd == 0 and hero.is_on_floor():
			_press(&"jump", 16)
			_jump_cd = 34
		_press(&"attack_a", 2)
