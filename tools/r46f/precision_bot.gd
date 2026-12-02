extends "res://tools/r46f/bot_base.gd"
## Run 46 lane F: the PRECISION bot (balance at real damage: it must win 30-60 % of n >= 10). A skilled person's answers, read from what a player SEES (Run 17 rule):
## the leopard's drawn pose name (crouch / swipe / strike / pounce / ball / cling / howl / pant), the crimson marks on screen (their place), the gold glint, the cyan ring on
## his back, the lances' warning stubs and the ice crests. Never the move id, never the brain state.
##   * a landing streak near him (a pounce / dive locked on him) -> when the leopard is in the air and close: DASH THROUGH it (the dash's i-frames pass the body box);
##     if a ring is in reach the other way, HOOK OUT instead (half the time);
##   * a wall streak at his height (the wall launch) -> jump the line if he is on the floor, else dash through the launch;
##   * claws raised crimson in front of him -> dash THROUGH to his back as the swing starts (he never turns mid-string) and hit his back; the GOLD glint -> PARRY 10 ticks
##     into the gold re-cock;
##   * a lance's warning stub on him -> dash sideways (or hook out); an ice crest coming -> jump it; the rolling ball coming -> jump it;
##   * the leopard panting / staggered -> run in and hit; the CYAN ring -> hook it, ride and hit;
##   * he is in another segment (a phase break) -> climb: hook the highest anchor in reach above him, again, then jump onto the footing.
## A person's limits: 10-14 ticks to react to a new read, 1 read in 6 missed (it does nothing), it never sees what is off its screen.

const REACT: Vector2i = Vector2i(10, 14)
const MISS_ONE_IN: int = 6
const HOOK_RANGE: float = 290.0
const NBot := preload("res://tools/r50n/n_bot.gd")  ## Run 50 N: a person's answers to the new moves (the tail sweep's floor ring), read from the screen

var _seen: Dictionary = {}  ## threat key -> {at, act_at, miss}
var _dash_cd: int = 0
var _jump_cd: int = 0
var _parry_cd: int = 0
var _hook_cd: int = 0
var _gold_t: int = -1
var _last_pose: String = ""
var _behind_until: int = -1
var _climb_tries: int = 0
var _stuck_f: int = 0
var _prev_d: float = INF
var _launch_seen: bool = false
var _close_f: int = 0
var _ball_try: int = -1  ## Run 49: -1 not in a gold window, 1 he will raise the guard, 0 he mistimes this one
var _claw_swipe: int = 0  ## Run 50 T: the swipes of the running claw string seen so far (each one a read of its own)
var _lance_tta: float = INF  ## ticks until the nearest lance on his line reaches him (this tick)
var last_act: String = ""  ## what it did this tick (the runner's debug HURT line prints it)


## A crimson line drawn along the floor at his feet (the slam's crest path).
func _floor_line(hp: Vector2) -> bool:
	for l: Dictionary in boss._lines:
		var c: Color = l["c"] as Color
		var a: Vector2 = l["a"] as Vector2
		var b2: Vector2 = l["b"] as Vector2
		if c.r > 0.6 and c.g < 0.45 and absf(a.y - b2.y) < 1.0 and absf(a.y - hp.y) < 12.0 and absf(a.x - b2.x) > 40.0:
			return true
	return false


## The landing streak near him is HOT (the aim locked: the hot crimson pixels at its end).
func _mark_hot(hp: Vector2) -> bool:
	for r: Dictionary in boss._rects:
		var c: Color = r["c"] as Color
		var rc: Rect2 = r["r"] as Rect2
		if c.r > 0.95 and c.g > 0.3 and c.b > 0.3 and absf(rc.get_center().x - hp.x) < 80.0 and absf(rc.get_center().y - hp.y) < 40.0:
			return true
	return false
var _t: int = 0
var log_n: Dictionary = {}  ## answers given (report)


var _dmg_by: Dictionary = {}
var _hp_prev: int = -1


func _physics_process(_d: float) -> void:
	if not alive():
		return
	_t += 1
	if boss.health != null:
		var hp: int = boss.health.hp
		if _hp_prev >= 0 and hp < _hp_prev:
			var k: String = String(boss.brain_state()) + ":" + String(boss.cur.get("id", ""))
			_dmg_by[k] = int(_dmg_by.get(k, 0)) + (_hp_prev - hp)
		_hp_prev = hp
	_dash_cd = maxi(0, _dash_cd - 1)
	_jump_cd = maxi(0, _jump_cd - 1)
	_parry_cd = maxi(0, _parry_cd - 1)
	_hook_cd = maxi(0, _hook_cd - 1)
	var bc: Vector2 = boss.global_position + Vector2(0.0, -40.0)
	hero.input.mouse_override = bc
	if boss.state == &"plea":
		walk_to(boss.global_position.x - 50.0)
		press(&"attack_a", 2)
		apply_input()
		return
	if boss.state != &"fight":
		apply_input()
		return
	if _pocket_exit():
		last_act = "zigzag"
		return
	if _route_climb():
		last_act = "route_climb"
		return
	_lance_tta = INF
	var busy: bool = false
	last_act = ""
	if _riding():
		_ride()
		busy = true
		last_act = "ride"
	elif _ring_up():
		busy = _hook_ring()
		last_act = "ring" if busy else ""
	if not busy:
		busy = _climb()
		last_act = "climb" if busy else ""
	if not busy:
		busy = _hazards()
		last_act = "hazard" if busy else ""
	if not busy:
		busy = NBot.tail(self)  # Run 50 N: the tail sweep's ring and the charge rake's streak (before the flights and the claws: its streak is not a footprint, its coil not their crouch)
		last_act = "tail" if busy else ""
	if not busy:
		busy = _flights()
		last_act = "flight" if busy else ""
	if not busy:
		busy = _claws()
		last_act = "claws" if busy else ""
	if not busy:
		_fight()
		last_act = "fight"
	last_act += " cd=%d" % _dash_cd
	_last_pose = boss.pose
	apply_input()


