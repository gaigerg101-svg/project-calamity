extends Node
## Run 42 lane E: the Warden's Eye played by a person-pace bot at REAL damage on the stage (EyeStage), never god mode. The bot reads the screen like a person: it sees a move's marks / lines / shaft / bolt (the eye's own
## drawn lists), reacts 22-34 ticks after a move it has not met (35 % misread), 8-16 after (12 %), hides behind a pile from the shaft, steps off marks / bulges / lines / burning flares, parries the bolt in the last
## 3-8 ticks of its flight, and after the overheat climbs pile -> gantry and strikes the lens (the way A's arena gives).
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r42e/eye_balance.tscn -- --fights=4 [--seed=1] [--hp=5]
## Prints "R42E EYE <i> {result, seconds, hits, parries, overheats, hp_left, hurt_by}" and "R42E EYES wins=a/b ...".

const MAX_F: int = 60 * 160
var fights: int = 4
var seed0: int = 1
var hero_hp: int = 5
var hero: Hero = null
var eye: WardenEye = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hold: Dictionary[StringName, int] = {}
var hits: int = 0
var died: bool = false
var react_at: int = -1
var wrong: bool = false
var met: Dictionary = {}
var cur_move: StringName = &""
var prev_t: int = 9999
var jump_cd: int = 0
var parry_cd: int = 0
var hurt_by: Dictionary = {}
var wins: int = 0
var total_hits: int = 0
var times: Array[float] = []
var _atk_t: int = 0
var _last_x: float = 0.0
var _stuck_f: int = 0
var _dj_in: int = -1
var parry_lead: float = 11.0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--hp="):
			hero_hp = int(a.substr(5))
		elif a.begins_with("--lead="):
			parry_lead = float(a.substr(7))
	await get_tree().process_frame
	R43Soldiers.register_f2()  # Run 43 E: --motion=1 pins F2 BOSSES > R43 EYE MOTION ON (the animated clips)
	if OS.get_cmdline_user_args().has("--motion=1"):
		F2Tunables.set_value(R43Soldiers.EYE_ROW, true)
	for i: int in fights:
		var res: Dictionary = await _fight(seed0 + i)
		print("R42E EYE %d %s" % [i + 1, JSON.stringify(res)])
		total_hits += int(res["hits"])
		if String(res["result"]) == "won":
			wins += 1
			times.append(float(res["seconds"]))
	times.sort()
	print("R42E EYES wins=%d/%d hits_per_fight=%.1f median_win_s=%.1f hurt_by=%s" % [wins, fights, float(total_hits) / float(fights), times[times.size() / 2] if not times.is_empty() else -1.0, JSON.stringify(hurt_by)])
	get_tree().quit(0)


func _fight(seed_v: int) -> Dictionary:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	WardenEye.reset_for_test()
	rng.seed = seed_v * 11 + 5
	var st: Dictionary = EyeStage.build(get_tree(), 380.0)
	hero = st["hero"] as Hero
	eye = st["eye"] as WardenEye
	eye.rng.seed = seed_v * 13 + 1
	hero.max_hp = hero_hp
	hero.hp = hero_hp
	hits = 0
	died = false
	react_at = -1
	cur_move = &""
	met.clear()
	jump_cd = 0
	parry_cd = 0
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(func(_p: Vector2) -> void: died = true)
	await get_tree().physics_frame
	eye.lamp_open()
	for i: int in 70:
		await get_tree().physics_frame
	eye.begin_fight()
	var f: int = 0
	var end: String = "timeout"
	while f < MAX_F:
		await get_tree().physics_frame
		f += 1
		_play()
		if eye.result != &"":
			end = "won"
			break
		if died:
			end = "died"
			break
	var res: Dictionary = {"result": end, "seconds": snappedf(float(f) / 60.0, 0.1), "hits": hits, "parries": eye.parries, "overheats": eye.overheats, "eye_hp": eye.health.hp, "hero_hp": hero.hp,
		"moves": eye.move_log.size()}
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down"]:
		Input.action_release(a)
	hold.clear()
	if Events.hero_hurt.is_connected(_on_hurt):
		Events.hero_hurt.disconnect(_on_hurt)
	MoveKit.drop(hero)
	await get_tree().physics_frame
	return res


func _on_hurt(_p: Vector2, _d: int) -> void:
	hits += 1
	var who: String = String(eye.move_id) if eye.state == &"move" else String(eye.state)
	hurt_by[who] = int(hurt_by.get(who, 0)) + 1
	if OS.get_cmdline_user_args().has("--debug=1"):
		var hz: Array[String] = []
		for h: Vector2 in _hazards():
			hz.append("%d+-%d" % [int(h.x), int(h.y)])
		print("R42E HURT t=%d move=%s move_t=%d hero=(%d,%d) react_in=%d wrong=%s hz=%s shaft=%s/%s" % [eye.tick, String(eye.move_id), eye.move_t, int(hero.global_position.x), int(hero.global_position.y), react_at - eye.tick, str(wrong), ",".join(hz), str(eye.shaft.warn), str(eye.shaft.locked)])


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


