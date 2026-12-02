extends RefCounted
## Run 57 lead (tools): THE PERSON BOT for the R57 boss. It decides only from the reader (tools/r57/boss_reader.gd: the drawn pose and the drawn marks on
## its screen) and from the body it sees (where the beast stands, which way it faces, which parts are still on it), with tools/r46f/person_bot.gd's limits:
##   * it reacts in 22-30 ticks to a tell met fewer than twice, 16-20 once met twice (r46f's person); it MISREADS (no answer at all) 35 % of the reads of a tell
##     met fewer than twice and 12 % once met twice (the Eye's own person bot, tools/r42e/eye_balance.gd: the baseline's rule); what it has met carries over the
##     fights of one run (the stage hands every fight's bot the same `met` / `warn_len`: a person retries a boss); nothing off its screen. Pinned by the lead on
##     30 Nov 00:45, before any claim was read (docs/goal57/ANSWERS.md 4, amendment 2). Rejected: r46f's "1 read in 3, for ever, memory wiped each fight":
##     with about 30 aimed moves a fight and 5 health it makes every fight a loss by arithmetic, whatever the design (it measures the rule, not the boss).
##   * a gold parry is timed from the gold mark's approach as he sees it (distance / its speed on screen), and it mistimes 1 in 3 (12 ticks early).
## Its answers are section 4's lanes: step out of the marks (rings, stripe, column, belly bracket, landing, fan spots; a mark's "poly" when it has one),
## the cone: behind an intact pile (the arena's EyePile nodes) when one is nearer than the beast, else under the belly; jump a low kick / a foot's
## waves (timed by the warn length it has SEEN before; the first time, on its reaction), parry gold or step out. Between tells it stands under the
## belly (the deliberate best spot: lead 00:04 note 6) and swings the sword chain; every third opening it jumps and aims at a part still on.
## At the plea it kills (or holds INTERACT: --choice=spare). Input only through Input.action_press / release and hero.input.mouse_override.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"interact"]
const REACT_NEW: Vector2i = Vector2i(22, 30)
const REACT_LEARNED: Vector2i = Vector2i(16, 20)
const MISS_ONE_IN: int = 3  ## the gold parry's mistime only (1 in 3, 12 ticks early)
const MISS_NEW: float = 0.35  ## a tell met fewer than twice
const MISS_LEARNED: float = 0.12  ## once met twice
const JUMP_SHAPES: Array[String] = ["bar", "kick"]  ## jump lanes (a low kick); the stomp's foot marks are stepped out of, its waves jumped as they come (_wave_jump)
const GOLD_SHAPES: Array[String] = ["plate", "glint", "shot"]
const RAM_SHAPES: Array[String] = ["backing", "stripe", "plate"]  ## the ram's marks: one read from the back-hop on (its tell)

var hero: Hero = null
var boss: Node2D = null
var reader: RefCounted = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var trench: Vector2 = Vector2(232.0, 1512.0)
var choice: String = "kill"
var t: int = 0
var met: Dictionary = {}  ## tell -> times met
var plan: Dictionary = {}  ## tell -> {at, act_at, miss, parry}
var warn_len: Dictionary = {}  ## tell -> ticks from its first showing to its first live tick (as SEEN)
var reads: Dictionary = {"new": 0, "learned": 0, "missed": 0}
var did: Dictionary = {}  ## what it pressed (report)
var last_act: String = ""
var _hold: Dictionary[StringName, int] = {}
var _jump_cd: int = 0
var _parry_cd: int = 0
var _openings: int = 0
var _in_open: bool = false
var _last_x: float = 0.0
var _stuck_f: int = 0
var _dj_in: int = 0
var fam_last: Dictionary = {}  ## family -> {plan, t}: the last read of a mark family (the ram: backing -> stripe -> plate)
var ram_hold_until: int = -1  ## a read ram holds him (no walking in) until its marks have been gone this long
var roof_ticks: int = 0  ## ticks he stood on the hull's roof (report)
var ram_parry: bool = false  ## this ram: stand and parry its gold end (decided when its stripe is read)
# R63H begin
var cheese: String = ""  ## the stage's --cheese=: "noparry" = this person never presses F
# R63H end
var where: Dictionary = {}  ## ticks by where he was (report): under_belly / in_reach / behind_pile / walking / waiting
var _gold_prev: Dictionary = {}  ## tell -> last x of its gold mark (its speed on screen)


