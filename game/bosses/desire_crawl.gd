class_name DesireCrawl
extends RefCounted
## Run 18 lane A: PHASE 2, the monster in the Cloister (brief: "fast, horror, no hooks"; "it crawls fast over everything: the floor, the tower
## face, the walkway's underside. It leaps between them"). DesireFinale owns the body and calls `tick` while its state is &"crawl".
##
## SURFACES (lane C's Cloister): the DECK (top y = floor_y), the TOWER FACE (the Hall's outer east wall, x = WALL_X, above the Lip), the
## UNDERSIDE of the walkway (y = UNDER_Y, x LEDGE_X0..EDGE). It prowls the deck fast on a spring, and every few seconds it LEAPS to the tower
## face (and attacks from it) or drops under the walkway and crawls along beneath him to come up on his other side. Lane B's clips:
## stalk (deck), stalk_wall (90 deg), stalk_under (180 deg), leap.
## ATTACKS (6; each danger >= 30 ticks ahead in its shape; a punish window after each):
##   rake    the Rake + Backhand   a low sweep along the deck (glow), the arm comes back (jump, land, jump)
##   grasp   the Grasp             bone hands burst from the floor around him (cracks), his spot among them
##   stoop   the Stoop             a head-first dive at a column of falling light (from the deck it rises first; from the wall it drops)
##   scythe  the Scythe            a wing crescent along the deck at shin height (jump it)
##   spit    Ichor Spit            3 arcing globs loosely aimed, short-lived puddles (glows where they land)
##   rain    the Shedding Rain     feathers fall straight down columns 60 px apart (stand between)
## THE END (0 health): at the deck's edge, the Last Lunge (gold). Parried, it reels and hangs open at the edge: HOLD attack beside it (or
## land 6 blows) to drive the blade in; `edge_struck` fires (the room plays lane B's grab and the drag over). After 3 unparried lunges it
## reels anyway (never a fight that cannot finish).

const TAB: String = "FINALE"
const WALL_X: float = 1136.0  ## the tower face (lane C: the Hall's outer east wall)
const WALL_Y_TOP: float = 150.0
const WALL_Y_LOW: float = 280.0  ## above the Lip (304)
const UNDER_Y: float = 432.0  ## the walkway's underside
const UNDER_DROP: float = 116.0  ## stalk_under's node hangs this far under the ceiling (lane B)
## Run 19 A (brief: >= 8, >= 5 projectile): 10 from the same poses; projectile patterns: spit, needles, shriek, rain, moths, mortar
## (the Ichor Mortar is cut for now: it landed 72-91% in every retune and the bot could not show why in time; its code stays, F2-free)
## Run 20 B (brief R5: the Moth Swarm 7% and the Shedding Rain 0% are weak): replaced by Bone Eruption and the Shard Walls. Their code
## stays (`_moths`, `_rain`); the gallery no longer shows them.
const ATTACKS: Array[StringName] = [&"rake", &"scythe", &"needles", &"stoop", &"spit", &"shriek", &"grasp", &"eruption", &"walls"]
const UNLOCK: Dictionary = {&"rake": 1.01, &"scythe": 1.01, &"needles": 0.94, &"stoop": 0.88, &"spit": 0.8, &"shriek": 0.72, &"grasp": 0.64, &"moths": 0.56, &"eruption": 0.56, &"rain": 0.48, &"walls": 0.48, &"mortar": 0.4}
const SIGNATURE: Array[StringName] = [&"walls"]  ## Run 20 B: starts on a downbeat (the Cloister's signature)
var _pending: StringName = &""
var _pending_f: int = 0
const NAMES: Dictionary = {&"rake": "THE RAKE AND BACKHAND", &"grasp": "THE GRASP", &"stoop": "THE STOOP", &"scythe": "THE SCYTHE",
	&"spit": "ICHOR SPIT", &"rain": "THE SHEDDING RAIN", &"needles": "BONE NEEDLES", &"shriek": "THE SHRIEK", &"moths": "THE MOTH SWARM",
	&"mortar": "THE ICHOR MORTAR", &"eruption": "BONE ERUPTION", &"walls": "THE SHARD WALLS"}
const WEIGHT: Dictionary = {&"rake": 2.5, &"scythe": 2.0, &"needles": 2.5, &"stoop": 2.0, &"spit": 2.0, &"shriek": 2.5, &"grasp": 2.0, &"moths": 2.0, &"rain": 2.0, &"eruption": 2.5, &"walls": 2.5, &"mortar": 2.0}

var d: DesireFinale = null
var surface: StringName = &"deck"  ## deck, wall, under, air (a leap)
var move: StringName = &""
var t: int = 0
var gap: int = 60
var relocate_in: int = 300
var vel: Vector2 = Vector2.ZERO
var side: float = 1.0
var dist: float = 150.0
var history: Array[StringName] = []
var started_moves: Dictionary = {}
var mv: Dictionary = {}
var marks: Array[Node] = []
var leap: Dictionary = {}  ## {from, to, f, n, then}
var under_t: int = -1
var wall_t: int = 0
var last_on: bool = false
var lunges: int = 0
var open_f: int = 0  ## ticks left of its stagger at the edge (the end)
var drive_f: int = 0  ## ticks he has held attack beside it while it is open at the edge
var drive_hits: int = 0
# R63Z begin
## Run 63 Z (Z3, GG 1 Dec: "second wphase when it jumps alot nees sto be mor efun"; STORY > R63 LAST FIGHT ON, wherever the Cloister is fought):
## every leap that lands on the DECK coils first and marks its landing spot (a crimson floor glow) >= R63Z_MARK_LEAD ticks before it lands;
## the landing slams the marked spot (one hit, R63Z_SLAM_F ticks); every third deck landing is HEAVY (it sticks: a punish window of
## R63Z_HEAVY_F ticks, no slam); after a light landing that did not touch him it may go straight into the Rake or the Scythe (their own full
## tells: F1 holds; never after a hit on him: F12). Wall perches, the underside and the end's bound to the edge are unchanged. OFF: Run 62.
const R63Z_MARK_LEAD: int = 32
const R63Z_COIL_MIN: int = 8
const R63Z_SLAM_F: int = 4
const R63Z_SLAM_W: float = 56.0
const R63Z_HEAVY_EVERY: int = 3
const R63Z_HEAVY_F: int = 84
const R63Z_CHAIN_P: float = 0.35  ## (the reading 03:15: rake 9 + scythe 9 of the Cloister's 35 hits at 0.6)
var r63z_coil: Dictionary = {}  ## {to, then, f, coil}: a coiled deck leap waiting to spring
var r63z_landings: int = 0  ## deck landings so far this phase
var r63z_slam_f: int = -1  ## ticks into the landing's slam (-1: none)
var r63z_slam_x: float = 0.0
var r63z_heavy: int = 0  ## heavy landings so far (tests, the reading)
var r63z_log: Array[String] = []  ## tests: "coil:<lead>", "slam", "heavy", "chain:<move>"
# R63Z end
var struck: bool = false
var stagger_left: int = 0
var strike_rect: Rect2 = Rect2()
var strike_touched: bool = false
var _marked: Array[Hurtbox] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var gallery: Array[StringName] = []  ## Run 19 A: the attack gallery's queue (picked in order, then again)
var far_f: int = 0  ## ticks he has stood off (260+ px)