## The climb to the fight's new segment after a phase break: lane R's climber BY PATH (tools/r46r/climb_bot.gd, the route a person takes in its data:
## walk, hook the listed anchors, jump onto the footing; never a copy, Run 23 rule). While it runs, this bot presses nothing itself. A failed step is R's ASSIST
## (counted in its `assists`: the report shows it).
var _climber: Node = null


func _route_climb() -> bool:
	var a: Node = boss.arena46
	if a == null or not is_instance_valid(a) or not ResourceLoader.exists("res://tools/r46r/climb_bot.gd"):
		return false
	var reached: int = int(a.get(&"reached")) if a.get(&"reached") != null else boss.phase
	if reached >= boss.phase:
		if _climber != null and bool(_climber.call(&"climbing")):
			_climber.call(&"release_all")
		return false
	if _climber == null:
		_climber = (load("res://tools/r46r/climb_bot.gd") as GDScript).new()
		_climber.name = "RouteClimber"
		add_child(_climber)
		_climber.call(&"setup", a, hero)
	if not bool(_climber.call(&"climbing")):
		release_all()  # my own holds off: the climber owns the keys now
		_climber.call(&"begin", boss.phase)
	return bool(_climber.call(&"tick"))


func report() -> Dictionary:
	var d: Dictionary = counts.duplicate()
	d["answers"] = log_n.duplicate()
	d["dmg_by"] = _dmg_by.duplicate()  # Run 50 T (measurement only): the damage the leopard took, by "<brain state>:<move>"
	if _climber != null:
		d["climb_assists"] = int(_climber.get(&"assists"))
	return d


## A person does not walk off a ledge into the shaft: on a footing, the walk stops 10 px from its ends (the crown's rib stubs, the bridge's halves).
func walk_to(x: float, tol: float = 6.0) -> void:
	var tx: float = x
	if hero.is_on_floor():
		var f: Dictionary = boss.geo.footing_at(hero.global_position.x, hero.global_position.y - 4.0)
		if not f.is_empty() and absf((f["pos"] as Vector2).y - hero.global_position.y) < 8.0:
			tx = clampf(x, float(f.get("x0", x)) + 10.0, float(f.get("x1", x)) - 10.0)
	super.walk_to(tx, tol)


func _did(what: String) -> void:
	log_n[what] = int(log_n.get(what, 0)) + 1


## A new read: true once its reaction time has passed (and it was not missed). A skilled person reads a shape he has met twice sooner
## (12-16 ticks the first time, 6-10 once learned) and misses less (1 in 6, then 1 in 10).
var _met: Dictionary = {}  ## read kind (the key without its instance id) -> times met


func _ready_for(key: String) -> bool:
	if not _seen.has(key):
		var kind: String = key.rstrip("0123456789")
		var n: int = int(_met.get(kind, 0))
		_met[kind] = n + 1
		var react: int = rng.randi_range(12, 16) if n < 2 else rng.randi_range(6, 10)
		_seen[key] = {"at": _t, "act_at": _t + react, "miss": rng.randi() % (MISS_ONE_IN if n < 2 else 10) == 0}
	var s: Dictionary = _seen[key] as Dictionary
	if _t - int(s["at"]) > 240:
		_seen.erase(key)
		return false
	return not bool(s["miss"]) and _t >= int(s["act_at"])


func _forget(prefix: String) -> void:
	for k: Variant in _seen.keys():
		if String(k).begins_with(prefix):
			_seen.erase(k)


func _hc() -> Vector2:
	return hero.global_position + Vector2(0.0, -24.0)


## The crimson marks the leopard draws this tick (their rects).
func _red_marks() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Dictionary in boss._rects:
		var c: Color = r["c"] as Color
		if c.r > 0.6 and c.g < 0.45 and c.b < 0.45:
			out.append(r["r"] as Rect2)
	return out


func _dash_toward(x: float) -> void:
	if _dash_cd > 0:
		return
	press(&"move_right" if x > hero.global_position.x else &"move_left", 4)
	press(&"dash", 2)
	_dash_cd = 30
	_did("dash")


func _jump() -> void:
	if _jump_cd > 0:
		return
	press(&"jump", 14)
	_jump_cd = 26
	_did("jump")


func _hook_at(p: Vector2) -> void:
	if _hook_cd > 0 or hero.grapple.flying():
		return  # never throw again while the hook flies (a new throw replaces it: it never reached a ring 250 px away)
	hero.grapple.aim_point = p
	press(&"grapple", 2)
	_hook_cd = 26
	_did("hook")


## The anchors a person sees (every ring in the room, the spurs too), in reach, not the leopard's back ring.
func _anchors() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for n: Node in hero.get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not r.is_visible_in_tree() or r == boss.ring:
			continue
		if r.global_position.distance_to(hero.global_position + Vector2(0.0, -30.0)) <= HOOK_RANGE:
			out.append(r.global_position)
	return out


## Hook out of a line: the anchor in reach farthest from `danger`, that is not on the danger's side.
func _hook_out(danger: Vector2) -> bool:
	var best: Vector2 = Vector2.INF
	var bd: float = -1.0
	for a: Vector2 in _anchors():
		var d: float = a.distance_to(danger)
		if d > bd and d > 120.0:
			bd = d
			best = a
	if best == Vector2.INF:
		return false
	_hook_at(best)
	_did("hook_out")
	return true