func setup(h: Hero, b: Node2D, r: RefCounted, seed_v: int, tr: Vector2) -> void:
	hero = h
	boss = b
	reader = r
	trench = tr
	rng.seed = seed_v * 7 + 3


func release_all() -> void:
	for a: StringName in ACTIONS:
		if InputMap.has_action(a):
			Input.action_release(a)
	_hold.clear()
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func press(a: StringName, frames: int = 1) -> void:
	# R63H begin
	if cheese == "noparry" and a == &"parry":
		return  # Run 63 H (the lead, 05:19): the same person who never presses F (the P1 bound for a non-parrier); off unless the stage hands --cheese=noparry
	# R63H end
	_hold[a] = maxi(int(_hold.get(a, 0)), frames)
	did[String(a)] = int(did.get(String(a), 0)) + 1


func _apply() -> void:
	for a: StringName in _hold.keys():
		if not InputMap.has_action(a):
			continue
		var left: int = _hold[a]
		if left > 0:
			Input.action_press(a)
			_hold[a] = left - 1
		else:
			Input.action_release(a)


func _walk_to(x: float, tol: float = 5.0) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > tol:
		press(&"move_right" if dx > 0.0 else &"move_left", 2)
		# a person hops what blocks him (a sandbag pile): pressing on, not moving, 8 ticks = a held jump, the second in the air
		if hero.is_on_floor() and absf(hero.global_position.x - _last_x) < 0.4:
			_stuck_f += 1
			if _stuck_f >= 8 and _jump_cd == 0:
				press(&"jump", 16)
				_jump_cd = 30
				_dj_in = 16
				_stuck_f = 0
		else:
			_stuck_f = 0
	_last_x = hero.global_position.x


func _hurt_rect() -> Rect2:
	for n: Node in hero.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero" and hb.enabled:
			return hb.global_rect()
	return Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))


## One tick: `fresh` = the tells the reader first named this tick.
func tick(fresh: Array[String]) -> void:
	t += 1
	_jump_cd = maxi(0, _jump_cd - 1)
	if _dj_in > 0:
		_dj_in -= 1
		if _dj_in == 0 and not hero.is_on_floor():
			press(&"jump", 20)
	_parry_cd = maxi(0, _parry_cd - 1)
	var on0: Dictionary = reader.get(&"on_screen") as Dictionary
	for tn: String in fresh:
		var shp0: String = _shape(tn)
		var heir: String = ""
		for tp: String in plan.keys():
			if tp != tn and on0.has(tp) and _family(_shape(tp)) == _family(shp0) and int((on0[tp] as Dictionary)["first"]) < int(reader.get(&"tick")):
				heir = tp
		var fam: String = _family(shp0)
		if heir == "" and fam == "ram" and fam_last.has(fam) and t - int((fam_last[fam] as Dictionary)["t"]) <= 45:
			plan[tn] = ((fam_last[fam] as Dictionary)["plan"] as Dictionary).duplicate()  # the ram's marks go dark for 8 ticks at its lock: still the same read
			continue
		if heir != "":
			plan[tn] = (plan[heir] as Dictionary).duplicate()  # the same drawn mark going on under the next pose (brace -> ram, red -> gold): one read, not a new one
			continue
		var n: int = int(met.get(tn, 0))
		met[tn] = n + 1
		var react: int = rng.randi_range(REACT_NEW.x, REACT_NEW.y) if n < 2 else rng.randi_range(REACT_LEARNED.x, REACT_LEARNED.y)
		var miss: bool = rng.randf() < (MISS_NEW if n < 2 else MISS_LEARNED)
		var shape: String = String((reader.get(&"tells") as Dictionary)[tn]["shape"])
		var parry: bool = false
		if RAM_SHAPES.has(shape) or GOLD_SHAPES.has(shape):
			parry = n >= 1 and rng.randf() < 0.5  # once it has seen the ram, half the time it stands and parries the gold end
		if RAM_SHAPES.has(shape):
			ram_parry = parry
		plan[tn] = {"at": t, "act_at": t + react, "miss": miss, "parry": parry, "jumped": false}
		reads["missed" if miss else ("new" if n < 2 else "learned")] = int(reads["missed" if miss else ("new" if n < 2 else "learned")]) + 1
	# the warn length it has SEEN: first showing -> first live mark of the same tell
	var on: Dictionary = reader.get(&"on_screen") as Dictionary
	for m: Dictionary in (reader.get(&"marks") as Array):
		var tn2: String = String(m["tell"])
		if tn2 != "" and String(m["stage"]) == "live" and on.has(tn2) and not warn_len.has(tn2):
			warn_len[tn2] = int(reader.get(&"tick")) - int((on[tn2] as Dictionary)["first"])
	var st: StringName = boss.get(&"state") as StringName
	_count_where()
	var on_roof: bool = hero.is_on_floor() and hero.global_position.y < boss.global_position.y - 60.0 and absf(hero.global_position.x - boss.global_position.x) < 90.0
	if st == &"plea":
		_plea()
	elif st in [&"kill", &"spare", &"done", &"dormant"]:
		pass
	elif not _answer():
		if on_roof:
			# he landed on the hull's roof (a part jump) and nothing is to be dodged: he steps off to his side (never instead of a dodge)
			var sd: float = signf(hero.global_position.x - boss.global_position.x)
			if sd == 0.0:
				sd = -1.0
			_walk_to(boss.global_position.x + sd * 120.0, 4.0)
			last_act = "off the roof"
			roof_ticks += 1
		else:
			_offense(st)
	_apply()


