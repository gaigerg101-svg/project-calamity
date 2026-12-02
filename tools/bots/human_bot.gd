class_name HumanBot
extends Node
## Run 16 lane A: a bot that plays Desire's finale the way a person does, to MEASURE the fight (docs/design/DESIRE_FIGHT.md section 9). Run 15's
## bot was perfect: six attacks never hit it, so they could not be judged.
##
## What it may know, and how:
##   - A move begins: only from Events.boss_move_started(boss, move_id), and only after its REACTION TIME (220-300 ms, jittered per move).
##     It never reads the boss's state, its runner's frame, its plan, or any debug line.
##   - What that move is: what a player learns by watching it (the contract's tell length and colour, data/bosses/desire_moves.json): how long
##     until the blow, and whether it is gold. Its sense of that timing is rough (a few ticks of error) and sharpens each time it sees the move.
##   - Where things are: positions on the screen (the boss, feathers, floor hazards), as a player sees them.
## How it is human: it reacts late, a new move costs it a beat more, it sometimes reads a move wrong (the wrong answer, or none), it stands a
## little too near or too far, and at low health it panics and dashes early. `knows` (it has fought this before) sharpens its reactions by
## about 80 ms and its timing and reads with them.
## Three styles: parry (stays close, parries every gold blow, cuts in between), mobile (dashes and jumps, cuts in the punish windows),
## ranged (keeps away, shoots, jumps and dashes); bow (Run 21 A: the same play with the bow, Sagitta, instead of the magic).
## It touches the hero only through the input seam (Input.action_press / release, hero.input.mouse_override), like FightBot.
## Session 1: it plays the Chamber. The Ledge and the Fall join with their moves.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"grapple", &"weapon_1", &"weapon_2"]
const REACH_PX: float = 66.0
const TICK_MS: float = 1000.0 / 60.0

var hero: Hero = null
var boss: DesireFinale = null
var room: FinaleRoom = null
var style: StringName = &"parry"
var knows: bool = false
var react_ms: Vector2 = Vector2(220.0, 300.0)
var knows_ms: float = 80.0
var wrong_first: float = 0.08  ## the chance it misreads a move it is seeing for the first time (Build 3: the same as later. The brief's first-try player has "occasional wrong reads"; a 25% first-sight rate made 4 or 5 misreads a run, which decided every first try whatever the fight did)
var wrong_later: float = 0.08
var wrong_knows: float = 0.04
var panic_hp: int = 2
var panic_chance: float = 0.3
var parry_lead: int = 2  ## the parry is pressed this many ticks before the blow it expects (Run 17 screen bot: 4; its estimate runs a tick late and the press needs a tick to take)
var feather_hold: bool = false  ## Run 17 screen bot: before the feathers leave, a Volley is a danger (he does not walk in under the wing)
var swing_stop: int = 10  ## the parry style stops swinging this many ticks before the blow it expects (Run 17 screen bot: 22, a sword string is 21 ticks and a parry cannot cut into a swing)
var target_stage: StringName = &"chamber"  ## the run ends when this stage is won

# the log
var ticks: int = 0
var starts: Dictionary[StringName, int] = {}
var hits_by: Dictionary[StringName, int] = {}
var answers: Dictionary[String, int] = {}
var wrong_reads: int = 0
var panics: int = 0
var parries: int = 0
var hits_taken: int = 0
var died_tick: int = -1
var won_tick: int = -1
var first_input_after_tell: Array[int] = []  ## ticks between a tell's start and its first answer input (the test reads it)
var hurt_log: Array[Array] = []

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _want: Dictionary[StringName, bool] = {}
var _down: Dictionary[StringName, bool] = {}
var _hold: Dictionary[StringName, int] = {}
var _seen: Dictionary[StringName, int] = {}  ## times it has watched each move
var _queue: Array[Dictionary] = []  ## tells on their way to its eyes: {move, start, seen}
var _threat: Dictionary = {}  ## the tell it is answering: {move, start, seen, hit, kind, answer, at, done, dir}
var _last_move: StringName = &""
var _last_move_tick: int = -100000
var _space_err: float = 0.0
var _space_f: int = 0
var _swings: int = 0
var _backoff_f: int = 0
var _punish_seen_tick: int = -1
var _weapon_set: bool = false
var _dodge_x: float = NAN
var _mark_seen: int = -1
var _shot_jump: int = -1000