# ------------------------------------------------------------------ the ring and the ride
func _ring_up() -> bool:
	return boss.ring != null and not boss.ring.parked and boss.ring.visible


func _riding() -> bool:
	return boss.hero_on_ring()


func _hook_ring() -> bool:
	if not _ready_for("ring"):
		return false
	var rp: Vector2 = boss.ring.global_position
	if rp.distance_to(hero.global_position + Vector2(0.0, -30.0)) > HOOK_RANGE - 20.0:
		walk_to(rp.x)
		return true
	_hook_at(rp)
	_did("hook_ring")
	return true


func _ride() -> void:
	_forget("ring")
	press(&"attack_a", 2)


# ------------------------------------------------------------------ climbing (a phase break: he is below the leopard's footing)
func _climb() -> bool:
	var mf: Dictionary = boss.geo.main_footing()  # the fight's footing this phase (a person sees the bridge / the ribs above him)
	var fy: float = (mf["pos"] as Vector2).y if not mf.is_empty() else boss.stand_y()
	var hy: float = hero.global_position.y
	if hy - fy < 90.0:
		return false
	if hero.grapple.attached():
		if hy - fy < 150.0:
			press(&"jump", 14)  # off the hook, onto the footing
			return true
	var best: Vector2 = Vector2.INF
	var by: float = INF
	var chest: Vector2 = hero.global_position + Vector2(0.0, -30.0)
	for a: Vector2 in _anchors():
		if a.y < chest.y - 40.0 and a.y < by:
			by = a.y
			best = a
	var under: Vector2 = Vector2(clampf(hero.global_position.x, float(mf.get("x0", 40.0)) + 10.0, float(mf.get("x1", 700.0)) - 10.0), fy + 3.0)  # the footing's underside (planks hook)
	if under.distance_to(chest) <= HOOK_RANGE and under.y < by:
		best = under
	# the shaft's wall just above the footing's level (rock: always hookable): from the hang there a jump lands on the footing
	var wx: float = boss.geo.x_min() + 1.0 if hero.global_position.x < boss.geo.rect.get_center().x else boss.geo.x_max() - 1.0
	var wall_pt: Vector2 = Vector2(wx + (-3.0 if wx < boss.geo.rect.get_center().x else 3.0), fy - 24.0)
	if wall_pt.distance_to(chest) <= HOOK_RANGE and (best == Vector2.INF or _climb_tries % 2 == 1):
		best = wall_pt
	if hero.grapple.attached() and hy - fy < 60.0 + 30.0:
		press(&"jump", 14)
		return true
	if hero.grapple.attached() and best == Vector2.INF:
		_stuck_f += 1
		if _stuck_f > 60:  # nothing higher in reach from this ring: drop and try another way (a person does)
			_stuck_f = 0
			press(&"jump", 6)
			walk_to(boss.geo.rect.get_center().x)
		return true
	_stuck_f = 0
	if best != Vector2.INF and (not hero.grapple.attached() or hero.grapple.anchor.y > best.y + 20.0):
		if _hook_cd == 0:
			_climb_tries += 1
		_hook_at(best)
		_did("climb")
		return true
	if hero.is_on_floor():
		walk_to(boss.global_position.x)
	return true


# ------------------------------------------------------------------ hazards on screen: lances, crests, the ball
func _hazards() -> bool:
	var hc: Vector2 = _hc()
	for n: Node in boss._hazards_root.get_children():
		if n is RimefangHazards.Lance:
			var l: RimefangHazards.Lance = n as RimefangHazards.Lance
			var dir: Vector2 = l.vel.normalized()
			var rel: Vector2 = hc - l._pos
			var along: float = rel.dot(dir)
			var off: float = absf(rel.cross(dir))
			if along > -10.0 and off < 26.0 and along < 900.0:
				var key: String = "lance%d" % l.get_instance_id()
				if not _ready_for(key):
					continue
				# ticks until it reaches him: its warning left + the flight (a lance is a straight line through his chest: moving ALONG it does nothing,
				# a skilled person leaves the line across it at the last moment: a jump over a flat one, a dash out of a steep one)
				var spd: float = maxf(1.0, l.vel.length())
				var tta: float = float(maxi(0, l.warn_f - l.age)) + maxf(0.0, along - 14.0) / spd
				if debug and _t % 3 == 0:
					print("R46F BOT lance tta=%.1f along=%.0f off=%.0f dir=(%.2f,%.2f) floor=%s jcd=%d dcd=%d age=%d warn=%d" % [tta, along, off, dir.x, dir.y, str(hero.is_on_floor()), _jump_cd, _dash_cd, l.age, l.warn_f])
				_lance_tta = minf(_lance_tta, tta)
				if tta <= 3.0 and _dash_cd == 0:
					_dash_toward(l._pos.x)  # through it: the dash's 4 i-frames cover the lance's pass (the designed dash-through)
					_did("lance_dash")
					return true
				if tta <= 16.0:
					if absf(dir.y) > 0.6:
						_dash_toward(hc.x + (80.0 if hc.x > l._pos.x else -80.0))  # steep: step out sideways
					elif hero.state != &"attack" and (hero.is_on_floor() or _jump_cd == 0):
						_jump()  # flat: over it (from the air: the double jump)
					_did("lance")
					return true
				continue  # seen, not yet: keep fighting
		elif n is RimefangHazards.FirePatch:
			# Run 49: the flame's burning strip on the floor: a person never stands in it (it burns every 45 ticks): out by the nearer end, or over it when it is wide and the end is far
			var fp: RimefangHazards.FirePatch = n as RimefangHazards.FirePatch
			if absf(hero.global_position.y - fp.floor_y) < 24.0 and hero.global_position.x > fp.x0 - 6.0 and hero.global_position.x < fp.x0 + fp.w + 6.0 and fp.age < fp.life - 10:
				var left_d: float = hero.global_position.x - fp.x0
				var right_d: float = fp.x0 + fp.w - hero.global_position.x
				var out_x: float = fp.x0 - 26.0 if left_d <= right_d else fp.x0 + fp.w + 26.0
				if minf(left_d, right_d) > 70.0 and hero.is_on_floor():
					_jump()  # deep in a wide strip: over it
				walk_to(out_x, 4.0)
				_did("fire_out")
				return true
		elif n is RimefangHazards.Wave:
			var w: RimefangHazards.Wave = n as RimefangHazards.Wave
			var dx: float = hero.global_position.x - w.x
			if absf(hero.global_position.y - w.floor_y) < 20.0 and signf(dx) == signf(w.dir) and absf(dx) < 80.0:
				if _ready_for("wave%d" % w.get_instance_id()) or absf(dx) < 50.0:
					_jump()
					_did("wave")
					return true
	if _ball_threat():
		return true
	return false


