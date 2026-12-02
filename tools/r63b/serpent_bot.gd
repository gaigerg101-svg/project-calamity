extends "res://tools/r45b/sp_bot.gd"
## Run 63 lane B: the Rot Serpent's person bot for B1 = Run 36 / 45's bot BY PATH (tools/r45b/sp_bot.gd -> tools/r36/b_bot.gd: a move's answer after a
## 22-32 tick reaction, misread 35 % the first time a move is met and 12 % after, 1 of 3 swings hesitates) + THE BODY'S ANSWER a person gives (Run 55
## lesson 5; the critic's S3: the same human numbers, written in docs/goal63/ITER_B.md before the first reading):
##  - it READS a hump's crimson edge (dithered or solid) `react` ticks after the hump's clock starts (22-32 until it has been touched 3 times, then
##    16-20); once read, the hump is tracked as it moves (a person follows a thing he has seen);
##  - it MISREADS a hump (ignores it) 35 % of the time for its first 3 humps, 12 % after;
##  - it never walks into an edged part at its height (it waits, or hops a low one from the floor), and steps out of one it stands in;
##  - in front of the face, never through the neck, it hits the head (the body trails behind the neck).
## With the row OFF no part is ever edged and this bot plays exactly as sp_bot.gd. FROZEN at the first reading's sha (ITER_B).

const LOOK_PX: float = 22.0
const HIGH_PX: float = 64.0  ## a part whose top is under this height over the floor is low enough to hop
var _escape_f: int = 0
var _escape_dir: float = 0.0
var _seen: Array[Array] = []  ## ring of perceived danger lists: [[x0, x1, top_y], ...] per tick
var _react: int = 26
var _touched: int = 0
var _humps_met: int = 0
var _misread: Dictionary = {}  ## hump start tick -> true when this person misreads it
var _judged: Dictionary = {}


func setup(h: Hero, b: Sapheart, seed_v: int) -> void:
	super.setup(h, b, seed_v)
	Events.hero_hurt.connect(_on_hurt_body)


func _exit_tree() -> void:
	if Events.hero_hurt.is_connected(_on_hurt_body):
		Events.hero_hurt.disconnect(_on_hurt_body)
	super._exit_tree()


func _on_hurt_body(_p: Vector2, _d: int) -> void:
	if boss != null and boss.r63_contact_log.size() > 0 and int(boss.r63_contact_log[boss.r63_contact_log.size() - 1]["t"]) == boss.tick:
		_touched += 1
		# a person's reaction to a touch (the lead, 02:55; written in ITER_B before the reading): leave the body's line at once, away from the part that hurt
		var c: Dictionary = boss.r63_contact_log[boss.r63_contact_log.size() - 1]
		var bi: int = int(c["bead"])
		var px: float = boss.seg_pos[bi].x if bi >= 0 and bi < boss.n_seg else boss.head.x
		_escape_dir = signf(hero.global_position.x - px + 0.01)
		if hero.global_position.x < boss.bounds.x + 50.0:
			_escape_dir = 1.0
		elif hero.global_position.x > boss.bounds.y - 50.0:
			_escape_dir = -1.0
		_escape_f = 30


## The edged body at his height NOW, as x spans (a misread hump left out).
func _danger_now() -> Array:
	var out: Array = []
	var band_top: float = boss.floor_y - 50.0
	for i: int in boss.n_seg:
		if boss.r63_edge(i) <= 0:
			continue
		var st: int = boss.r63_start[i]
		if boss.tick - st < _react:
			continue  # this hump's edge is not READ yet (the reaction); once read it is tracked as it moves
		if not _judged.has(st):
			_judged[st] = true
			_misread[st] = rng.randf() < (0.35 if _humps_met < 3 else 0.12)
			_humps_met += 1
		if bool(_misread.get(st, false)):
			continue
		var p: Vector2 = boss.seg_pos[i]
		var rr: float = boss.seg_r[i] * 0.82
		if p.y + rr < band_top or p.y - rr > boss.floor_y:
			continue
		out.append([p.x - rr - 10.0, p.x + rr + 10.0, p.y - rr])
	if boss.state == &"idle" and boss.r63_head_start >= 0 and boss.tick - boss.r63_head_start >= _react:
		var hc: Vector2 = boss.head + boss.hdir * (RotSerpent.HEAD_AHEAD * 0.6)
		if hc.y + 18.0 >= band_top and hc.y - 18.0 <= boss.floor_y:
			out.append([hc.x - 34.0, hc.x + 34.0, hc.y - 18.0])
	return out


