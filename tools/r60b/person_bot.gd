extends RefCounted
## Run 60 lane B: THE PERSON BOT for the final boss at Cairnspire (X6, X7). It decides ONLY from the reader (tools/r60b/reader.gd: the drawn pose
## and the drawn marks on its screen) and from the body it sees (where he stands). Never a move id. Its limits are Run 57's person, pinned in
## docs/goal60/ANSWERS_B.md BEFORE the first reading (frozen: a change after a reading means a new reading on 24):
##   * it reacts in 22-30 ticks to a tell met fewer than twice, 16-20 once met twice; it MISREADS (no answer at all for that showing) 35 % of the
##     reads of a tell met fewer than twice and 12 % after; what it has met carries over the fights of one run (a person retries); nothing off screen;
##   * a gold parry is timed from the gold seed's approach as it is SEEN (distance / its speed on screen) and mistimed 1 in 3 (12 ticks early).
## Answers (BOSS_FIGHT_PLAN.md section 1, the paper's dodges): the crook's arc = a full hop (or nothing if he is not in it); the red glint = its motes
## dodged as they come (a hop when one's path crosses him); the gold glint = parry the seed; the rain's columns = walk to the nearest gap and stay;
## the floor ring = hop each wave front as it reaches him. Between tells: in to ~36 px of his body and swing every 14-20 ticks; never into a warn.
## At the plea it kills (or holds INTERACT: choice spare). Input only through Input.action_press / release and hero.input.mouse_override.
## Never named as a class: loaded by path.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"interact"]
const REACT_NEW: Vector2i = Vector2i(22, 30)
const REACT_LEARNED: Vector2i = Vector2i(16, 20)
const MISS_NEW: float = 0.35
const MISS_LEARNED: float = 0.12
const PARRY_MISS_ONE_IN: int = 3
const SWING: Vector2i = Vector2i(14, 20)
const NEAR_PX: float = 36.0
const HOP_LEAD: int = 8  ## a hop timed by a SEEN warn length leaves this many of HIS ticks before the strike (the feet pass 32 px about 5-6 ticks in)
## How long a READ answer lasts after its reaction (the tell's own marks may leave the screen before its shots, waves or columns do)
const HOLD: Dictionary = {"crook_arc": 30, "red_glint": 160, "gold_glint": 260, "gold_seed": 260, "rain_columns": 90, "floor_ring": 150, "return_mark": 0}
# R63H begin
## Run 63 H (Run 55 lesson 5: a bot gets a new kind's answer before it is measured): with BOSSES > R63 WAR + HALL BOSS the crook's arc is crook_turn's
## two arcs (front live 46, back live 76): the read answer holds 70 ticks so the second arc meets a second hop (a person sees both arcs drawn from tick 8).
const R63H_HOLD_CROOK: int = 70
# R63H end

var hero: Hero = null
var boss: Node2D = null
var reader: RefCounted = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hall: Vector2 = Vector2(272.0, 2112.0)
var choice: String = "kill"
var t: int = 0
var met: Dictionary = {}  ## tell -> times met (shared by the fights of one run)
var plan: Dictionary = {}  ## tell -> {"act_at", "miss", "parry_at"}
var reads: Dictionary = {"new": 0, "learned": 0, "missed": 0}
var did: Dictionary = {}
var last_act: String = ""
var where: Dictionary = {}  ## ticks by what he was doing (report)
var _hold: Dictionary[StringName, int] = {}
var _jump_cd: int = 0
var _swing_at: int = 0
var _gap_x: float = INF  ## the rain: the floor x he walks to
var _shot_prev: Array[Vector2] = []  ## last tick's shot centres (their speed on screen)
var _gold_prev: Vector2 = Vector2.INF
var _answer: Dictionary = {}  ## tell -> the last tick its read answer holds
var warn_len: Dictionary = {}  ## tell -> ticks from its first showing to its first live tick, as SEEN (carried over the fights of one run, like met)
var bt: int = 0  ## ticks the boss's drawing MOVED (not frozen by hit-stop): a person times a strike by the drawn motion, not by the clock


func setup(h: Hero, b: Node2D, r: RefCounted, seed_v: int, hl: Vector2) -> void:
	hero = h
	boss = b
	reader = r
	hall = hl
	rng.seed = seed_v * 7 + 3


func release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_hold.clear()
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func press(a: StringName, frames: int = 1) -> void:
	_hold[a] = maxi(int(_hold.get(a, 0)), frames)
	did[String(a)] = int(did.get(String(a), 0)) + 1


## Held keys count HIS ticks: while the hero is frozen by hit-stop a held jump stays held (a key held through a freeze is still held after it;
## counting wall ticks cut every hop that followed a landed blow to a 37 px tap).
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