# ------------------------------------------------------------------ flights: the pounce, the dive, the wall launch
func _flights() -> bool:
	var hp: Vector2 = hero.global_position
	# Run 51 T (the lead, 03:57): a new hang (the dive's own tell, his body on the wall) long after the last flight read is a new threat, so a new read: one
	# missed read taken at a chain's first mark covered its dive ~140 ticks later (the marks never left the floor): 8 of 8 forced-dive hits on the person
	# bot. (Rejected: a new read at the launch itself: the reaction then starts after the launch: 20 of 20 hit.)
	if boss.pose.begins_with("cling") and not _last_pose.begins_with("cling") and _seen.has("flight") and _t - int((_seen["flight"] as Dictionary)["at"]) > 90:
		_forget("flight")
	# Run 50 T: R50 TELEGRAPHS keeps the LOCKED footprint (a crimson bar >= 40 px wide, hot ends) on the floor through the flight: get off it, flying or not
	# (the dash THROUGH below was tuned for Run 49's 27 px a tick: at 7.5 the 48 px box takes ~5 ticks to pass the dash's 4 i-frames). No such bar (Run 49): as before.
	if _leave_footprint(hp):
		return true
	var marks: Array[Rect2] = _red_marks()
	var near_mark: bool = false
	var wall_line: bool = false
	for r: Rect2 in marks:
		var c: Vector2 = r.get_center()
		if _claw_floor(r):
			continue  # Run 51 T: the claws' own floor mark is no landing streak (it held the bot still "ready for a flight" through the claws' tell: claws 60 -> 48 %)
		if r.size.x >= 10.0 and r.size.y <= 3.0 and absf(c.x - hp.x) < 70.0 and absf(c.y - hp.y) < 40.0:
			near_mark = true  # a landing streak at his feet
		if r.size.y >= 10.0 and r.size.x <= 3.0 and absf(c.y - (hp.y - 24.0)) < 60.0 and (boss.on_wall or boss.pose.begins_with("cling")):
			wall_line = true  # the far wall's streak at his height
	var flying: bool = boss.pose.begins_with("pounce")
	if near_mark or wall_line:
		if not _ready_for("flight"):
			if debug and flying:
				print("R51T FLY t=%d not ready %s" % [_t, str(_seen.get("flight", {}))])
			return false
		if wall_line and hero.is_on_floor() and not flying:
			return true  # wait for the launch: a jump too early comes down into it
		if not flying:
			if wall_line:
				_launch_seen = true
			if near_mark and _mark_hot(hp):
				# the landing streak at his feet turned hot: the aim is LOCKED: leave the spot (hook out, or a dash away from where he will land)
				if rng.randi() % 3 == 0 and _hook_out(boss.global_position):
					return true
				var away: float = 1.0 if hp.x >= boss.global_position.x else -1.0
				var f: Dictionary = boss.geo.footing_at(hp.x, hp.y - 4.0)
				if not f.is_empty() and (hp.x + away * 100.0 > float(f.get("x1", 9999.0)) or hp.x + away * 100.0 < float(f.get("x0", -9999.0))):
					away = -away  # not off the ledge: the other way
				if _dash_cd == 0:
					_dash_toward(hp.x + away * 100.0)
					_did("flight_out")
				else:
					walk_to(hp.x + away * 120.0, 2.0)  # the dash is spent: run off the mark (26 ticks of running clear the 48 px box)
					_did("flight_run")
				return true
			return true  # hold still, ready
	if flying:
		var bp: Vector2 = boss.global_position
		var d: float = bp.distance_to(hp + Vector2(0.0, -30.0))
		# Run 51 T (the lead, 03:57): a head-down dive leads with its drawn HEAD (~96 px ahead of his middle; R51 FIXES hits there): a person times the dash on
		# what he sees coming, the head, not the middle (the drawing's own lowest row: the screen)
		var tip: float = _drawn_tip_distance(hp)
		if tip < INF:
			if debug:
				print("R51T TIP t=%d mid=%.0f head=%.0f" % [_t, d, tip])
			d = minf(d, tip)  # the head's box (48 x 44, as the middle's) reaches him as the middle's would: the same ~36 px below
		var closing: float = (_prev_d - d) if _prev_d < INF else 0.0  # how fast the drawn body comes at him (px a tick)
		_prev_d = d
		var ttc: float = maxf(0.0, d - 36.0) / closing if closing > 0.5 else INF  # ticks to contact (the body box reaches him ~36 px before the middles meet)
		if debug:
			print("R51T FLY t=%d d=%.0f tip=%.0f ttc=%.1f seen=%s" % [_t, d, tip, ttc, str(_seen.get("flight", {}))])
		if ttc < INF and _ready_for("flight"):
			var level: bool = absf(bp.y - (hp.y - 30.0)) < 40.0
			if _launch_seen and level and hero.is_on_floor() and ttc <= 12.0:
				_jump()  # a body flying level at his chest: over it
				_did("flight_jump")
				return true
			if ttc <= 3.5:
				_dash_toward(bp.x)  # through it: the dash's 4 i-frames cover the pass of the 48-56 px box
				_did("flight")
				return true
		return ttc < 20.0
	else:
		_prev_d = INF
		_tip_prev = Vector2.INF  # Run 51 T: the dive's speed is measured inside one flight only
		if not boss.on_wall and not boss.pose.begins_with("cling"):
			_launch_seen = false
		if not near_mark and not wall_line:
			_forget("flight")
	return false


