class_name DesireTall
extends RefCounted
## Run 18 lane A: PHASE 1, the tall upright form in the Hall (GG after Run 17: "the original tall upright form. Slower, projectile and parry
## based ... more like a Terraria boss: it follows you, it floats, you're always moving and dodging, with projectiles that home in at times
## but not fully"). Contract: data/bosses/desire_moves.json > hall_r18; design: docs/design/DESIRE_FIGHT.md section 0.
## DesireFinale owns the body (health, hurtbox, visual, parries) and calls `tick` every tick while its state is &"tall".
##
## MOVEMENT. It floats: its middle 1.5-3 hero heights over the floor, 160-260 px from him, on a damped spring toward a spot beside him (never a
## linear slide; the node is pixel-snapped by DesireFinale._snap). Every 6-10 s it blinks (feathers) to his other side.
## ATTACKS (few poses, many patterns; each a pattern of DesireShot or a body blow; every danger shows >= 30 ticks before, in its shape):
##   volley  the Gilded Volley   p1_cast_b    3-5 slow feathers in a fan; the first or the last is gold (parry it back)
##   wisps   Covetous Wisps      p1_cast_c    3-4 eye-wisps orbit, chase 150 ticks under the caps, fly straight and pop; one hit cuts each
##   halo    the Halo Wheel      p1_cast_a    its halo rolls out along the floor (jump it), back on a high arc (stay low)
##   glass   Glass Rain          p1_cast_a    3-4 columns of falling light, staggered; a shard falls down each (a balcony shelters)
##   snatch  the Gilded Snatch   p1_lunge_*   a glide lunge along a thin line, gold; parried: p1_stagger and a free punish
##   rose    the Rose Dance      p1_cast_c    below 35%: a slow turning ring of 8 shards with two gaps, widening
## and at 0 health the Last Snatch (70-tick coil): parried, `window_break()` (lane B's transformation takes over through last_gift_parried).

const TAB: String = "FINALE"
const HERO_H: float = 46.0
## Run 19 A (brief: at least 8 a phase, at least 5 of them projectile patterns): 10 attacks from the same 11 poses, plus the Last Snatch
## (the Halo Burst is cut: 0 hits in 40+ starts over three measurements; its code stays)
## Run 20 B (brief R5: the Wisps 6% and the Candle Souls 7% are weak): replaced by the Halo Rings and the Gilded Rays (DesireSweep). Their
## code stays (`_wisps`, `_candles`) and the gallery no longer shows them.
const ATTACKS: Array[StringName] = [&"volley", &"snatch", &"lances", &"rings", &"mirror", &"halo", &"rays", &"glass", &"rose"]
## unlock by health share (a new type never arrives together with another: one at a time, in this order)
const UNLOCK: Dictionary = {&"volley": 1.01, &"snatch": 1.01, &"lances": 0.95, &"wisps": 0.88, &"rings": 0.88, &"mirror": 0.8, &"halo": 0.72, &"candles": 0.64, &"rays": 0.64, &"glass": 0.56, &"burst": 0.46, &"rose": 0.35}
const NAMES: Dictionary = {&"volley": "THE GILDED VOLLEY", &"snatch": "THE GILDED SNATCH", &"lances": "ETHEREAL LANCES", &"wisps": "COVETOUS WISPS",
	&"mirror": "THE MIRROR", &"halo": "THE HALO WHEEL", &"candles": "CANDLE SOULS", &"rings": "THE HALO RINGS", &"rays": "THE GILDED RAYS", &"glass": "GLASS RAIN", &"burst": "THE HALO BURST",
	&"rose": "THE ROSE DANCE", &"last_snatch": "THE LAST SNATCH"}
const SIGNATURE: Array[StringName] = [&"rose"]  ## starts on a downbeat (brief)
const WINDOWS_X: Array[float] = [176.0, 400.0, 624.0, 848.0]  ## lane C's Hall clerestory windows (world x)
const WINDOW_SILL_Y: float = 146.0
const WEIGHT: Dictionary = {&"volley": 2.5, &"snatch": 2.5, &"lances": 2.5, &"wisps": 2.0, &"rings": 2.5, &"mirror": 2.0, &"halo": 2.0, &"candles": 2.0, &"rays": 2.5, &"glass": 2.0, &"burst": 2.0, &"rose": 2.5}

var d: DesireFinale = null
var on_now: bool = false
var move: StringName = &""  ## the attack running (&"" while it floats between them)
var t: int = 0  ## ticks into the attack
var gap: int = 60  ## ticks to the next attack
var blink_in_f: int = 420  ## ticks to the next blink
var blink_t: int = -1  ## ticks into a blink (-1: none)
var stagger_left: int = 0
var last_snatch: bool = false
var last_snatches: int = 0
var history: Array[StringName] = []
var started_moves: Dictionary = {}  ## id -> times started (tests, bots)
var vel: Vector2 = Vector2.ZERO
var side: float = 1.0  ## which side of him it keeps
var dist: float = 210.0
var hover: float = 100.0  ## its feet over the floor while it floats
var mv: Dictionary = {}  ## the running attack's working values
var marks: Array[Node] = []
var _marked: Array[Hurtbox] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var gallery: Array[StringName] = []  ## Run 19 A: the attack gallery's queue (Esc > CHEATS > ATTACK GALLERY): picked in order, then again
var _pending: StringName = &""  ## a signature attack waiting for its downbeat (<= 2 s)
var _pending_f: int = 0


static func register_f2() -> void:
	F2Tunables.add_toggle(TAB, &"tall_form_r18", "TALL FORM (R18)", "Run 18: phase 1 is the tall upright form floating in the Hall (6 projectile and parry attacks). Off: Run 17's crawling Hall", true)
	F2Tunables.add_number(TAB, &"tall_dist_lo", "TALL: NEAREST (px)", "Run 18: the nearest it floats to you across", 120.0, 260.0, 10.0, 160.0)
	F2Tunables.add_number(TAB, &"tall_dist_hi", "TALL: FARTHEST (px)", "Run 18: the farthest it floats from you across", 160.0, 320.0, 10.0, 260.0)
	F2Tunables.add_number(TAB, &"tall_spring", "TALL: FOLLOW SPRING", "Run 18: how hard it is pulled toward its spot beside you (the lag)", 0.002, 0.03, 0.001, 0.008)
	F2Tunables.add_number(TAB, &"tall_damp", "TALL: FOLLOW DAMPING", "Run 18: how quickly its drift settles (1 = no overshoot)", 0.02, 0.3, 0.01, 0.12)
	F2Tunables.add_number(TAB, &"tall_blink_lo_s", "TALL: BLINK EVERY FROM (s)", "Run 18: the soonest it blinks to your other side", 3.0, 12.0, 0.5, 6.0)
	F2Tunables.add_number(TAB, &"tall_blink_hi_s", "TALL: BLINK EVERY TO (s)", "Run 18: the latest it blinks to your other side", 4.0, 16.0, 0.5, 10.0)
	F2Tunables.add_number(TAB, &"tall_breath_lo", "TALL: BREATH AT LOW HP (ticks)", "Run 19: the gap between attacks when it is nearly spent (Run 18: 50)", 20.0, 120.0, 5.0, 40.0)
	F2Tunables.add_number(TAB, &"tall_breath_hi", "TALL: BREATH AT FULL HP (ticks)", "Run 19: the gap between attacks at the start (Run 18: 90)", 30.0, 180.0, 5.0, 70.0)
	F2Tunables.add_number(TAB, &"tall_feather_px_t", "TALL: VOLLEY FEATHER SPEED", "Run 18: px a tick of the Gilded Volley's feathers (slow)", 1.0, 4.0, 0.1, 1.9)
	F2Tunables.add_number(TAB, &"tall_wisp_chase_f", "TALL: WISP CHASE (ticks)", "Run 18: how long the Covetous Wisps steer before they fly straight", 30.0, 240.0, 10.0, 150.0)
	F2Tunables.add_number(TAB, &"tall_glass_cols", "TALL: GLASS COLUMNS", "Run 18: the columns of Glass Rain", 2.0, 5.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"tall_snatch_px_t", "TALL: SNATCH SPEED", "Run 18: px a tick of the Gilded Snatch's glide", 6.0, 24.0, 1.0, 14.0)
	F2Tunables.add_number(TAB, &"tall_ranged_pct", "TALL: SHOTS %", "Run 18: your bolts and arrows on the tall form, on top of the Hall's own share (it asks for the parry and the blade)", 25.0, 100.0, 5.0, 75.0)
	F2Tunables.add_number(TAB, &"tall_hp", "TALL: HEALTH", "Run 20: the tall form's health in the Hall (Run 20's new patterns made 370 too hard: bot 1/9; Run 19: 370, Run 18: 240)", 120.0, 600.0, 10.0, 300.0)
	F2Tunables.add_number(TAB, &"r19_dart_px_t", "TALL: WISP / SOUL DART (px/tick)", "Run 19: when a Wisp's or a Candle Soul's chase ends it flashes 30 ticks, then darts straight at you this fast", 1.5, 5.0, 0.1, 3.0)
	F2Tunables.add_number(TAB, &"r19_lance_px_t", "TALL: LANCE SPEED", "Run 19: px a tick of the Ethereal Lances along their lines", 4.0, 12.0, 0.5, 6.0)
	F2Tunables.add_number(TAB, &"r19_soul_px_t", "TALL: CANDLE SOUL SPEED", "Run 19: px a tick of the Candle Souls (never over 0.7x his run)", 0.4, 1.75, 0.05, 1.25)
	F2Tunables.add_number(TAB, &"r20_ring_px_t", "TALL: HALO RINGS SPEED", "Run 20: px a tick the Halo Rings widen (Build 1 critic: slower ones stacked into a spiral)", 0.8, 3.0, 0.1, 2.2)
	F2Tunables.add_number(TAB, &"r20_ray_px_t", "TALL: GILDED RAYS SWEEP", "Run 20: px a tick the Gilded Rays' feet sweep the floor (his run is ~2.5)", 0.4, 2.0, 0.1, 1.1)
	F2Tunables.add_number(TAB, &"r21_ray_wedge", "TALL: GILDED RAYS WEDGE (px)", "Run 21 (they landed 62-73%, cap 40%): the safe wedge between the two rays at the floor, him in its middle. 160 = Run 20 (240 made the bot worse: 15/15 hits, 1/9 wins)", 120.0, 320.0, 10.0, 160.0)
	F2Tunables.add_number(TAB, &"tall_stagger_f", "TALL: PARRY STAGGER (ticks)", "Run 18: a parried Snatch hangs it open this long", 40.0, 180.0, 5.0, 90.0)