## Answer every read tell whose reaction time has come. True when it is dodging (no offense this tick).
func _answer() -> bool:
	var busy: bool = false
	var hr: Rect2 = _hurt_rect()
	var hx: float = hero.global_position.x
	var on: Dictionary = reader.get(&"on_screen") as Dictionary
	var avoid: Array[Vector2] = []  ## x intervals to leave
	for tn: String in plan.keys():
		if not on.has(tn):
			continue
		var p: Dictionary = plan[tn] as Dictionary
		if bool(p["miss"]) or t < int(p["act_at"]):
			continue
		var ms: Array[Dictionary] = reader.call(&"marks_of", tn) as Array[Dictionary]
		if ms.is_empty():
			continue
		var shape: String = _shape(tn)
		if JUMP_SHAPES.has(shape):
			busy = true
			_jump_lane(tn, p, ms, hr)
			continue
		if shape == "cone":
			busy = true
			_cone_lane(ms)
			continue
		if RAM_SHAPES.has(shape):
			fam_last["ram"] = {"plan": p.duplicate(), "t": t}  # only the ram's own marks carry a read over its dark lock ticks (never two uses of any other move)
			busy = true
			ram_hold_until = t + 30
			_ram_lane(tn, ms, hr)
			continue
		if bool(p["parry"]) and GOLD_SHAPES.has(shape):
			busy = true
			last_act = "parry_wait " + tn
			_parry_lane(tn, ms, hr)
			continue
		var warn_now: Array[Vector2] = []
		for m: Dictionary in ms:
			var r: Rect2 = m["rect"] as Rect2
			if r.end.y < hr.position.y - 8.0:
				continue  # above his head (a shell still in the air, the column's top): the floor mark under it is what he leaves
			var iv: Vector2 = _x_span(m, hr)
			if iv.y >= iv.x:
				avoid.append(iv)
				if String(m["stage"]) == "warn":
					warn_now.append(iv)
		if shape != "foot":
			continue  # only the stomp's fixed paths are remembered after they go dark (a moving mark's old place means nothing)
		if not warn_now.is_empty():
			p["spans"] = warn_now.duplicate()  # the last warn it SAW for this tell
		else:
			for v: Variant in (p.get("spans", []) as Array):
				avoid.append(v as Vector2)  # the warn went dark (the stomp's paths when its waves run): it still remembers where they were
	_wave_jump(hr)
	# R64H begin
	if not avoid.is_empty():
		var lg: Vector2 = _r64_legs()
		if lg.y >= lg.x:
			avoid.append(lg)  # the legs are no place to step out to
	# R64H end
	if not busy and t < ram_hold_until:
		busy = true  # between the back-hop and the stripe (the lock's first 8 ticks draw nothing): he does not walk into the beast that just backed off
		last_act = "ram hold (lock)"
	if not avoid.is_empty():
		busy = true
		var inside: bool = false
		for iv: Vector2 in avoid:
			if hr.end.x > iv.x - 2.0 and hr.position.x < iv.y + 2.0:
				inside = true
		if inside:
			var sx: float = _safe_x(avoid, 3.0)
			last_act = "step_out to %d" % int(sx)
			_walk_to(sx, 2.0)
			if absf(sx - hx) > 36.0 and hero.is_on_floor() and _jump_cd == 0:
				press(&"dash", 1)
				_jump_cd = 30
		else:
			last_act = "hold clear"
			_hit_if_close()  # safe where he stands: keep swinging if the beast is in reach (never walk back in under a mark)
	return busy