func _walk_to(x: float, tol: float = 5.0) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > tol:
		_press(&"move_right" if dx > 0.0 else &"move_left", 2)
		if hero.is_on_floor() and jump_cd == 0 and _drop_ahead(signf(dx)):  # a pit's lip: a running jump, the double jump over the middle
			_press(&"jump", 14)
			jump_cd = 40
			_dj_in = 16
		# a person hops a pile that blocks him (and a pit's lip): stuck 10 ticks while walking = jump
		if absf(hero.global_position.x - _last_x) < 0.4 and hero.is_on_floor():
			_stuck_f += 1
			if _stuck_f >= 10 and jump_cd == 0:
				_press(&"jump", 14)
				jump_cd = 40
				_stuck_f = 0
				_dj_in = 16  # and the double jump in the air (out of a pit, over a pile)
		else:
			_stuck_f = 0
	_last_x = hero.global_position.x


## Is there a drop (a pit) just ahead of him?
func _drop_ahead(dir: float) -> bool:
	var p: Vector2 = hero.global_position + Vector2(dir * 30.0, -6.0)
	var hit: Vector2 = eye.ray_first(p, p + Vector2(0.0, 80.0))
	return hit.y - hero.global_position.y > 26.0


func _play() -> void:
	jump_cd = maxi(0, jump_cd - 1)
	parry_cd = maxi(0, parry_cd - 1)
	if _dj_in >= 0:
		_dj_in -= 1
		if _dj_in == 0:
			_press(&"jump", 24)  # the second jump, held to its top (a tap is a hop: the held jump is what reaches the gantry)
	match eye.state:
		&"move":
			_note_move()
			_dodge()
		&"overheat", &"choice":
			_strike()
		_:
			_stage()
	_apply()


## The staging spot between moves: the foot of the pile under the gantry (cover, and the way up).
func _stage() -> void:
	cur_move = &""
	var hz: Array[Vector2] = _hazards()  # a flare still burning on the floor
	var hx: float = hero.global_position.x
	for h: Vector2 in hz:
		if absf(hx - h.x) < h.y + 10.0:
			_walk_to(_safe_x(hz, 12.0), 3.0)
			return
	var p: Rect2 = _pile_rect(1)
	_walk_to(p.position.x - 22.0, 8.0)


func _pile_rect(i: int) -> Rect2:
	return eye.piles[i]["rect"] as Rect2


## A new move: when will he have read it, and has he misread it?
func _note_move() -> void:
	if eye.move_id != cur_move or eye.move_t < prev_t - 5:
		cur_move = eye.move_id
		var n: int = int(met.get(cur_move, 0))
		met[cur_move] = n + 1
		react_at = eye.tick + (rng.randi_range(22, 34) if n == 0 else rng.randi_range(8, 16))
		wrong = rng.randf() < (0.35 if n == 0 else 0.12)
	prev_t = eye.move_t


## Hazards on the floor right now as (x, half width) pairs (what a person sees drawn).
func _hazards() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Dictionary in eye._gmarks:
		out.append(Vector2((float(m["x0"]) + float(m["x1"])) * 0.5, (float(m["x1"]) - float(m["x0"])) * 0.5 + 4.0))
	for l: Dictionary in eye._lines:
		var a: Vector2 = l["a"] as Vector2
		var b: Vector2 = l["b"] as Vector2
		if absf(a.x - b.x) < 1.0 and absf(a.y - b.y) > 40.0:
			out.append(Vector2(a.x, 10.0))
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if n is KiteFlare:
			out.append(Vector2((n as KiteFlare).global_position.x, 22.0 if (n as KiteFlare).burning else 12.0))
	if eye.move_id == &"pipe" and eye.mv.has("xs"):
		for xv: Variant in (eye.mv["xs"] as Array):
			out.append(Vector2(float(xv), 24.0))
	if eye.move_id == &"cover" and eye.mv.has("pile") and int(eye.mv["pile"]) >= 0:
		var r: Rect2 = _pile_rect(int(eye.mv["pile"]))
		out.append(Vector2(r.get_center().x, r.size.x * 0.5 + 40.0))
	return out