static func on() -> bool:
	return F2Tunables.get_b(&"tall_form_r18", true)


func _init(owner_d: DesireFinale) -> void:
	d = owner_d
	rng.seed = 18


func begin() -> void:
	on_now = true
	move = &""
	t = 0
	gap = 70
	blink_t = -1
	stagger_left = 0
	last_snatch = false
	last_snatches = 0
	vel = Vector2.ZERO
	rng.seed = d.rng.seed if d.rng != null else 18
	_reset_blink()
	side = signf(d.global_position.x - _hx()) if absf(d.global_position.x - _hx()) > 1.0 else 1.0
	dist = rng.randf_range(F2Tunables.get_f(&"tall_dist_lo", 160.0), F2Tunables.get_f(&"tall_dist_hi", 260.0))
	hover = rng.randf_range(HERO_H * 1.5, HERO_H * 2.5) - 40.0
	d.hurtbox.enabled = true
	d.visual.visible = true
	d.visible = true
	d.visual.play(&"p1_idle")
	# R63Z begin
	var hp: int = Chain.desire_hp(int(F2Tunables.get_f(&"tall_hp", 300.0)), &"tall")  # Run 24 B: x the chain's level multiplier; Z1: the stage name lets the last fight scale this form alone (data hp_pct_tall)
	# R63Z end
	if d.health.max_hp != hp:
		d.health.hp = clampi(roundi(float(d.health.hp) * float(hp) / float(maxi(1, d.health.max_hp))), 1, hp)
		d.health.max_hp = hp


func stop() -> void:
	on_now = false
	_end_marks()
	d.visual.set_tell(&"")
	if move != &"":
		_end_move()


func _hx() -> float:
	return d.hero.global_position.x if d.hero != null else d._fx


func _view_rect() -> Rect2:
	var cam: Camera2D = d.get_viewport().get_camera_2d() if d.get_viewport() != null else null
	if cam == null:
		return Rect2(d.bounds.x, d.floor_y - 360.0, d.bounds.y - d.bounds.x, 360.0)
	return Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


# ------------------------------------------------------------------ the tick
func tick() -> void:
	if d.hero == null:
		return
	_lift_off_him()
	if blink_t >= 0:
		_blink_tick()
		return
	if stagger_left > 0:
		_stagger_tick()
		return
	if move != &"":
		t += 1
		_attack_tick()
		return
	_float()
	_face_hero()
	if d.visual.anim != &"p1_idle" and d.visual.anim != &"p1_drift" or d.visual.finished:
		d.visual.play(&"p1_drift" if vel.length() > 1.5 else &"p1_idle")
	elif d.visual.anim == &"p1_idle" and vel.length() > 1.8:
		d.visual.play(&"p1_drift")
	elif d.visual.anim == &"p1_drift" and vel.length() < 0.8:
		d.visual.play(&"p1_idle")
	if not F2Tunables.get_b(&"desire_ai", true):
		return
	# Run 19 A (the B1 critic: "no attack before the entrance's name card"): while a cutscene plays or his control is held, it floats and
	# waits; after control returns it gives him a full breath (70 ticks) before the first attack
	if Beats.is_playing() or d.hero.input.is_locked():
		gap = maxi(gap, 70)
		blink_in_f = maxi(blink_in_f, 120)
		return
	blink_in_f -= 1
	if blink_in_f <= 0 and DesireShot.alive(d.get_tree()) <= 2:
		_begin_blink()
		return
	if gap > 0:
		gap -= 1
		return
	if DesireShot.alive(d.get_tree()) > 3:
		return  # the last pattern is still in the air: it waits (never two patterns stacked into a wall)
	if last_snatch:
		_start(&"last_snatch")
		return
	var id: StringName = _pending if _pending != &"" else _pick()
	if not gallery.is_empty() and _pending == &"":
		id = gallery.pop_front()
		gallery.append(id)
	# Run 19 A (brief: "the big signature attacks start on a downbeat"): it holds its float until the bar line, at most 2 s
	if id in SIGNATURE and _pending_f < 120:
		var db: int = DesireTall.downbeat_wait()
		if db > 0:
			_pending = id
			_pending_f += 1
			return
	_pending = &""
	_pending_f = 0
	_start(id)


## Run 19 A (the lead's drawn-silhouette check, overlap_01..05: he stood inside its robe hem as it drifted low over him): it floats, so it
## LIFTS off him: whenever its drawn body (at his height) comes within his drawn width + 6 px, it rises 3 px a tick (and keeps the new
## height) until no drawn pixel of it is at his height there. Not in the Snatch's glide (that path stops 52 px short of him by itself).
func _lift_off_him() -> void:
	if d.hero == null or (move in [&"snatch", &"last_snatch"] and t >= wind_ticks(move) and t < wind_ticks(move) + 12):
		return
	var sp: Vector2 = d.body_span()
	if sp.is_equal_approx(Vector2.ZERO):
		return
	var hx: float = _hx()
	var half: float = DesireFinale.HERO_DRAWN_HALF + 6.0
	if hx + half > sp.x and hx - half < sp.y:
		hover = minf(hover + 3.0, HERO_H * 3.2)
		d._fy -= 3.0
		vel.y = minf(vel.y, 0.0)
		lifts += 1


var lifts: int = 0  ## tests