static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, &"crawl_r18", "MONSTER CLOISTER (R18)", "Run 18: phase 2 is the monster crawling the Cloister (deck, tower face, underside) with 6 attacks and the edge ending. Off: Run 17's hovering Cloister", true)
	F2Tunables.add_number(TAB, &"r20_erupt_px_t", "CRAWL: BONE ERUPTION SPEED", "Run 20: px a tick the spike wave runs along the deck", 2.0, 10.0, 0.5, 5.0)
	F2Tunables.add_number(TAB, &"r20_wall_px_t", "CRAWL: SHARD WALLS SPEED", "Run 20: px a tick the Shard Walls sink", 0.6, 3.0, 0.1, 1.5)
	F2Tunables.add_number(TAB, &"crawl_hp", "CRAWL: HEALTH", "Run 19: the monster's health in the Cloister (Run 18: 210)", 120.0, 600.0, 10.0, 290.0)
	F2Tunables.add_number(TAB, &"crawl_speed", "CRAWL: TOP SPEED (px/tick)", "Run 18: how fast it crawls the deck (lane B: crawl does not slide up to ~0.7, crawl_fast to ~1.3; further spots it LEAPS to)", 0.5, 3.0, 0.1, 1.3)
	F2Tunables.add_number(TAB, &"crawl_breath_lo", "CRAWL: BREATH AT LOW HP", "Run 18: ticks between attacks when it is nearly spent", 20.0, 120.0, 5.0, 55.0)
	F2Tunables.add_number(TAB, &"crawl_breath_hi", "CRAWL: BREATH AT FULL HP", "Run 18: ticks between attacks at the start", 30.0, 180.0, 5.0, 95.0)
	F2Tunables.add_number(TAB, &"crawl_relocate_s", "CRAWL: LEAP EVERY (s)", "Run 18: about how often it leaps to the tower face or under the walkway", 2.0, 15.0, 0.5, 6.0)
	F2Tunables.add_number(TAB, &"r19_crawl_shots_pct", "CRAWL: SHOTS % (R19)", "Run 19: your bolts and arrows on the monster (the Hall and the Fall take x0.5; the Cloister asks for the blade: the ranged style won 3/3 in 35 s at 50, 5/6 at 35, 6/6 at 30, 3/3 at 22 in 103 s: kept at 30)", 10.0, 100.0, 5.0, 30.0)
	F2Tunables.add_number(TAB, &"crawl_ranged_pct", "CRAWL: SHOTS %", "Run 18: your bolts and arrows on the monster, on top of the Cloister's own share (it asks for the blade)", 25.0, 100.0, 5.0, 60.0)
	F2Tunables.add_number(TAB, &"r19_scythe_px_t", "CRAWL: SCYTHE SPEED", "Run 19: px a tick of the Scythe's crescent along the deck (jump it; the old glide was 17)", 3.0, 18.0, 0.5, 9.0)
	F2Tunables.add_number(TAB, &"r19_needle_px_t", "CRAWL: NEEDLE SPEED", "Run 19: px a tick of the Bone Needles", 1.5, 5.0, 0.1, 2.6)
	F2Tunables.add_number(TAB, &"r19_shriek_px_t", "CRAWL: SHRIEK SPEED", "Run 19: px a tick the Shriek's ring widens", 0.8, 3.0, 0.1, 2.2)
	F2Tunables.add_number(TAB, &"r19_moth_px_t", "CRAWL: MOTH SPEED", "Run 19: px a tick of the Moth Swarm (never over 0.7x his run)", 0.4, 1.75, 0.05, 1.0)
	F2Tunables.add_number(TAB, &"crawl_drive_f", "EDGE: HOLD TO DRIVE IN (ticks)", "Run 18: how long you hold attack beside it at the edge to drive the blade in", 10.0, 120.0, 5.0, 40.0)
	F2Tunables.add_number(TAB, &"crawl_last_tries", "EDGE: LAST LUNGE TRIES", "Run 18: unparried Last Lunges before it reels anyway", 1.0, 10.0, 1.0, 3.0)


static func on() -> bool:
	return F2Tunables.get_b(&"crawl_r18", true)


func _init(owner_d: DesireFinale) -> void:
	d = owner_d
	rng.seed = 28


func begin() -> void:
	rng.seed = (d.rng.seed if d.rng != null else 28) + 5
	surface = &"deck"
	move = &""
	t = 0
	gap = 60
	vel = Vector2.ZERO
	leap = {}
	under_t = -1
	last_on = false
	lunges = 0
	open_f = 0
	struck = false
	stagger_left = 0
	# R63Z begin
	_r63z_reset()
	# R63Z end
	relocate_in = _relocate_ticks()
	d._fy = d.floor_y
	d.hurtbox.enabled = true
	d.visual.visible = true
	d.visible = true
	d.visual.air_only = false
	# R63Z begin
	var hp: int = Chain.desire_hp(int(F2Tunables.get_f(&"crawl_hp", 290.0)), &"crawl")  # Run 24 B: x the chain's level multiplier; Z1: the stage name lets the last fight scale this form alone (data hp_pct_crawl)
	# R63Z end
	if d.health.max_hp != hp:
		d.health.max_hp = hp
		d.health.hp = hp
	d.visual.play(&"crawl" if d.visual.has_anim(&"crawl") else &"broken")


func stop() -> void:
	_end_marks()
	# R63Z begin
	r63z_coil = {}
	r63z_slam_f = -1
	# R63Z end
	d.visual.set_tell(&"")
	d.visual.afterimage = false
	move = &""


func _relocate_ticks() -> int:
	return int(F2Tunables.get_f(&"crawl_relocate_s", 6.0) * 60.0 * rng.randf_range(0.8, 1.3))


func _hx() -> float:
	return d.hero.global_position.x if d.hero != null else d._fx


func _deck(x: float) -> float:
	return DesireCloister._deck_x(d, clampf(x, d.bounds.x + 20.0, d.bounds.y - 20.0))


func _sync_hurtbox() -> void:
	match surface:
		&"wall":
			d.hurtbox.rect = Rect2(0.0, -100.0, 60.0, 96.0)  # its body hangs off the wall to the east
		&"under":
			d.hurtbox.rect = Rect2(-40.0, -116.0, 80.0, 60.0)
		_:
			d.hurtbox.rect = Rect2(-30.0, -70.0, 60.0, 66.0) if d.facing > 0 else Rect2(-30.0, -70.0, 60.0, 66.0)


func _face_hero() -> void:
	if surface == &"wall":
		d.facing = 1
		d.visual.set_flipped(true)  # the wall is on its left (stalk_wall is drawn with the wall on its right)
		return
	var dx: float = _hx() - d.global_position.x
	if absf(dx) > 6.0:
		d.facing = 1 if dx > 0.0 else -1
	d.visual.set_flipped(d.facing < 0)


# ------------------------------------------------------------------ the tick
func tick() -> void:
	if d.hero == null:
		return
	_sync_hurtbox()
	# R63Z begin
	if _r63z_tick():
		return
	# R63Z end
	if not leap.is_empty():
		_leap_tick()
		return
	if last_on:
		_end_tick()
		return
	if stagger_left > 0:
		stagger_left -= 1
		if stagger_left == 0:
			d._end_punish()
			d.parry_open_on = false
			d.visual.play(&"crawl" if d.visual.has_anim(&"crawl") else &"broken")
		return
	if move != &"":
		t += 1
		_attack_tick()
		return
	match surface:
		&"wall":
			_wall_tick()
			return
		&"under":
			_under_tick()
			return
	_prowl()
	if not F2Tunables.get_b(&"desire_ai", true):
		return
	# Run 19 balance (p2: the ranged style won 3/3, hit once): standing off for 2 s brings it bounding in at him
	far_f = far_f + 1 if absf(_hx() - d._fx) > 170.0 else 0
	if far_f > 90 and DesireShot.alive(d.get_tree()) <= 3:
		far_f = 0
		_leap_to(Vector2(_deck(_hx() - signf(_hx() - d._fx) * 120.0), d.floor_y), &"deck")
		return
	relocate_in -= 1
	if relocate_in <= 0 and DesireShot.alive(d.get_tree()) <= 2:
		relocate_in = _relocate_ticks()
		var wy: float = _wall_y_in_view()
		if not is_nan(wy) and rng.randf() < 0.7:
			_leap_to(Vector2(WALL_X, wy), &"wall")
		else:
			_go_under()
		return
	if gap > 0:
		gap -= 1
		return
	if DesireShot.alive(d.get_tree()) > 4:
		return
	var gid: StringName = _pending if _pending != &"" else _pick()
	if not gallery.is_empty() and _pending == &"":
		gid = gallery.pop_front()
		gallery.append(gid)
	# Run 20 B (brief, if time: "each phase's signature attack on its strongest beat"): the Shard Walls wait for the bar line, <= 2 s
	if gid in SIGNATURE and _pending_f < 120 and DesireTall.downbeat_wait() > 0:
		_pending = gid
		_pending_f += 1
		return
	_pending = &""
	_pending_f = 0
	_start(gid)


