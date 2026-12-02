extends Node
## Run 28 B: a rough human bot for the Sapheart (balance, real damage; never god mode). It plays through the input seam only
## (Input.action_press / release, hero.input.mouse_override) and reads what a player sees: a move starts (Sapheart.move_started, after a
## 15-21 tick reaction), the slit's colour, the spores and the pod on screen, the rain's bare canopy (the lane), the slam's raised root.
## It is not perfect: a jittered reaction, a 25% chance to misread a move it meets for the first time (8% after), parries the pod 60% of the
## time (else steps away), and between moves it walks under the heart and jump-attacks it.
## Per fight it logs: the result, the time, the hits it took by move, the damage it dealt.

const REACT: Vector2i = Vector2i(15, 21)
## Run 31 B: --person=1 (b_balance): a first-timer's pace (GG's 90-150 s is a person's, not this bot's): slower reactions (22-32 ticks), a
## misread 35 % first met / 12 % after, and it hesitates: it only presses attack on 2 of 3 chances.
var person: bool = false
var rain_until: int = -1

var hero: Hero = null
var boss: Sapheart = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hurt_by: Dictionary[String, int] = {}
var moves_seen: Dictionary[String, int] = {}
var ticks: int = 0
var died: bool = false
var plan: StringName = &""
var plan_at: int = -1
var plan_wrong: bool = false
var move_t0: int = 0
var _hold: Dictionary[StringName, int] = {}
var _jump_cd: int = 0
var _dash_cd: int = 0


func setup(h: Hero, b: Sapheart, seed_v: int) -> void:
	hero = h
	boss = b
	rng.seed = seed_v
	boss.move_started.connect(_on_move)
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(func(_p: Vector2) -> void: died = true)
	process_physics_priority = -100  # before the hero samples his input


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
	plan_at = boss.tick + (rng.randi_range(22, 32) if person else rng.randi_range(REACT.x, REACT.y))
	plan_wrong = rng.randf() < ((0.35 if seen == 0 else 0.12) if person else (0.25 if seen == 0 else 0.08))


func _on_hurt(_p: Vector2, _d: int) -> void:
	var key: String = String(boss.attack_id) if boss.state == &"attack" else "after_" + String(boss.last_attack)
	hurt_by[key] = int(hurt_by.get(key, 0)) + 1


func _press(a: StringName, frames: int = 1) -> void:
	if person and a == &"attack_a" and rng.randi() % 3 == 0:
		return  # a person hesitates
	_hold[a] = maxi(int(_hold.get(a, 0)), frames)


func _walk_to(x: float) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > 6.0:
		_press(&"move_right" if dx > 0.0 else &"move_left", 2)


func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero) or boss == null:
		return
	ticks += 1
	_jump_cd = maxi(0, _jump_cd - 1)
	_dash_cd = maxi(0, _dash_cd - 1)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, 30.0)
	var t: int = boss.tick - move_t0
	var busy: bool = false
	if boss.state == &"plea":
		_walk_to(boss.global_position.x - 40.0)
		_press(&"attack_a", 2)
	elif boss.state == &"attack" and boss.tick >= plan_at and not plan_wrong:
		busy = _answer(plan, t)
	if not busy and Sapheart.r31_on() and boss.tick < rain_until and boss.state != &"attack":
		_walk_to(boss.rain_lane)  # the drops still falling: stay in the dry lane
		busy = true
	if not busy and boss.state in [&"idle", &"attack", &"open", &"sag"]:
		_dodge_spores()
		if Sapheart.r31_on() and boss.wide:
			_fight_r31()
		else:
			_fight()
	for a: StringName in _hold.keys():
		var left: int = _hold[a]
		if left > 0:
			Input.action_press(a)
			_hold[a] = left - 1
		else:
			Input.action_release(a)