## A live low thing (a stomp wave, a kick, a landing wave) running at him on the floor: jump it when its front is 4-26 px away (he sees it come).
## The ram (section 4: "get OUT past the stop line, or stand and parry the end"). The back-hop (`backing`) is its tell: he holds his ground (never
## follows it in: the line is his x at the lock + 24, so where he stands is where the stripe ends). Once the stripe is drawn: run past its upright
## bar (the stop line) by his half body + 12 px, dashing when far; or, with a parry read, stand and parry the gold plate as it comes.
func _ram_lane(tn: String, ms: Array[Dictionary], hr: Rect2) -> void:
	var bx: float = boss.global_position.x
	var line_x: float = INF
	for m: Dictionary in (reader.get(&"marks") as Array):
		var r: Rect2 = m["rect"] as Rect2
		if String(m["shape"]) == "stripe" and r.size.y >= 40.0:
			line_x = r.get_center().x  # the stop line's upright bar
	if line_x == INF:
		for m2: Dictionary in (reader.get(&"marks") as Array):
			var r2: Rect2 = m2["rect"] as Rect2
			if String(m2["shape"]) == "stripe" and r2.size.x > 1.0:
				line_x = r2.end.x if r2.get_center().x > bx else r2.position.x  # the stripe's far end (the bar is gone in the run)
	if ram_parry:
		last_act = "ram parry_wait " + tn
		hero.input.mouse_override = Vector2(bx, boss.global_position.y - 60.0)
		for m3: Dictionary in ms:
			if String(m3["shape"]) == "plate" and String(m3["kind"]) == "gold":
				_parry_lane(tn, ms, hr)
		return
	if line_x == INF:
		last_act = "ram hold (backing)"
		return
	var dir: float = signf(line_x - bx)
	var target: float = line_x + dir * 19.0
	var hx: float = hero.global_position.x
	if (target - hx) * dir > 0.0:
		last_act = "ram past line %d" % int(target)
		_walk_to(target + dir * 6.0, 1.0)
		if absf(target - hx) > 30.0 and hero.is_on_floor() and _jump_cd == 0:
			press(&"dash", 1)
			_jump_cd = 30
	else:
		last_act = "ram clear"


func _family(shape: String) -> String:
	return "ram" if RAM_SHAPES.has(shape) else ("bolt" if shape in ["glint", "shot"] else shape)


func _wave_jump(hr: Rect2) -> void:
	if not hero.is_on_floor() or _jump_cd > 0:
		return
	for m: Dictionary in (reader.get(&"marks") as Array):
		if String(m["stage"]) != "live" or String(m["kind"]) != "red":
			continue
		var r: Rect2 = m["rect"] as Rect2
		if r.size.y > 24.0 or r.end.y < hr.end.y - 4.0:
			continue
		var gap: float = maxf(r.position.x - hr.end.x, hr.position.x - r.end.x)
		if gap >= 4.0 and gap <= 26.0:
			press(&"jump", 14)
			_jump_cd = 26
			last_act = "jump wave"
			return


func _hit_if_close() -> void:
	var bx: float = boss.global_position.x
	if absf(hero.global_position.x - bx) < 100.0 and t % 3 != 0:
		hero.input.mouse_override = Vector2(bx, boss.global_position.y - 70.0)
		press(&"attack_a", 2)


func _shape(tn: String) -> String:
	return String(((reader.get(&"tells") as Dictionary).get(tn, {}) as Dictionary).get("shape", ""))


func plan_of(tn: String) -> Dictionary:
	var p: Dictionary = (plan.get(tn, {}) as Dictionary).duplicate()
	p["now"] = t
	return p


func _count_where() -> void:
	var dx: float = absf(hero.global_position.x - boss.global_position.x)
	var k: String = "waiting"
	if dx < 38.0:
		k = "under_belly"
	elif dx < 110.0:
		k = "in_reach"
	else:
		for pile: Node in _piles():
			if hero.global_position.x > float(pile.get(&"x0")) - 30.0 and hero.global_position.x < float(pile.get(&"x1")) + 30.0:
				k = "behind_pile"
		if k == "waiting" and absf(hero.velocity.x) > 20.0:
			k = "walking"
	where[k] = int(where.get(k, 0)) + 1