## The deck: a fast prowl on a spring to a spot `dist` from him on its `side` (never a linear slide), its node on the deck.
func _prowl(scale: float = 1.0) -> void:
	var hx: float = _hx()
	var tx: float = _deck(hx + side * dist)
	if absf(tx - hx) < 60.0:
		side = -side
		tx = _deck(hx + side * dist)
	var top: float = F2Tunables.get_f(&"crawl_speed", 1.3)
	if absf(tx - d._fx) > 200.0 and move == &"" and F2Tunables.get_b(&"desire_ai", true):
		_leap_to(Vector2(tx, d.floor_y), &"deck")  # too far to crawl without skating: it bounds there
		return
	vel.x += (tx - d._fx) * 0.02 * scale
	vel.x *= 0.82
	vel.x = clampf(vel.x, -top, top)
	d._fx = clampf(d._fx + vel.x, d.bounds.x, d.bounds.y)
	d._fy = move_toward(d._fy, d.floor_y, 6.0)
	_face_hero()
	# the critic (Build 1): "it turns back into the tall form" on the walkway: `stalk` and `idle` are the floating drawings. On the deck it
	# is the monster on all fours (`broken`, or lane B's `crawl` when it exists)
	var want: StringName = &"broken"
	if d.visual.has_anim(&"crawl"):
		want = &"crawl_fast" if absf(vel.x) > 0.75 and d.visual.has_anim(&"crawl_fast") else &"crawl"
	if move == &"" and (d.visual.anim != want and (d.visual.anim in [&"stalk", &"idle", &"leap", &"stalk_wall", &"stalk_under", &"hurt", &"broken", &"crawl", &"crawl_fast"] or d.visual.finished)):
		d.visual.play(want)
	if rng.randf() < 0.004:
		dist = rng.randf_range(110.0, 220.0)


# ------------------------------------------------------------------ leaps, the wall, the underside
func _leap_to(to: Vector2, then: StringName) -> void:
	# R63Z begin
	if _r63z_on() and then == &"deck" and not last_on and r63z_coil.is_empty():
		var n0: int = clampi(int(Vector2(d._fx, d._fy).distance_to(to) / 9.0), 18, 40)
		var coil: int = maxi(R63Z_COIL_MIN, R63Z_MARK_LEAD - n0)
		r63z_coil = {"to": to, "then": then, "f": 0, "coil": coil}
		_mark([Rect2(to.x - R63Z_SLAM_W * 0.5, d.floor_y - 24.0, R63Z_SLAM_W, 24.0)], coil + n0 + R63Z_SLAM_F, DesireFinaleHazards.DangerMark.GLOW)
		r63z_log.append("coil:%d" % (coil + n0))
		d.visual.set_tell(&"red")
		d.hook(&"dsr_leap_coil")
		return
	# R63Z end
	var from: Vector2 = Vector2(d._fx, d._fy)
	var n: int = clampi(int(from.distance_to(to) / 9.0), 18, 40)
	leap = {"from": from, "to": to, "f": 0, "n": n, "then": then, "arc": maxf(48.0, minf(96.0, from.distance_to(to) * 0.35))}
	surface = &"air"
	d.visual.play(&"leap")
	d.visual.afterimage = true
	d.facing = 1 if to.x >= from.x else -1
	d.visual.set_flipped(d.facing < 0)
	d.hook(&"dsr_leap")


func _leap_tick() -> void:
	var f: int = int(leap["f"]) + 1
	leap["f"] = f
	if f % 10 == 0 and f + 4 < int(leap["n"]):
		d.visual.play(&"leap", 4)  # lane B's leap is 14 ticks: a longer flight loops its airborne drawings, never holds the last one
	var n: int = int(leap["n"])
	var k: float = float(f) / float(n)
	var e: float = k * k * (3.0 - 2.0 * k)  # eased: it springs off and lands soft
	var from: Vector2 = leap["from"] as Vector2
	var to: Vector2 = leap["to"] as Vector2
	var p: Vector2 = from.lerp(to, e) + Vector2(0.0, -float(leap["arc"]) * 4.0 * k * (1.0 - k))
	d._fx = p.x
	d._fy = p.y
	if f >= n:
		var then: StringName = leap["then"] as StringName
		leap = {}
		d.visual.afterimage = false
		surface = then
		match then:
			&"wall":
				wall_t = 0
				d.visual.play(&"stalk_wall")
				_face_hero()
			&"under":
				under_t = 0
				d.visual.play(&"stalk_under")
			_:
				surface = &"deck"
				d._fy = d.floor_y
				d.visual.play(&"crawl" if d.visual.has_anim(&"crawl") else &"broken")
				gap = maxi(gap, 20)
				# R63Z begin
				_r63z_landed()
				# R63Z end


# R63Z begin
var _r63z_spring: bool = false  ## the coil is over: _leap_to springs at once (no second coil)


func _r63z_on() -> bool:
	return R63ZLast.row() and not _r63z_spring


## The coil before a deck leap, the landing's slam and its chained attack. True when it took the tick.
func _r63z_tick() -> bool:
	if not r63z_coil.is_empty():
		if last_on:
			r63z_coil = {}
			_end_marks()
			d.visual.set_tell(&"")
			return false
		var f: int = int(r63z_coil["f"]) + 1
		r63z_coil["f"] = f
		var to: Vector2 = r63z_coil["to"] as Vector2
		d.facing = 1 if to.x >= d._fx else -1
		d.visual.set_flipped(d.facing < 0)
		if f >= int(r63z_coil["coil"]):
			var then: StringName = r63z_coil["then"] as StringName
			r63z_coil = {}
			d.visual.set_tell(&"")
			_r63z_spring = true
			_leap_to(to, then)
			_r63z_spring = false
		return true
	if r63z_slam_f >= 0:
		r63z_slam_f += 1
		if r63z_slam_f <= R63Z_SLAM_F:
			_strike(Rect2(r63z_slam_x - R63Z_SLAM_W * 0.5, d.floor_y - 20.0, R63Z_SLAM_W, 20.0))
			return true
		r63z_slam_f = -1
		strike_rect = Rect2()
		_end_marks()
		var touched: bool = strike_touched
		strike_touched = false
		if not touched and not last_on and F2Tunables.get_b(&"desire_ai", true) and rng.randf() < R63Z_CHAIN_P:
			var id: StringName = &"rake" if absf(_hx() - d._fx) < 140.0 else &"scythe"
			if history.size() >= 2 and history[-1] == id and history[-2] == id:
				id = &"scythe" if id == &"rake" else &"rake"  # F7: never three in a row
			r63z_log.append("chain:%s" % id)
			_start(id)
		return true
	return false


## A deck landing (after its coil and mark): every third is heavy (it sticks open), the others slam the marked spot.
func _r63z_landed() -> void:
	if not R63ZLast.row() or last_on:
		return
	r63z_landings += 1
	if r63z_landings % R63Z_HEAVY_EVERY == 0:
		r63z_heavy += 1
		r63z_log.append("heavy")
		_end_marks()
		stagger_left = R63Z_HEAVY_F
		d._begin_punish()
		if d.visual.has_anim(&"stagger_open"):
			d.visual.play(&"stagger_open")
		d.hook(&"dsr_leap_heavy")
		return
	r63z_slam_f = 0
	r63z_slam_x = d._fx
	_marked.clear()
	strike_touched = false
	r63z_log.append("slam")
	d.hook(&"dsr_leap_slam")


func _r63z_reset() -> void:
	r63z_coil = {}
	r63z_landings = 0
	r63z_slam_f = -1
	r63z_heavy = 0
	_r63z_spring = false
# R63Z end


## Lane B (Build 2 check): the climb happened half off screen under the HUD. The tower face is used only when the camera shows its whole
## body there, clear of the HUD (44 px): the highest such y, or NAN when it is not in view.
func _wall_y_in_view() -> float:
	var v: Rect2 = _view_rect()
	var lo_x: float = WALL_X - 4.0
	var hi_x: float = WALL_X + 74.0
	if lo_x < v.position.x + 8.0 or hi_x > v.end.x - 8.0:
		return NAN
	var top: float = maxf(WALL_Y_TOP, v.position.y + 44.0 + 110.0)
	var low: float = minf(WALL_Y_LOW, v.end.y - 8.0)
	if top > low:
		return NAN
	return rng.randf_range(top, low)