func _safe_x(hz: Array[Vector2], margin: float) -> float:
	var hx: float = hero.global_position.x
	var best: float = hx
	var bd: float = INF
	var x: float = hx - 220.0
	while x <= hx + 220.0:
		var ok: bool = x > eye.trench.x + 12.0 and x < eye.trench.y - 12.0
		for p: Variant in (eye.arena.get("pits", []) as Array):
			var xs: Array = (p as Dictionary)["x"] as Array
			if x > float(xs[0]) - 40.0 and x < float(xs[1]) + 40.0:
				ok = false
		for h: Vector2 in hz:
			if absf(x - h.x) < h.y + margin:
				ok = false
		if ok and absf(x - hx) < bd:
			bd = absf(x - hx)
			best = x
		x += 6.0
	return best


func _cover_x() -> float:
	var hx: float = hero.global_position.x
	var best: float = hx
	var bd: float = INF
	for pd: Dictionary in eye.piles:
		if int(pd["state"]) >= 2:
			continue
		var r: Rect2 = pd["rect"] as Rect2
		var x: float = r.position.x - 16.0 if r.get_center().x < eye.lens.x else r.end.x + 16.0
		var edge_pen: float = 140.0 if (pd["id"] == "pile_0" or pd["id"] == "pile_3") else 0.0  # the end piles box him against a wall: a person prefers the middle two
		if absf(x - hx) + edge_pen < bd:
			bd = absf(x - hx) + edge_pen
			best = x
	return best


func _dodge() -> void:
	var ready: bool = eye.tick >= react_at and not wrong
	var hx: float = hero.global_position.x
	match eye.move_id:
		&"sweep":
			if ready or (wrong and eye.shaft.warn):
				_walk_to(_cover_x(), 4.0)
		&"mortar", &"pipe", &"drones", &"cover":
			if ready:
				var hz: Array[Vector2] = _hazards()
				var sx: float = _safe_x(hz, 12.0)
				if absf(sx - hx) > 3.0:
					_walk_to(sx, 3.0)
					if absf(sx - hx) > 110.0 and hero.is_on_floor():
						_press(&"dash", 1)
			else:
				_walk_to(hx, 99.0)
		&"bolt":
			var b: WardenEye.Bolt = eye.bolt
			if b != null and is_instance_valid(b) and not b.parried and not wrong:
				var tt: float = b.pos.distance_to(eye.torso()) / maxf(0.1, b.vel.length())
				hero.input.mouse_override = eye.lens  # the parried shot goes where he aims: at the lens
				if tt <= 15.0 and tt >= 7.0:
					_press(&"move_right" if b.pos.x > hero.global_position.x else &"move_left", 1)  # face it
				if tt <= parry_lead and tt >= parry_lead - 5.0 and parry_cd == 0:
					_press(&"parry", 3)
					parry_cd = 30
					if OS.get_cmdline_user_args().has("--debug=1"):
						print("R42E PARRY pressed tt=%.1f" % tt)
			elif b == null:
				# stand in the open with a clear line to the lens (a pile in the way would stop the bolt, and there is nothing to parry)
				var open_x: float = _pile_rect(1).position.x - 98.0  # a clear line from the mast gun (a pile in the way would stop the bolt)
				_walk_to(open_x, 8.0)
		_:
			pass


## The overheat / the choice: up the pile onto the gantry, under the lens, and cut it.
func _strike() -> void:
	var hx: float = hero.global_position.x
	var hy: float = hero.global_position.y
	if OS.get_cmdline_user_args().has("--debug=2") and eye.state_f % 15 == 0:
		print("R42E STRIKE f=%d hero=(%d,%d) floor=%s vy=%d eye_hp=%d" % [eye.state_f, int(hx), int(hy), str(hero.is_on_floor()), int(hero.velocity.y), eye.health.hp])
	var on_gantry: bool = hy < 230.0 and hero.is_on_floor()
	hero.input.mouse_override = eye.lens + Vector2(0.0, 30.0)
	if on_gantry:
		_walk_to(eye.lens.x, 14.0)
		_atk_t += 1
		if absf(hx - eye.lens.x) < 70.0 and _atk_t % 3 != 0:
			_press(&"attack_a", 2)
		return
	var p: Rect2 = _pile_rect(1 if hx < eye.lens.x else 2)
	var on_pile: bool = hy < 292.0 and hy > 250.0 and hero.is_on_floor()
	if not hero.is_on_floor():
		_press(&"move_right" if eye.lens.x > hx else &"move_left", 2)
		return
	if on_pile and jump_cd == 0:
		_press(&"jump", 16)
		jump_cd = 60
		_dj_in = 18  # the second jump, held
		_press(&"move_right" if eye.lens.x > hx else &"move_left", 44)
		return
	var edge: float = p.position.x - 20.0 if hx < p.get_center().x else p.end.x + 20.0
	if absf(hx - edge) > 10.0:
		_walk_to(edge, 6.0)
	elif jump_cd == 0:
		_press(&"jump", 16)  # onto the pile: one held jump
		jump_cd = 20
		_press(&"move_right" if p.get_center().x > hx else &"move_left", 26)