func setup(h: Hero, b: DesireFinale, r: FinaleRoom, st: StringName, seed_v: int, knows_fight: bool) -> void:
	hero = h
	boss = b
	room = r
	style = st
	knows = knows_fight
	_rng.seed = seed_v * 7919 + 101
	process_physics_priority = -100  # its inputs are down before the hero's tick, as a key press is
	Events.boss_move_started.connect(_on_move)
	Events.boss_punish.connect(_on_punish)
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(_on_died)
	Events.parried.connect(_on_parried)


func _exit_tree() -> void:
	release_all()
	for pair: Array in [[Events.boss_move_started, _on_move], [Events.boss_punish, _on_punish], [Events.hero_hurt, _on_hurt], [Events.hero_died, _on_died], [Events.parried, _on_parried]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable):
			(pair[0] as Signal).disconnect(pair[1] as Callable)


func release_all() -> void:
	for a: StringName in ACTIONS:
		if bool(_down.get(a, false)):
			Input.action_release(a)
	_down.clear()
	if is_instance_valid(hero):
		hero.input.mouse_override = null


func finished() -> bool:
	return died_tick >= 0 or won_tick >= 0


# ------------------------------------------------------------------ what reaches its eyes
func reaction_ticks(move: StringName) -> int:
	var ms: float = _rng.randf_range(react_ms.x, react_ms.y) - (knows_ms if knows else 0.0)
	if not knows and int(_seen.get(move, 0)) == 0:
		ms += 40.0  # a move it has never seen: a moment of "what is that?" (Build 3: 40 ms, was 100: the brief's first try is 220-300 ms)
	return maxi(1, roundi(ms / TICK_MS))


func _on_move(b: Node, move: StringName) -> void:
	if b != boss:
		return
	starts[move] = int(starts.get(move, 0)) + 1
	_last_move = move
	_last_move_tick = ticks
	_queue.append({"move": move, "start": ticks, "seen": ticks + reaction_ticks(move)})


func _on_punish(b: Node, on: bool) -> void:
	if b == boss and on:
		_punish_seen_tick = ticks + reaction_ticks(&"_open")


func _on_hurt(_p: Vector2, _d: int) -> void:
	hits_taken += 1
	if OS.get_cmdline_user_args().has("--botlog"):
		print("BOTLOG t=%d HURT by %s f=%d hero state %s" % [ticks, boss.move_id, boss.runner.frame, hero.state])
	var by: StringName = _last_move if ticks - _last_move_tick < 260 else &"other"
	# R63Z begin
	if by == &"other" and _last_move != &"" and is_instance_valid(hero) and DesireShot.alive(hero.get_tree()) > 0:
		by = StringName("shot_of_" + String(_last_move))  # Run 63 Z (claim 3, the lead 04:25): a drawn shot still flying from its move's cast (the shot is its own mark on screen); a label only, the bot's play is unchanged
	# R63Z end
	hits_by[by] = int(hits_by.get(by, 0)) + 1
	hurt_log.append([ticks, String(by), ticks - _last_move_tick, String(_threat.get("answer", "")), int(absf(hero.global_position.x - boss.global_position.x))])


func _on_died(_p: Vector2) -> void:
	if died_tick < 0:
		died_tick = ticks


func _on_parried(_v: Node, _h: HitInfo, _perfect: bool) -> void:
	parries += 1


