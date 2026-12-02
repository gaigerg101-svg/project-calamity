class_name FallPilot
extends ScreenBot  # Run 17 A: it reads the screen (tools/bots/screen_bot.gd); it is never told which move started
## Run 16 lane E: lane A's human-like bot (tools/bots/human_bot.gd: the same reaction delay, wrong reads, spacing errors and panic dashes, the same
## three styles), taught the fall. Lane A's file is not changed: this only adds what a person does with Up and Down in a fall, and the fall's own
## answers, on top of the bot's left / right spacing, swings and answers.
##   - it keeps level with Desire: a short dive when it is more than a body below, a flare when it is well above (flares allowing);
##   - a ranged player keeps his height and shoots;
##   - shots that leave one by one are answered one by one (a parry each, or a dash across each); a line or a band at his height is left by
##     going up or down;
##   - when Desire is spent it steers over it and dives: the one authored dive of the ending;
##   - `no_dive`: Down is never held during the fight (rule E8: fast-fall is optional). The ending's dive is still made.
## The run is won when the dive connects (the room leaves the stage "fall").

const SHOT_MOVES: Array[StringName] = [&"shard_ring", &"shards", &"rain_of_shards"]
const LINE_MOVES: Array[StringName] = [&"debris_throw", &"hurl", &"wing_slash", &"scythe_air"]

var no_dive: bool = false
var dives: int = 0
var flares: int = 0
var _flare_cd: int = 0
var _shot_cd: int = 0
var _last_shot_d: float = 1e9


## Run 17 A: the Shard Ring has no box mark: its shards circling it ARE the mark (crimson, the next one glints). He reads the ring on sight,
## after a reaction, as "shots are coming, one by one": the same answer the Run 16 pilot was told from the move id.
var _ring_seen_at: int = -1


func _see() -> void:
	super._see()
	if room == null or room.stage != &"fall":
		return
	var ring: bool = false
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if n.get(&"orbiting") != null and bool(n.get(&"orbiting")):
			ring = true
			break
	if ring and _ring_seen_at < 0:
		_ring_seen_at = ticks + reaction_ticks(&"ring")
	elif not ring and _ring_seen_at >= 0 and ticks > _ring_seen_at:
		_ring_seen_at = -1
	if ring and ticks == _ring_seen_at:
		var th: Dictionary = {"move": &"ring", "start": ticks, "seen": ticks, "kind": &"gold", "class": "ring", "done": false, "first": true,
				"hit": ticks + 24, "end": ticks + 90}
		th["answer"] = _choose_answer(th)
		answers[String(th["answer"])] = int(answers.get(String(th["answer"]), 0)) + 1
		_seen[&"ring"] = int(_seen.get(&"ring", 0)) + 1
		_threat = th


func _stage_won() -> bool:
	return room.stage in [&"freeze", &"choose", &"ending", &"over"]


func _play_style() -> void:
	if room.stage != &"fall":
		super._play_style()
		return
	var dx: float = boss.global_position.x - hero.global_position.x
	var dy: float = boss.global_position.y - hero.global_position.y  # > 0: it is below him
	if boss.state == &"spent":
		if absf(dx) > 8.0:
			_walk(1 if dx > 0.0 else -1)
		if absf(dx) < 60.0:
			_press(&"move_down")
		return
	if _late_shot():
		return
	super._play_style()
	_flare_cd -= 1
	if style == &"ranged":
		return
	if dy > 52.0 + _space_err and not no_dive and not hero.is_on_floor():
		_press(&"move_down")
		if not bool(_down.get(&"move_down", false)):
			dives += 1
	elif dy < -64.0 and _flare_cd <= 0 and hero.fall_frame != null and hero.fall_frame.flares_left > 0:
		_tap(&"jump", 3)
		_flare_cd = 40
		flares += 1


# ------------------------------------------------------------------ the fall's own answers (the base bot knows the Chamber's)
## The same wrong reads and panic dashes as the base bot; only the right answer differs.
func _choose_answer(th: Dictionary) -> StringName:
	if room.stage != &"fall":
		return super._choose_answer(th)
	var mv: StringName = th["move"]  # Run 17: the SHAPE it read on the screen (screen_bot.gd), never a move id
	var cls: String = String(th.get("class", ""))
	var right: StringName = &""
	if cls == "column" or cls == "floor":
		right = &"leave_floor"  # the Sky Lance's column: step sideways off it
	elif cls == "ring":
		right = &"shot_parry"  # a ring of shards round it: parry each as it comes (the listed way out)
		th["end"] = int(th["hit"]) + 60
	elif cls == "line" or cls == "lunge":
		right = &"parry" if (style == &"parry" and StringName(String(th.get("kind", ""))) == &"gold") else &"line_leave"
	elif mv in SHOT_MOVES:
		# session 3: the run-away answer still took a shard a ring in every numbers pass (68% mobile, 65% ranged, against 8% for the parry);
		# the ring's listed way out is "parry each back", and a person who keeps being hit by them parries: every style does now
		right = &"shot_parry"
		th["end"] = int(th["hit"]) + 45  # the volley; a late shard after that is dodged on sight (_late_shot). Session 3: 70 kept the mobile style running away for half the fall: it dealt almost no damage
	elif mv in LINE_MOVES:
		right = &"line_leave"
	if right == &"":
		return super._choose_answer(th)
	var n: int = int(_seen.get(mv, 0))
	var wrong: float = wrong_knows if knows else (wrong_first if n == 0 else wrong_later)
	if hero.hp <= panic_hp and _rng.randf() < panic_chance:
		panics += 1
		return &"panic_dash"
	if _rng.randf() < wrong:
		wrong_reads += 1
		var bad: Array[StringName] = [&"freeze", &"dash_away", &"jump_early"]
		return bad[_rng.randi() % bad.size()]
	return right