## The damped spring toward its spot: beside him at `dist` on its `side`, its feet `hover` over the floor, bobbing. Pixel-snapped by _snap.
func _float(scale: float = 1.0) -> void:
	var hx: float = _hx()
	var target: Vector2 = Vector2(hx + side * dist, d.floor_y - hover + sin(float(d.frame_n) * 0.05) * 4.0)
	target.x = clampf(target.x, d.bounds.x + 30.0, d.bounds.y - 30.0)
	if absf(target.x - hx) < F2Tunables.get_f(&"tall_dist_lo", 160.0) * 0.8:  # a wall in the way: it takes his other side instead
		side = -side
		target.x = clampf(hx + side * dist, d.bounds.x + 30.0, d.bounds.y - 30.0)
	var view: Rect2 = _view_rect()
	target.y = clampf(target.y, view.position.y + 122.0, d.floor_y - 12.0)  # its whole body (110 px over its feet) stays in the view
	var k: float = F2Tunables.get_f(&"tall_spring", 0.008) * scale
	var c: float = F2Tunables.get_f(&"tall_damp", 0.12)
	vel += (target - Vector2(d._fx, d._fy)) * k
	vel *= (1.0 - c)
	vel = vel.limit_length(3.2)
	d._fx = clampf(d._fx + vel.x, d.bounds.x, d.bounds.y)
	d._fy += vel.y


func _face_hero() -> void:
	var dx: float = _hx() - d.global_position.x
	if absf(dx) > 6.0:
		d.facing = 1 if dx > 0.0 else -1
	d.visual.set_flipped(d.facing < 0)
	_sync_hurtbox()


func _sync_hurtbox() -> void:
	# its drawn body leans toward its front: the box follows (the old BODY_RECT was the crawler's)
	d.hurtbox.rect = Rect2(-16.0, -100.0, 50.0, 92.0) if d.facing > 0 else Rect2(-34.0, -100.0, 50.0, 92.0)


func _reset_blink() -> void:
	blink_in_f = int(rng.randf_range(F2Tunables.get_f(&"tall_blink_lo_s", 6.0), F2Tunables.get_f(&"tall_blink_hi_s", 10.0)) * 60.0)


# ------------------------------------------------------------------ the blink
func _begin_blink() -> void:
	blink_t = 0
	d.visual.play(&"p1_blink_out")
	_feathers(d.global_position + Vector2(0.0, -50.0))
	d.hook(&"dsr_blink_out")


func _blink_tick() -> void:
	blink_t += 1
	if blink_t == 16:
		d.visual.visible = false
		d.hurtbox.enabled = false
	if blink_t == 36:  # it reforms on his other side, at its float height, facing him
		side = -signf(d.global_position.x - _hx()) if absf(d.global_position.x - _hx()) > 1.0 else -side
		dist = rng.randf_range(F2Tunables.get_f(&"tall_dist_lo", 160.0), F2Tunables.get_f(&"tall_dist_hi", 260.0))
		hover = rng.randf_range(HERO_H * 1.5, HERO_H * 2.5) - 40.0
		d._fx = clampf(_hx() + side * dist, d.bounds.x + 30.0, d.bounds.y - 30.0)
		if absf(d._fx - _hx()) < 120.0:
			side = -side
			d._fx = clampf(_hx() + side * dist, d.bounds.x + 30.0, d.bounds.y - 30.0)
		d._fy = d.floor_y - hover
		vel = Vector2.ZERO
		d.visual.visible = true
		d.hurtbox.enabled = true
		_face_hero()
		d.visual.play(&"p1_blink_in")
		_feathers(Vector2(d._fx, d._fy - 50.0))
		d.hook(&"dsr_blink_in")
	if blink_t == 46:
		d.visual.play(&"p1_idle")  # Run 20 B (lane check: p1_blink_in's last drawing held 27 ticks): it settles into its float sooner
	if blink_t >= 50:
		blink_t = -1
		_reset_blink()
		gap = maxi(gap, 24)
		d.visual.play(&"p1_idle")


func _feathers(at: Vector2) -> void:
	# Run 19 A (gallery strip: the feather burst read as a pink disc with a dotted ring on its chest: GG, no ball shape on it, ever): a small
	# plain spark only; the afterimage carries the blink
	var fx: StringName = &"hit_spark"
	var s: AnimatedSprite2D = FxSpawner.spawn_in(d.get_tree(), fx, at.round(), d.facing, 0.0)
	if s != null:
		s.self_modulate = Color(1.15, 0.85, 0.95, 1.0)  # its own ivory and wine (not gold: gold is the parry)
		s.z_index = -1


# ------------------------------------------------------------------ picking
func _pick() -> StringName:
	var hp: float = d.hp_ratio()
	# Run 19 A (brief: "The Last Snatch is no longer a gate. It becomes Desire's final attack below 10% HP"): below 10% every other attack
	# can be the Last Snatch (a 70-tick coil, gold: parried, it hangs open longer than the Snatch). Its 0 HP ends the Hall at once
	if d.instant_end_here() and hp <= 0.1 and (history.is_empty() or history[-1] != &"last_snatch"):
		return &"last_snatch"
	var pool: Array[StringName] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for id: StringName in ATTACKS:
		if hp > float(UNLOCK[id]):
			continue
		if not history.is_empty() and history[-1] == id:
			continue  # never the same attack twice running (GG: "it repeats a lot")
		var w: float = float(WEIGHT[id])
		if not started_moves.has(id):
			w *= 3.0  # a newly unlocked attack comes soon, alone
		if history.size() >= 2 and history[-2] == id:
			w *= 0.4
		pool.append(id)
		weights.append(w)
		total += w
	if pool.is_empty():
		return &"volley"
	var r: float = rng.randf() * total
	for i: int in pool.size():
		r -= weights[i]
		if r <= 0.0:
			return pool[i]
	return pool[-1]


## Run 19 A: the conductor (lane C, `Music`). A release waits for the next beat, at most one beat: never shortens a tell. 0 with MUSIC SYNC off.
static func beat_wait() -> int:
	return clampi(Music.ticks_to_next_beat(1), 0, 40)


static func downbeat_wait() -> int:
	return clampi(Music.ticks_to_next_downbeat(), 0, 160)


## Holds the attack's clock on tick `at` until the next beat (<= 1 beat): every live mark of it lives on as long. True while it holds.
func _beat_hold(at: int) -> bool:
	if t != at:
		return false
	var key: String = "bw_%d" % at
	if not mv.has(key):
		mv[key] = DesireTall.beat_wait()
		mv["beat_waits"] = int(mv.get("beat_waits", 0)) + int(mv[key])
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
	_float(0.25)
	return true


func _start(id: StringName) -> void:
	move = id
	t = 0
	mv = {}
	_marked.clear()
	history.append(id)
	if history.size() > 8:
		history.pop_front()
	started_moves[id] = int(started_moves.get(id, 0)) + 1
	_face_hero()
	d.move_id = id
	d.attack_id = id
	d.hook(StringName("dsr_%s_windup" % id))
	if d.hero != null:
		d._log_tell(id)
	Events.boss_move_started.emit(d, id)
	if id != &"last_snatch":  # Run 21 D: R21 INFERNAL, a second pattern from its halo overlaps this one
		DesireInfernal.maybe_layer(d.get_tree(), d, d.hero, Vector2(0.0, -96.0), 1, DesireInfernal.roll(), &"feather")
	match id:
		&"volley":
			d.visual.play(&"p1_cast_b")
		&"wisps", &"rose":
			d.visual.play(&"p1_cast_c")
		&"halo", &"glass", &"lances", &"burst":
			d.visual.play(&"p1_cast_a")
		&"candles", &"rings":
			d.visual.play(&"p1_cast_c")
		&"rays":
			d.visual.play(&"p1_cast_a")
		&"mirror":
			d.visual.play(&"p1_cast_b")
		&"snatch", &"last_snatch":
			d.visual.play(&"p1_lunge_windup")
			if id == &"last_snatch":
				last_snatches += 1
				d.last_gift_tell.emit(true)


func _end_move() -> void:
	strike_rect = Rect2()
	d.visual.afterimage = false
	_end_marks()
	d.visual.set_tell(&"")
	d._end_punish()
	move = &""
	d.move_id = &""
	d.attack_id = &""
	t = 0
	var hp: float = d.hp_ratio()
	var lo: float = F2Tunables.get_f(&"tall_breath_lo", 40.0)
	var hi: float = F2Tunables.get_f(&"tall_breath_hi", 70.0)
	gap = DesireInfernal.gap(int(lerpf(lo, hi, clampf(hp, 0.0, 1.0))) + rng.randi_range(0, 20))  # Run 21 D: R21 INFERNAL, 40% shorter
	d.visual.play(&"p1_idle")