## What a player learns about a move by watching it: ticks from its start to its blow, and its colour.
static func learned(move: StringName) -> Dictionary:
	if String(move).begins_with("feast") or String(move).begins_with("starve"):  # each swoop is announced; he learns which are low and which are high
		var starving: bool = String(move).begins_with("starve")
		var n: int = int(String(move).get_slice("_", 1)) if String(move).contains("_") else 1
		var hs: Array = DesireMoves.move_json(&"starve").get("pass_heights", []) as Array
		var high: bool = (String(hs[n - 1]) == "high") if (starving and n - 1 < hs.size()) else n % 2 == 0
		var pm: Dictionary = DesireMoves.resolve_pass(n, high, false, -1, "starve" if starving else "feast", int(DesireMoves.move_json(&"starve").get("coil_ticks", 40)) if starving else -1)
		return {"hit": int(pm["hit_on"]), "kind": &"gold", "class": "swoop_high" if high else "swoop_low", "total": int(pm["total"])}
	if DesireMoves.has_move(move) and DesireMoves.built(move):
		var mv: Dictionary = DesireMoves.resolve(move)
		var c: String = String(DesireMoves.move_json(move).get("class", ""))
		if c == "denial" or DesireMoves.base_of(move) == &"rain":
			c = "floor"  # the Shedding Rain is read from its floor marks, whatever his style
		elif c == "projectile":
			c = "feathers"
		elif c == "end" or DesireMoves.base_of(move) == &"grab":
			c = "lunge"  # the Clash's rush is a gold body blow: parry it or get out of its line
		elif c == "dive" or c == "setpiece" or DesireMoves.base_of(move) == &"rain":
			c = "floor"  # the Stoop, the Shedding Rain, the Tempest: read from their floor marks
		elif c == "grab":
			c = "sweep"  # the Clutch swoops along the deck: jump it
		return {"hit": int(mv["hit_on"]), "kind": StringName(String(mv["kind"])), "class": c, "total": int(mv["total"])}
	var a: AttackData = DesireMoves.build(move)
	var cls: String = "legacy"
	if move == &"fan":
		cls = "feathers"
	elif move in [&"pillars", &"columns", &"sunburst"]:
		cls = "floor"
	return {"hit": a.startup_f, "kind": StringName(String(a.get_meta(&"kind", &"red"))), "class": cls, "total": a.total_f()}

## How far off its sense of a move's timing is, in ticks: rough at first, better each time it has seen the move.
func timing_error(move: StringName) -> int:
	var n: int = int(_seen.get(move, 0))
	var sd: float = 2.0 if knows else maxf(2.5, 6.0 - float(n))
	return roundi(_rng.randfn(0.0, sd))


# ------------------------------------------------------------------ the tick
func _physics_process(_delta: float) -> void:
	if hero == null or boss == null or not is_instance_valid(hero) or not is_instance_valid(boss):
		return
	ticks += 1
	_want.clear()
	if won_tick < 0 and room != null and _stage_won():
		won_tick = ticks
	if finished():
		release_all()
		return
	_see()
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -44.0)  # he looks at it
	if not _weapon_set:
		_weapon_set = true
		if style == &"bow":
			hero.combat.set_slot(&"a", &"sagitta")  # Run 21 A (P4): "bow" = ranged play with the bow (Sagitta); key 3 is gated by Progression in the story
		else:
			_tap(&"weapon_2" if style == &"ranged" else &"weapon_1", 2)
	var busy: bool = _answer()
	if not busy and not _dodge_floor():  # leaving marked floor comes before his own plan
		_play_style()
	_apply()


func _stage_won() -> bool:
	if target_stage == &"chamber":
		return room.stage != &"chamber"
	if target_stage == &"ledge":
		return room.stage != &"ledge" and ticks > 30  # its Cloister health is gone: it cracks and offers the hook
	return room.stage in [&"freeze", &"choose", &"ending", &"over"]  # Run 19 A: 0 health in the Fall goes straight to the ride (the freeze)


## Tells arrive after the reaction time. The newest one it has seen is the one it answers.
func _see() -> void:
	while not _queue.is_empty() and int(_queue[0]["seen"]) <= ticks:
		var q: Dictionary = _queue.pop_front()
		var move: StringName = q["move"]
		var k: Dictionary = HumanBot.learned(move)
		var th: Dictionary = {"move": move, "start": int(q["start"]), "seen": ticks, "kind": k["kind"], "class": k["class"], "done": false, "first": true}
		th["hit"] = int(q["start"]) + int(k["hit"]) + timing_error(move)
		th["end"] = int(q["start"]) + int(k["total"])
		_mark_seen = -1
		th["answer"] = _choose_answer(th)
		answers[String(th["answer"])] = int(answers.get(String(th["answer"]), 0)) + 1
		_seen[move] = int(_seen.get(move, 0)) + 1
		_threat = th