## The way out of the move it is reading (true = it is busy with it and does not attack now).
func _answer(id: StringName, t: int) -> bool:
	var j: Dictionary = Sapheart.move(id)
	match id:
		&"volley", &"ring", &"spiral":
			# a player backs off to give the fan room to open (its gaps widen with distance), then reads the darts
			if t < int(j["tell_f"]) + 50:
				var away: float = -1.0 if boss.global_position.x > hero.global_position.x else 1.0
				if absf(boss.global_position.x - hero.global_position.x) < 170.0:
					_walk_to(hero.global_position.x + away * 40.0)
				_dodge_spores()
				return true
		&"root_row":
			if Sapheart.r31_on() and _on_ledge() >= 0:
				return false  # Run 31: the roots burst from the floor: on a ledge he is already safe
			if t < int(j["tell_f"]) + 40:
				_walk_to(boss.global_position.x - 40.0)
				return true
		&"slam":
			if t >= int(j["lock_f"]) and t < int(j["tell_f"]) + int(j["active_f"]):
				_walk_to(boss.slam_x + (50.0 if hero.global_position.x >= boss.slam_x else -50.0))
				return true
		&"lance":
			var fire: int = int(j["tell_f"])
			if boss.lance_low and t >= fire - 6 and t <= fire + 2 and _jump_cd == 0:
				_press(&"jump", 14)
				_jump_cd = 30
			return t < fire + int(j["active_f"])
		&"pod":
			var pods: Array[Node] = get_tree().get_nodes_in_group(ForestHazards.GROUP)
			for n: Node in pods:
				var p: ForestHazards.Pod = n as ForestHazards.Pod
				if p == null:
					continue
				var parry: bool = (rng.randi() % 10) < 6 if p.age == 1 else bool(p.get_meta(&"bot_parry", false))
				if p.age == 1:
					p.set_meta(&"bot_parry", parry)
				if parry:
					_walk_to(p.to_pos.x - 24.0 * signf(p.to_pos.x - hero.global_position.x + 0.01))
					if p.age == p.burst_at - 3:
						_press(&"parry", 3)
				else:
					_walk_to(p.to_pos.x + (70.0 if hero.global_position.x >= p.to_pos.x else -70.0))
				return true
		&"swing":
			# Run 30 F: the heart pulls back on its leash: a player runs to the floor's end on the side it pulled toward (the arc is
			# high there) and waits for the passes
			if t < int(j["tell_f"]) + int(j["passes"]) * int(j["pass_f"]):
				var side: float = -boss.swing_side
				_walk_to(boss.rest.x + side * 250.0)
				return true
		&"sweep":
			# Run 30 F: the crack runs along the floor, then the root: a player jumps it as its head comes close
			if t >= int(j["tell_f"]) and boss.sweep_x > boss.bounds.x - 100.0:
				var d: float = (hero.global_position.x - boss.sweep_x) * boss.sweep_dir
				if d > 20.0 and d < 70.0 and _jump_cd == 0 and hero.is_on_floor():
					_press(&"jump", 16)
					_jump_cd = 26
			return false
		&"seeker":
			return false  # Run 31: the bud is cut in _fight_r31 when it comes close (a mana source)
		&"wither":
			# Run 31: the ledge he stands on cracks: a player steps off it (to the floor) before it goes
			if boss.wither_i >= 0 and boss.wither_hot and _on_ledge() == boss.wither_i:
				var r: Rect2 = boss.ledges[boss.wither_i]
				_walk_to(r.position.x - 30.0 if hero.global_position.x < r.get_center().x else r.end.x + 30.0)
				return true
			return false
		&"canopy_drop":
			# Run 31: the canopy shakes: step away from under it; when the ring runs out along the floor, jump its head
			if t < int(j["tell_f"]) + int(j["fall_f"]):
				if absf(hero.global_position.x - boss.drop_x) < 80.0:
					_walk_to(boss.drop_x + (110.0 if hero.global_position.x >= boss.drop_x else -110.0))
					return true
				return false
			if boss.drop_ring >= 0.0 and hero.is_on_floor():
				var d2: float = absf(hero.global_position.x - boss.drop_x) - boss.drop_ring
				if d2 > 14.0 and d2 < 60.0 and _jump_cd == 0:
					_press(&"jump", 16)
					_jump_cd = 26
			return false
		&"rain":
			rain_until = boss.tick + 200  # Run 31: in the wide arena the drops fall ~3 s from the canopy: a player stays in the dry lane while they fall
			if t >= int(j["lock_f"]) and t < int(j["tell_f"]) + 120:
				_walk_to(boss.rain_lane)
				return true
		&"dash", &"triple_dash", &"cage":
			if boss.dash_moving or (boss.dash_wind >= boss.dash_lock_at and boss.dash_plan > 0):
				if _dash_cd == 0 and boss.dash_moving and hero.global_position.distance_to(boss.global_position) < 120.0:
					_press(&"move_right" if boss.global_position.x > hero.global_position.x else &"move_left", 4)
					_press(&"dash", 2)
					_dash_cd = 50
				else:
					_walk_to(hero.global_position.x + (80.0 if boss.global_position.x > hero.global_position.x else -80.0))
				return true
	return false