func _end_marks() -> void:
	for m: Node in marks:
		if is_instance_valid(m):
			m.queue_free()
	marks.clear()


func _mark(rs: Array[Rect2], frames: int, shape: StringName, dir: int = 1) -> DesireFinaleHazards.DangerMark:
	var m: DesireFinaleHazards.DangerMark = DesireFinaleHazards.DangerMark.spawn(d.get_tree(), rs, frames, shape, dir)
	marks.append(m)
	d.marks_shown.append({"move": move, "from": t, "active": t + frames, "rects": rs.duplicate(), "shape": shape})
	return m


func _hand() -> Vector2:
	var s: Vector2 = d.visual.socket(&"hand_r")
	return s if s != Vector2.ZERO else d.global_position + Vector2(float(d.facing) * 40.0, -60.0)


func _chest() -> Vector2:
	return d.global_position + Vector2(float(d.facing) * 8.0, -58.0)


## Open after the blow: it sags toward the floor (a lower body he can reach with the sword) and takes the punish share.
func _open(on: bool) -> void:
	if on:
		d._begin_punish()
	else:
		d._end_punish()


# ------------------------------------------------------------------ the attacks
func _attack_tick() -> void:
	match move:
		&"volley":
			_volley()
		&"wisps":
			_wisps()
		&"halo":
			_halo()
		&"glass":
			_glass()
		&"snatch", &"last_snatch":
			_snatch()
		&"rose":
			_rose()
		&"lances":
			_lances()
		&"burst":
			_burst()
		&"candles":
			_candles()
		&"rings":
			_rings()
		&"rays":
			_rays()
		&"mirror":
			_mirror()
		_:
			_end_move()


## Casting moves drift slowly on their spring (a quarter of the pull) so it never stands still; the recovery sags it 20 px lower.
func _cast_drift(recover_from: int) -> void:
	if t >= recover_from:
		# it sags low (open), but never down onto him: over his column it stops above his head (lane B's capture: its feet on him)
		var over_him: bool = absf(_hx() - d._fx) < 70.0
		var low: float = 58.0 if over_him else 18.0
		if hover > low:
			hover = maxf(hover - 1.0, low)
		elif over_him:
			hover = minf(hover + 2.0, low)  # he walked under it: it lifts off him
	_float(0.25)
	if t < recover_from - 10:
		_face_hero()


func _volley() -> void:
	if _beat_hold(40):
		return
	_cast_drift(50)
	if t == 1:
		mv["n"] = DesireInfernal.count(4 if d.hp_ratio() > 0.66 else (5 if d.hp_ratio() > 0.33 else 6))  # Run 19 balance: +1 (13% hit rate); Run 21 D: +50%
		mv["gold_first"] = rng.randf() < 0.5
	if t == 10:
		_mark([Rect2(_hand() - Vector2(2, 2), Vector2(4, 4))], 30, DesireFinaleHazards.DangerMark.FLARE)
	if t == 40:
		d.visual.play(&"p1_cast_b_release")
		var n: int = int(mv["n"])
		var lead: Vector2 = Vector2(d.hero.velocity.x / 60.0 * 28.0, 0.0)  # Run 19 balance (8%): the fan is aimed where he is running to
		var aim: float = (d.hero.global_position + lead + Vector2(0.0, -24.0) - _hand()).angle()
		var spd: float = F2Tunables.get_f(&"tall_feather_px_t", 1.9) * 1.25
		var spread: float = deg_to_rad(14.0)
		var salvo: int = DesireShot.new_salvo()
		for i: int in n:
			var a: float = aim + (float(i) - float(n - 1) * 0.5) * spread
			var is_gold: bool = (i == 0) if bool(mv["gold_first"]) else (i == n - 1)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, _hand(), Vector2.from_angle(a) * spd, &"feather", is_gold, 1)
			if s != null:
				s.life = 300
				s.half = Vector2(5.0, 4.0)
				s.salvo = salvo
		d.volley_shots += n
		d.hook(&"dsr_volley_hit")
	if t == 50:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= 80:
		_end_move()


func _wisps() -> void:
	if _beat_hold(8):
		return
	_cast_drift(54)
	if t == 2:  # a short flare at each spot a wisp will appear (they appear on 8 and circle it until they chase on 44)
		var n0: int = 4
		var rs: Array[Rect2] = []
		for i: int in n0:
			var a0: float = TAU * float(i) / float(n0)
			rs.append(Rect2(d.global_position + Vector2(0.0, -56.0) + Vector2(cos(a0), sin(a0)) * 26.0 - Vector2(2, 2), Vector2(4, 4)))
		_mark(rs, 12, DesireFinaleHazards.DangerMark.FLARE)
	if t == 8:
		var n: int = 4  # Run 19 balance: 4 always (7% hit rate)
		var spawned: Array[DesireShot] = []
		for i: int in n:
			var a: float = TAU * float(i) / float(n)
			var at: Vector2 = d.global_position + Vector2(0.0, -56.0) + Vector2(cos(a), sin(a)) * 26.0
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, at, Vector2.ZERO, &"wisp", false, 1)
			if s == null:
				continue
			s.cuttable = true
			s.orbit_f = 36 + i * 6  # they leave the circle one after another (36 ticks of orbit, the tell, then 6 apart)
			s.orbit_a = a
			s.orbit_r = 26.0
			s.speed = DesireShot.speed_cap_px_t(d.hero)
			s.homing_f = int(F2Tunables.get_f(&"tall_wisp_chase_f", 150.0))
			s.dart_speed = F2Tunables.get_f(&"r19_dart_px_t", 3.0)  # Run 19 balance (1% hit rate): the chase ends in a flash and a dart
			s.life = s.orbit_f + s.homing_f + 70
			s.half = Vector2(4.0, 4.0)
			spawned.append(s)
		mv["n"] = spawned.size()
	if t == 44:
		d.visual.play(&"p1_cast_c_release" if d.visual.has_anim(&"p1_cast_c_release") else &"p1_cast_recover")
	if t == 54:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= 84:
		_end_move()


## The halo leaves its head on 40, drops to the floor on his side and rolls OUT past him to the wall (a floor glow shows the roll from 10);
## at the wall it turns and comes BACK 64 px over the floor (a thin line shows the return 30 ticks before it turns). Jump it out, stay low back.
func _halo() -> void:
	if _beat_hold(40):
		return
	_cast_drift(50)
	var dir: float = signf(_hx() - d.global_position.x) if t <= 30 else float(mv.get("dir", 1.0))
	if t == 10:
		mv["dir"] = dir
		var x0: float = d.global_position.x
		var x1: float = d.bounds.x + 8.0 if dir < 0.0 else d.bounds.y - 8.0
		_mark([Rect2(minf(x0, x1), d.floor_y - 18.0, absf(x1 - x0), 18.0)], 60, DesireFinaleHazards.DangerMark.GLOW)
	if t == 40:
		d.visual.play(&"p1_cast_a_release")
		var at: Vector2 = d.visual.socket(&"halo")
		if at == Vector2.ZERO:
			at = d.global_position + Vector2(0.0, -96.0)
		var s: DesireShot = DesireShot.fire(d.get_tree(), d, at, Vector2(dir * 1.0, 2.6), &"halo", false, 1)
		if s != null:
			s.life = 900
			s.half = Vector2(7.0, 7.0)
			mv["shot"] = s
			mv["phase"] = &"drop"
	if t == 50:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t == 80:
		_open(false)
		d.visual.play(&"p1_idle")
	var sv: Variant = mv.get("shot", null)
	var s2: DesireShot = sv as DesireShot if is_instance_valid(sv) else null
	if s2 != null and is_instance_valid(s2) and s2.active:
		var ph: StringName = mv.get("phase", &"") as StringName
		if ph == &"drop" and s2.global_position.y >= d.floor_y - 8.0:
			s2._pos.y = d.floor_y - 8.0
			s2.vel = Vector2(float(mv["dir"]) * 2.6, 0.0)
			mv["phase"] = &"out"
		elif ph == &"out":
			var wall: float = d.bounds.x + 8.0 if float(mv["dir"]) < 0.0 else d.bounds.y - 8.0
			var left_f: float = absf(wall - s2._pos.x) / 2.6
			if left_f <= 30.0 and not mv.has("ret_mark"):
				mv["ret_mark"] = true
				var y: float = d.floor_y - 64.0
				_mark([Rect2(Vector2(wall, y), Vector2.ONE), Rect2(Vector2(d.global_position.x, y), Vector2.ONE)], int(left_f) + 40, DesireFinaleHazards.DangerMark.LINE, -int(mv["dir"]))
			if (float(mv["dir"]) > 0.0 and s2._pos.x >= wall) or (float(mv["dir"]) < 0.0 and s2._pos.x <= wall):
				mv["phase"] = &"rise"
				s2.vel = Vector2(0.0, -2.4)
		elif ph == &"rise" and s2._pos.y <= d.floor_y - 64.0:
			s2._pos.y = d.floor_y - 64.0
			s2.vel = Vector2(-float(mv["dir"]) * 2.4, 0.0)
			mv["phase"] = &"back"
		elif ph == &"back" and absf(s2._pos.x - d.global_position.x) < 12.0:
			s2.pop(true)
	if t >= 80 and (s2 == null or not is_instance_valid(s2) or not s2.active or t > 600):
		if s2 != null and is_instance_valid(s2):
			s2.pop(true)
		_end_move()


