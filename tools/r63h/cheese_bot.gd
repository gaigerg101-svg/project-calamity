extends RefCounted
## Run 63 H: THE CHEESE BOT (docs/goal63/MOMENTS_procession.md and MOMENTS_headmaster.md, section 1). A scripted policy in place of the person bot on
## either boss stage (tools/r57/boss_balance.gd: the Iron Procession; tools/r60b/boss_balance.gd: the Headmaster), chosen by `cheese` (the stage's
## --cheese=<name>). It never reads a tell: it does the one thing a player who found a cheese does, so the stage's own count of hits taken and of the
## bar's fall says whether the cheese works. Input only through Input.action_press / release and hero.input.mouse_override (as the person bots).
##   far      walk to the end of the floor farthest from the boss (chosen once) and stand still
##   kite     keep >= 300 px from the boss: run away; cornered with it near, dash past it to the open side; never attack
##   under    stand under the hull's front (boss x + facing x 40) and attack non-stop
##   behind   stand 24 px BEHIND the boss (its back) and attack non-stop
##   perch    double-jump onto the gallery nearest the boss (the Headmaster's hall) and stand there
##   jumploop in front within ~50 px: jump + attack, forever
## Loaded by path: tools/r63h/cheese.py <boss> <name>.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"interact"]
const GALLERIES: Array[float] = [530.0, 1180.0, 1810.0]  ## the Headmaster's three galleries' centres (docs/goal59/BOSS_DESIGN.md s. 2), 88 px up

var cheese: String = "far"
var hero: Hero = null
var boss: Node2D = null
var reader: RefCounted = null
var span: Vector2 = Vector2(272.0, 2112.0)  ## the floor's two ends (the trench or the hall)
var choice: String = "kill"
var met: Dictionary = {}
var warn_len: Dictionary = {}
var plan: Dictionary = {}
var last_act: String = ""
var t: int = 0
var did: Dictionary = {}
var _hold: Dictionary[StringName, int] = {}
var _far_x: float = INF
var _jump_at: int = -1
var _cd: int = 0


func setup(h: Hero, b: Node2D, r: RefCounted, _seed_v: int, hl: Vector2) -> void:
	hero = h
	boss = b
	reader = r
	span = hl


func release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_hold.clear()
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func report() -> Dictionary:
	return {"cheese": cheese, "did": did.duplicate()}


func press(a: StringName, frames: int = 1) -> void:
	_hold[a] = maxi(int(_hold.get(a, 0)), frames)
	did[String(a)] = int(did.get(String(a), 0)) + 1


func _apply() -> void:
	var frozen: bool = hero.hitstop_f > 0
	for a: StringName in _hold.keys():
		if not InputMap.has_action(a):
			continue
		var left: int = _hold[a]
		if left > 0:
			Input.action_press(a)
			if not frozen:
				_hold[a] = left - 1
		else:
			Input.action_release(a)


func _walk_to(x: float, tol: float = 5.0) -> bool:
	var dx: float = x - hero.global_position.x
	if absf(dx) > tol:
		press(&"move_right" if dx > 0.0 else &"move_left", 2)
		return false
	return true


func _face() -> float:
	var f: Variant = boss.get(&"facing")
	return float(int(f)) if f != null and int(f) != 0 else 1.0


func _swing() -> void:
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -40.0)
	if t % 14 == 0:
		press(&"attack_a", 3)
		last_act = "swing"


func tick(_fresh: Array[String]) -> void:
	t += 1
	_cd = maxi(0, _cd - 1)
	if not is_instance_valid(boss):
		_apply()
		return
	var st: StringName = boss.get(&"state") as StringName
	if st == &"plea":
		hero.input.mouse_override = boss.global_position
		if t % 20 == 0:
			press(&"attack_a", 3)
	elif st in [&"kill", &"spare", &"done"]:
		pass
	else:
		match cheese:
			"far":
				_far()
			"kite":
				_kite()
			"under":
				_walk_to(boss.global_position.x + _face() * 40.0, 8.0)
				_swing()
			"behind":
				_walk_to(boss.global_position.x - _face() * 24.0, 6.0)
				_swing()
			"perch":
				_perch()
			"snipe":
				_snipe()
			"hitrun", "hitrunbow":
				_hitrun(cheese == "hitrunbow")
			"parryspam":  # the critic's P3: in front of it, F every 26 ticks, never a blow (RED = a plate breaks by spam)
				_walk_to(boss.global_position.x + _face() * 110.0, 10.0)
				if t % 26 == 0:
					press(&"parry", 2)
				last_act = "spam"
			"jumploop":
				_walk_to(boss.global_position.x + _face() * 50.0, 12.0)
				hero.input.mouse_override = boss.global_position + Vector2(0.0, -40.0)
				if hero.is_on_floor() and _cd == 0:
					press(&"jump", 12)
					_cd = 20
				if t % 10 == 0:
					press(&"attack_a", 3)
				last_act = "jumploop"
	_apply()