func _view_rect() -> Rect2:
	var cam: Camera2D = d.get_viewport().get_camera_2d() if d.get_viewport() != null else null
	if cam == null:
		return Rect2(0.0, 0.0, 0.0, 0.0)
	return Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


## On the tower face it climbs a little, watches him, and attacks from there (a Stoop down at him or an Ichor Spit), then leaps back.
func _wall_tick() -> void:
	wall_t += 1
	_face_hero()
	d._fx = WALL_X
	d._fy = clampf(d._fy + sin(float(wall_t) * 0.05) * 1.2, WALL_Y_TOP, WALL_Y_LOW)
	var v: Rect2 = _view_rect()
	if v.size.x > 0.0 and (WALL_X - 4.0 < v.position.x or d._fy - 110.0 < v.position.y + 40.0):
		_leap_to(Vector2(_deck(_hx() - 150.0), d.floor_y), &"deck")  # the camera has left it: back to the deck, never attacking from off screen
		return
	if wall_t == 40 and F2Tunables.get_b(&"desire_ai", true):
		var wr: float = rng.randf()
		_start(&"needles" if wr < 0.4 else (&"stoop" if wr < 0.75 or d.hp_ratio() > 0.8 else &"spit"))  # Run 19 A: the needles fan from the tower face
		return
	if wall_t > 70:
		_leap_to(Vector2(_deck(_hx() - 160.0), d.floor_y), &"deck")


## It drops off the deck's front, crawls along under the walkway past him (unseen, never attacking from there), and comes up on his other side.
func _go_under() -> void:
	# lane B (1x on a scratch merge): the drop under the walkway went straight DOWN through the solid deck. A leap never passes through a
	# surface: until the walkway has an open end to swing under, it LEAPS OVER him to his other side instead (an arc, deck to deck)
	var to_x: float = _deck(_hx() + (-1.0 if d._fx > _hx() else 1.0) * rng.randf_range(130.0, 190.0))
	side = signf(to_x - _hx()) if absf(to_x - _hx()) > 1.0 else -side
	_leap_to(Vector2(to_x, d.floor_y), &"deck")


func _under_tick() -> void:
	under_t += 1
	var to: float = float(mv.get("under_to", _hx()))
	var dir: float = signf(to - d._fx)
	d.facing = 1 if dir >= 0.0 else -1
	d.visual.set_flipped(d.facing < 0)
	d._fx += dir * minf(5.0, absf(to - d._fx))
	d._fy = UNDER_Y + UNDER_DROP
	if absf(to - d._fx) < 2.0 or under_t > 120:
		_leap_to(Vector2(_deck(to), d.floor_y), &"deck")


# ------------------------------------------------------------------ picking
func _pick() -> StringName:
	var hp: float = d.hp_ratio()
	var pool: Array[StringName] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for id: StringName in ATTACKS:
		if hp > float(UNLOCK[id]) or (not history.is_empty() and history[-1] == id):
			continue
		var w: float = float(WEIGHT[id]) * (3.0 if not started_moves.has(id) else 1.0)
		if id == &"rake" and absf(_hx() - d._fx) > 200.0:
			w *= 0.4
		# Run 19 balance (p2_r0: the ranged style won 3/3 in 30 s, hit twice; the blade styles 0/8): far from it, it answers with its
		# shots; close, with its claws
		var far: bool = absf(_hx() - d._fx) > 170.0
		if id in [&"needles", &"spit", &"mortar", &"shriek", &"moths", &"rain", &"scythe", &"eruption", &"walls"]:
			w *= 3.0 if far else 0.8  # (the Scythe's crescent travels the deck to a far hero: a ground line that travels)
		pool.append(id)
		weights.append(w)
		total += w
	if pool.is_empty():
		return &"scythe"
	var r: float = rng.randf() * total
	for i: int in pool.size():
		r -= weights[i]
		if r <= 0.0:
			return pool[i]
	return pool[-1]


func _start(id: StringName) -> void:
	move = id
	t = 0
	mv = {}
	_marked.clear()
	strike_rect = Rect2()
	strike_touched = false
	history.append(id)
	if history.size() > 8:
		history.pop_front()
	started_moves[id] = int(started_moves.get(id, 0)) + 1
	_face_hero()
	d.move_id = id
	d.attack_id = id
	d.hook(StringName("dsr_%s_windup" % id))
	d._log_tell(id)
	Events.boss_move_started.emit(d, id)
	DesireInfernal.maybe_layer(d.get_tree(), d, d.hero, Vector2(0.0, -40.0), 2, DesireInfernal.roll(), &"needle")  # Run 21 D: R21 INFERNAL overlap


func _end_move(breath: bool = true) -> void:
	_end_marks()
	d.visual.set_tell(&"")
	d.visual.afterimage = false
	d._end_punish()
	strike_rect = Rect2()
	move = &""
	d.move_id = &""
	d.attack_id = &""
	t = 0
	if breath:
		var lo: float = F2Tunables.get_f(&"crawl_breath_lo", 55.0)
		var hi: float = F2Tunables.get_f(&"crawl_breath_hi", 95.0)
		gap = DesireInfernal.gap(int(lerpf(lo, hi, clampf(d.hp_ratio(), 0.0, 1.0))) + rng.randi_range(0, 16))  # Run 21 D: R21 INFERNAL
	if surface == &"wall":
		_leap_to(Vector2(_deck(_hx() - 150.0), d.floor_y), &"deck")
	elif surface == &"deck":
		d.visual.play(&"crawl" if d.visual.has_anim(&"crawl") else &"broken")


func _end_marks() -> void:
	for m: Node in marks:
		if is_instance_valid(m):
			m.queue_free()
	marks.clear()


func _mark(rs: Array[Rect2], frames: int, shape: StringName, dir: int = 1) -> DesireFinaleHazards.DangerMark:
	var m: DesireFinaleHazards.DangerMark = DesireFinaleHazards.DangerMark.spawn(d.get_tree(), rs, frames, shape, dir)
	marks.append(m)
	d.marks_shown.append({"move": move, "from": t, "active": t + frames, "rects": rs.duplicate(), "shape": shape})
	d.cloister_marks += 1
	return m


func _play(clip: StringName) -> void:
	if d.visual.has_anim(clip):
		d.visual.play(clip)


func _attack_tick() -> void:
	match move:
		&"rake":
			_rake()
		&"grasp":
			_grasp()
		&"stoop":
			_stoop()
		&"scythe":
			_scythe()
		&"spit":
			_spit()
		&"rain":
			_rain()
		&"needles":
			_needles()
		&"shriek":
			_shriek()
		&"moths":
			_moths()
		&"eruption":
			_eruption()
		&"walls":
			_walls()
		&"mortar":
			_mortar()
		_:
			_end_move()


## A red blow on him with the rect (world). Gold blows (the Last Lunge) are parryable.
func _strike(r: Rect2, gold: bool = false) -> void:
	strike_rect = r
	for n: Node in d.get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or not hb.enabled or hb.team != &"hero" or _marked.has(hb) or not hb.is_inside_tree():
			continue
		var hr: Rect2 = hb.global_rect()
		if not r.intersects(hr):
			continue
		_marked.append(hb)
		strike_touched = true
		var info: HitInfo = HitInfo.new()
		info.attacker = d
		info.damage = 1
		info.team = &"enemy"
		info.kind = &"gold" if gold else &"red"
		info.parryable = gold
		info.source_pos = d.global_position
		var o: Rect2 = r.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		info.knockback = Vector2(float(d.facing) * 170.0, -80.0)
		info.hitstop_f = BossRunner.hitstop_frames()
		if hb.receive(info):
			BossRunner.hit_shake()


func _front_rect(x_from: float, x_to: float, top: float, h: float) -> Rect2:
	var a: float = d._fx + float(d.facing) * x_from
	var b: float = d._fx + float(d.facing) * x_to
	return Rect2(minf(a, b), d.floor_y + top, absf(b - a), h)