## The windows crack: 3-4 columns of falling light on and around him, staggered 16 ticks; 36 ticks after each column shows, a shard falls down
## it from the top of the view. A balcony (a one-way floor) over him stops the shard: it shelters. Columns are 64+ px apart (gaps >= 4 widths).
func _glass() -> void:
	_cast_drift(50)
	if t == 4:
		# lane C's four clerestory windows (art/arenas/chamber/s0/lights.json): the rain comes from them, the one nearest him first
		var n: int = int(F2Tunables.get_f(&"tall_glass_cols", 4.0))  # Run 19 balance: 4 always (6% hit rate)
		var hx: float = _hx()
		var wins: Array[float] = []
		for w: float in WINDOWS_X:
			wins.append(w)
		wins.sort_custom(func(a: float, b: float) -> bool: return absf(a - hx) < absf(b - hx))
		var xs: Array[float] = []
		for i: int in mini(n, wins.size()):
			xs.append(clampf(wins[i] + rng.randf_range(-10.0, 10.0), d.bounds.x + 12.0, d.bounds.y - 12.0))
		mv["xs"] = xs
		mv["dropped"] = 0
	var xs2: Array = mv.get("xs", []) as Array
	var top: float = maxf(_view_rect().position.y + 4.0, WINDOW_SILL_Y)
	for i: int in xs2.size():
		var x: float = float(xs2[i])
		if t == 4 + i * 16:
			# the pane leaves its window and falls on a slant to a spot on the floor near him, fixed now (a thin line from the window, a
			# glow where it lands); the spots are 64 px apart around him, so there is always a gap of 4+ widths. A balcony on the way shelters.
			var lead: float = (d.hero.velocity.x / 60.0) * 18.0 if d.hero != null else 0.0  # where he is going, a little (a runner is still caught)
			var hx2: float = _hx() + lead
			var offs: Array[float] = [0.0, -64.0, 64.0, -128.0, 128.0]
			var gx: float = clampf(hx2 + offs[i % offs.size()] + rng.randf_range(-6.0, 6.0), d.bounds.x + 12.0, d.bounds.y - 12.0)
			var from: Vector2 = Vector2(x, top)
			var land: Vector2 = _land_on_slant(from, Vector2(gx, d.floor_y))
			mv["land_%d" % i] = land
			var fly_f: int = int(from.distance_to(land) / 5.0)
			# a short flare at the window where the pane will appear, and a glow rising off the floor where it will land (B1 strips: a
			# window-to-floor line across the nave read as a laser)
			_mark([Rect2(from - Vector2(2, 2), Vector2(4, 4))], 36, DesireFinaleHazards.DangerMark.FLARE)
			_mark([Rect2(land.x - 9.0, land.y - 16.0, 18.0, 16.0)], 36 + fly_f + 2, DesireFinaleHazards.DangerMark.GLOW)
		if t == 40 + i * 16 and mv.has("land_%d" % i):
			var land2: Vector2 = mv["land_%d" % i] as Vector2
			var from2: Vector2 = Vector2(x, top)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, from2, (land2 - from2).normalized() * 5.0, &"shard", false, 1)
			if s != null:
				s.life = int(from2.distance_to(land2) / 5.0) + 1
				s.half = Vector2(4.0, 6.0)
				mv["dropped"] = int(mv["dropped"]) + 1
	if t == 40:
		d.visual.play(&"p1_cast_a_release")
	if t == 50:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= 40 + xs2.size() * 16 + 40:
		_end_move()


func _land_on_slant(from: Vector2, to: Vector2) -> Vector2:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from + (to - from).normalized() * 12.0, to, Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = d.get_world_2d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector2).round() if not hit.is_empty() else to


func _land_y(x: float, top: float) -> float:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, top), Vector2(x, d.floor_y + 4.0), Actor.L_WORLD | Actor.L_ONEWAY)
	var hit: Dictionary = d.get_world_2d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector2).y if not hit.is_empty() else d.floor_y


## The Gilded Snatch: it coils (gold claw from 14), its line from its claw to where he is, aimed until 34, then glides along it on 44-56.
func _snatch() -> void:
	var wind: int = wind_ticks(move)
	if t < wind:
		_float(0.2)
		if t < wind - 10:
			_face_hero()
	if t == 14:
		d.visual.set_tell(&"gold")
	if t >= 14 and t <= wind - 12:  # the line is fixed 12 ticks before the glide (F11: the lock is 8+ ticks before the blow)
		var from: Vector2 = _chest()
		var to: Vector2 = d.hero.global_position + Vector2(0.0, -22.0)
		var dv: Vector2 = to - from
		# the critics (Build 1): the glide went THROUGH him and ended inside him. It stops SHORT of where he stood (its claw reaches him from
		# there: the strike box leads its body), so it is never drawn on top of him
		var reach: float = clampf(dv.length() - 52.0, 40.0, 360.0)
		var end: Vector2 = from + dv.normalized() * reach
		end.y = minf(end.y, d.floor_y - 30.0)
		end.x = clampf(end.x, d.bounds.x + 20.0, d.bounds.y - 20.0)
		mv["from"] = from
		mv["to"] = end
		var claw: Vector2 = end + dv.normalized() * 60.0  # the mark shows where the CLAW reaches (the hitbox's path), not where the body stops
		var rs: Array[Rect2] = [Rect2(from, Vector2.ONE), Rect2(claw, Vector2.ONE)]
		if t == 14:
			_mark(rs, wind - 14 + 2, DesireFinaleHazards.DangerMark.LINE, 1)  # the line holds until the glide leaves (it meets him 3-6 ticks later)
		elif not marks.is_empty() and is_instance_valid(marks[-1]):
			(marks[-1] as DesireFinaleHazards.DangerMark).set_rects(rs)
	if t == wind:
		strike_touched = false
		d.visual.afterimage = true  # lane B's afterimage (DesireVisual) on the glide
		d.visual.play(&"p1_lunge")
		mv["start"] = Vector2(d._fx, d._fy)
		d.hook(&"dsr_snatch_hit")
	if t >= wind and t < wind + 12:
		var k: float = float(t - wind + 1) / 12.0
		var e: float = 1.0 - pow(1.0 - k, 2.0)  # fast out of the coil, braking at the end
		var travel: Vector2 = (mv["to"] as Vector2) - (mv["from"] as Vector2)
		var p: Vector2 = (mv["start"] as Vector2) + travel * e
		d._fx = clampf(p.x, d.bounds.x, d.bounds.y)
		d._fy = minf(p.y, d.floor_y - 6.0)
		_strike(Rect2(d.global_position + Vector2(-10.0 if d.facing > 0 else -70.0, -72.0), Vector2(80.0, 64.0)))  # its claw out in front (the drawing is ~100 px long)
	if t == wind + 12:
		strike_rect = Rect2()
		d.visual.afterimage = false
		d.visual.set_tell(&"")
		d.visual.play(&"p1_lunge_recover")
		hover = 24.0
		_open(true)
	if t > wind + 12:
		_float(0.3)
	if t >= wind + 12 + 36:
		if move == &"last_snatch":
			d.last_gift_tell.emit(false)
			if not d.instant_end_here() and last_snatches >= int(F2Tunables.get_f(&"finale_last_snatch_tries", 3.0)):
				window_break()  # never a fight that cannot finish (HALLFIX): after the tries it is spent anyway
				return
		_end_move()