# ------------------------------------------------------------------ the claw string: dash through behind him, hit his back; parry the gold
func _claws() -> bool:
	var pose: String = boss.pose
	var bp: Vector2 = boss.global_position
	var hp: Vector2 = hero.global_position
	var dx: float = hp.x - bp.x
	var in_front: bool = signf(dx) == float(boss.facing_f) and absf(dx) < 170.0 and absf(hp.y - bp.y) < 80.0
	if pose.ends_with("_gold") and pose.begins_with("swipe"):
		if _gold_t < 0:
			_gold_t = 0
		_gold_t += 1
		if in_front and _gold_t >= 10 and _parry_cd == 0 and _ready_for("gold"):
			release(&"attack_a")
			press(&"parry", 3)
			_parry_cd = 30
			_did("parry")
		return in_front
	_gold_t = -1
	_forget("gold")
	if _t < _behind_until:
		if signf(dx) == float(boss.facing_f) or absf(dx) < 30.0:
			walk_to(bp.x - float(boss.facing_f) * 70.0, 4.0)  # the dash carried him under the body: run on past the hips
		else:
			press(&"attack_a", 2)  # behind him: his back is open for the rest of the string
		hero.input.mouse_override = bp + Vector2(0.0, -40.0)
		return true
	var streak: bool = false  # a landing streak anywhere = the crouch is a pounce, not the claws
	for r: Rect2 in _red_marks():
		if r.size.x >= 10.0 and r.size.y <= 3.0:
			if _claw_floor(r):
				continue  # Run 51 T: the claws' own floor mark (R51 STRINGS) starts at his paws: it is the claws, not a pounce's footprint
			streak = true
	var cocked: bool = pose.begins_with("crouch") or pose.begins_with("swipe") or (pose.begins_with("strike") and absf(dx) < 150.0)  # the silhouette drops low: read from its first drawing, not only the crimson
	if debug and cocked and _t % 4 == 0:
		print("R46F BOT claws? pose=%s in_front=%s streak=%s wall=%s dash_cd=%d seen=%s" % [pose, str(in_front), str(streak), str(boss.on_wall), _dash_cd, str(_seen.get("claws", {}))])
	# Run 50 T: every swipe of a string is a cue of its own (a read missed on the crouch gets another chance as each swipe comes): "claws", then "claws1", "claws2"
	if pose.begins_with("strike") and not _last_pose.begins_with("strike"):
		_claw_swipe += 1
	if not pose.begins_with("crouch") and not pose.begins_with("swipe") and not pose.begins_with("strike"):
		_claw_swipe = 0
	if cocked and not pose.ends_with("_gold") and not streak and in_front and not boss.on_wall:
		if not _ready_for("claws" if _claw_swipe == 0 else "claws%d" % _claw_swipe):
			return false
		if absf(dx) < 70.0 and _dash_cd == 0:
			_dash_toward(bp.x)  # close: a short dash carries him past the hips, to the open back
			_behind_until = _t + 40
			_did("claws_dash")
		elif _dash_cd == 0 and absf(dx) < 150.0:
			_dash_toward(hp.x + signf(dx) * 120.0)  # farther: dash OUT of the string's reach (92 + 24 a swipe), then come back for the window
			_did("claws_out")
		else:
			walk_to(hp.x + signf(dx) * 60.0)  # out of reach
		return true
	if not pose.begins_with("crouch") and not pose.begins_with("swipe") and not pose.begins_with("strike"):
		_forget("claws")
	return false


# ------------------------------------------------------------------ the rest of the time: stay at a safe distance, go in on a window
func _fight() -> void:
	var bp: Vector2 = boss.global_position
	var hp: Vector2 = hero.global_position
	# open: panting (a window), breathing between strings, or rearing for a roar / a slam (the lances come from the WALLS, the crest is jumped):
	# a skilled person hits then; he keeps ~66 px off (never hugging him for long: the hug is punished by the back-leap claws)
	var open: bool = boss.pose == "pant" or boss.pose.begins_with("stalk") or (boss.pose.begins_with("howl") and not _floor_line(hp))
	var dx: float = hp.x - bp.x
	if boss.pose.begins_with("howl") and _floor_line(hp):
		walk_to(bp.x + signf(dx if dx != 0.0 else 1.0) * 150.0, 6.0)  # the crimson line along the floor: the slam's crest will run there: off the paws, ready to jump
		return
	# Run 49 (the den): a person does not fight pinned between a wall and a pillar (the start is a 112 px slot): he takes the open floor, 200+ px from every face
	if boss.is_den() and hero.is_on_floor() and _face_gap(hp.x) < 170.0 and not (open and absf(dx) < 150.0):
		walk_to(_open_x(hp.x), 10.0)
		return
	var side: float = signf(dx if dx != 0.0 else 1.0)
	if open and absf(hp.y - bp.y) < 90.0:
		_close_f = _close_f + 1 if absf(dx) < 60.0 else 0
		if _close_f > 22:
			walk_to(bp.x + side * 110.0, 6.0)  # step back out of the hug before he hops
		else:
			walk_to(bp.x + side * 66.0, 8.0)
		if absf(dx) < 100.0 and _lance_tta > 26.0:
			press(&"attack_a", 2)  # (not with a lance coming: a swing would hold him on its line)
		return
	_close_f = 0
	if absf(dx) < 100.0:
		walk_to(bp.x + side * 140.0)
	elif absf(dx) > 200.0:
		walk_to(bp.x + signf(dx) * 150.0)