## The x span a mark covers at his height (its "poly" when it has one: the cone, the jets; else its rect). Empty = (1, 0).
func _x_span(m: Dictionary, hr: Rect2) -> Vector2:
	var r: Rect2 = m["rect"] as Rect2
	if not m.has("poly") or (m["poly"] as PackedVector2Array).size() < 3:
		return Vector2(r.position.x, r.end.x)
	var band: PackedVector2Array = PackedVector2Array([Vector2(r.position.x - 400.0, hr.position.y), Vector2(r.end.x + 400.0, hr.position.y),
		Vector2(r.end.x + 400.0, hr.end.y), Vector2(r.position.x - 400.0, hr.end.y)])
	var lo: float = INF
	var hi: float = -INF
	for cut: PackedVector2Array in Geometry2D.intersect_polygons(m["poly"] as PackedVector2Array, band):
		for q: Vector2 in cut:
			lo = minf(lo, q.x)
			hi = maxf(hi, q.x)
	return Vector2(lo, hi) if lo <= hi else Vector2(1.0, 0.0)


## The sweep's cone (section 4): far away, behind an intact sandbag pile (>= 70 px from the lamp); close in, under the belly (the beam cannot dip
## under 25 degrees). The piles are read from the arena's EyePile nodes (their rects and state as drawn), never from the boss.
func _cone_lane(_ms: Array[Dictionary]) -> void:
	var hx: float = hero.global_position.x
	var bx: float = boss.global_position.x
	var face: int = int(boss.get(&"facing")) if boss.get(&"facing") != null else 1
	var lamp_x: float = bx - 4.0 * float(face)
	var side: float = signf(hx - bx)
	if side == 0.0:
		side = -1.0
	var belly_x: float = bx + side * 18.0
	# R64H begin
	var lg: Vector2 = _r64_legs()
	if lg.y >= lg.x:
		belly_x = (lg.x - 6.0 - R64_MARGIN) if side < 0.0 else (lg.y + 6.0 + R64_MARGIN)  # close in but outside the legs: the beam cannot dip under 25 deg there either
	# R64H end
	var best_x: float = belly_x
	var best_d: float = absf(belly_x - hx)
	for pile: Node in _piles():
		if int(pile.get(&"state")) >= 2:
			continue  # rubble: no cover
		var x0: float = float(pile.get(&"x0"))
		var x1: float = float(pile.get(&"x1"))
		var behind: float = x0 - 14.0 if lamp_x > x1 else x1 + 14.0
		if absf(behind - lamp_x) < 70.0:
			continue
		if absf(behind - hx) < best_d:
			best_d = absf(behind - hx)
			best_x = behind
	last_act = "cone -> %s %d" % ["belly" if best_x == belly_x else "pile", int(best_x)]
	_walk_to(best_x, 4.0)
	if best_d > 110.0 and hero.is_on_floor() and _jump_cd == 0:
		press(&"dash", 1)
		_jump_cd = 30


var _pile_cache: Array[Node] = []
var _piles_scanned: bool = false


func _piles() -> Array[Node]:
	if not _piles_scanned and hero != null and hero.get_parent() != null:
		_piles_scanned = true
		var stack: Array[Node] = [hero.get_parent()]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is EyePile:
				_pile_cache.append(n)
			for c: Node in n.get_children():
				stack.append(c)
	return _pile_cache


func _jump_lane(tn: String, p: Dictionary, ms: Array[Dictionary], hr: Rect2) -> void:
	var near: bool = false
	var live_now: bool = false
	for m: Dictionary in ms:
		var r: Rect2 = m["rect"] as Rect2
		if hr.end.x > r.position.x - 30.0 and hr.position.x < r.end.x + 30.0:
			near = true
		if String(m["stage"]) == "live":
			live_now = true
	if not near:
		last_act = "clear of " + tn
		return
	var first: int = int(((reader.get(&"on_screen") as Dictionary)[tn] as Dictionary)["first"])
	var since: int = int(reader.get(&"tick")) - first
	var go: bool = false
	if warn_len.has(tn):
		go = since >= int(warn_len[tn]) - 5  # it knows the rhythm: jump just before the bar goes live
	else:
		go = true  # the first time: jump on its reaction
	if live_now and since > int(warn_len.get(tn, 0)) + 18:
		go = true  # a second wave / a long live bar
	if go and hero.is_on_floor() and _jump_cd == 0:
		press(&"jump", 14)
		_jump_cd = 26
		last_act = "jump " + tn