## The Rake: it crawls in to him, cocks its arm along the floor (40), sweeps low (8), and most times the arm comes back (the Backhand,
## 28 + 8) under the same glow: jump, land, jump. Open after.
func _rake() -> void:
	if t == 1:
		mv["back"] = rng.randf() < 0.5
		_play(&"rake_windup")
	if t < 30:
		var hx: float = _hx()
		var want: float = _deck(hx - float(d.facing) * 84.0)
		d._fx = move_toward(d._fx, want, 1.3)  # (lane B: faster than ~1.3 a tick its feet skate)
	if t == 10:
		var span: float = 76.0 + 24.0 + (40.0 if bool(mv["back"]) else 0.0)
		_mark([_front_rect(4.0, span, -30.0, 30.0)], 34 + (44 if bool(mv["back"]) else 0), DesireFinaleHazards.DangerMark.GLOW, d.facing)
	if t == 40:
		_play(&"rake_strike")
	if t >= 40 and t < 48:
		d._fx = clampf(d._fx + float(d.facing) * 3.0, d.bounds.x, d.bounds.y)
		_claws_off_him()
		_strike(_front_rect(4.0, 80.0, -22.0, 22.0))  # Run 19 balance: lower (a jump clears it; 5 parry-style hits jumping)
	if t == 48:
		strike_rect = Rect2()
		if bool(mv["back"]):
			_marked.clear()
			_play(&"rake_back_windup")
		else:
			_play(&"rake_recover")
			d._begin_punish()
	if bool(mv.get("back", false)):
		if t >= 76 and t < 84:
			if t == 76:
				_play(&"rake_back_strike")
			_claws_off_him()
			_strike(_front_rect(4.0, 80.0, -24.0, 24.0))
		if t == 84:
			strike_rect = Rect2()
			_play(&"rake_back_recover")
			d._begin_punish()
		if t >= 84 + 32:
			_end_move()
	elif t >= 48 + 36:
		_end_move()


## Run 20 B (brief: "the Cloister claw overlap: the Rake's claws pass over the hero"; the gallery audit: 2 ticks of 24+ drawn pixels on him
## in the Rake): the sweep's DRAWING reaches farther than its body moved, so the body stops short instead: while its drawn claws would
## lie on his drawn body it gives ground (2 px at a time, up to 40 px) until only the tips touch. The strike box (80 px) still meets him:
## the contact is a hit with knockback from outside its silhouette, never drawn on top of him.
const CLAW_SHARE_PX: int = 12


func _claws_off_him() -> void:
	if d.hero == null or not is_instance_valid(d.hero):
		return
	d._snap()
	var back: float = 0.0
	while back < 40.0 and DrawnOverlap.shared(d, d.hero) >= CLAW_SHARE_PX:
		d._fx = clampf(d._fx - float(d.facing) * 2.0, d.bounds.x, d.bounds.y)
		d._snap()
		back += 2.0
	if back > 0.0:
		mv["gave"] = float(mv.get("gave", 0.0)) + back


## The Grasp: it rears (44); the floor cracks under and round him (3-4 spots, 40 px apart, one under him, its own side clear); claws burst on 50.
func _grasp() -> void:
	if t == 1:
		_play(&"grasp_windup")
	if t == 10:
		var hx: float = _hx()
		var n: int = 2  # Run 19 balance: his spot and one past it (61% with 4, 53% with 3)
		var away: float = -signf(d._fx - hx) if absf(d._fx - hx) > 1.0 else 1.0
		var xs: Array[float] = []
		for i: int in n:
			var x: float = _deck(hx + away * 56.0 * float(i) + rng.randf_range(-4.0, 4.0))
			xs.append(x)
			DesireBurst.spawn(d.get_tree(), Vector2(x, d.floor_y), d, 1, 48, 24, 13.0, 28.0)  # its own mark: a crack along the floor, 40 ticks
			d.marks_shown.append({"move": move, "from": t, "active": t + 48, "rects": [Rect2(x - 13.0, d.floor_y - 28.0, 26.0, 28.0)], "shape": &"crack"})
		mv["xs"] = xs
		d.grasp_spots.clear()
		for x2: float in xs:
			d.grasp_spots.append(x2)
	if t == 52:
		_play(&"grasp_strike")  # the claws burst on the crack's 48-tick clock (10 + 48)
	if t == 58:
		_play(&"grasp_recover")
		d._begin_punish()
	if t >= 58 + 50:
		_end_move()


## The Stoop: it rises (from the deck) or hangs (from the wall) over a spot ahead of him, a column of falling light marks it from 16 (fixed
## on 26), it dives on 46 head-first and sticks in the deck: the long punish.
func _stoop() -> void:
	if t == 1:
		_play(&"stoop_windup")
		mv["from"] = Vector2(d._fx, d._fy)
	var lead: float = (d.hero.velocity.x / 60.0) * 16.0
	if t <= 26:
		mv["tx"] = _deck(_hx() + lead)
	var tx: float = float(mv.get("tx", _hx()))
	var hang: Vector2 = Vector2(tx - float(d.facing) * 36.0, DesireCloister._cap_y(d, d.floor_y - 128.0))  # its whole body stays in the view
	if t < 46:
		var k: float = clampf(float(t) / 30.0, 0.0, 1.0)
		var p: Vector2 = (mv["from"] as Vector2).lerp(hang, k * k * (3.0 - 2.0 * k))
		d._fx = p.x
		d._fy = minf(p.y, d.floor_y)
		if surface == &"wall" and t > 4:
			surface = &"air"
	if t == 16:
		_mark([Rect2(tx - 14.0, d.floor_y - 128.0, 28.0, 128.0)], 46 - 16 + 10, DesireFinaleHazards.DangerMark.COLUMN)
	if t == 46:
		_play(&"stoop_strike")
		d.visual.afterimage = true
		mv["dive_from"] = Vector2(d._fx, d._fy)
	if t >= 46 and t < 56:
		var k2: float = float(t - 45) / 10.0
		var p2: Vector2 = (mv["dive_from"] as Vector2).lerp(Vector2(tx, d.floor_y), k2)
		d._fx = p2.x
		d._fy = p2.y
		_strike(Rect2(d._fx - 14.0, d._fy - 58.0, 28.0, 58.0))
	if t == 56:
		strike_rect = Rect2()
		d.visual.afterimage = false
		surface = &"deck"
		d._fy = d.floor_y
		_play(&"stoop_recover")
		d._begin_punish()
		Events.camera_shake.emit(2, 8)
	if t >= 56 + 56:
		_end_move()


## The Scythe: it draws a wing back (40), then glides 240 px along the deck with the wing's edge at shin height (14): jump it. Open after.
func _scythe() -> void:
	if t == 1:
		_play(&"scythe_windup")
	if t < 30:
		_face_hero()
	if t == 10:
		_mark([_front_rect(20.0, 40.0 + 480.0, -24.0, 20.0)], 30 + 4, DesireFinaleHazards.DangerMark.GLOW, d.facing)  # the whole deck the crescent will skim (480 px: the critic, the far stretch was unmarked)
	# Run 19 A (the walkthrough's drawn overlap: its body gliding 240 px along the deck went THROUGH him, and a jump over it still put him on
	# its back): the body stays; the wing's edge leaves it as a crescent that skims the deck at shin height (jump it)
	if _beat_hold(40):
		return
	if t == 40:
		_play(&"scythe_strike")
		var at: Vector2 = Vector2(d._fx + float(d.facing) * 40.0, d.floor_y - 8.0)
		var s: DesireShot = DesireShot.fire(d.get_tree(), d, at, Vector2(float(d.facing) * F2Tunables.get_f(&"r19_scythe_px_t", 9.0), 0.0), &"crescent", false, 2)
		if s != null:
			s.life = int(480.0 / F2Tunables.get_f(&"r19_scythe_px_t", 9.0))  # 480 px: it reaches a hero who stands off
			s.half = Vector2(9.0, 3.0)
		d.hook(&"dsr_scythe")
	if t == 54:
		_play(&"scythe_recover")
		d._begin_punish()
	if t >= 54 + 40:
		_end_move()