func _far() -> void:
	if _far_x == INF:
		var mid: float = (span.x + span.y) * 0.5
		_far_x = span.x + 40.0 if boss.global_position.x > mid else span.y - 40.0
	if _walk_to(_far_x, 6.0):
		last_act = "camp"


func _kite() -> void:
	var dx: float = hero.global_position.x - boss.global_position.x
	var away: float = signf(dx) if dx != 0.0 else 1.0
	var hx: float = hero.global_position.x
	var cornered: bool = (away < 0.0 and hx < span.x + 60.0) or (away > 0.0 and hx > span.y - 60.0)
	if cornered and absf(dx) < 220.0 and _cd == 0:
		press(&"move_right" if away < 0.0 else &"move_left", 10)  # dash past it to the open side
		press(&"dash", 2)
		_cd = 40
		last_act = "dash_past"
		return
	if absf(dx) < 300.0 and not cornered:
		press(&"move_right" if away > 0.0 else &"move_left", 2)
		last_act = "run"
	else:
		last_act = "wait"


## The critic's P2 / H5: the bow from just past the range where the boss starts a move (the Procession: 500 px, r57_boss.gd; the Headmaster: the
## motes' 420 px band), back-pedalling to keep it, dashing past when cornered; an arrow every 14 ticks at the boss's middle.
func _snipe() -> void:
	var procession: bool = boss.has_signal(&"part_broken")
	var band: Vector2 = Vector2(505.0, 540.0) if procession else Vector2(425.0, 520.0)
	var dx: float = hero.global_position.x - boss.global_position.x
	var d: float = absf(dx)
	var away: float = signf(dx) if dx != 0.0 else 1.0
	var hx: float = hero.global_position.x
	var cornered: bool = (away < 0.0 and hx < span.x + 50.0) or (away > 0.0 and hx > span.y - 50.0)
	if cornered and d < band.x and _cd == 0:
		press(&"move_right" if away < 0.0 else &"move_left", 10)
		press(&"dash", 2)
		_cd = 40
		last_act = "dash_past"
	elif d < band.x and not cornered:
		press(&"move_right" if away > 0.0 else &"move_left", 2)
		last_act = "back"
	elif d > band.y:
		press(&"move_left" if away > 0.0 else &"move_right", 2)
		last_act = "in"
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -50.0 if procession else -36.0)
	if t % 14 == 0:
		press(&"attack_a", 3)


## The lead's probe (02:10) of what a PERSON does ("you can just run away and camp it"): run to the far end, wait out a move there (>= 60 ticks and
## until the boss is between moves), come back for 3 blows (sword: to its body; bow: to 260 px), and the moment a move starts, leave again.
var _hr_phase: String = "away"
var _hr_t: int = 0
var _hr_blows: int = 0
var _hr_end: float = INF


func _hitrun(bow: bool) -> void:
	var procession: bool = boss.has_signal(&"part_broken")
	var st: StringName = boss.get(&"state") as StringName
	var bx: float = boss.global_position.x
	_hr_t += 1
	if _hr_phase == "away":
		if _hr_end == INF:
			_hr_end = span.x + 40.0 if bx > (span.x + span.y) * 0.5 else span.y - 40.0
		var d: float = absf(hero.global_position.x - bx)
		var at_end: bool = _walk_to(_hr_end, 8.0)
		if not at_end and d < 140.0 and _cd == 0 and absf(_hr_end - hero.global_position.x) > 200.0:
			press(&"dash", 2)  # past it on the way out
			_cd = 40
		last_act = "away"
		if _hr_t >= 60 and st == &"idle":
			_hr_phase = "in"
			_hr_t = 0
			_hr_blows = 0
		return
	# in: back for three blows; any move starting sends him away again
	if st == &"move" and _hr_t > 6:
		_hr_phase = "away"
		_hr_t = 0
		_hr_end = INF
		return
	var reach: float = 260.0 if bow else (92.0 if procession else 34.0)
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = 1.0
	_walk_to(bx + side * reach, 10.0)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -50.0 if procession else -36.0)
	if absf(hero.global_position.x - bx) <= reach + 14.0 and t % 16 == 0:
		press(&"attack_a", 3)
		_hr_blows += 1
		last_act = "blow %d" % _hr_blows
	if _hr_blows >= 3 or _hr_t > 240:
		_hr_phase = "away"
		_hr_t = 0
		_hr_end = INF


func _perch() -> void:
	var best: float = GALLERIES[0]
	for g: float in GALLERIES:
		if absf(g - boss.global_position.x) < absf(best - boss.global_position.x):
			best = g
	var up: bool = hero.global_position.y < 240.0
	if up:
		last_act = "perched"
		return
	if _jump_at >= 0 and t - _jump_at == 14:
		press(&"jump", 14)  # the second jump in the air
	if not _walk_to(best, 10.0):
		return
	if hero.is_on_floor() and _cd == 0:
		press(&"jump", 16)
		_jump_at = t
		_cd = 60
		last_act = "climb"
