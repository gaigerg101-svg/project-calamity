class_name DesireCloister
extends RefCounted
## Run 16 lane A: the Cloister's moves (the finale's `ledge` phase) on the brain: what Desire's body does on each tick of the Stoop, the Scythe
## and its Return Cut, the Shedding Rain, the Clutch, the Shed and the Tempest (docs/design/DESIRE_FIGHT.md 3.2). WHEN is the contract's
## (data/bosses/desire_moves.json, resolved into `d.mv`); DesireFinale owns the state and calls `events` from its `_move_events`. These are
## its Cloister pages, kept out of its own file. A move's working values (its landing spot, its step) live in `d.mv` for the move's life.
## Like every blow of the contract, its travel runs one tick ahead of the hit ticks, so the hitbox is checked at every place it reaches.

const SEAM_PX: float = 26.0
const VIEW_TOP_PX: float = 104.0  ## its drawing stands about 96 px over its feet: its feet are never higher than this below the top of the view
const TEMPEST_MARK_F: int = 20  ## a Tempest line marks the deck this long before its feathers leave
const FEATHER_FALL_DEG: float = 45.0  ## the feather sheet has drawn angles to 45: a falling feather is drawn on that tilt (never rotated in the engine) and falls straight down (_drop)


## True when `base` is one of the Cloister's moves and its tick was handled.
static func events(d: DesireFinale, base: StringName, f: int) -> bool:
	match base:
		&"stoop":
			_stoop(d, f)
		&"scythe", &"scythe_back":
			_scythe(d, f, base)
		&"rain":
			_rain(d, f)
		&"clutch":
			_clutch(d, f)
		&"shed":
			_shed(d, f)
		&"tempest":
			_tempest(d, f)
		_:
			return false
	return true


## The critic, Build 3 (rule F8 in spirit): it is never out of the view during its own move. Its feet go no higher than VIEW_TOP_PX under the
## top of the camera's view, whatever height a move asks for.
static func _cap_y(d: DesireFinale, y: float) -> float:
	var cam: Camera2D = d.get_viewport().get_camera_2d() if d.get_viewport() != null else null
	if cam == null:
		return y
	return minf(maxf(y, cam.get_screen_center_position().y - 180.0 + VIEW_TOP_PX), d.floor_y)


## A crimson streak behind a falling feather (the critic, Build 3: a pale yellow feather alone is neither danger nor a parry tell). The feather
## itself stays gold: it can be parried.
class FallStreak:
	extends Node2D

	func _draw() -> void:
		draw_rect(Rect2(-1.0, -20.0, 2.0, 12.0), DesireFinale.DANGER)
		draw_rect(Rect2(0.0, -30.0, 1.0, 10.0), Color(0.55, 0.1, 0.24, 1.0))


static func _hz(d: DesireFinale) -> Dictionary:
	var a: Array = d.mv.get("hazards", []) as Array
	return (a[0] as Dictionary) if not a.is_empty() else {}


## The x nearest `x` that still has deck under it (the room tells it; a gap is never aimed at).
static func _deck_x(d: DesireFinale, x: float) -> float:
	var out: float = x
	if d.ledge_floor_x.is_valid():
		var near: float = float(d.ledge_floor_x.call(x))
		if absf(near - x) > SEAM_PX:  # the room answers 24 px inside a section: closer than that is a seam between two sections, not a gap
			out = near
	return clampf(out, d.bounds.x, d.bounds.y)


static func _has_deck(d: DesireFinale, x: float) -> bool:
	if not d.ledge_floor_x.is_valid():
		return true
	return absf(float(d.ledge_floor_x.call(x)) - x) <= SEAM_PX