## Run 51 T (the lead, 03:57): in a dive (the body coming down at >= ~17 deg), the distance from the drawn HEAD to his chest: the drawing's lowest drawn
## row (its own pixels, read as R51QFixes.dive_head_hit reads them: what a player sees), on the dive's line, the 44 px tall box above it. INF otherwise.
var _tip_prev: Vector2 = Vector2.INF


func _drawn_tip_distance(hp: Vector2) -> float:
	var bp: Vector2 = boss.global_position
	var v: Vector2 = bp - _tip_prev if _tip_prev != Vector2.INF else Vector2.ZERO
	_tip_prev = bp
	var spr: Sprite2D = boss.body
	if spr == null or spr.texture == null or v.length() < 1.0 or v.normalized().y < 0.3:
		return INF
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(spr.texture.get_size()))
	var row: int = R51QFixes.lowest_row(spr.texture, reg)
	if row < 0:
		return INF
	var head_y: float = spr.global_position.y + spr.offset.y - (float(reg.size.y) * 0.5 if spr.centered else 0.0) + float(row)
	var cy: float = head_y - 22.0
	if head_y <= bp.y + 22.0:
		return INF  # nothing drawn below the middle's own box: the middle's timing is the read
	var head: Vector2 = Vector2(bp.x + v.x / v.y * (cy - bp.y), cy)
	return head.distance_to(hp + Vector2(0.0, -30.0))


## Run 49 (the den): the distance from x to the nearest wall or pillar face (what pins him).
func _face_gap(x: float) -> float:
	var best: float = INF
	for f: Dictionary in boss.geo.faces():
		best = minf(best, absf((f["pos"] as Vector2).x - x))
	return best


## The nearest x on his footing at least 200 px from every face (else the one with the most room).
func _open_x(x: float) -> float:
	var f: Dictionary = boss.geo.footing_at(x, hero.global_position.y - 4.0)
	var x0: float = float(f.get("x0", x - 400.0)) + 10.0
	var x1: float = float(f.get("x1", x + 400.0)) - 10.0
	var best_x: float = x
	var best_d: float = INF
	var best_room: float = -1.0
	var cx: float = x0
	while cx <= x1:
		var room: float = _face_gap(cx)
		var d: float = absf(cx - x)
		if room >= 200.0 and d < best_d:
			best_d = d
			best_x = cx
			best_room = 200.0
		elif best_room < 200.0 and room > best_room:
			best_room = room
			best_x = cx
		cx += 20.0
	return best_x


## Run 49 (the den): the fight starts in a 112 px pocket between the west wall and the west pillar (lane A's wall zigzag: the shaft a person climbs by wall kicks, then walks off the
## pillar's top onto the open floor). A person does not stand in it: this climbs out the way tools/r49a/den_probe.gd's wall mode does (jump held through the arc, a fresh press at each wall,
## the direction flips after every kick) through the input seam, then walks off the pillar's east edge. True while it is doing that.
var _zz_dir: int = -1
var _zz_last: int = 0
var _zz_last_t: int = 0
var _zz_hold: int = 0
var _zz_press: int = 0
var _zz_active: bool = false
var _zz_done: bool = false


func _pocket() -> Dictionary:
	if _zz_done or not boss.is_den() or boss.geo.pillars.is_empty():
		return {}
	var west: Dictionary = boss.geo.pillars[0]
	for p: Dictionary in boss.geo.pillars:
		if float(p.get("x0", 0.0)) < float(west.get("x0", 0.0)):
			west = p
	var wall_x: float = -INF
	for w: Dictionary in boss.geo.walls:
		if w["kind"] == &"wall_l":
			wall_x = maxf(wall_x, (w["pos"] as Vector2).x)
	var hx: float = hero.global_position.x
	if hx > wall_x and hx < float(west.get("x0", 0.0)):
		return west
	return {}


var _zz_descend: bool = false
var _zz_top: float = 560.0
var _zz_x1: float = 208.0