func wind_ticks(id: StringName) -> int:
	return 70 if id == &"last_snatch" else 44


var strike_rect: Rect2 = Rect2()  ## the glide's live box this tick (the push-out never moves him off it before its hit or his parry)
var strike_touched: bool = false  ## the glide's box has met him (hit, parried or shrugged off in god mode): the push-out may act


func _strike(r: Rect2) -> void:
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
		info.kind = &"gold"
		info.parryable = true
		info.source_pos = d.global_position
		var o: Rect2 = r.intersection(hr)
		info.contact = (o.position + o.size * 0.5).round()
		info.knockback = Vector2(float(d.facing) * 180.0, -90.0)
		info.hitstop_f = BossRunner.hitstop_frames()
		if hb.receive(info) and stagger_left <= 0 and move != &"":
			BossRunner.hit_shake()


func _rose() -> void:
	if t == 1:
		hover = HERO_H * 3.0 - 30.0
		dist = 230.0
	if t == 44 and _chest().distance_to(d.hero.global_position + Vector2(0.0, -24.0)) < 150.0 and int(mv.get("wait", 0)) < 60:
		mv["wait"] = int(mv.get("wait", 0)) + 1  # he is under it: it holds the pose and drifts off before the rose forms (never on him)
		t -= 1
		_float(0.6)
		return
	_cast_drift(220)
	if t == 10:
		_mark([Rect2(_chest() - Vector2(36.0, 36.0), Vector2(72.0, 72.0))], 34, DesireFinaleHazards.DangerMark.RING)
	if t == 44:
		d.visual.play(&"p1_cast_c_hold" if d.visual.has_anim(&"p1_cast_c_hold") else &"p1_cast_c")
		var c: Vector2 = _chest()
		var gap_at: int = rng.randi_range(0, 9)
		var n: int = 0
		for i: int in 10:
			if i == gap_at or i == (gap_at + 1) % 10:
				continue  # Run 19 balance (0-8%): one double gap (8 shards; it had a second gap opposite)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, c, Vector2.ZERO, &"shard", false, 1)
			if s == null:
				continue
			s.centre = c
			s.orbit_a = TAU * float(i) / 10.0
			s.radius = 18.0
			s.spin = 0.011 * (1.0 if rng.randf() < 0.5 else -1.0) if n == 0 else 0.0
			s.speed = 1.05  # Run 19 balance (0%): widens faster
			s.life = 300
			s.half = Vector2(3.0, 4.0)
			n += 1
		# every shard turns the same way at the same rate
		var sp: float = 0.013 * (1.0 if rng.randf() < 0.5 else -1.0)
		for s2: Node in d.get_tree().get_nodes_in_group(DesireShot.GROUP):
			var ds: DesireShot = s2 as DesireShot
			if ds.look == &"shard" and ds.centre == c:
				ds.spin = sp
	if t == 200:
		d.visual.play(&"p1_cast_c_release" if d.visual.has_anim(&"p1_cast_c_release") else &"p1_cast_recover")
	if t == 210:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= 240:
		_end_move()


# ------------------------------------------------------------------ Run 19 A: the new patterns
## ETHEREAL LANCES (Empress of Light): thin lines flash across the room, one after another 14 ticks apart, the first through him, the
## others 72 px either side; 40 ticks (+ up to a beat) after each line shows, a lance flies along it, edge to edge, fast. Step off each line.
func _lances() -> void:
	_cast_drift(70)
	var n: int = 3 if d.hp_ratio() > 0.5 else 4
	if t == 6:
		var view: Rect2 = _view_rect()
		var hc: Vector2 = d.hero.global_position + Vector2(0.0, -20.0)
		var offs: Array[float] = [0.0, -88.0, 88.0, -176.0]
		var lines: Array = []
		for i: int in n:
			var from_left: bool = (i % 2 == 0) == (rng.randf() < 0.5)
			var ang: float = deg_to_rad(rng.randf_range(28.0, 58.0)) * (1.0 if rng.randf() < 0.5 else -1.0)  # Run 19 balance: steep (a step aside clears it; flat lines hit the mobile style 11 times in 4 runs)
			var dirv: Vector2 = Vector2(cos(ang) * (1.0 if from_left else -1.0), sin(ang))
			var through: Vector2 = Vector2(clampf(hc.x + offs[i], view.position.x + 24.0, view.end.x - 24.0), clampf(hc.y + rng.randf_range(-10.0, 10.0), view.position.y + 40.0, d.floor_y - 10.0))
			var a: Vector2 = _edge_point(through, -dirv, view)
			var b: Vector2 = _edge_point(through, dirv, view)
			lines.append([a, b])
		mv["lines"] = lines
		mv["fired"] = 0
	var ls: Array = mv.get("lines", []) as Array
	for i: int in ls.size():
		var show_t: int = 6 + i * 18
		var ln: Array = ls[i] as Array
		if t == show_t:
			var rel: int = 40 + DesireTall.beat_wait()
			mv["rel_%d" % i] = show_t + rel
			_mark([Rect2(ln[0] as Vector2, Vector2.ONE), Rect2(ln[1] as Vector2, Vector2.ONE)], rel + 2, DesireFinaleHazards.DangerMark.LINE, 1 if (ln[1] as Vector2).x >= (ln[0] as Vector2).x else -1)
		if mv.has("rel_%d" % i) and t == int(mv["rel_%d" % i]):
			if i == 0:
				d.visual.play(&"p1_cast_a_release")
			var a2: Vector2 = ln[0] as Vector2
			var b2: Vector2 = ln[1] as Vector2
			var spd: float = F2Tunables.get_f(&"r19_lance_px_t", 6.0)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, a2, (b2 - a2).normalized() * spd, &"lance", false, 1)
			if s != null:
				s.life = int(a2.distance_to(b2) / spd) + 2
				s.half = Vector2(4.0, 4.0)
				mv["fired"] = int(mv["fired"]) + 1
			d.hook(&"dsr_lance_fly")
	var last_rel: int = int(mv.get("rel_%d" % (ls.size() - 1), 9999)) if not ls.is_empty() else 9999
	if t == last_rel + 4:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= last_rel + 40:
		_end_move()


## Where a line from `p` along `dirv` leaves the view rect.
func _edge_point(p: Vector2, dirv: Vector2, view: Rect2) -> Vector2:
	var best: float = 2000.0
	if absf(dirv.x) > 0.001:
		for x: float in [view.position.x + 2.0, view.end.x - 2.0]:
			var k: float = (x - p.x) / dirv.x
			if k > 0.0:
				best = minf(best, k)
	if absf(dirv.y) > 0.001:
		for y: float in [view.position.y + 24.0, d.floor_y - 2.0]:
			var k2: float = (y - p.y) / dirv.y
			if k2 > 0.0:
				best = minf(best, k2)
	return (p + dirv * best).round()