## The Stoop: its wings snap shut, it shoots up to hang at the top of the frame beside him, tilted on its dive line. At the lock the landing spot
## is fixed: where he is GOING (his speed over the lead ticks), on deck that is still there, with a floor mark until it lands. It dives on the
## hit ticks and sticks in the deck: the long punish.
static func _stoop(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hero: Hero = d.hero
	var hit_on: int = int(mv["hit_on"])
	# The lock is always the same distance before the dive (26 ticks), fast variant included: he who reacts to the mark can still walk out of it.
	var lock: int = maxi(10, hit_on - int(mo.get("lock_before_hit", 26)))
	var hang_y: float = _cap_y(d, d.floor_y - float(mo.get("hang_px", 128)))
	if f == 1:
		d.air.close_wings()
		mv["side"] = 1.0 if (hero == null or d._fx >= hero.global_position.x) else -1.0
	if f == maxi(1, int(mv["hurtbox_off"])):
		d.hurtbox.enabled = false  # it is a streak going up: nothing reaches it until it dives
	if f < lock and hero != null:
		var fast: bool = f < 14
		d._fy = move_toward(d._fy, hang_y, 20.0 if fast else 4.0)
		var want: float = clampf(hero.global_position.x + float(mv["side"]) * float(mo.get("hang_side_px", 120)), d.bounds.x, d.bounds.y)
		d._fx = move_toward(d._fx, want, 12.0 if fast else 3.0)
		d._face_hero()
		d.runner.facing = d.facing
	if f == lock:
		var tx: float = d._fx
		if hero != null:
			var vx: float = clampf(d.brain.hero_vx, -6.0, 6.0)  # px a tick, from where it saw him last tick and this (a teleport is not a speed)
			var lead: float = clampf(vx * float(mo.get("lead_ticks", 20)), -float(mo.get("lead_max_px", 48)), float(mo.get("lead_max_px", 48)))
			tx = hero.global_position.x + lead
		tx = _deck_x(d, tx)
		mv["to"] = Vector2(tx, d.floor_y)
		d.facing = 1 if tx >= d._fx else -1
		d.runner.facing = d.facing
		d.visual.set_flipped(d.facing < 0)
		DesireFinaleHazards.FloorMark.spawn(d.get_tree(), Vector2(tx, d.floor_y), 16, hit_on - lock + 8)  # where it lands: on the floor only, its width
		d.cloister_marks += 1
	if f > lock and f < hit_on - 1 and mv.has("to"):
		# it slides in over the mark as it tips: the dive is steep (36 px of slant in its 128 px of height), so the floor beside the mark is safe on
		# both sides. (At 120 px of slant its body crossed 40 px of floor on its own side at his head height: the bot was hit there 13 times in 20.)
		d._fx = move_toward(d._fx, (mv["to"] as Vector2).x + float(mv["side"]) * float(mo.get("dive_side_px", 36)), 6.0)
	if f == hit_on - 1 and mv.has("to"):
		mv["step"] = ((mv["to"] as Vector2) - Vector2(d._fx, d._fy)) / 8.0
	if f >= hit_on - 1 and f < hit_on + 7 and mv.has("step"):
		d._fx += (mv["step"] as Vector2).x
		d._fy += (mv["step"] as Vector2).y
	if f == hit_on + 7 and mv.has("to"):
		d._fx = (mv["to"] as Vector2).x
		d._fy = d.floor_y
		d.air.open_wings()
	if f >= hit_on + 7:
		d._fy = d.floor_y  # stuck in the deck until it pulls free
	if f == int(mv["hurtbox_on"]):
		d.hurtbox.enabled = true


## The Scythe and its Return Cut: it drops to his height, side-on, 150-240 px away, one wing drawn back; at the lock its height and its line are
## fixed; it glides through him with the wing swept flat ahead. The Return Cut is the same cut back along the line.
static func _scythe(d: DesireFinale, f: int, base: StringName) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hero: Hero = d.hero
	var lock: int = int(mv["aim_lock"])
	var hit_on: int = int(mv["hit_on"])
	var hit_off: int = int(mv["hit_off"])
	if f < lock and hero != null:
		d._face_hero()
		d.runner.facing = d.facing
		var level: float = clampf(hero.global_position.y, d.floor_y - 170.0, d.floor_y)  # its feet level with his
		d._fy = move_toward(d._fy, level, 7.0)
		if base == &"scythe":
			var want: float = clampf(hero.global_position.x - float(d.facing) * 200.0, d.bounds.x, d.bounds.y)
			d._fx = move_toward(d._fx, want, 3.0)
	if f == lock:
		mv["step"] = float(d.facing) * float(mo.get("travel_px", 320)) / float(maxi(1, hit_off - hit_on))
	if f >= hit_on - 1 and f < hit_off - 1 and mv.has("step"):
		d._fx = clampf(d._fx + float(mv["step"]), d.bounds.x, d.bounds.y)


## The Shedding Rain: it rises with its wings joined overhead; at the lock five landing spots are fixed, 60 px apart, walking from its side of
## him to past him, each with a floor mark; on each wing beat a feather comes down on its spot. Gold: parry one back.
static func _rain(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hz: Dictionary = _hz(d)
	var hero: Hero = d.hero
	var lock: int = int(mv["aim_lock"])
	var hit_on: int = int(mv["hit_on"])
	var speed: float = float(hz.get("fall_px_t", 4.5))
	var up: float = d.floor_y - _cap_y(d, d.floor_y - (d._hover_px() + float(mo.get("rise_px", 30))))
	var fall_f: int = ceili(up / speed)
	if f < hit_on:
		d._fy = move_toward(d._fy, d.floor_y - up, 3.0)
		if hero != null:
			d._face_hero()
			d.runner.facing = d.facing
	var n: int = int(hz.get("count", 5))
	if f == lock and hero != null:
		var from_side: float = 1.0 if d._fx >= hero.global_position.x else -1.0
		var xs: Array[float] = []
		for i: int in n:
			xs.append(hero.global_position.x + from_side * (float(n - 1) * 0.5 - float(i)) * float(hz.get("spacing_px", 60)))
		mv["xs"] = xs
		mv["slant"] = -from_side  # they fall away from it, toward and past him
		d.fan_landed = false
		for i: int in n:
			if _has_deck(d, xs[i]):
				DesireFinaleHazards.FloorMark.spawn(d.get_tree(), Vector2(xs[i], d.floor_y), 8, (hit_on - lock) + 8 * i + fall_f)
				d.cloister_marks += 1
	var k: int = (f - hit_on) / 8 if f >= hit_on else -1
	if k >= 0 and k < n and (f - hit_on) % 8 == 0 and mv.has("xs"):
		var x: float = (mv["xs"] as Array[float])[k]
		if _has_deck(d, x):
			_drop(d, x, up, float(mv["slant"]), speed, fall_f)


## The Clutch: low, arms thrown wide, then a swoop along the deck to close them on him. Red: it cannot be parried. Caught, he is thrown toward the
## middle of the deck, never toward a gap. (The hold-and-lift of the design is not built: the catch is the blow and the throw.)
static func _clutch(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hero: Hero = d.hero
	var lock: int = int(mv["aim_lock"])
	var hit_on: int = int(mv["hit_on"])
	var hit_off: int = int(mv["hit_off"])
	if f < lock and hero != null:
		d._face_hero()
		d.runner.facing = d.facing
		d._fy = move_toward(d._fy, d.floor_y - 6.0, 6.0)
		var want: float = clampf(hero.global_position.x - float(d.facing) * 180.0, d.bounds.x, d.bounds.y)
		d._fx = move_toward(d._fx, want, 3.0)
	if f == lock:
		mv["step"] = float(d.facing) * float(mo.get("travel_px", 250)) / float(maxi(1, hit_off - hit_on))
	if f >= lock:
		d._fy = move_toward(d._fy, d.floor_y - 6.0, 6.0)
	if f >= hit_on - 1 and f < hit_off - 1 and mv.has("step"):
		d._fx = clampf(d._fx + float(mv["step"]), d.bounds.x, d.bounds.y)
	if d.runner.hits > 0 and not mv.has("thrown") and hero != null:
		mv["thrown"] = true
		var mid: float = (d.bounds.x + d.bounds.y) * 0.5
		var dir: float = 1.0 if mid >= hero.global_position.x else -1.0
		if not _has_deck(d, hero.global_position.x + dir * 120.0):
			dir = -dir
		hero.velocity = Vector2(dir * 260.0, -220.0)
		d.clutch_throws += 1


## The Shed: it curls into a shuddering ball, then bursts open: four quills stand in the deck round him, and stay. Marks first, on deck that is there.
static func _shed(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var hz: Dictionary = _hz(d)
	var hero: Hero = d.hero
	var lock: int = int(mv["aim_lock"])
	if f < lock and hero != null:
		d._face_hero()
		d.runner.facing = d.facing
	if f != lock or hero == null:
		return
	var r: Array = hz.get("rect", [-8, -40, 16, 40]) as Array
	var going: float = signf(d.brain.hero_vx) if absf(d.brain.hero_vx) > 0.5 else (1.0 if hero.global_position.x >= d._fx else -1.0)
	var placed: Array[float] = []
	for o: float in [-96.0, 0.0, 96.0, 192.0 * going]:
		var x: float = hero.global_position.x + o
		if not _has_deck(d, x) or x < d.bounds.x - 20.0 or x > d.bounds.y + 20.0:
			continue
		DesireBurst.spawn(d.get_tree(), Vector2(x, d.floor_y), d, int(d.runner.data.damage), int(mv["hit_on"]) - lock, int(hz.get("stand_ticks", 80)), float(r[2]) * 0.5, float(-int(r[1])))
		placed.append(x)
	d.shed_spots = placed


## The Tempest (the Cloister's set-piece, once at 50%, with the lightning): it climbs to the top middle of the frame at full span, a gale leans on
## him, and four lines of feathers sweep the deck, each with one gap two feathers wide that moves; then it drops to the deck, spent.
static func _tempest(d: DesireFinale, f: int) -> void:
	var mv: Dictionary = d.mv
	var mo: Dictionary = mv["motion"] as Dictionary
	var hz: Dictionary = _hz(d)
	var hero: Hero = d.hero
	var w: int = int(mv["windup"])
	var s: int = int(mv["strike"])
	var up: float = d.floor_y - _cap_y(d, d.floor_y - 150.0)
	var speed: float = 6.0
	var fall_f: int = ceili(up / speed)
	if mv.has("line") and f == int(mv["line_at"]):
		for x: float in (mv["line"] as Array[float]):
			_drop(d, x, up, float(mv["line_slant"]), speed, fall_f)
		mv.erase("line")
	if f < w + s:
		d._fy = move_toward(d._fy, d.floor_y - up, 6.0)
		if hero != null:
			var cam: Camera2D = d.get_viewport().get_camera_2d() if d.get_viewport() != null else null
			var mid: float = cam.get_screen_center_position().x if cam != null else hero.global_position.x
			d._fx = move_toward(d._fx, clampf(mid, d.bounds.x, d.bounds.y), 5.0)
			d._face_hero()
			d.runner.facing = d.facing
	else:
		d._fy = move_toward(d._fy, d.floor_y, 8.0)  # spent: it drops to the deck and kneels
	var g: Dictionary = mo.get("gale", {}) as Dictionary
	if f == int(g.get("from", 30)):
		d.gale_dir = 1 if d.rng.randf() < 0.5 else -1
		var blow: int = int(g.get("to", 236)) - int(g.get("from", 30))
		d.gale.emit(d.gale_dir, blow)
		d.gale_left = blow
	var lines: int = int(hz.get("lines", 4))
	var per: int = int(hz.get("per_line", 9))
	var gap_px: float = float(hz.get("spacing_px", 56))
	var first: int = w + 20
	var k: int = (f - first) / 44 if f >= first else -1
	if k < 0 or k >= lines or (f - first) % 44 != 0 or hero == null:
		return
	if k == 0:
		d.fan_landed = false
	var cx: float = hero.global_position.x
	var ok: Array[int] = []
	for i: int in per - 1:
		var gx: float = cx + (float(i) - float(per - 1) * 0.5 + 0.5) * gap_px
		if absf(gx - cx) <= 150.0 and i != int(mv.get("last_gap", -1)) and _has_deck(d, gx):
			ok.append(i)
	var gap_i: int = ok[d.rng.randi() % ok.size()] if not ok.is_empty() else (per / 2)
	mv["last_gap"] = gap_i
	var slant: float = 1.0 if k % 2 == 0 else -1.0
	var line: Array[float] = []
	for i: int in per:
		if i == gap_i or i == gap_i + 1:
			continue
		var x: float = cx + (float(i) - float(per - 1) * 0.5) * gap_px
		if not _has_deck(d, x):
			continue
		DesireFinaleHazards.FloorMark.spawn(d.get_tree(), Vector2(x, d.floor_y), 8, TEMPEST_MARK_F + fall_f + 2)
		line.append(x)
	mv["line"] = line  # the marks first; the feathers leave TEMPEST_MARK_F ticks later and take fall_f to land
	mv["line_at"] = f + TEMPEST_MARK_F
	mv["line_slant"] = slant
	d.tempest_lines += 1


## A feather that falls STRAIGHT DOWN onto its mark, drawn tilted (the sheet's 45 degree row; `tilt` is which way it leans). Build 3: on a 45
## degree slant it crossed 50 px of floor below his head on its way to the mark, so standing between two marks was a hit (the bot: 85% of Rains).
static func _drop(d: DesireFinale, x: float, up: float, tilt: float, speed: float, fall_f: int) -> void:
	var fe: DesireHazards.Feather = DesireHazards.Feather.spawn(d.get_tree(), Vector2(x, d.floor_y - up), 1 if tilt > 0.0 else -1, FEATHER_FALL_DEG, speed, fall_f + 6, int(d.runner.data.damage), d)
	fe.vel = Vector2(0.0, speed)
	var streak: FallStreak = FallStreak.new()
	streak.z_index = -1
	fe.add_child(streak)
	d.rain_feathers += 1