func _perceived() -> Array:
	return _seen[_seen.size() - 1] if not _seen.is_empty() else []


func _span_at(x: float) -> Array:
	for s: Array in _perceived():
		if x >= float(s[0]) and x <= float(s[1]):
			return s
	return []


## A move's answer (the base's: step off the crack, the gap in the spears, jump the line) comes FIRST: a person dodging a strike does not also
## weave the body (the critic's S3: the body's answer must not break the old answers).
func _answer(id: StringName, t: int) -> bool:
	_answering = true
	var r: bool = super._answer(id, t)
	_answering = false
	return r


var _answering: bool = false


func _walk_to(x: float) -> void:
	if _answering:
		super._walk_to(x)
		return
	if _escape_f > 0:
		return  # stepping out of the body beats any target
	var dx: float = x - hero.global_position.x
	if absf(dx) <= 6.0:
		return
	var s: float = signf(dx)
	var hit: Array = _span_at(hero.global_position.x + s * LOOK_PX)
	if not hit.is_empty():
		if float(hit[2]) > boss.floor_y - HIGH_PX and hero.is_on_floor() and _jump_cd == 0:
			_press(&"jump", 16)  # a low part: hop it
			_jump_cd = 30
			_press(&"move_right" if s > 0.0 else &"move_left", 2)
		return  # a high one: wait for it to pass
	_press(&"move_right" if s > 0.0 else &"move_left", 2)


## Between moves: with the body live a person hits the head from IN FRONT of its face (the body trails behind the neck).
func _fight() -> void:
	if not boss.r63_live:
		super._fight()
		return
	if boss.state == &"idle" and boss.head.y < boss.floor_y - 8.0:
		# the swim: its head and humps hurt and the head swims on; a person steps back out of its way (a little off the head, on his own side,
		# never into an edged part) and waits there for the next move's window
		var side: float = signf(hero.global_position.x - boss.head.x + 0.01)
		var wx: float = boss.head.x + side * 90.0
		if wx < boss.bounds.x + 24.0 or wx > boss.bounds.y - 24.0:
			wx = boss.head.x - side * 90.0
		_walk_to(clampf(wx, boss.bounds.x + 24.0, boss.bounds.y - 24.0))
		return
	if boss.exposed and boss.head.y < boss.floor_y - 8.0:
		var target: Vector2 = boss.head + boss.hdir * RotSerpent.HEAD_AHEAD
		hero.input.mouse_override = target
		var s: float = signf(boss.hdir.x) if absf(boss.hdir.x) > 0.2 else signf(hero.global_position.x - boss.head.x + 0.01)
		var stand: float = clampf(target.x + 30.0 * s, boss.bounds.x + 20.0, boss.bounds.y - 20.0)
		_walk_to(stand)
		if absf(hero.global_position.x - target.x) < 70.0:
			if target.y < hero.global_position.y - 40.0 and _jump_cd == 0 and hero.is_on_floor():
				_press(&"jump", 16)
				_jump_cd = 34
			_press(&"attack_a", 2)
		return
	super._fight()


func _physics_process(delta: float) -> void:
	if hero != null and is_instance_valid(hero) and boss != null:
		if boss.tick % 30 == 0:
			_react = rng.randi_range(22, 32) if _touched < 3 else rng.randi_range(16, 20)
		_seen.append(_danger_now() if boss.r63_live else [])
		while _seen.size() > 40:
			_seen.pop_front()
		if _escape_f > 0:
			_escape_f -= 1
			_hold[&"move_right" if _escape_dir > 0.0 else &"move_left"] = 2
		elif boss.r63_live:
			var sp: Array = _span_at(hero.global_position.x)
			if not sp.is_empty():
				var mid: float = (float(sp[0]) + float(sp[1])) * 0.5
				_escape_dir = signf(hero.global_position.x - mid + 0.01)
				_escape_f = 8
	super._physics_process(delta)