func _pocket_exit() -> bool:
	if _zz_descend:
		# on the pillar's top: he walks off its east edge and drops to the floor (the walk clamp that keeps him off a ledge's end does not apply to a deliberate step off)
		if hero.global_position.y > _zz_top + 30.0 or hero.global_position.x > _zz_x1 + 90.0:
			_zz_descend = false
			Input.action_release(&"move_right")
			return false
		Input.action_press(&"move_right")
		return true
	var west: Dictionary = _pocket()
	if west.is_empty():
		if _zz_active:
			_zz_active = false
			_zz_done = true  # out (on the pillar's top or past it): never again this fight
			_zz_descend = true
			for a: StringName in [&"move_left", &"jump"]:
				Input.action_release(a)
			return true
		return false
	var top_y: float = float(west.get("y0", 560.0))
	_zz_top = top_y
	_zz_x1 = float(west.get("x1", 208.0))
	var h: Hero = hero
	if not _zz_active:
		release_all()  # my own holds off: the climb owns the keys now
		_zz_active = true
		_zz_last = h.wall_jumps_total
		_zz_dir = -1
	var kicks: int = h.wall_jumps_total
	if kicks != _zz_last:
		_zz_last = kicks
		_zz_last_t = _t
		_zz_dir = -_zz_dir  # the next wall is on the other side
	if h.global_position.y < top_y + 2.0 and h.velocity.y >= 0.0 and kicks >= 3:
		# above the pillar's top: over to it, and he stands on it (the pocket test then ends: x is past its west face)
		Input.action_release(&"move_left")
		Input.action_press(&"move_right")
		Input.action_release(&"jump")
		return true
	Input.action_release(&"move_left" if _zz_dir > 0 else &"move_right")
	Input.action_press(&"move_right" if _zz_dir > 0 else &"move_left")
	var near: bool = h._wall_at(_zz_dir)
	var since: int = _t - _zz_last_t
	if _zz_hold > 0:
		_zz_hold -= 1
		Input.action_release(&"jump")
	elif h.is_on_floor() or (near and since > 6):
		_zz_hold = 1
		Input.action_release(&"jump")
		_zz_press = 1
	elif _zz_press > 0:
		_zz_press = 0
	else:
		Input.action_press(&"jump")
	if _zz_press == 1 and _zz_hold == 0:
		Input.action_press(&"jump")
		_zz_press = 0
	return true


## Run 49: the bouncing ball. A person reads the floor: every hop's landing is marked (a crimson streak, a gold one in the parry window) and the ball is high (it passes overhead, nothing to
## do) or comes down on the mark. The ones that land on him: gold (the ring) = guard up as it comes down; crimson = step out of it (a dash through) at the last moment, never earlier
## (the last hop may turn gold 12 ticks before it lands: he waits for that, then decides).
func _ball_threat() -> bool:
	# Run 50 T: R50 TELEGRAPHS marks every bounce of the lane as a ~100 px footprint from the first tell tick (the curl): a person steps off the one under him early,
	# or holds the gold one to parry it. No such bar (Run 49): as before.
	if _ball_bars():
		return true
	if not boss.pose.begins_with("ball_"):
		_ball_try = -1
		return false
	var floor_y: float = boss.stand_y()
	var mark_x: float = NAN
	var best: float = INF
	for r: Dictionary in boss._rects:
		var rc: Rect2 = r["r"] as Rect2
		if rc.size.x >= 10.0 and rc.size.y <= 3.0 and absf(rc.get_center().y - (floor_y - 2.0)) < 6.0:
			var d: float = absf(rc.get_center().x - boss.global_position.x)
			if d < best:
				best = d
				mark_x = rc.get_center().x
	var hx: float = hero.global_position.x
	if is_nan(mark_x) or absf(mark_x - hx) > 70.0:
		_ball_try = -1 if not boss.pose.begins_with("ball_gold") else _ball_try
		return false  # it does not come down on him
	var dist: float = absf(mark_x - boss.global_position.x)
	var dir: float = signf(mark_x - boss.global_position.x) if dist > 1.0 else float(boss.facing_f)
	var lift: float = (floor_y - 42.0) - boss.global_position.y
	if boss.pose.begins_with("ball_gold"):
		if _ball_try < 0:
			_ball_try = 1 if rng.randi() % 6 != 0 else 0  # one in six he mistimes it
		if _ball_try == 1 and dist < 34.0 and _parry_cd == 0 and lift < 90.0:  # the ball is low only for its last ~4 ticks: the guard's 6 perfect ticks must cover that
			release(&"attack_a")
			press(&"parry", 3)
			_parry_cd = 30
			_did("parry_ball")
		return true  # a gold one is never dodged: hold the spot
	if dist < 30.0 and lift < 70.0:  # the dash's i-frames and a jump's rise are short: the last 4 ticks before it lands
		if _dash_cd == 0:
			_dash_toward(hx + dir * 110.0)
			_did("ball_dash")
		elif hero.is_on_floor():
			_jump()  # the dash is spent: over it
			_did("ball_jump")
		return true
	return dist < 160.0  # it is coming down on him: watch, hold the spot

# ------------------------------------------------------------------ Run 50 T: the R50 footprints (only when R50 TELEGRAPHS draws them: OFF = Run 49's answers exactly)
## The floor footprints he can see (a crimson or gold bar >= 40 px wide, <= 3 px tall) near his feet: [{r, c}].
func _floor_bars(hp: Vector2) -> Array[Dictionary]:
	var red: Array[Rect2] = _red_marks()  # what he can see (the person bot hides what is off his screen)
	var out: Array[Dictionary] = []
	for d: Dictionary in boss._rects:
		var rc: Rect2 = d["r"] as Rect2
		var c: Color = d["c"] as Color
		if rc.size.x < 40.0 or rc.size.y > 3.0 or absf(rc.get_center().y - hp.y) >= 40.0:
			continue
		var gold: bool = c.r > 0.9 and c.g > 0.6 and c.b < 0.4
		if gold or red.has(rc):
			out.append(d)
	return out