## What it means to do about the tell it has just seen: the right answer for its style, a wrong one now and then, a panic dash when it is nearly dead.
func _choose_answer(th: Dictionary) -> StringName:
	var cls: String = String(th["class"])
	var gold: bool = StringName(String(th["kind"])) == &"gold"
	if cls == "teleport" or StringName(String(th["kind"])) == &"none":
		return &"watch"
	var right: StringName = &"dash_away"
	if th["move"] == &"last_gift":
		right = &"parry"  # the phase's lesson: everyone parries this one
	elif cls == "feathers":
		right = &"parry_shot" if style == &"parry" else &"jump_shot"
	elif cls == "floor":
		right = &"leave_floor"
	elif cls == "sweep":
		right = &"jump"  # a low red sweep: everyone jumps it
	elif cls == "swoop_high":
		right = &"watch"  # it passes over a hero who stays on the floor
	elif cls == "swoop_low":
		right = &"parry" if style == &"parry" else &"jump"
	elif gold and style == &"parry":
		right = &"parry"
	elif cls == "lunge":
		right = (&"dash_through" if _rng.randf() < (0.35 if knows else 0.15) else &"jump") if style == &"mobile" else &"jump"  # the dash through is 5-6 ticks wide: the answer of someone who knows it
	elif gold:
		right = &"dash_through" if style == &"mobile" else &"jump"
	if room != null and room.stage == &"fall" and right in [&"jump", &"dash_through"]:
		right = &"line_leave"  # in the air there is no jump over a body blow: he leaves its line, up or down (lane E's pilot carries the answer out)
	var n: int = int(_seen.get(th["move"] as StringName, 0))
	var wrong: float = wrong_knows if knows else (wrong_first if n == 0 else wrong_later)
	if hero.hp <= panic_hp and _rng.randf() < panic_chance:
		panics += 1
		return &"panic_dash"
	if _rng.randf() < wrong:
		wrong_reads += 1
		var bad: Array[StringName] = [&"freeze", &"dash_away", &"jump_early", &"parry_early"]
		return bad[_rng.randi() % bad.size()]
	return right


## Carry out the answer on its tick. True while the answer owns the keys (the style's own play waits).
func _answer() -> bool:
	if _threat.is_empty():
		return false
	if ticks > int(_threat["end"]) + 4:
		_threat = {}
		return false
	var ans: StringName = _threat["answer"]
	var hit: int = int(_threat["hit"])
	var away: int = -1 if boss.global_position.x > hero.global_position.x else 1
	match ans:
		&"watch", &"freeze":
			return ans == &"freeze" and ticks < hit + 8
		&"parry":
			var p_at: int = hit - parry_lead  # measured with a driven hero: the Snatch's parry works on press ticks 38-45 of 44, a swoop's on 54-63 of 60  # a swoop reaches him about 5 ticks after its launch; a parry works from about 9 to 2 ticks before contact  # measured with a driven hero: the Snatch's parry works on press ticks 38-46 of 44
			if ticks >= p_at and not bool(_threat["done"]):
				if OS.get_cmdline_user_args().has("--botlog"):
					print("BOTLOG t=%d PARRY press (boss f=%d %s) hero state %s" % [ticks, boss.runner.frame, boss.move_id, hero.state])
				_tap(&"parry", 2)
				_did()
			return ticks >= hit - 8 and ticks < hit + 10  # he stops swinging to be ready
		&"parry_early":
			if ticks >= hit - 14 and not bool(_threat["done"]):
				_tap(&"parry", 2)
				_did()
			return ticks >= hit - 16 and ticks < hit
		&"parry_shot":
			var f: Node2D = _nearest_shot()
			if f != null and absf(f.global_position.x - hero.global_position.x) < 26.0 + _rng.randf_range(-6.0, 8.0) and absf(f.global_position.y - (hero.global_position.y - 24.0)) < 40.0:
				_tap(&"parry", 2)
				_log_first()
			return false
		&"jump_shot":
			var f2: Node2D = _nearest_shot()
			if f2 != null and absf(f2.global_position.x - hero.global_position.x) < maxf(40.0, (f2 as DesireHazards.Feather).vel.length() * 11.5) + _rng.randf_range(-8.0, 8.0) and hero.is_on_floor():  # he is over 29 px up from about 7 to 33 ticks after the press; the three take 17 ticks to pass
				_tap(&"jump", 12)
				_shot_jump = ticks
				_log_first()
			elif f2 != null and ticks - _shot_jump == 16 and absf(f2.global_position.x - hero.global_position.x) < 90.0:
				_tap(&"jump", 10)  # more are coming: the second jump keeps him over them
			return false
		&"jump":
			var j_at: int = hit - 12  # measured: the Snatch's jump works on press ticks 26-36 of 44, the Rake's on 18-30 of 36, a swoop's on 42-54 of 60  # measured: the Snatch's jump works on press ticks 26-38 of 44, the Rake's on 18-30 of 36
			if ticks >= j_at and not bool(_threat["done"]):
				_tap(&"jump", 12)
				_did()
			return ticks >= hit - 16 and ticks < hit + 6
		&"jump_early":
			if ticks >= hit - 24 and not bool(_threat["done"]):
				_tap(&"jump", 12)
				_did()
			return ticks >= hit - 24 and ticks < hit
		&"dash_through":
			if ticks >= hit - 1 and not bool(_threat["done"]):  # measured: the dash through the Snatch works on press ticks 41-46 of 44
				_walk(-away)
				_tap(&"dash", 2)
				_did()
			if ticks >= hit - 4 and ticks < hit + 8:
				_walk(-away)
				return true
			return false
		&"dash_away", &"panic_dash":
			var at: int = int(_threat["seen"]) if ans == &"panic_dash" else hit - 6
			if ticks >= at and not bool(_threat["done"]):
				_walk(away)
				_tap(&"dash", 2)
				_did()
			if ticks >= at and ticks < at + 16:
				_walk(away)
				return true
			return false
		&"leave_floor":
			return false  # _dodge_floor walks him off the marks he can see
	return false