## A shard still flying after its move's window: he sees it come and parries it or steps across its line, then goes back to his own play.
func _late_shot() -> bool:
	var f: Node2D = _launched_shot()
	if f == null:
		_last_shot_d = 1e9
		return false
	var d: float = f.global_position.distance_to(hero.global_position + Vector2(0.0, -24.0))
	var closing: bool = d < _last_shot_d
	_last_shot_d = d
	_shot_cd -= 1
	if not closing or d > 84.0:
		return false
	if style == &"parry":
		if d < 30.0 and _shot_cd <= 0:
			_tap(&"parry", 2)
			_shot_cd = 10
		return false
	if hero.fall_frame != null and hero.global_position.y > hero.fall_frame.box.end.y - 110.0:
		if _flare_cd <= 0 and hero.fall_frame.flares_left > 0:
			_tap(&"jump", 3)
			_flare_cd = 16
			flares += 1
	elif not no_dive:
		_press(&"move_down")
	return true


func _launched_shot() -> Node2D:
	var best: Node2D = null
	var bd: float = 1e9
	var body: Vector2 = hero.global_position + Vector2(0.0, -24.0)
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if not (n is DesireHazards.Feather) or (n.get(&"orbiting") != null and bool(n.get(&"orbiting"))) or bool(n.get(&"reflected")):
			continue
		var d: float = (n as Node2D).global_position.distance_to(body)
		if d < bd:
			bd = d
			best = n as Node2D
	return best


func _answer() -> bool:
	if _threat.is_empty() or room.stage != &"fall":
		return super._answer()
	var ans: StringName = _threat["answer"]
	if ans != &"shot_parry" and ans != &"shot_run" and ans != &"line_leave":
		return super._answer()
	if ticks > int(_threat["end"]) + 4:
		_threat = {}
		return false
	_shot_cd -= 1
	var body: Vector2 = hero.global_position + Vector2(0.0, -24.0)
	if ans == &"line_leave":
		var hit: int = int(_threat["hit"])
		if ticks >= hit - 18 and ticks < hit + 6:
			if not bool(_threat["done"]):
				_did()
				var can_rise: bool = hero.fall_frame != null and hero.fall_frame.flares_left > 0
				# the no-dive style never holds Down (rule E8): it rises on a flare when it has one, else it steps aside. This answer is the
				# Hurl's and the Broken Wing's (lane A's new Fall): both list a way out that is not a dive ("leave the line", "rise or drop")
				_threat["up"] = can_rise and (no_dive or _rng.randf() < 0.5)
				_threat["aside"] = no_dive and not can_rise
				if bool(_threat["up"]):
					_tap(&"jump", 3)
			if bool(_threat.get("aside", false)):
				_walk(-1 if boss.global_position.x > hero.global_position.x else 1)
			elif not bool(_threat.get("up", false)):
				_press(&"move_down")
			return true
		return false
	var f: Node2D = _launched_shot()
	if ans == &"shot_run":
		# each shard is aimed where he is when it leaves, and they come level with him: a person moves ACROSS their line and keeps moving, so
		# each one arrives where he was. Down while there is room below; near the bottom a flare up; and he backs away as he goes
		if ticks < int(_threat["hit"]) - 6 or (f == null and ticks > int(_threat["hit"]) + 60):
			return false
		_log_first()
		var box: Rect2 = hero.fall_frame.box if hero.fall_frame != null else Rect2(0.0, 0.0, 640.0, 360.0)
		# session 2: the pilot dived to the bottom and came straight back up THROUGH the shards aimed at where it had just been: one hit a
		# ring. A person does not double back: he runs for the open side (his drift is a little faster than a shard, so the ones behind
		# him never arrive) and drops ONCE to a new height, then holds it until they have gone
		if not _threat.has("run"):
			var away: int = -1 if boss.global_position.x > hero.global_position.x else 1
			var room_away: float = (hero.global_position.x - box.position.x) if away < 0 else (box.end.x - hero.global_position.x)
			_threat["run"] = away if room_away >= 260.0 else -away
			_threat["low_y"] = minf(hero.global_position.y + 110.0, box.end.y - 100.0)
		var dir: int = int(_threat["run"])
		if (dir < 0 and hero.global_position.x > box.position.x + 70.0) or (dir > 0 and hero.global_position.x < box.end.x - 70.0):
			_walk(dir)
		if not no_dive and hero.global_position.y < float(_threat["low_y"]):
			_press(&"move_down")
		_flare_cd -= 1
		return true
	if f == null:
		_last_shot_d = 1e9
		return false
	var d: float = f.global_position.distance_to(body)
	var closing: bool = d < _last_shot_d
	_last_shot_d = d
	if not closing or _shot_cd > 0:
		return false
	if ans == &"shot_parry":
		if d < 30.0 + _rng.randf_range(-6.0, 8.0):
			_tap(&"parry", 2)
			_shot_cd = 10
			_log_first()
	elif d < 64.0 + _rng.randf_range(-10.0, 10.0):
		# a dash across its line: up or down, whichever takes him off it
		_press(&"move_down" if (f.global_position.y <= body.y and not no_dive) else &"move_up")
		_tap(&"dash", 2)
		_shot_cd = 26
		_log_first()
	return false