func _walk_to(x: float, tol: float = 5.0) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > tol:
		press(&"move_right" if dx > 0.0 else &"move_left", 2)


func _hop() -> void:
	if hero.is_on_floor() and _jump_cd == 0:
		press(&"jump", 16)  # a full hop (held, his ticks): feet over 32 px from about tick 6
		_jump_cd = 30
		last_act = "hop"


func hurt_rect() -> Rect2:
	for n: Node in hero.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero" and hb.enabled:
			return hb.global_rect()
	return Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))


func _active(tn: String) -> bool:
	return int(_answer.get(tn, -1)) >= t


## One tick: `fresh` = the tells the reader first named this tick.
func tick(fresh: Array[String]) -> void:
	t += 1
	if is_instance_valid(boss) and int(boss.get(&"hitstop_f")) == 0:
		bt += 1
	_jump_cd = maxi(0, _jump_cd - 1)
	for tn: String in fresh:
		var n: int = int(met.get(tn, 0))
		met[tn] = n + 1
		var learned: bool = n >= 2
		var react: int = rng.randi_range(REACT_LEARNED.x, REACT_LEARNED.y) if learned else rng.randi_range(REACT_NEW.x, REACT_NEW.y)
		var miss: bool = rng.randf() < (MISS_LEARNED if learned else MISS_NEW)
		reads["learned" if learned else "new"] = int(reads["learned" if learned else "new"]) + 1
		if miss:
			reads["missed"] = int(reads["missed"]) + 1
		plan[tn] = {"act_at": t + react, "miss": miss, "parry_early": rng.randi_range(1, PARRY_MISS_ONE_IN) == 1, "seen": bt}
	for tn: String in plan.keys():  # a person learns when a tell's strike comes: its warn length as seen (first showing -> first live mark)
		var pl0: Dictionary = plan[tn] as Dictionary
		if not pl0.has("live_at"):
			var live_now: Array[Dictionary] = reader.call(&"marks_of", tn) as Array[Dictionary]
			if tn == "floor_ring":
				live_now = reader.call(&"marks_shaped", "wave", "live") as Array[Dictionary]  # the ring's strike is its fronts (another shape): defect found by reading 1's trace (the ring's timing was never learned, so a learned person hopped on his fast reaction and landed in the fronts)
			for m: Dictionary in live_now:
				if String(m["stage"]) == "live":
					pl0["live_at"] = bt
					warn_len[tn] = bt - int(pl0["seen"])
					break
	for tn: String in plan.keys():
		var pl: Dictionary = plan[tn] as Dictionary
		if not bool(pl["miss"]) and t == int(pl["act_at"]):
			# R63H begin
			var hold: int = int(HOLD.get(tn, 60))
			if tn == "crook_arc" and R63Scope.boss_wh():
				hold = R63H_HOLD_CROOK
			_answer[tn] = t + hold
			# R63H end
			if tn in ["gold_glint", "gold_seed"]:
				_answer["parry_early"] = bool(pl["parry_early"])  # this showing's parry is the 1-in-3 mistimed one (12 ticks early)
	var on: Dictionary = reader.get(&"on_screen") as Dictionary
	for tn: String in plan.keys():
		if not on.has(tn) and t > int((plan[tn] as Dictionary)["act_at"]):
			plan.erase(tn)
	var st: StringName = boss.get(&"state") as StringName if is_instance_valid(boss) else &"done"
	if st in [&"kill", &"spare", &"done"]:
		_walk_to(hall.y + 1000.0)  # the corridor and on to the far edge (past it: he keeps walking east)
		_count("after")
	elif st == &"plea":
		_plea()
	elif st == &"dormant":
		_walk_to(hall.x + 80.0)
	else:
		_fight()
	_apply()


func _count(k: String) -> void:
	where[k] = int(where.get(k, 0)) + 1


func _plea() -> void:
	var at: Vector2 = boss.call(&"plea_pos") as Vector2
	if absf(at.x - hero.global_position.x) > 60.0:
		_walk_to(at.x - 40.0 * signf(at.x - hero.global_position.x), 4.0)
	elif choice == "spare":
		if _hold.has(&"attack_a"):  # a person who spares stops swinging (a swing still held from the last blow would land on the plea: a kill)
			_hold.erase(&"attack_a")
			Input.action_release(&"attack_a")
		press(&"interact", 2)
	elif t % 20 == 0:
		hero.input.mouse_override = at
		press(&"attack_a", 3)