func _did() -> void:
	_threat["done"] = true
	_log_first()


func _log_first() -> void:
	if bool(_threat.get("first", false)):
		_threat["first"] = false
		first_input_after_tell.append(ticks - int(_threat["start"]))


func _nearest_shot() -> Node2D:
	var best: Node2D = null
	var bd: float = 1e9
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if not (n is DesireHazards.Feather):
			continue
		var d: float = absf((n as Node2D).global_position.x - hero.global_position.x)
		if d < bd:
			bd = d
			best = n as Node2D
	return best


## Floor hazards he can see (pillars, sigils): he walks to the nearest clear floor and waits there. A person does this without thinking once the
## marks show; his reaction time is already spent in the move's tell.
var _plan_tick: int = -1000


func _dodge_floor() -> bool:
	if _threat.is_empty() or String(_threat.get("answer", "")) != "leave_floor":
		_dodge_x = NAN
		return false
	var xs: Array[float] = []
	var need: float = 24.0
	var fresh: bool = false
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if n is DesireBurst or n is DesireHazards.Pillar or n is DesireHazards.Sigil or n is DesireHazards.SunPulse or n is DesireFinaleHazards.Lance:
			xs.append((n as Node2D).global_position.x)
		elif n is DesireFinaleHazards.DangerMark and ((n as DesireFinaleHazards.DangerMark).shape == DesireFinaleHazards.DangerMark.COLUMN 				or ((n as DesireFinaleHazards.DangerMark).shape == DesireFinaleHazards.DangerMark.GLOW and (n as DesireFinaleHazards.DangerMark).bounds().size.x < 40.0)):
			var dm: DesireFinaleHazards.DangerMark = n as DesireFinaleHazards.DangerMark  # Run 18: a column of falling light: off its x
			if dm.life - dm.age <= 2:
				continue
			if dm.age <= 1:
				fresh = true
			var b: Rect2 = dm.bounds()
			xs.append(b.get_center().x)
			need = maxf(need, b.size.x * 0.5 + 16.0)
		elif n is DesireFinaleHazards.FloorMark:  # where a dive or a feather will land
			var fm: DesireFinaleHazards.FloorMark = n as DesireFinaleHazards.FloorMark
			if fm.age <= 1:
				fresh = true
			if fm.life - fm.age <= 3:
				continue  # it has landed or is landing: the next marks are what he reads now
			xs.append((n as Node2D).global_position.x)
			need = maxf(need, float((n as DesireFinaleHazards.FloorMark).half) + 14.0)  # the mark is as wide as what lands on it
	if xs.is_empty():
		_dodge_x = NAN
		return false
	if fresh and not is_nan(_dodge_x) and ticks - _plan_tick > 12:
		_dodge_x = NAN  # new marks (the Tempest's next line): he reads them again, half a reaction later
		_mark_seen = -1
	if _mark_seen < 0:
		_mark_seen = ticks + int(_rng.randf_range(react_ms.x, react_ms.y) / TICK_MS * 0.5)  # the marks are a second thing to see; the pose has primed him: half a reaction
	if ticks < _mark_seen:
		return false
	if is_nan(_dodge_x):
		var best: float = hero.global_position.x
		var best_score: float = -1e9
		for step: int in range(-9, 10):
			var x: float = hero.global_position.x + float(step) * 20.0 + _rng.randf_range(-6.0, 6.0)
			if x < boss.bounds.x - 24.0 or x > boss.bounds.y + 24.0 or not _floor_at(x) or _blocked_x(x):
				continue
			var clear: float = 1e9
			for hx: float in xs:
				clear = minf(clear, absf(hx - x))
			var score: float = minf(clear, need) - absf(float(step)) * 2.0
			if score > best_score:
				best_score = score
				best = x
		_dodge_x = best
		_plan_tick = ticks
		_log_first()
	if absf(hero.global_position.x - _dodge_x) > 4.0:
		_walk(1 if _dodge_x > hero.global_position.x else -1)
		if need > 30.0 and absf(hero.global_position.x - _dodge_x) > 30.0 and not bool(_threat.get("dashed", false)) and ticks > int(_threat.get("hit", 0)) - 12:
			_threat["dashed"] = true  # it is nearly on him and he is still on the mark: he dashes off it
			_tap(&"dash", 2)
	return true


