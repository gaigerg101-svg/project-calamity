extends Node
## Run 37 lane E: a rough human bot for Rimefang (balance at real damage, never god mode), the Run 28 / Run 36 bots' shape: it plays through the input seam only (Input.action_press /
## release, hero.input.mouse_override) and reads what a player sees: where she is, her pose (the crouch, the raised claws glinting gold, the curl and the ball's colour), the landing patch,
## the roof's cracked columns, the cone's floor strip. A first-timer's pace: a 22-34 tick reaction, a misread 35 % the first time a move is met and 12 % after, it hesitates on 1 press in 3.
## Between moves it walks up to her and hits her where she stands (a jump attack when she is above the floor), and in her pant it never leaves her.

var person: bool = true
var debug: bool = false
var hero: Hero = null
var boss: Rimefang = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hurt_by: Dictionary[String, int] = {}
var moves_seen: Dictionary[String, int] = {}
var died: bool = false
var plan: StringName = &""
var plan_at: int = -1
var plan_wrong: bool = false
var move_t0: int = 0
var parries_tried: int = 0
var _hold: Dictionary[StringName, int] = {}
var _jump_cd: int = 0
var _dash_cd: int = 0
var _parry_cd: int = 0
var _aim_x: float = 0.0


func setup(h: Hero, b: Rimefang, seed_v: int) -> void:
	hero = h
	boss = b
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
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down", &"interact"]:
		Input.action_release(a)
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func _on_move(id: StringName) -> void:
	var seen: int = int(moves_seen.get(String(id), 0))
	moves_seen[String(id)] = seen + 1
	plan = id
	move_t0 = boss.tick
	plan_at = boss.tick + (rng.randi_range(22, 34) if seen == 0 else rng.randi_range(8, 16))  # a person learns the tell after the first time
	plan_wrong = rng.randf() < (0.35 if seen == 0 else 0.12)


func _on_hurt(_p: Vector2, _d: int) -> void:
	var key: String = String(boss.attack_id) if boss.state == &"attack" else "after_" + String(boss.last_attack)
	hurt_by[key] = int(hurt_by.get(key, 0)) + 1
	if debug and key.begins_with("ember_roll"):
		print("R37E HURT %s wrong=%s jump_cd=%d floor=%s hero=(%.0f,%.0f) ball=(%.0f,%.0f) seg=%s mt=%d plan_at=%d tick=%d" % [key, str(plan_wrong), _jump_cd, str(hero.is_on_floor()), hero.global_position.x, hero.global_position.y, boss.global_position.x, boss.global_position.y, str(boss.mv.get("seg")), int(boss.mv.get("t", -1)), plan_at, boss.tick])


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
	_parry_cd = maxi(0, _parry_cd - 1)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -30.0)
	var busy: bool = false
	if boss.state == &"plea":
		_walk_to(boss.global_position.x - 40.0)
		_press(&"attack_a", 2)
		busy = true
	elif boss.state == &"attack" and boss.tick >= plan_at and not plan_wrong:
		var mt: int = int(boss.mv.get("t", -1))  # the move's own clock (her walk up to him is not part of it)
		# a person who has met the breath goes up a plank while she is still walking to her end (she walks there every time)
		if mt < 0 and Rimefang.base_of(plan) == &"frost_breath" and int(moves_seen.get(String(plan), 0)) >= 2:
			mt = 0
		if mt >= 0:
			busy = _answer(plan, mt)
	if not busy:
		_dodge_hazards()
		_fight()
	for a: StringName in _hold.keys():
		var left: int = _hold[a]
		if left > 0:
			Input.action_press(a)
			_hold[a] = left - 1
		else:
			Input.action_release(a)