## Ichor Spit: it balls up (40) and spits 3 globs on arcs, loosely at him (one short, one on him, one long); each splashes into a puddle
## that hurts for 70 ticks. A flare at its mouth from 8, a glow where each will land from 10.
func _spit() -> void:
	if t == 1:
		_play(&"shed_windup")
	var mouth: Vector2 = d.global_position + Vector2(float(d.facing) * 30.0, -50.0)
	if surface == &"wall":
		mouth = d.global_position + Vector2(40.0, -70.0)
	if t == 8:
		_mark([Rect2(mouth - Vector2(2, 2), Vector2(4, 4))], 32, DesireFinaleHazards.DangerMark.FLARE)
	if t == 10:
		var hx: float = _hx()
		var lands: Array[float] = []
		for o: float in [-56.0, 0.0, 56.0]:
			var x: float = _deck(hx + o + rng.randf_range(-10.0, 10.0))
			lands.append(x)
# R54 begin

			x = spit_mark_x(mouth, x, lands.size() - 1, d.floor_y)  # B4: the glow goes where the glob really lands (its flight is untouched)

# R54 end
			_mark([Rect2(x - 12.0, d.floor_y - 12.0, 24.0, 12.0)], 30 + 40 + 6, DesireFinaleHazards.DangerMark.GLOW)
		mv["lands"] = lands
	if t == 40:
		_play(&"shed_strike")
		var lands2: Array = mv.get("lands", []) as Array
		for i: int in lands2.size():
			var x2: float = float(lands2[i])
			var n: float = 40.0 + float(i) * 4.0  # flight ticks
			var g: float = 0.22
			var v: Vector2 = Vector2((x2 - mouth.x) / n, ((d.floor_y - 2.0 - mouth.y) - 0.5 * g * n * n) / n)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, mouth, v, &"glob", false, 2)
			if s != null:
				s.gravity = g
				s.land_y = d.floor_y - 2.0
				s.puddle_f = 50
				s.puddle_w = 12.0
				s.life = int(n) + 80
				s.half = Vector2(4.0, 4.0)
	if t == 48:
		_play(&"shed_recover")
		d._begin_punish()
	if t >= 48 + 44:
		_end_move()


## The Shedding Rain: wings joined up (40), then feathers fall straight down 5 columns 60 px apart round him, one every 8 ticks (columns of
## falling light from 10). Stand between them.
func _rain() -> void:
	if t == 1:
		_play(&"rain_windup")
	var top: float = d.floor_y - 230.0
	if t == 10:
		var hx: float = _hx()
		var off: float = rng.randf_range(-30.0, 30.0)
		var xs: Array[float] = []
		for i: int in 5:
			var x: float = _deck(hx + off + (float(i) - 2.0) * 50.0)
			xs.append(x)
			_mark([Rect2(x - 6.0, top, 12.0, d.floor_y - top)], 30 + 8 * i + 46, DesireFinaleHazards.DangerMark.COLUMN)
		mv["xs"] = xs
	if t == 40:
		_play(&"rain_strike")
	var xs2: Array = mv.get("xs", []) as Array
	for i: int in xs2.size():
		if t == 40 + 8 * i:
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, Vector2(float(xs2[i]), top), Vector2(0.0, 5.0), &"feather", false, 2)
			if s != null:
				s.life = 60
				s.half = Vector2(4.0, 6.0)
	if t == 80:
		_play(&"rain_recover")
		d._begin_punish()
	if t >= 80 + 36:
		_end_move()


# ------------------------------------------------------------------ Run 19 A: the new patterns
## A release waits for the next beat (<= 1 beat; never shortens a tell). Holds the clock on `at`; live marks live as long.
func _beat_hold(at: int) -> bool:
	if t != at:
		return false
	var key: String = "bw_%d" % at
	if not mv.has(key):
		mv[key] = DesireTall.beat_wait()
	if int(mv[key]) <= 0:
		return false
	mv[key] = int(mv[key]) - 1
	t -= 1
	for m: Variant in marks:
		if not is_instance_valid(m):
			continue  # cleared from outside (a phase end, a test)
		var dm: DesireFinaleHazards.DangerMark = m as DesireFinaleHazards.DangerMark
		if dm != null:
			dm.life += 1
	return true


func _spines() -> Vector2:
	if surface == &"wall":
		return d.global_position + Vector2(30.0, -78.0)
	return d.global_position + Vector2(-float(d.facing) * 8.0, -52.0)


## BONE NEEDLES: the spines on its back rise (a flare on them from 8), and on 40 (+ a beat) a fan of 5 needles leaves them at him, 12 deg
## apart, quick and straight. From the tower face (the brief's picture) or the deck. Move across the fan.
func _needles() -> void:
	if _beat_hold(40):
		return
	if t == 1:
		_play(&"shed_windup")
	if surface == &"deck" and t < 30:
		_face_hero()
	if t == 8:
		var sp: Vector2 = _spines()
		_mark([Rect2(sp - Vector2(10.0, 2.0), Vector2(4.0, 4.0)), Rect2(sp - Vector2(2.0, 4.0), Vector2(4.0, 4.0)), Rect2(sp + Vector2(6.0, -2.0), Vector2(4.0, 4.0))], 32, DesireFinaleHazards.DangerMark.FLARE)
	if t == 40:
		_play(&"shed_strike")
		var from: Vector2 = _spines()
		var aim: float = (d.hero.global_position + Vector2(0.0, -22.0) - from).angle()
		var n: int = DesireInfernal.count(5 if d.hp_ratio() > 0.4 else 6)  # Run 21 D: +50%
		for i: int in n:
			var a: float = aim + (float(i) - float(n - 1) * 0.5) * deg_to_rad(12.0)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, from, Vector2.from_angle(a) * F2Tunables.get_f(&"r19_needle_px_t", 2.6), &"needle", false, 2)
			if s != null:
				s.life = 200
				s.half = Vector2(3.0, 3.0)
		d.hook(&"dsr_needles")
	if t == 48:
		_play(&"shed_recover")
		d._begin_punish()
	if t >= 48 + 40:
		_end_move()


## THE SHRIEK: it rears and screams (a ring at its head from 10); on 44 (+ a beat) a ring of shots leaves its head and widens slowly, with
## ONE gap of three missing, turned toward the side away from its back (always on screen). Stand in the gap as it passes.
func _shriek() -> void:
	if _beat_hold(44):
		return
	if t == 1:
		_play(&"grasp_windup")
	var head: Vector2 = d.global_position + Vector2(float(d.facing) * 22.0, -56.0)
	if t == 10:
		_mark([Rect2(head - Vector2(24.0, 24.0), Vector2(48.0, 48.0))], 34, DesireFinaleHazards.DangerMark.RING)
		var to_him: float = (d.hero.global_position + Vector2(0.0, -20.0) - head).angle()
		mv["gap_a"] = to_him + deg_to_rad(rng.randf_range(-50.0, 50.0))
	if t == 44:
		_play(&"grasp_strike")
		var n: int = 15
		var gap_a: float = float(mv.get("gap_a", 0.0))
		var spokes: int = 0
		for i: int in n:
			var a: float = TAU * float(i) / float(n)
			if absf(wrapf(a - gap_a, -PI, PI)) < TAU / float(n) * 1.6:
				continue  # the gap: three spokes out
			if spokes >= 12:
				break
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, head, Vector2.from_angle(a) * F2Tunables.get_f(&"r19_shriek_px_t", 2.2), &"shard", false, 2)
			if s != null:
				s.life = 220
				s.half = Vector2(4.0, 4.0)
				spokes += 1
		Events.camera_shake.emit(1, 10)
		d.hook(&"dsr_shriek")
	if t == 52:
		_play(&"grasp_recover")
		d._begin_punish()
	if t >= 52 + 50:
		_end_move()


## THE MOTH SWARM: moths crawl out of its rags (a flare on its back from 8) and on 40 (+ a beat) 5 of them drift after him, weakly (under
## the caps, a wobble on top), for 4 s. Pale violet: one cut each.
func _moths() -> void:
	if _beat_hold(40):
		return
	if t == 1:
		_play(&"rain_windup")
	var back: Vector2 = d.global_position + Vector2(-float(d.facing) * 10.0, -48.0)
	if t == 8:
		_mark([Rect2(back - Vector2(2.0, 2.0), Vector2(4.0, 4.0))], 32, DesireFinaleHazards.DangerMark.FLARE)
	if t == 40:
		_play(&"rain_strike")
		var n: int = 5 if d.hp_ratio() > 0.35 else 6
		for i: int in n:
			var a: float = deg_to_rad(-150.0 + 120.0 * float(i) / float(maxi(1, n - 1)))
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, back, Vector2.from_angle(a) * 1.2, &"moth", false, 2)
			if s == null:
				continue
			s.cuttable = true
			s.speed = minf(DesireShot.speed_cap_px_t(d.hero), F2Tunables.get_f(&"r19_moth_px_t", 1.0))
			s.homing_f = 110 + i * 14
			s.dart_speed = F2Tunables.get_f(&"r19_dart_px_t", 3.0)  # Run 19 balance (0%): a flash and a dart at the end of the drift
			s.life = 260
			s.half = Vector2(3.0, 3.0)
		d.hook(&"dsr_moths")
	if t == 50:
		_play(&"rain_recover")
		d._begin_punish()
	if t >= 50 + 40:
		_end_move()