## THE HALO BURST: its halo splits into 6 pieces that fan out turning like a pinwheel, slow, then fly straight back to it. The gaps
## between the spokes are wide out there; the way back is a straight line to its chest (do not stand between it and them).
func _burst() -> void:
	if _beat_hold(40):
		return
	_cast_drift(50)
	var at: Vector2 = d.visual.socket(&"halo")
	if at == Vector2.ZERO:
		at = d.global_position + Vector2(0.0, -96.0)
	if t == 8:
		_mark([Rect2(at - Vector2(14.0, 14.0), Vector2(28.0, 28.0))], 34, DesireFinaleHazards.DangerMark.RING)
	if t == 40:
		d.visual.play(&"p1_cast_a_release")
		var n: int = DesireInfernal.count(8)  # Run 19 balance: 8 (6 hit nobody); Run 21 D: 12
		var a0: float = rng.randf() * TAU
		var turn: float = 0.016 * (1.0 if rng.randf() < 0.5 else -1.0)
		for i: int in n:
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, at, Vector2.from_angle(a0 + TAU * float(i) / float(n)) * 2.6, &"spark", false, 1)
			if s == null:
				continue
			s.curve = turn
			s.drag = 0.985
			s.return_at = 70
			s.return_speed = 2.8
			s.life = 400
			s.half = Vector2(3.0, 3.0)
		d.hook(&"dsr_burst")
	if t == 50:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t == 104:
		# the pieces turn back: a flare on its chest says where they are going
		_mark([Rect2(_chest() - Vector2(2.0, 2.0), Vector2(4.0, 4.0))], 20, DesireFinaleHazards.DangerMark.FLARE)
	if t >= 200 or (t > 120 and _alive_look(&"spark") == 0):
		_end_move()


func _alive_look(lk: StringName) -> int:
	var n: int = 0
	for s: Node in d.get_tree().get_nodes_in_group(DesireShot.GROUP):
		var ds: DesireShot = s as DesireShot
		if ds.active and ds.look == lk:
			n += 1
	return n


## CANDLE SOULS: the flames leave the Hall's candelabra (lane C's, HallSet.CANDELABRA_X) and drift after him, slowly, under the homing
## caps (half his run speed at most), for 4 s; then they gutter out. Pale violet: one cut puts each out.
func _candles() -> void:
	if _beat_hold(36):
		return
	_cast_drift(46)
	if t == 4:
		var hx: float = _hx()
		var spots: Array[Vector2] = []
		var xs: Array[float] = []
		for cx: float in HallSet.CANDELABRA_X:
			xs.append(cx)
		xs.sort_custom(func(a: float, b: float) -> bool: return absf(a - hx) < absf(b - hx))
		for cx2: float in xs:
			if absf(cx2 - hx) >= 70.0 and absf(cx2 - hx) <= 520.0 and spots.size() < 3:
				spots.append(Vector2(cx2, d.floor_y - 50.0))
		while spots.size() < (3 if d.hp_ratio() > 0.5 else 4):
			var k: int = spots.size()
			spots.append(_hand() + Vector2(float(k) * 10.0 - 15.0, -6.0 - float(k % 2) * 8.0))  # the rest leave its hand
		mv["spots"] = spots
		var rs: Array[Rect2] = []
		for sp: Vector2 in spots:
			rs.append(Rect2(sp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)))
		_mark(rs, 34, DesireFinaleHazards.DangerMark.FLARE)
	if t == 36:
		d.visual.play(&"p1_cast_c_release" if d.visual.has_anim(&"p1_cast_c_release") else &"p1_cast_recover")
		var i: int = 0
		for sp2: Variant in (mv.get("spots", []) as Array):
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, sp2 as Vector2, Vector2(0.0, -0.6), &"soul", false, 1)
			if s == null:
				continue
			s.cuttable = true
			s.speed = minf(DesireShot.speed_cap_px_t(d.hero), F2Tunables.get_f(&"r19_soul_px_t", 1.25))
			s.homing_f = 150 - i * 12
			s.dart_speed = F2Tunables.get_f(&"r19_dart_px_t", 3.0)  # Run 19 balance (3% hit rate): then a flash and a dart
			s.life = 270
			s.half = Vector2(3.0, 4.0)
			i += 1
		d.hook(&"dsr_candles")
	if t == 46:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= 100:
		_end_move()


## THE MIRROR: it casts, and on tick 12 blinks away, leaving an image of itself in the cast; the image's hand flares, and on 50 (+ a beat)
## the image fires one fan of 5 feathers at him (the middle one gold: parry it back) and fades. It is already on his other side.
# ------------------------------------------------------------------ Run 20 B: the new patterns (DesireSweep)
## THE HALO RINGS: it rises and its halo throws three rings, one after another. Each ring first sits round its chest, thin and dim, its gap
## already open (40 ticks: the tell, in its own shape), then lights and widens at RINGS SPEED. The gap is cut where the ray from its chest
## through him meets him, set 64 px to one side, then the other: he walks into the gap, then back into the next. The gap is at least
## 2.6 hero widths where it reaches him.
const RING_GAP_SIDE_PX: float = 40.0  ## (balance b1: 21 hits in 18 starts at 64 px and 40 ticks: 128 px to cross between gaps) 40 px, 56 ticks
const RING_EVERY: int = 72  ## (b3: 33%) 64; (the Build 1 critic: 4 rings at once read as a spiral filling the screen) 72 and faster


## The gap is cut where its wedge crosses HIS FLOOR LINE `side` px beside him (a tangent offset pointed up or down when it was level with
## him: the wedge then met the floor far away), at least 2.6 hero widths wide there.
func _ring_gap(c: Vector2, side_sign: float) -> Vector2:  ## x: gap middle (rad), y: gap width (rad)
	var hp: Vector2 = d.hero.global_position + Vector2(0.0, -22.0)
	var at: Vector2 = Vector2(clampf(hp.x + side_sign * RING_GAP_SIDE_PX, d.bounds.x, d.bounds.y), hp.y)
	var r: float = maxf(60.0, c.distance_to(at))
	var w: float = maxf(DesireSweep.HERO_W * 3.2 / r, 0.3)  # (b3) 3.2 hero widths
	return Vector2((at - c).angle(), w)


func _rings() -> void:
	if t == 1:
		hover = HERO_H * 3.0 - 30.0
		dist = 220.0
		mv["side"] = 1.0 if rng.randf() < 0.5 else -1.0
	_cast_drift(150)
	var n: int = 2 if d.hp_ratio() > 0.66 else (3 if d.hp_ratio() > 0.33 else 4)  # (balance b2: 36%) it builds up
	var spd: float = F2Tunables.get_f(&"r20_ring_px_t", 2.2)
	for i: int in n:
		var at_t: int = 6 + i * RING_EVERY
		if t == at_t:
			var c: Vector2 = _chest()
			var g: Vector2 = _ring_gap(c, float(mv["side"]) * (1.0 if i % 2 == 0 else -1.0))
			var s: DesireSweep = DesireSweep.ring(d.get_tree(), d, c, 22.0, spd, g.x, g.y, 40, 1)
			if s != null:
				d.marks_shown.append({"move": move, "from": t, "active": t + 40, "rects": [Rect2(c - Vector2(22, 22), Vector2(44, 44))], "shape": &"ring"})
			if i == 0:
				d.visual.play(&"p1_cast_c_hold" if d.visual.has_anim(&"p1_cast_c_hold") else &"p1_cast_c")
			d.hook(&"dsr_rings_throw")
	var last: int = 6 + (n - 1) * RING_EVERY + 40
	if t == last:
		d.visual.play(&"p1_cast_c_release" if d.visual.has_anim(&"p1_cast_c_release") else &"p1_cast_recover")
	if t == last + 10:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= last + 40:
		_end_move()