## The right answer to the move she is in (the person has had its reaction time). True = it is busy answering.
func _answer(id: StringName, t: int) -> bool:
	var base: StringName = Rimefang.base_of(id)
	var hx: float = hero.global_position.x
	match base:
		&"claw_rake":
			# out of the first (red) swipe's reach, then back in for the second: its claws glint gold, parry it just before it lands
			var j: Dictionary = Rimefang.move(id)
			var s1: int = int(j["swipe1_f"])
			var s2: int = int(j["swipe2_f"])
			var dist: float = absf(hx - boss.global_position.x)
			if t < s1 + 6:
				if dist < 80.0:  # just out of the first swipe's reach (66 px), so the way back for the gold one is short
					_walk_to(hx + (60.0 if hx >= boss.global_position.x else -60.0))
				return true
			if t < s2 - 8:
				if dist > 46.0:
					_walk_to(boss.global_position.x + (44.0 if hx >= boss.global_position.x else -44.0))
				return true
			if t >= s2 - 8 and t <= s2 - 4 and _parry_cd == 0 and dist < 72.0:
				_hold[&"attack_a"] = 0
				Input.action_release(&"attack_a")
				_press(&"parry", 3)
				_parry_cd = 40
				parries_tried += 1
			return true
		&"ember_roll":
			var gold: bool = String(Rimefang.move(id).get("colour", "red")) == "gold"
			if boss.pose.begins_with("ball_"):
				if not hero.is_on_floor() and not gold:
					return true  # in the air over it: he holds his ground (walking off in the air keeps him in its way)
				var dx: float = boss.global_position.x - hx
				var dist: float = absf(dx)
				var coming: bool = (dx > 0.0 and boss.facing_f < 0) or (dx < 0.0 and boss.facing_f > 0)
				if gold and coming and dist < 84.0 and dist > 26.0 and _parry_cd == 0 and absf(boss.global_position.y - hero.global_position.y) < 80.0:
					_press(&"parry", 3)
					_parry_cd = 30
					parries_tried += 1
					return true
				if not gold and coming and dist < 165.0 and hero.is_on_floor() and _jump_cd == 0:
					_press(&"jump", 18)
					_jump_cd = 26
					if debug:
						print("R37E JUMP at dist %.0f tick %d hero_y %.0f" % [dist, boss.tick, hero.global_position.y])
					return true
		&"frost_breath":
			# above it: climb the nearest plank (a jump toward it, then stand on it) until the breath is over
			var plank: Rect2 = _nearest_plank()
			if plank.size.x > 0.0:
				_walk_to(plank.get_center().x)
				if absf(hx - plank.get_center().x) < 60.0 and _jump_cd == 0 and hero.global_position.y > plank.position.y - 6.0:
					_press(&"jump", 18)  # the second press in the air is the double jump
					_jump_cd = 18
				return true
		&"icicle_shake":
			# the open column (no roof there) is the safe place
			_walk_to(480.0)
			return true
		&"flame_pounce":
			# off the landing patch, and out of the fire after
			var tgt: Variant = boss.mv.get("target")
			if tgt is Vector2 and absf(hx - (tgt as Vector2).x) < 90.0:
				_walk_to((tgt as Vector2).x + (110.0 if hx >= (tgt as Vector2).x else -110.0))
				return true
		&"wall_leap":
			# the landing streak is where she comes down: step 110 px off it, a dash when she is already flying
			var e: Variant = boss.mv.get("end")
			if e is Vector2 and absf(hx - (e as Vector2).x) < 110.0:
				_walk_to((e as Vector2).x + (130.0 if hx >= (e as Vector2).x else -130.0))
				if boss.pose.begins_with("pounce") and _dash_cd == 0 and absf(boss.global_position.x - hx) < 90.0:
					_press(&"dash", 2)
					_dash_cd = 50
				return true
	return false


func mouse_to_boss() -> void:
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -60.0)


func _nearest_plank() -> Rect2:
	var best: Rect2 = Rect2()
	var bd: float = INF
	for p: Rect2 in boss.platforms:
		if p.position.y < boss.floor_y - 60.0 and p.position.y > boss.roof_y:
			var d: float = absf(p.get_center().x - hero.global_position.x)
			if d < bd:
				bd = d
				best = p
	return best


## Hazards on the floor: a patch of fire, a falling icicle: step off.
func _dodge_hazards() -> void:
	var hx: float = hero.global_position.x
	for n: Node in get_tree().get_nodes_in_group(RimefangHazards.GROUP):
		if n is RimefangHazards.FirePatch:
			var f: RimefangHazards.FirePatch = n as RimefangHazards.FirePatch
			if hx > f.x0 - 10.0 and hx < f.x0 + f.w + 10.0:
				_press(&"move_right" if hx >= f.x0 + f.w * 0.5 else &"move_left", 4)
				return
		elif n is RimefangHazards.Icicle:
			var ic: RimefangHazards.Icicle = n as RimefangHazards.Icicle
			if ic.falling and absf(hx - ic.x) < 22.0:
				_press(&"move_right" if hx >= ic.x else &"move_left", 4)
				return


## Between moves: walk up to her and hit her; jump when she is above him; wait in her pant. While a move runs and the bot has not read it yet (its reaction time) it keeps away from her.
func _fight() -> void:
	var target: Vector2 = boss.global_position + Vector2(0.0, -30.0)
	hero.input.mouse_override = target
	if boss.state == &"intro" or boss.state == &"ignite":
		return
	var dist: float = absf(hero.global_position.x - boss.global_position.x)
	if boss.state == &"attack":
		if dist < 150.0 and not boss.pose.begins_with("cling"):
			_walk_to(hero.global_position.x + (80.0 if hero.global_position.x >= boss.global_position.x else -80.0))
		return
	var stand: float = boss.global_position.x - 38.0 * signf(boss.global_position.x - hero.global_position.x + 0.01)
	if boss.pose.begins_with("cling"):
		stand = boss.global_position.x + float(-boss.wall_side) * 40.0
	_walk_to(stand)
	if dist < 80.0 and absf(hero.global_position.y - boss.global_position.y) < 120.0:
		if boss.global_position.y < hero.global_position.y - 50.0 and _jump_cd == 0 and hero.is_on_floor():
			_press(&"jump", 16)
			_jump_cd = 34
		_press(&"attack_a", 2)