# ------------------------------------------------------------------ Run 20 B: the new patterns
## BONE ERUPTION: it rears and slams the deck (grasp poses). From 10 a crack runs along the deck from its claws out past him (every 28 px,
## all shown at once: the wave's whole path, 36+ ticks before the first spike); the spikes burst one after another at ERUPTION SPEED, a
## running wave he jumps as it passes (the spikes never pass his waist), then a second wave runs back from the far end. Open after.
const ERUPT_STEP: float = 28.0


func _eruption() -> void:
	if t == 1:
		_play(&"grasp_windup")
	if t == 10:
		var dir: float = float(d.facing)
		var x0: float = d._fx + dir * 44.0
		var x_end: float = _deck(_hx() + dir * 140.0)
		var n: int = clampi(int(absf(x_end - x0) / ERUPT_STEP) + 1, 4, 18)
		var per: float = ERUPT_STEP / maxf(1.0, F2Tunables.get_f(&"r20_erupt_px_t", 5.0))  # ticks a step
		var xs: Array[float] = []
		for i: int in n:
			var x: float = _deck(x0 + dir * ERUPT_STEP * float(i))
			if not xs.is_empty() and absf(x - xs[-1]) < 4.0:
				break  # the deck's end
			xs.append(x)
		var waves: int = 2 if d.hp_ratio() < 0.5 else 1  # (balance b0: 3 of 4 starts hit) the return wave only in its last half
		var back_at: int = 36 + int(per * float(xs.size())) + 30  # the return wave starts 30 ticks after the first ends
		for i: int in xs.size():
			var tl: int = 36 + int(per * float(i))
			var b1: DesireBurst = DesireBurst.spawn(d.get_tree(), Vector2(xs[i], d.floor_y), d, 1, tl, 9, 12.0, 24.0)
			b1.wave = true
			b1.claw = true  # (gallery B: the code spikes read as a bar chart) the Grasp's pale bone hands, a wave of them
			if waves == 2:
				var j: int = xs.size() - 1 - i
				var b2: DesireBurst = DesireBurst.spawn(d.get_tree(), Vector2(xs[j], d.floor_y), d, 1, back_at + int(per * float(i)), 9, 12.0, 24.0)
				b2.wave = true
				b2.claw = true
		mv["end_t"] = 10 + (back_at + int(per * float(xs.size())) if waves == 2 else 36 + int(per * float(xs.size())))
		d.marks_shown.append({"move": move, "from": t, "active": t + 36, "rects": [Rect2(minf(xs[0], xs[-1]) - 12.0, d.floor_y - 26.0, absf(xs[-1] - xs[0]) + 24.0, 26.0)], "shape": &"crack"})
		d.hook(&"dsr_eruption")
	if t == 44:
		_play(&"grasp_strike")
		Events.camera_shake.emit(1, 8)
	if t == 52:
		_play(&"grasp_recover")
		d._begin_punish()
	if t >= maxi(52 + 40, int(mv.get("end_t", 0)) + 12):
		_end_move()


## THE SHARD WALLS: it sheds (rain poses); three slanted walls of shards hang over the deck, one after another 46 ticks apart, each shown
## thin and dim with its GAP for 40 ticks, then it lights and sinks at WALLS SPEED while the gap slides along it. Stand under the gap as
## the wall passes him (the gap is 64 px: almost 3 hero widths). Each wall slants the other way and slides its gap the other way.
func _walls() -> void:
	if t == 1:
		_play(&"rain_windup")
	var n: int = 3 if d.hp_ratio() < 0.5 else 2  # (balance b0: 2 of 2 starts hit) two walls until its last half
	var spd: float = F2Tunables.get_f(&"r20_wall_px_t", 1.5)
	for i: int in n:
		if t == 6 + i * 60:
			var hx: float = _hx()
			var top: float = d.floor_y - 190.0
			var slant: float = 18.0 * (1.0 if (i + int(mv.get("flip", 0))) % 2 == 0 else -1.0)  # (gallery B: 46 crossed the next wall into an X)
			var p0: Vector2 = Vector2(hx - 280.0, top - slant)
			var p1: Vector2 = Vector2(hx + 280.0, top + slant)
			var gw: float = 72.0  # 3.3 hero widths
			var slide: float = 0.6 * (1.0 if i % 2 == 0 else -1.0)
			# (balance b1: the walls hit 7 of 9 starts) the gap reaches him on the side AWAY from its body (its drawn body is a wall he
			# cannot walk through) and inside the deck, 40-80 px from him when the wall comes down to his head (~96 ticks after it lights)
			var away: float = signf(hx - d._fx) if absf(hx - d._fx) > 1.0 else 1.0
			# (balance b2: the second wall hit at its 215th tick: the first gap had walked him to the deck's end, and "the other side" was
			# behind its body) the first spot on the deck, off its drawn body, 40-80 px from him, away from it first
			var span: Vector2 = d.body_span()
			var want_x: float = hx
			for off: float in [60.0, 44.0, 80.0, -44.0, -60.0, -80.0]:
				var x: float = hx + away * off
				var on_deck: bool = absf(_deck(x) - x) < 1.0
				var on_body: bool = not span.is_equal_approx(Vector2.ZERO) and x > span.x - 20.0 and x < span.y + 20.0
				if on_deck and not on_body:
					want_x = x
					break
			var at: float = (want_x - p0.x) - slide * 96.0
			var len: float = p0.distance_to(p1)
			at = clampf(at, gw, len - gw)
			var s: DesireSweep = DesireSweep.seg(d.get_tree(), d, p0, p1, at - gw * 0.5, at + gw * 0.5, 40, 2)
			if s != null:
				s.va = Vector2(0.0, spd)
				s.vb = Vector2(0.0, spd)
				s.gv = slide
				s.kill_y = d.floor_y + 6.0
				s.shards = true
			d.marks_shown.append({"move": move, "from": t, "active": t + 40, "rects": [Rect2(p0.x, minf(p0.y, p1.y), p1.x - p0.x, absf(p1.y - p0.y) + 1.0)], "shape": &"line"})
			_play(&"rain_strike")  # each wall is shed with its own beat of the pose (the audit: a 14-tick hold)
			if i == 0:
				d.hook(&"dsr_walls")
	if t == 6 + (n - 1) * 60 + 40:
		_play(&"rain_recover")
		d._begin_punish()
	if t >= 6 + (n - 1) * 60 + 40 + 60:
		_end_move()


## THE ICHOR MORTAR: it hunches and lobs 2 globs high over him (a glow where each lands from 10); each bursts on the deck into a small
## fan of 3 shots up and out. Leave the glow, then step away from its fan.
func _mortar() -> void:
	if _beat_hold(40):
		return
	if t == 1:
		_play(&"shed_windup")
	var mouth: Vector2 = d.global_position + Vector2(float(d.facing) * 30.0, -50.0)
	if t == 10:
		var hx: float = _hx()
		var lands: Array[float] = []
		var offs: Array[float] = [rng.randf_range(-12.0, 12.0), (70.0 if rng.randf() < 0.5 else -70.0)]
		if d.hp_ratio() < 0.25:
			offs.append(-offs[1])
		for o: float in offs:
			var x: float = _deck(hx + o)
			lands.append(x)
			# the lob comes DOWN on the spot: a column of falling light (a floor glow said "jump", and the lob fell on the jumper: 83%)
			_mark([Rect2(x - 12.0, d.floor_y - 140.0, 24.0, 140.0)], 30 + 64 + 6, DesireFinaleHazards.DangerMark.COLUMN)
		mv["lands"] = lands
	if t == 40:
		_play(&"shed_strike")
		var lands2: Array = mv.get("lands", []) as Array
		for i: int in lands2.size():
			var x2: float = float(lands2[i])
			var n: float = 62.0 + float(i) * 6.0
			var g: float = 0.16
			var v: Vector2 = Vector2((x2 - mouth.x) / n, ((d.floor_y - 2.0 - mouth.y) - 0.5 * g * n * n) / n)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, mouth, v, &"glob", false, 2)
			if s != null:
				s.gravity = g
				s.land_y = d.floor_y - 2.0
				s.burst_n = 3
				s.life = int(n) + 20
				s.half = Vector2(4.0, 4.0)
		d.hook(&"dsr_mortar")
	if t == 48:
		_play(&"shed_recover")
		d._begin_punish()
	if t >= 48 + 90:
		_end_move()