## THE GILDED RAYS: its raised hand lets down three rays to the floor, 120 px apart, the middle one on him. Thin dim lines first (40 ticks,
## in their own shape: the rays themselves), then they light and sweep together across the floor at RAYS SWEEP (well under his run), turn
## once, and sweep back. Out: step into a wedge between two rays and walk with it (each wedge is 120 px at the floor: 5 hero widths).
func _rays() -> void:
	_cast_drift(176)
	if t == 6:
		var hx: float = _hx()
		var hand: Vector2 = _hand()
		var off: Vector2 = hand - d.global_position
		var dir: float = 1.0 if rng.randf() < 0.5 else -1.0
		mv["dir"] = dir
		var sp: float = F2Tunables.get_f(&"r20_ray_px_t", 1.1)
		var rays: Array = []
		# (balance b2: 6 hits in 10) above half health two rays 140 px apart with him in the wedge between them (the brief's "safe wedge":
		# walk with it); under half three, the middle one on him
		# (balance b3: 8 hits in 10, all on the tick they lit) always two rays, 160 px apart, him in the wedge between
		# Run 21 lead (leftover 1): the wedge is an F2 number (TALL: GILDED RAYS WEDGE); 240 was tried and made the bot worse (15/15), so 160 (Run 20) stays
		var half: float = F2Tunables.get_f(&"r21_ray_wedge", 160.0) * 0.5
		var offs: Array[float] = [-half, half]
		for o: float in offs:
			var fx: float = hx + o
			var s: DesireSweep = DesireSweep.seg(d.get_tree(), d, hand, Vector2(fx, d.floor_y), -1.0, -1.0, 40, 1)
			if s == null:
				continue
			s.follow_off = off
			s.vb = Vector2(dir * sp, 0.0)
			s.b_min_x = d.bounds.x - 60.0
			s.b_max_x = d.bounds.y + 60.0
			s.life = 40 + 128
			rays.append(s)
		mv["rays"] = rays
		d.marks_shown.append({"move": move, "from": t, "active": t + 40, "rects": [Rect2(hx - half - 40.0, d.floor_y - 8.0, half * 2.0 + 80.0, 8.0)], "shape": &"line"})
		d.hook(&"dsr_rays_cast")
	if t == 46:
		d.visual.play(&"p1_cast_a_release" if d.visual.has_anim(&"p1_cast_a_release") else &"p1_cast_a")
	if t == 46 + 64:
		for r: Variant in mv.get("rays", []) as Array:
			if is_instance_valid(r):
				(r as DesireSweep).vb = -(r as DesireSweep).vb  # it turns once and sweeps back
	if t == 176:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t >= 206:
		_end_move()


func _mirror() -> void:
	if _beat_hold(50):
		return
	if t < 12:
		_cast_drift(200)
	if t == 12:
		mv["mhand"] = _hand()
		var img: Sprite2D = Sprite2D.new()
		var b: Sprite2D = d.visual.body
		img.texture = b.texture
		img.region_enabled = b.region_enabled
		img.region_rect = b.region_rect
		img.offset = b.offset
		img.centered = b.centered
		img.flip_h = b.flip_h
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		img.self_modulate = Color(0.62, 0.5, 0.78, 1.0)  # a cold image of it (not violet-bright: violet shots are the cuttable ones)
		img.z_index = -1
		img.name = "MirrorImage"
		FxSpawner.fx_root(d.get_tree()).add_child(img)
		img.global_position = b.global_position
		marks.append(img)
		mv["img"] = img
		_mark([Rect2((mv["mhand"] as Vector2) - Vector2(2.0, 2.0), Vector2(4.0, 4.0))], 38, DesireFinaleHazards.DangerMark.FLARE)
		d.visual.play(&"p1_blink_out")
		_feathers(d.global_position + Vector2(0.0, -50.0))
		d.hook(&"dsr_blink_out")
	if t == 26:
		d.visual.visible = false
		d.hurtbox.enabled = false
	if t == 40:  # the real one forms on his other side from the image
		var img_x: float = (mv["mhand"] as Vector2).x
		side = signf(img_x - _hx()) * -1.0 if absf(img_x - _hx()) > 1.0 else -side
		dist = rng.randf_range(F2Tunables.get_f(&"tall_dist_lo", 160.0), F2Tunables.get_f(&"tall_dist_hi", 260.0))
		d._fx = clampf(_hx() + side * dist, d.bounds.x + 30.0, d.bounds.y - 30.0)
		if absf(d._fx - _hx()) < 120.0:
			side = -side
			d._fx = clampf(_hx() + side * dist, d.bounds.x + 30.0, d.bounds.y - 30.0)
		hover = rng.randf_range(HERO_H * 1.5, HERO_H * 2.5) - 40.0
		d._fy = d.floor_y - hover
		vel = Vector2.ZERO
		d.visual.visible = true
		d.hurtbox.enabled = true
		_face_hero()
		d.visual.play(&"p1_blink_in")
		_feathers(Vector2(d._fx, d._fy - 50.0))
	if t > 40:
		_float(0.3)
	if t == 48:
		d.visual.play(&"p1_cast_b_release" if d.visual.has_anim(&"p1_cast_b_release") else &"p1_cast_b")  # Run 20 B (lane check: p1_blink_in held 27 ticks): it throws with its own hand
	if t == 50:
		var from: Vector2 = mv["mhand"] as Vector2
		var aim: float = (d.hero.global_position + Vector2(0.0, -24.0) - from).angle()
		var salvo: int = DesireShot.new_salvo()
		for i: int in 5:  # Run 19 balance: 5 at 1.2x (7 at 1.35x hit 38%: the top killer of every style)
			var a: float = aim + (float(i) - 2.0) * deg_to_rad(13.0)
			var s: DesireShot = DesireShot.fire(d.get_tree(), d, from, Vector2.from_angle(a) * F2Tunables.get_f(&"tall_feather_px_t", 1.9) * 1.2, &"feather", i == 2, 1)
			if s != null:
				s.life = 300
				s.half = Vector2(5.0, 4.0)
				s.salvo = salvo
		d.hook(&"dsr_mirror_fire")
	if t == 56:
		d.visual.play(&"p1_cast_recover")
		_open(true)
	if t == 70:
		var iv: Variant = mv.get("img", null)
		if iv != null and is_instance_valid(iv):
			(iv as Node).queue_free()
	if t >= 90:
		_end_move()


# ------------------------------------------------------------------ parry, hurt, the end
## A parried Snatch: it is thrown back and hangs slack (p1_stagger), open for the punish share. The Last Snatch parried: the window breaks.
func on_parried(hit: HitInfo) -> void:
	if hit != null and hit.projectile != null:
		return  # a parried feather: it flies back on its own (DesireShot.on_parried)
	if move == &"last_snatch" and not d.instant_end_here():
		window_break()
		return
	if move == &"snatch" or move == &"last_snatch":
		var last: bool = move == &"last_snatch"
		_end_marks()
		d.visual.set_tell(&"")
		move = &""
		d.move_id = &""
		d.attack_id = &""
		stagger_left = int(F2Tunables.get_f(&"tall_stagger_f", 90.0) * (1.5 if last else 1.0))
		d.visual.play(&"p1_stagger")
		vel = Vector2(-float(d.facing) * 3.0, -1.0)
		hover = 18.0
		d.parry_opens += 1
		d.parry_open_on = true
		_open(true)
		d.hook(&"dsr_parried")


func _stagger_tick() -> void:
	stagger_left -= 1
	vel *= 0.86
	d._fx = clampf(d._fx + vel.x, d.bounds.x, d.bounds.y)
	d._fy = minf(d._fy + 0.6, d.floor_y - hover)
	if stagger_left <= 0:
		d.parry_open_on = false
		_open(false)
		gap = 30
		hover = rng.randf_range(HERO_H * 1.5, HERO_H * 2.5) - 40.0
		d.visual.play(&"p1_idle")


## Hit outside an attack: a flinch on its body (p1_hurt), never a word.
func on_hurt() -> void:
	if move == &"" and blink_t < 0 and stagger_left <= 0 and d.visual.anim in [&"p1_idle", &"p1_drift"]:
		d.visual.play(&"p1_hurt")


## Its health is gone: the Last Snatch, again until parried (or spent after LAST SNATCH TRIES).
func begin_last() -> void:
	last_snatch = true
	last_snatches = 0
	DesireShot.clear_all(d.get_tree())
	if move != &"":
		_end_move()
	stagger_left = 0
	gap = 40


## The rose window breaks: the hand-off to lane B's transformation (the room plays it on DesireFinale.last_gift_parried).
func window_break() -> void:
	if not last_snatch:
		return
	last_snatch = false
	_end_marks()
	d.visual.set_tell(&"")
	move = &""
	d.move_id = &""
	d.attack_id = &""
	DesireShot.clear_all(d.get_tree())
	d.last_gift_on = false
	d._stage_won()
	d.last_gift_tell.emit(false)
	Events.boss_stage_changed.emit(d, &"window_break", 0)
	d.last_gift_parried.emit()