func _parry_lane(tn: String, ms: Array[Dictionary], hr: Rect2) -> void:
	var g: Rect2 = Rect2()
	var found: bool = false
	for m: Dictionary in ms:
		if String(m["shape"]) in GOLD_SHAPES:
			g = m["rect"] as Rect2
			found = true
	if not found:
		return
	var cx: float = g.get_center().x
	var px: float = float(_gold_prev.get(tn, cx))
	_gold_prev[tn] = cx
	var speed: float = maxf(0.5, absf(cx - px))
	var gap: float = maxf(0.0, maxf(g.position.x - hr.end.x, hr.position.x - g.end.x))
	var tt: float = gap / speed
	hero.input.mouse_override = g.get_center()
	var lead: float = 4.0
	if not _gold_prev.has(tn + "_mis"):
		_gold_prev[tn + "_mis"] = 12.0 if rng.randi() % MISS_ONE_IN == 0 else 0.0
	lead += float(_gold_prev[tn + "_mis"])
	if (tt <= lead or gap <= 10.0) and _parry_cd == 0:  # timed by its approach; a gold blade already at his face: parry now
		press(&"parry", 3)
		_parry_cd = 40
		last_act = "parry " + tn
		_gold_prev.erase(tn + "_mis")


## The nearest x (inside the trench) where his body is out of every interval.
func _safe_x(iv: Array[Vector2], margin: float) -> float:
	var hx: float = hero.global_position.x
	var best: float = hx
	var bd: float = INF
	var x: float = hx - 320.0
	while x <= hx + 320.0:
		var ok: bool = x > trench.x + 14.0 and x < trench.y - 14.0
		for v: Vector2 in iv:
			if x + 7.0 > v.x - margin and x - 7.0 < v.y + margin:
				ok = false  # his body is 12 px wide (the hurt rect)
		for pile: Node in _piles():
			if int(pile.get(&"state")) < 2 and x + 7.0 > float(pile.get(&"x0")) and x - 7.0 < float(pile.get(&"x1")):
				ok = false  # inside a standing pile: no floor there
		var cost: float = absf(x - hx)
		for pile2: Node in _piles():
			var pc: float = (float(pile2.get(&"x0")) + float(pile2.get(&"x1"))) * 0.5
			if int(pile2.get(&"state")) < 2 and hero.is_on_floor() and minf(x, hx) < pc and pc < maxf(x, hx):
				cost += 120.0  # a standing pile between him and the spot: a person takes the free side (he stalled against pile B under a belly bracket)
		if ok and cost < bd:
			bd = cost
			best = x
		x += 4.0
	return best


func _parts_on() -> Array[StringName]:
	var out: Array[StringName] = []
	var br: Array = boss.call(&"broken_parts") as Array if boss.has_method(&"broken_parts") else []
	for id: StringName in [&"turret", &"pod"]:
		if not br.has(id):
			out.append(id)
	return out


# R64H begin
## Run 64 H (BOSSES > R64 CONTACT; the bot's answer written BEFORE the first contact reading, Run 55 lesson 5; the brief: "the test player learns to leave
## the body's line first"): the machine's body hurts on touch, so this person never stands in it. It reads the body AS DRAWN (the boss's
## r64_body_parts(): the hull and the drawn legs) and (1) fights from OUTSIDE the legs on its own side (the outer leg's edge + its half body + 12 px), never
## under the belly; (2) a leg is an obstacle for every step-out; (3) caught inside the legs' span (it walked over him) it dashes out the near side (the dash's
## own frames carry him through a leg) or walks out; (4) no jump at a part that stands over the legs. With the row OFF nothing here runs.
const R64_MARGIN: float = 12.0


func _r64_legs() -> Vector2:
	if not R64Contact.on() or not is_instance_valid(boss) or not boss.has_method(&"r64_body_parts"):
		return Vector2(1.0, 0.0)
	var lo: float = INF
	var hi: float = -INF
	var floor_y: float = boss.global_position.y
	for v: Variant in (boss.call(&"r64_body_parts") as Array):
		var r: Rect2 = v as Rect2
		if r.end.y > floor_y - 50.0:  # what reaches his height on the floor: the legs (and the hull when it squats)
			lo = minf(lo, r.position.x)
			hi = maxf(hi, r.end.x)
	return Vector2(lo, hi) if lo <= hi else Vector2(1.0, 0.0)