## Spores close and closing: jump over a low one, or step away from it.
func _dodge_spores() -> void:
	var me: Vector2 = hero.global_position + Vector2(0.0, -20.0)
	for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
		var s: ForestHazards.Spore = n as ForestHazards.Spore
		if s == null:
			continue
		var d: Vector2 = me - s.global_position
		if d.length() < 46.0 and s.vel.dot(d) > 0.0:
			if d.length() < 30.0 and _dash_cd == 0:
				# a player dashes through a spore that is about to land (the dash's invincible ticks)
				_press(&"move_right" if d.x > 0.0 else &"move_left", 3)
				_press(&"dash", 2)
				_dash_cd = 45
			elif s.global_position.y > me.y and _jump_cd == 0:
				_press(&"jump", 10)
				_jump_cd = 30
			else:
				_press(&"move_right" if d.x > 0.0 else &"move_left", 6)
			return


## Between moves: kill a seedling near it, else get under the heart and jump-attack it.
func _fight() -> void:
	for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
		var sd: ForestHazards.Seedling = n as ForestHazards.Seedling
		if sd != null and sd.state != &"dead" and absf(sd.global_position.x - hero.global_position.x) < 50.0:
			hero.input.mouse_override = sd.global_position + Vector2(0.0, -10.0)
			_press(&"attack_a", 2)
			return
	var under: float = boss.global_position.x - 36.0
	_walk_to(under)
	if absf(hero.global_position.x - under) < 40.0:
		if _jump_cd == 0 and hero.is_on_floor():
			_press(&"jump", 16)
			_jump_cd = 34
		_press(&"attack_a", 2)


## Run 31 (R31 SAPHEART REBUILT): the ledge index he stands on (-1 = the floor or the air).
func _on_ledge() -> int:
	if not hero.is_on_floor():
		return -1
	for i: int in boss.ledges.size():
		var r: Rect2 = boss.ledges[i]
		if absf(hero.global_position.y - r.position.y) < 6.0 and hero.global_position.x >= r.position.x - 4.0 and hero.global_position.x <= r.end.x + 4.0:
			return i
	return -1


## Run 31: how a player fights the rebuilt heart. Cut a seeker bud that comes close (+mana). When it is low (the sag, the canopy drop's
## lie, a parried pod's opening, the free flight near the floor) fight it from the floor as before. Else it hangs out of a floor jump's
## reach: climb the low ledge nearest under it and jump-attack it from there.
func _fight_r31() -> void:
	for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
		var b: ForestHazards.Bud = n as ForestHazards.Bud
		if b != null and b.popped < 0 and b.global_position.distance_to(hero.global_position + Vector2(0.0, -20.0)) < 70.0:
			hero.input.mouse_override = b.global_position
			_press(&"attack_a", 2)
			if b.global_position.y < hero.global_position.y - 40.0 and _jump_cd == 0 and hero.is_on_floor():
				_press(&"jump", 10)
				_jump_cd = 30
			return
	var bottom: float = boss.global_position.y + boss.hurtbox.rect.end.y
	if boss.floor_y - bottom < 110.0:
		_fight()
		return
	# the low ledge whose span is nearest under the heart (never the one withering)
	var best: int = -1
	var best_d: float = INF
	for i: int in boss.ledges.size():
		var r: Rect2 = boss.ledges[i]
		if r.position.y < 250.0 or i == boss.wither_i:
			continue
		var d: float = absf(clampf(boss.global_position.x, r.position.x, r.end.x) - boss.global_position.x)
		if d < best_d:
			best_d = d
			best = i
	if best < 0:
		_fight()
		return
	var lr: Rect2 = boss.ledges[best]
	var stand: float = clampf(boss.global_position.x - 20.0 * signf(boss.global_position.x - lr.get_center().x + 0.01), lr.position.x + 8.0, lr.end.x - 8.0)
	var on: int = _on_ledge()
	if on != best:
		if on >= 0:
			# on another ledge: walk off its end toward the right one
			_walk_to(lr.get_center().x)
			return
		if hero.is_on_floor():
			_walk_to(stand)
			if absf(hero.global_position.x - stand) < 24.0 and _jump_cd == 0:
				_press(&"jump", 18)
				_jump_cd = 30
		else:
			_walk_to(stand)
		return
	_walk_to(stand)
	if absf(boss.global_position.x - hero.global_position.x) < 100.0:
		if _jump_cd == 0 and hero.is_on_floor():
			_press(&"jump", 16)
			_jump_cd = 34
		if absf(boss.global_position.x - hero.global_position.x) > 40.0:
			_press(&"move_right" if boss.global_position.x > hero.global_position.x else &"move_left", 2)
		_press(&"attack_a", 2)