func _fight() -> void:
	var hr: Rect2 = hurt_rect()
	var bx: float = boss.global_position.x
	last_act = ""
	# the gold question: parry the seed when it arrives (as seen), else hold still facing it
	if _active("gold_glint") or _active("gold_seed"):
		var gs: Array[Dictionary] = reader.call(&"marks_shaped", "shot") as Array[Dictionary]
		for m: Dictionary in gs:
			if String(m["kind"]) != "gold":
				continue
			var c: Vector2 = (m["rect"] as Rect2).get_center()
			var sp: float = c.distance_to(_gold_prev) if _gold_prev != Vector2.INF else 0.0
			_gold_prev = c
			var dist: float = maxf(0.0, absf(c.x - hr.get_center().x) - 11.0)  # its edge to his body's edge (the seed is 10 wide, his hurt rect 12)
			var eta: float = dist / maxf(0.5, sp)
			var early: bool = bool(_answer.get("parry_early", false))
			if eta <= (16.0 if early else 4.0):
				hero.input.mouse_override = c
				press(&"parry", 3)
				last_act = "parry"
			_count("gold")
			return
	else:
		_gold_prev = Vector2.INF
	# the rain's columns: the nearest gap, held while the columns are drawn
	var cols: Array[Dictionary] = reader.call(&"marks_shaped", "column_warn") as Array[Dictionary]
	cols.append_array(reader.call(&"marks_shaped", "column") as Array[Dictionary])
	if not cols.is_empty() and (_active("rain_columns") or _gap_x != INF):
		# R64H begin
		var body: Rect2 = _r64_body()
		if body.size.x > 0.0:
			cols.append({"rect": body.grow_individual(4.0, 0.0, 4.0, 0.0), "kind": "red", "stage": "warn", "shape": "body"})  # his body is no gap
		# R64H end
		if not _in_any(cols, hr):
			_gap_x = hero.global_position.x  # already clear: stand still (a person stops in the gap)
		elif _gap_x == INF or _in_any(cols, Rect2(Vector2(_gap_x - hr.size.x * 0.5, hr.position.y), hr.size)):
			_gap_x = _nearest_gap(cols, hr)
		_walk_to(_gap_x, 2.0)
		last_act = "gap"
		_count("gap")
		return
	_gap_x = INF
	# the floor ring and its waves: hop each front as it reaches him
	if _active("floor_ring"):
		for m: Dictionary in reader.call(&"marks_shaped", "wave", "live") as Array[Dictionary]:
			var r: Rect2 = m["rect"] as Rect2
			if r.grow_individual(30.0, 0.0, 30.0, 0.0).intersects(hr):
				_hop()  # a front 5 of its ticks away: up before it arrives (a hop passes 20 px about 4 ticks in)
		var ring: Array[Dictionary] = reader.call(&"marks_shaped", "wave_warn") as Array[Dictionary]
		if not ring.is_empty() and absf(hr.get_center().x - (ring[0]["rect"] as Rect2).get_center().x) < 60.0:
			var pl: Dictionary = plan.get("floor_ring", {}) as Dictionary
			var wl: int = int(warn_len.get("floor_ring", -1))
			if wl < 0 or bt >= int(pl.get("seen", bt)) + wl - HOP_LEAD:
				_hop()  # near the ring when it slams: up on the reaction (first met) or timed to the slam it has seen
	# the motes: hop a shot whose path crosses him within 14 ticks (only when the glint was read)
	var shots: Array[Vector2] = []
	for m: Dictionary in reader.call(&"marks_shaped", "shot") as Array[Dictionary]:
		if String(m["kind"]) == "red":
			shots.append((m["rect"] as Rect2).get_center())
	if _active("red_glint"):
		for c: Vector2 in shots:
			var v: Vector2 = _vel_of(c)
			for k: int in range(2, 15, 2):
				if Rect2(c + v * float(k) - Vector2(4.0, 4.0), Vector2(8.0, 8.0)).intersects(hr.grow(4.0)):
					_hop()
					break
	_shot_prev = shots
	# the crook: a full hop when he stands in the arc's mark
	if _active("crook_arc"):
		for m: Dictionary in reader.call(&"marks_of", "crook_arc") as Array[Dictionary]:
			if (m["rect"] as Rect2).grow(10.0).intersects(hr):
				var pl: Dictionary = plan.get("crook_arc", {}) as Dictionary
				var wl: int = int(warn_len.get("crook_arc", -1))
				if wl < 0 or String(m["stage"]) == "live" or bt >= int(pl.get("seen", bt)) + wl - HOP_LEAD:
					_hop()  # first met: on its reaction; learned: timed to the strike it has seen before
				_count("crook")
				return
	# R64H begin
	if _r64_leave_body(hr):
		return
	# R64H end
	# between tells: in to ~36 px of his body (never into a warn mark), swing every 14-20 ticks
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = -1.0
	if _active("red_glint") and absf(hero.global_position.x - bx) < 90.0:
		# R64H begin
		if not (R64Contact.on() and -float(int(boss.get(&"facing"))) != side):  # his body hurts: no walking through him to his back (the motes are hopped)
			side = -float(int(boss.get(&"facing")))  # the crimson lantern read up close: behind him (his motes fly the way he faces)
			last_act = "behind"
		# R64H end
	var want: float = clampf(bx + side * NEAR_PX, hall.x + 16.0, hall.y - 16.0)
	var into_warn: bool = false
	var step: Rect2 = hr
	step.position.x += signf(want - hero.global_position.x) * 8.0
	for m: Dictionary in reader.get(&"marks") as Array:
		if String(m["kind"]) == "red" and String(m["shape"]) in ["sweep", "column_warn", "column"] and (m["rect"] as Rect2).intersects(step) and not (m["rect"] as Rect2).intersects(hr):
			into_warn = true
	if not into_warn:
		_walk_to(want, 8.0)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -30.0)
	if absf(hero.global_position.x - bx) < 64.0 and t >= _swing_at and boss.visible:
		press(&"attack_a", 3)
		_swing_at = t + rng.randi_range(SWING.x, SWING.y)
		last_act = "swing"
		_count("in_reach")
	else:
		_count("walking")