# ------------------------------------------------------------------ parry, hurt, the end
func on_parried(hit: HitInfo) -> void:
	if hit != null and hit.projectile != null:
		return
	if last_on and mv.get("phase", &"") == &"lunge":
		_edge_open()


func on_hurt() -> void:
	if move == &"" and leap.is_empty() and surface == &"deck" and not last_on and d.visual.anim in [&"stalk", &"idle", &"broken", &"crawl", &"crawl_fast"]:
		d.visual.play(&"hurt")
	if last_on and open_f > 0:
		drive_hits += 1


## Its health is gone: it goes to the deck's edge and turns on him. The Last Lunge (gold) again and again; parried, it hangs open at the edge.
func begin_last() -> void:
	last_on = true
	lunges = 0
	open_f = 0
	drive_f = 0
	drive_hits = 0
	struck = false
	DesireShot.clear_all(d.get_tree())
	if move != &"":
		_end_move(false)
	if not leap.is_empty() or surface != &"deck":
		leap = {}
		surface = &"deck"
		d._fy = d.floor_y
	mv = {"phase": &"to_edge"}
	t = 0
	d.hurtbox.enabled = true


func _edge_x() -> float:
	return float(FinaleRoom.EDGE_X0) + 120.0 if d.cliff_x <= 0.0 else d.cliff_x - 30.0


func _end_tick() -> void:
	t += 1
	var ph: StringName = mv.get("phase", &"") as StringName
	match ph:
		&"to_edge":
			var ex: float = minf(_edge_x(), d.bounds.y - 10.0)
			if absf(d._fx - ex) > 90.0:
				_leap_to(Vector2(ex, d.floor_y), &"deck")  # it bounds to the edge (crawling that far would skate)
				return
			d._fx = move_toward(d._fx, ex, 1.3)
			d._fy = d.floor_y
			d.facing = -1 if _hx() < d._fx else 1
			d.visual.set_flipped(d.facing < 0)
			if d.visual.anim != &"broken" and d.visual.anim != &"crawl" and d.visual.anim != &"crawl_fast":
				d.visual.play(&"crawl" if d.visual.has_anim(&"crawl") else &"broken")
			if absf(d._fx - ex) < 1.0 and t > 20:
				mv = {"phase": &"coil"}
				t = 0
				lunges += 1
				_marked.clear()
				strike_touched = false
				d.move_id = &"last_lunge"
				d._log_tell(&"last_lunge")
				Events.boss_move_started.emit(d, &"last_lunge")
				d.last_gift_tell.emit(true)
				_play(&"lunge_windup")
		&"coil":
			_face_hero()
			if t == 14:
				d.visual.set_tell(&"gold")
				var from: Vector2 = Vector2(d._fx, d.floor_y - 30.0)
				var to: Vector2 = Vector2(clampf(clampf(_hx() + float(d.facing) * 20.0, d._fx - 260.0, d._fx + 260.0), d.bounds.x, d.bounds.y), d.floor_y - 30.0)
				_mark([Rect2(from, Vector2.ONE), Rect2(to, Vector2.ONE)], 44 - 14 + 2, DesireFinaleHazards.DangerMark.LINE, d.facing)
				mv["to"] = to.x
			if t <= 34:  # aimed at him until 34, never further than 260 px (from the edge it cannot reach the far deck)
				mv["to"] = clampf(clampf(_hx() + float(d.facing) * 20.0, d._fx - 260.0, d._fx + 260.0), d.bounds.x, d.bounds.y)
			if t == 44:
				mv["phase"] = &"lunge"
				mv["from"] = d._fx
				t = 0
				_play(&"lunge_strike")
				d.visual.afterimage = true
		&"lunge":
			var k: float = clampf(float(t) / 10.0, 0.0, 1.0)
			d._fx = lerpf(float(mv["from"]), float(mv["to"]), 1.0 - (1.0 - k) * (1.0 - k))
			_strike(Rect2(d._fx + (-10.0 if d.facing > 0 else -50.0), d.floor_y - 60.0, 60.0, 56.0), true)
			if t >= 10:
				strike_rect = Rect2()
				d.visual.afterimage = false
				d.visual.set_tell(&"")
				_end_marks()
				if lunges >= int(F2Tunables.get_f(&"crawl_last_tries", 3.0)):
					_edge_open()  # it is spent: it reels anyway (never a fight that cannot finish)
					return
				mv = {"phase": &"recover"}
				t = 0
				_play(&"lunge_recover")
		&"recover":
			if t >= 46:
				d.last_gift_tell.emit(false)
				mv = {"phase": &"to_edge"}
				t = 0
		&"open":
			open_f -= 1
			if d.visual.anim == &"parried_reel" and d.visual.finished:
				d.visual.play(&"stagger_open")  # it hangs open at the edge, head down
			# he drives the blade in: hold attack beside it, or land enough blows
			var near: bool = absf(_hx() - d._fx) < 80.0
			if near and d.hero.input.held(&"attack_a"):
				drive_f += 1
			if (drive_f >= int(F2Tunables.get_f(&"crawl_drive_f", 40.0)) or drive_hits >= 6) and not struck:
				struck = true
				d.move_id = &""
				d._end_punish()
				d.edge_struck.emit()
				return
			if open_f <= 0 and not struck:
				d._end_punish()
				d.parry_open_on = false
				mv = {"phase": &"to_edge"}
				t = 0


func _edge_open() -> void:
	_end_marks()
	strike_rect = Rect2()
	d.visual.set_tell(&"")
	d.visual.afterimage = false
	d.last_gift_tell.emit(false)
	mv = {"phase": &"open"}
	t = 0
	open_f = 300
	drive_f = 0
	drive_hits = 0
	_play(&"parried_reel")
	d.parry_open_on = true
	d._begin_punish()
	d.hook(&"dsr_edge_open")
# R54 begin


## Run 54 lane B (BUGS_B B4; R54 BOSS FIXES; the lead's ruling: fix the MARK, never the glob). Ichor Spit aims each glob to land on its target in 40 + 4i ticks
## (`_spit` t == 40), then R21 INFERNAL multiplies every crimson shot's velocity on its first tick (DesireShot, x1.4) while its gravity stays 0.22: the arc goes
## higher and longer and lands ~1.7x as far from the mouth as aimed, past the glow drawn at t == 10. With the row ON the glow is drawn where the glob will
## REALLY land: the same launch numbers stepped with DesireShot's own integration (vel *= x on tick 1; each tick vel.y += g, pos += vel; it lands on the first
## tick at or below the floor line). Its speed, gravity, flight and puddle are exactly as played; OFF (or INFERNAL off): the target, as Run 53.
const R54_SPIT_G: float = 0.22  ## the glob's gravity in _spit (kept in step with it)


static func spit_mark_x(mouth: Vector2, target_x: float, i: int, floor_y: float) -> float:
	if not R54Scope.boss_fixes():
		return target_x
	var n: float = 40.0 + float(i) * 4.0
	var land_y: float = floor_y - 2.0
	var v: Vector2 = Vector2((target_x - mouth.x) / n, ((land_y - mouth.y) - 0.5 * R54_SPIT_G * n * n) / n) * DesireInfernal.speed_x(false)
	var p: Vector2 = mouth
	for _k: int in 600:
		v.y += R54_SPIT_G
		p += v
		if p.y >= land_y:
			return p.x
	return target_x

# R54 end