## Off the bar under him toward its nearer end (the other way at a ledge's end): a dash when it is far, else a run.
func _step_off(hp: Vector2, bar: Rect2, tag: String) -> void:
	var cx: float = bar.get_center().x
	var half: float = bar.size.x * 0.5 + 14.0  # the bar's half width + his own half width
	var away: float = signf(hp.x - cx) if absf(hp.x - cx) > 2.0 else (1.0 if hp.x >= boss.global_position.x else -1.0)
	var need: float = half - absf(hp.x - cx) + 24.0
	var f: Dictionary = boss.geo.footing_at(hp.x, hp.y - 4.0)
	if not f.is_empty() and (hp.x + away * need > float(f.get("x1", 9999.0)) - 10.0 or hp.x + away * need < float(f.get("x0", -9999.0)) + 10.0):
		away = -away
		need = half + absf(hp.x - cx) + 24.0
	if _dash_cd == 0 and need > 60.0:
		_dash_toward(hp.x + away * 100.0)
		_did(tag + "_dash")
	else:
		walk_to(hp.x + away * need, 2.0)
		_did(tag + "_run")


## The LOCKED footprint of a pounce / dive near him (hot ends = the aim locked): leave it and stay off it until it lands.
## Run 51 T: the claws' floor mark (F2 SNOW BOSS > R51 STRINGS): a 3 px bar whose near end is at his paws (8 px in front of his middle, on the side he faces).
## A pounce's footprint is centred on its target >= 110 px away (its near end >= 62 px from him), so this never takes one for the other.
func _claw_floor(r: Rect2) -> bool:
	var paw: float = boss.global_position.x + float(boss.facing_f) * 8.0
	return r.size.y <= 3.0 and absf((r.position.x if boss.facing_f > 0 else r.end.x) - paw) <= 2.0


func _leave_footprint(hp: Vector2) -> bool:
	for cf: Rect2 in _red_marks():
		if _claw_floor(cf):
			return false  # Run 51 T: the claws' floor mark is read by _claws (dash through to his back, or out of the whole string's reach); none with R51 STRINGS OFF
	if not _mark_hot(hp) or boss.pose.begins_with("ball_") or boss._cur_clip.begins_with("roll") or boss.pose.begins_with("charge") or boss.pose.begins_with("coil") or boss.pose.begins_with("sweep"):
		return false  # (lane N's charge streak and sweep ring are NBot's)
	var best: Rect2 = Rect2()
	for d: Dictionary in _floor_bars(hp):
		var rc: Rect2 = d["r"] as Rect2
		if absf(rc.get_center().x - hp.x) < rc.size.x * 0.5 + 60.0 and (best.size == Vector2.ZERO or absf(rc.get_center().x - hp.x) < absf(best.get_center().x - hp.x)):
			best = rc
	if best.size == Vector2.ZERO:
		return false
	if not _ready_for("flight"):
		return false
	if absf(hp.x - best.get_center().x) > best.size.x * 0.5 + 14.0:
		_did("flight_clear")
		return true  # clear of it: hold (the fight's walk would bring him back onto it)
	_step_off(hp, best, "mark")
	return true


## The ball's footprints (R50): the one under him -> step off it early; a GOLD one under him -> hold for the parry (the Run 49 answer below), 1 in 6 he does not
## trust it and steps off.
func _ball_bars() -> bool:
	if not (boss.pose.begins_with("ball_") or boss._cur_clip.begins_with("roll")):
		return false
	var hp: Vector2 = hero.global_position
	var under: Dictionary = {}
	for d: Dictionary in _floor_bars(hp):
		var rc: Rect2 = d["r"] as Rect2
		if hp.x >= rc.position.x - 14.0 and hp.x <= rc.end.x + 14.0:
			if under.is_empty() or (d["c"] as Color).g > 0.6:
				under = d
	if debug and _t % 2 == 0:
		var dbg: String = ""
		for d3: Dictionary in _floor_bars(hp):
			dbg += "[%.0f-%.0f %s]" % [(d3["r"] as Rect2).position.x, (d3["r"] as Rect2).end.x, "g" if (d3["c"] as Color).g > 0.6 else "r"]
		print("R50T BALL t=%d hx=%.0f hy=%.0f pose=%s clip=%s bars=%s under=%s seen=%s ball=(%.0f,%.0f)" % [_t, hp.x, hp.y, boss.pose, boss._cur_clip, dbg, str(not under.is_empty()), str(_seen.get("ballbar", {})), boss._pos.x, boss._pos.y])
	if under.is_empty():
		_forget("ballbar")
		_forget("ballhot")
		for d4: Dictionary in _floor_bars(hp):
			var r4: Rect2 = d4["r"] as Rect2
			if hp.x >= r4.position.x - 44.0 and hp.x <= r4.end.x + 44.0:
				_did("ballbar_clear")
				return true  # beside a footprint: hold here until the ball has passed (the fight's walk would carry him into it)
		return false
	if (under["c"] as Color).g > 0.6:
		if _ball_try < 0:
			_ball_try = 1 if rng.randi() % 6 != 0 else 0
		if _ball_try == 1:
			return false  # the gold one: the Run 49 parry answer holds the spot and raises the guard
	# two cues, two reads: the pulsing footprint (from the curl) and, as its hop leaves the ground, the same footprint turning hot (its own read)
	var ub: Rect2 = under["r"] as Rect2
	var ok: bool = _ready_for("ballbar")
	if _bar_hot(ub):
		ok = _ready_for("ballhot%d" % roundi(ub.get_center().x)) or ok
	if not ok:
		return false
	_step_off(hp, ub, "ballbar")
	return true


## A footprint with its hot end caps drawn (RED_HOT 2 px left of its start): the landing is locked.
func _bar_hot(bar: Rect2) -> bool:
	for d: Dictionary in boss._rects:
		var c: Color = d["c"] as Color
		var rc: Rect2 = d["r"] as Rect2
		if c.r > 0.95 and c.g > 0.3 and c.b > 0.3 and absf(rc.position.x - (bar.position.x - 2.0)) < 1.0 and absf(rc.end.y - bar.end.y) < 2.0:
			return true
	return false