## A floor spot he cannot stand on for another reason (the screen bot: inside its drawn body). Run 16's bot: none.
func _blocked_x(_x: float) -> bool:
	return false


## True when there is floor under x (the Cloister's deck has gaps: he can see them).
func _floor_at(x: float) -> bool:
	if room == null or room.stage != &"ledge":
		return true
	if hero.global_position.y < boss.floor_y - 20.0:
		return true  # Run 17 A: above the deck (the breach's sill) he drops down onto it: there is no gap to fall into from up there
	return absf(room.nearest_floor_x(x) - x) <= 26.0  # the room answers 24 px inside a section: nearer than that is a seam, not a gap

# ------------------------------------------------------------------ its own play, between answers
func _play_style() -> void:
	# R63Z begin
	if room != null and room.stage in [&"walk", &"finisher"]:  # Run 63 Z (the whole last fight in one run): the walk out through the breach, then the edge finisher, as a person does (no fight there)
		_walk(1)
		if room.stage == &"finisher":
			_press(&"attack_a")
		return
	# R63Z end
	var dx: float = boss.global_position.x - hero.global_position.x
	var dist: float = absf(dx)
	var toward: int = 1 if dx > 0.0 else -1
	_space_f -= 1
	if _space_f <= 0:
		_space_f = 45
		_space_err = _rng.randf_range(-14.0, 14.0)  # he never stands quite where he means to
	var danger: bool = not _threat.is_empty() and ticks < int(_threat["end"]) and (String(_threat["answer"]) not in ["watch", "leave_floor", "parry_shot", "jump_shot"] or (feather_hold and String(_threat["answer"]) in ["parry_shot", "jump_shot"] and ticks < int(_threat["hit"])))
	match style:
		&"ranged", &"bow":
			var keep: float = 230.0 + _space_err * 2.0
			if dist < keep - 50.0:
				_walk(-toward)
				if dist < 100.0 and _rng.randf() < 0.05:
					_tap(&"dash", 2)
			elif dist > keep + 70.0:
				_walk(toward)
			if not danger or ticks < int(_threat.get("hit", 0)) - 14:
				_press(&"attack_a")
		&"mobile":
			var open: bool = _punish_seen_tick >= 0 and ticks >= _punish_seen_tick and ticks < _punish_seen_tick + 50
			if _backoff_f > 0:
				_backoff_f -= 1
				if dist < 150.0:
					_walk(-toward)
				return
			if open or not danger:
				if dist > 50.0 + _space_err:
					_walk(toward)
				if dist <= REACH_PX + _space_err * 0.5:
					_press(&"attack_a")
					if boss.state == &"tall" and hero.is_on_floor() and boss.global_position.y < hero.global_position.y - 50.0 and _rng.randf() < 0.25:
						_tap(&"jump", 10)  # Run 18: it floats over his reach: he jumps to cut it
					_swings += 1
					if _swings >= 70 and not open:
						_swings = 0
						_backoff_f = 16  # hit and run (Build 3: he stays in longer and steps out for less: at 46 swings and 40 ticks out he dealt a third less damage than the other styles, so his fights were half as long again and he met half as many blows again)
			elif dist < 130.0 + _space_err:
				_walk(-toward)
		_:
			var quiet: bool = _threat.is_empty() or ticks >= int(_threat["end"])  # Build 3: he jumped up into the Feast's high swoop while he "watched" it (5 hits in 10 runs): never during a move he has read
			var high: float = 0.3 if boss.state == &"tall" else 0.08  # Run 18: the tall form floats over his reach: a player jumps to cut it
			if hero.is_on_floor() and boss.global_position.y < hero.global_position.y - 50.0 and dist < 60.0 and quiet and _rng.randf() < high:
				_tap(&"jump", 10)  # it hovers over him: he jumps to cut at it
			if dist > 52.0 + _space_err:
				_walk(toward)
			elif dist < 34.0 + _space_err:
				_walk(-toward)
			if dist <= REACH_PX + _space_err * 0.5 and (not danger or ticks < int(_threat.get("hit", 0)) - swing_stop):
				_press(&"attack_a")