## True when it is leaving the body's line this tick (no offense).
func _r64_leave_body(hr: Rect2) -> bool:
	var lg: Vector2 = _r64_legs()
	if lg.y < lg.x:
		return false
	var hx: float = hr.get_center().x
	var half: float = hr.size.x * 0.5
	if hx + half < lg.x - 6.0 or hx - half > lg.y + 6.0:
		return false
	var mid: float = (lg.x + lg.y) * 0.5
	var out_x: float = (lg.x - half - R64_MARGIN) if hx < mid else (lg.y + half + R64_MARGIN)
	_walk_to(out_x, 2.0)
	if hx > lg.x and hx < lg.y and hero.is_on_floor() and _jump_cd == 0:
		press(&"dash", 1)  # inside the legs' span: out the near side on the dash's own frames
		_jump_cd = 30
	last_act = "leave body"
	where["leave_body"] = int(where.get("leave_body", 0)) + 1
	return true
# R64H end


## No tell to answer: under the belly, the sword chain; every third opening a jump at a part still on the beast.
func _offense(st: StringName) -> void:
	var bx: float = boss.global_position.x
	var fy: float = boss.global_position.y
	var face: int = int(boss.get(&"facing")) if boss.get(&"facing") != null else 1
	var open: bool = st in [&"idle", &"kneel", &"shed"] or (st == &"move" and (reader.get(&"marks") as Array).is_empty())
	if open and not _in_open:
		_openings += 1
	_in_open = open
	var side: float = signf(hero.global_position.x - bx)
	if side == 0.0:
		side = -1.0
	# R64H begin
	var lg: Vector2 = _r64_legs()
	if lg.y >= lg.x:
		if _r64_leave_body(_hurt_rect()):
			hero.input.mouse_override = Vector2(bx, fy - 70.0)
			return
		var stand: float = (lg.x - 6.0 - R64_MARGIN) if side < 0.0 else (lg.y + 6.0 + R64_MARGIN)
		_walk_to(stand, 4.0)  # outside the drawn legs on its own side: the sword reaches the legs' box from there
	else:
		_walk_to(bx + side * 30.0, 8.0)  # under the hull, just behind the front foot slam (22..52 in front): a short step out of every hull mark
	# R64H end
	var parts: Array[StringName] = _parts_on()
	var aim: Vector2 = Vector2(bx, fy - 80.0)
	var go_part: bool = _openings % 3 == 0 and not parts.is_empty() and (reader.get(&"marks") as Array).is_empty()  # never jumps at a part while anything is marked (the vent column is above)
	# R64H begin
	if lg.y >= lg.x:
		go_part = false  # a part stands over the legs: no jump into the body
	# R64H end
	if go_part:
		var id: StringName = parts[0]
		aim = Vector2(bx - 4.0 * face, fy - 128.0) if id == &"turret" else Vector2(bx - 56.0 * face, fy - 118.0)
		if absf(hero.global_position.x - aim.x) > 40.0:
			_walk_to(aim.x - side * 20.0, 6.0)
		elif hero.is_on_floor() and _jump_cd == 0:
			press(&"jump", 16)
			_jump_cd = 40
	hero.input.mouse_override = aim
	if absf(hero.global_position.x - aim.x) < 90.0 and t % 3 != 0:
		press(&"attack_a", 2)
		last_act = "hit " + ("part" if go_part else "hull")


func _plea() -> void:
	var bx: float = boss.global_position.x
	hero.input.mouse_override = Vector2(bx, boss.global_position.y - 70.0)
	if choice == "spare":
		if absf(hero.global_position.x - bx) > 80.0:
			_walk_to(bx, 40.0)
		else:
			press(&"interact", 2)
		last_act = "spare"
		return
	_walk_to(bx, 30.0)
	if absf(hero.global_position.x - bx) < 90.0 and t % 3 != 0:
		press(&"attack_a", 2)
		last_act = "kill"


func report() -> Dictionary:
	return {"reads": reads.duplicate(), "pressed": did.duplicate(), "warn_len_seen": warn_len.duplicate(), "where": where.duplicate(), "roof_ticks": roof_ticks}