# R64H begin
## Run 64 H (BOSSES > R64 CONTACT; the bot's answer written BEFORE the first contact reading, Run 55 lesson 5; the brief: "the test player learns to leave
## the body's line first"): his body hurts on touch, so this person never stands in it. It reads the body AS DRAWN (the boss's r64_body_parts(): his
## robe and head) and (1) when that body (grown 6 px) is on or beside its hurt rect, walks out to its own side, never through him; (2) never walks through
## him to his back for the motes (it hops them where it stands); (3) his body is no rain gap. With the row OFF nothing here runs.
func _r64_body() -> Rect2:
	if not R64Contact.on() or not is_instance_valid(boss) or not boss.has_method(&"r64_body_parts"):
		return Rect2()
	var out: Rect2 = Rect2()
	var any: bool = false
	for v: Variant in (boss.call(&"r64_body_parts") as Array):
		out = (v as Rect2) if not any else out.merge(v as Rect2)
		any = true
	return out


func _r64_leave_body(hr: Rect2) -> bool:
	var b: Rect2 = _r64_body()
	if b.size.x <= 0.0 or not b.grow(6.0).intersects(hr):
		return false
	var side: float = signf(hr.get_center().x - b.get_center().x)
	if side == 0.0:
		side = -float(int(boss.get(&"facing")))
	_walk_to(b.get_center().x + side * (b.size.x * 0.5 + hr.size.x * 0.5 + 14.0), 2.0)
	hero.input.mouse_override = boss.global_position + Vector2(0.0, -30.0)
	last_act = "leave body"
	_count("leave_body")
	return true
# R64H end


func _vel_of(c: Vector2) -> Vector2:
	var best: Vector2 = Vector2.ZERO
	var bd: float = 12.0
	for p: Vector2 in _shot_prev:
		var d: float = p.distance_to(c)
		if d < bd:
			bd = d
			best = c - p
	return best


func _in_any(ms: Array[Dictionary], r: Rect2) -> bool:
	for m: Dictionary in ms:
		if (m["rect"] as Rect2).grow(3.0).intersects(r):
			return true
	return false


## The nearest floor x whose hurt-rect-wide strip is clear of every column (grown 3 px), inside the hall.
func _nearest_gap(ms: Array[Dictionary], hr: Rect2) -> float:
	var x0: float = hero.global_position.x
	for k: int in 200:
		for s: float in [1.0, -1.0]:
			var x: float = x0 + s * float(k) * 2.0
			if x < hall.x + 16.0 or x > hall.y - 16.0:
				continue
			if not _in_any(ms, Rect2(Vector2(x - hr.size.x * 0.5, hr.position.y), hr.size)):
				var x2: float = x  # the gap's far edge the same way: aim at its middle
				while x2 + s * 2.0 >= hall.x + 16.0 and x2 + s * 2.0 <= hall.y - 16.0 and not _in_any(ms, Rect2(Vector2(x2 + s * 2.0 - hr.size.x * 0.5, hr.position.y), hr.size)) and absf(x2 - x) < 80.0:
					x2 += s * 2.0
				return (x + x2) * 0.5
	return x0


func report() -> Dictionary:
	return {"reads": reads.duplicate(), "did": did.duplicate(), "where": where.duplicate(), "met": met.duplicate()}