# ------------------------------------------------------------------ the input seam
func _tap(a: StringName, frames: int = 2) -> void:
	_hold[a] = maxi(frames, int(_hold.get(a, 0)))


func _press(a: StringName) -> void:
	_want[a] = true


func _walk(dir: int) -> void:
	if dir > 0:
		_want[&"move_right"] = true
		_want.erase(&"move_left")
	elif dir < 0:
		_want[&"move_left"] = true
		_want.erase(&"move_right")


func _apply() -> void:
	for a: StringName in _hold.keys():
		if int(_hold[a]) > 0:
			_want[a] = true
			_hold[a] = int(_hold[a]) - 1
	if room != null and room.stage == &"ledge" and hero.is_on_floor():
		var dir: int = 1 if bool(_want.get(&"move_right", false)) else (-1 if bool(_want.get(&"move_left", false)) else 0)
		if dir != 0 and not _floor_at(hero.global_position.x + float(dir) * 26.0) and not bool(_want.get(&"dash", false)):
			_want.erase(&"move_right")  # a gap in the deck ahead: he stops at its edge
			_want.erase(&"move_left")
		if dir != 0:
			for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):  # a quill standing in his way: he hops it
				var q: DesireBurst = n as DesireBurst
				if q != null and q.standing() and (q.global_position.x - hero.global_position.x) * float(dir) > 0.0 and absf(q.global_position.x - hero.global_position.x) < 34.0:
					_want[&"jump"] = true
	for a: StringName in ACTIONS:
		var on: bool = bool(_want.get(a, false))
		var was: bool = bool(_down.get(a, false))
		if on and not was:
			Input.action_press(a)
		elif was and not on:
			Input.action_release(a)
		_down[a] = on


# ------------------------------------------------------------------ the result
func result() -> Dictionary:
	var per: Dictionary = {}
	for m: StringName in starts:
		var s: int = starts[m]
		var h: int = int(hits_by.get(m, 0))
		per[String(m)] = {"starts": s, "hits": h, "rate": snappedf(float(h) / float(maxi(1, s)), 0.01)}
	if hits_by.has(&"other"):
		per["other"] = {"starts": 0, "hits": int(hits_by[&"other"]), "rate": 0.0}
	var phases: Dictionary = {}
	if room != null:
		for k: StringName in room.stage_ticks:
			phases[String(k)] = snappedf(float(room.stage_ticks[k]) / 60.0, 0.1)
	return {
		"bot": "human", "style": String(style), "knows": knows, "react_ms": [react_ms.x - (knows_ms if knows else 0.0), react_ms.y - (knows_ms if knows else 0.0)],
		"result": "died" if died_tick >= 0 else ("won" if won_tick >= 0 else "timeout"),
		"seconds": snappedf(float(ticks) / 60.0, 0.1), "phase_s": phases, "hero_hp": hero.hp if (is_instance_valid(hero) and died_tick < 0) else 0,  # the room refills him the moment he dies
		"hits_taken": hits_taken, "parries": parries, "wrong_reads": wrong_reads, "panics": panics, "moves": per, "answers": answers,
		"boss_hp": [boss.health.hp, boss.health.max_hp] if is_instance_valid(boss) else [0, 0], "hurt_log": hurt_log,
	}
