class_name FallFrame
extends Node
## Run 13 lane A, the fall system (docs/design/FINALE.md section 8). GG: "The fall phase must not drift away from the core gameplay. Grapple, parry and
## shooting stay in it." So this is a change of FRAME, not a mini-game: the same hero, the same inputs, the same moves, inside a fixed box the size of the
## screen. Only the debris, the sky, the wind and the rain scroll upward; Desire, every shot, every hitbox and the camera need no new maths.
##
## Hero.fall_frame is null outside a fall. Hero._apply_gravity, _air_drift, _try_air_jump, try_dash / _begin_dash / _tick_dash and take_hit each ask it first
## (a guarded line each: tests/r13a_no_frame_test.gd proves the hero without a frame is byte for byte the old hero). What changes in here:
##   Drift  left / right with weight (accel 12 ticks to 220 px/s).     Sink  gravity 260 px/s2, cap 110 px/s.     Dive  hold Down: cap 280 px/s.
##   Jump   on a foothold it is the normal jump; in the air it is the FLARE: cloth opens, brakes and rises (300 px/s, 2 flares; one back on a hit, a parry, a
##          foothold, a bounce or the updraft: the Enemy Step idea, chaining pays for itself).
##   Dash   any of 8 directions; down is a dive burst. Normal cost, normal refunds, normal i-frames.
##   Grapple  unchanged. This node keeps a hook on a moving ring or a moving piece of debris attached (the anchor rides, a hold rides with it).
##   Hit    a tumble of 24 ticks, then control, then a short safe time.
##   Edges  the sides are soft walls of wind. Below the box an updraft lifts him: no pit, no instant death. A foothold leaves through the top.
##   Fair   wings steer better (accel x1.3) but cannot hover or rise past a flare; float and glide sink slower, only to 60% of the cap; extra-jump gear gives
##          at most +1 flare; movement speed gear applies to drift at half value.
## Every number is an F2 row (tab FALL, section BOSSES). `allows(verb)` lets the opening teach one verb at a time.
##
## Run 16 lane E (GG: "focus more time on the falling movement so the gameplay is fun and polished, not gimmicky and unfair"; FINALE_WORLD.md section 7):
##   Rest line   he no longer sinks to the bottom edge and bobs on the updraft with everything arriving under his feet. He settles on a REST LINE
##               (42% down the box): above it he sinks as before and slows over the last 80 px; below it he floats level with the world and drifts
##               gently back up. Down still dives to the updraft, a flare still rises. So there is always more room BELOW him than above (rule E2).
##   Steering    full drift speed in 8 ticks (was 12), an opposite press kills his speed in 4 ticks, letting go stops him in 10 (was 18) (rule E6).
##   Catch       a foothold that rises to his feet takes him the tick it touches them: no bounce, no slide, no falling through a slow slab (rule E11).
##   Look-ahead  in a box taller or wider than the screen the view leads the fall: its top sits LEAD px above his feet (view_goal; rule E2).

signal verb_used(id: StringName)  ## flare, dash_air, dash_down, dive, tumble, updraft, refill: the bot and the opening listen

const TAB: String = "FALL"
const EDGE_PX: float = 14.0  ## his body centre never gets closer than this to the side of the box
const CEIL_PX: float = 92.0  ## his feet never get closer than this to the top: his head stays below the boss bar
const FLOOR_PX: float = 4.0  ## ... nor closer than this to the bottom
const SOFT_PX: float = 44.0  ## the wind wall starts this far inside the side of the box
const FLARE_CLIP_F: int = 16  ## ticks the flare drawing holds
const REFILL_CD_F: int = 20  ## a beam that hits every tick gives one flare, not a stream
const REST_SOFT_PX: float = 80.0  ## Run 16 E: the sink eases to nothing over this many px above the rest line (and the return rise over the same below it)
const RETURN_SOFT_PX: float = 24.0  ## the return rise eases out over this many px under the line
const REST_ROW: StringName = &"fall_rest_line"
const LEAD_ROW: StringName = &"fall_cam_lead"
const CATCH_ROW: StringName = &"fall_catch"

var hero: Hero = null
var box: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
var flares_left: int = 2
var infinite_life: bool = false  ## the opening: he cannot die
var off_verbs: Dictionary[StringName, bool] = {}  ## the opening: verbs not taught yet (attack, parry, grapple, dash, flare, skill)
var counts: Dictionary[StringName, int] = {}  ## every verb used, for the bot
var dash_vec: Vector2 = Vector2.ZERO  ## this dash's direction when it is not plain sideways
var ticks: int = 0

var _flare_until: int = -1
var _flare_rising: bool = false
var _safe_until: int = -1
var _safe_on: bool = false
var _in_updraft: bool = false
var _refill_ready: int = 0
var _diving: bool = false
var _body_last: Vector2 = Vector2.ZERO
var _body_seen: Node2D = null
var _old_leave: CharacterBody2D.PlatformOnLeave = CharacterBody2D.PLATFORM_ON_LEAVE_ADD_VELOCITY
var _wired: bool = false
var _hold_clip: StringName = &""
var _hold_until: int = -1
var caught: int = 0  ## Run 16 E: footholds that took him by the catch (tests, the numbers script)


## Shows `id` for `n` ticks whatever he does in the air (the clash, the sister's push).
func hold_clip(id: StringName, n: int) -> void:
	_hold_clip = id
	_hold_until = ticks + n


static func register_f2() -> void:
	if F2Tunables.has(&"fall_top_px_s"):
		return
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	F2Tunables.add_number(TAB, &"fall_top_px_s", "DRIFT TOP (px/s)", "how fast he drifts sideways while falling", 80.0, 360.0, 10.0, 220.0)
	F2Tunables.add_number(TAB, &"fall_accel_f", "DRIFT ACCEL (ticks)", "ticks to reach the drift top: more = more weight (Run 16: 8, was 12: steering answers sooner)", 1.0, 30.0, 1.0, 8.0)
	F2Tunables.add_number(TAB, &"fall_turn_f", "DRIFT TURN (ticks)", "Run 16: pressing the other way kills his sideways speed in this many ticks, then he speeds up the new way", 1.0, 20.0, 1.0, 4.0)
	F2Tunables.add_number(TAB, &"fall_stop_f", "DRIFT STOP (ticks)", "Run 16: letting go of left / right stops him in this many ticks (was 18)", 2.0, 30.0, 1.0, 10.0)
	F2Tunables.add_toggle(TAB, REST_ROW, "R16 REST LINE", "ON (Run 16): he settles part-way down the screen instead of sinking to the bottom edge, so what comes from below is seen early. Down still dives. OFF: he sinks until the updraft, as before", true)
	F2Tunables.add_number(TAB, &"fall_rest_pct", "REST LINE (% down)", "where he settles, as a share of the fall box's height from its top", 25.0, 80.0, 1.0, 42.0)
	F2Tunables.add_number(TAB, &"fall_return_px_s", "RETURN RISE (px/s)", "below the rest line he drifts back up at this speed once Down is let go (0 = he stays where the dive left him)", 0.0, 120.0, 5.0, 45.0)
	F2Tunables.add_toggle(TAB, CATCH_ROW, "R16 FOOTHOLD CATCH", "ON (Run 16): a foothold that rises to his feet takes him cleanly on the tick it touches them. OFF: the plain physics landing", true)
	F2Tunables.add_toggle(TAB, LEAD_ROW, "R16 FALL LOOK-AHEAD", "ON (Run 16): in a fall space bigger than the screen the view leads the fall, with more room below him. OFF: the view stays on the middle of the space", true)
	F2Tunables.add_number(TAB, &"fall_lead_px", "LOOK-AHEAD (px)", "the top of the view sits this far above his feet: 144 puts him a little above the middle with two thirds of the screen below his head", 100.0, 220.0, 4.0, 144.0)
	F2Tunables.add_number(TAB, &"fall_sink_g", "SINK GRAVITY (px/s2)", "how fast the sink builds", 60.0, 900.0, 20.0, 260.0)
	F2Tunables.add_number(TAB, &"fall_sink_cap", "SINK CAP (px/s)", "the slow sink inside the box", 20.0, 240.0, 10.0, 110.0)
	F2Tunables.add_number(TAB, &"fall_dive_cap", "DIVE CAP (px/s)", "hold Down: drops through the box", 120.0, 500.0, 10.0, 280.0)
	F2Tunables.add_number(TAB, &"fall_flare_px_s", "FLARE SPEED (px/s)", "Jump in the air: the rise it gives", 100.0, 500.0, 10.0, 300.0)
	F2Tunables.add_number(TAB, &"fall_flare_g", "FLARE GRAVITY (px/s2)", "how fast the flare's rise dies: lower = higher", 200.0, 2000.0, 50.0, 700.0)
	F2Tunables.add_number(TAB, &"fall_flares", "FLARES", "flares per fill (extra-jump gear gives +1, at most)", 0.0, 4.0, 1.0, 2.0)
	F2Tunables.add_number(TAB, &"fall_tumble_f", "TUMBLE (ticks)", "ticks out of control after a hit", 6.0, 60.0, 2.0, 24.0)
	F2Tunables.add_number(TAB, &"fall_safe_f", "SAFE TIME (ticks)", "ticks he cannot be hit after a tumble ends", 0.0, 90.0, 5.0, 24.0)
	F2Tunables.add_number(TAB, &"fall_updraft_h", "UPDRAFT HEIGHT (px)", "the updraft starts this far above the bottom of the box", 20.0, 160.0, 4.0, 64.0)
	F2Tunables.add_number(TAB, &"fall_updraft_a", "UPDRAFT PUSH (px/s2)", "how hard the updraft lifts him at the bottom", 200.0, 3000.0, 50.0, 1400.0)
	F2Tunables.add_number(TAB, &"fall_wind_a", "WIND WALL PUSH (px/s2)", "how hard the sides of the box blow him back", 100.0, 3000.0, 50.0, 1200.0)
	F2Tunables.add_number(TAB, &"fall_scroll_pct", "FALL SCROLL %", "Run 14: how fast the debris, cliff and clouds rush past, as a share of the data rate (1.6 px a tick, 20% slower than Run 13). His own steering is not changed", 50.0, 150.0, 5.0, 100.0)
	F2Tunables.add_number(TAB, &"fall_gap_pct", "DEBRIS GAP %", "Run 14: the space between two pieces of debris, as a share of the data (already 37.5% fewer pieces than Run 13). Higher = fewer footholds", 50.0, 250.0, 10.0, 100.0)
	for id: StringName in [&"fall_sink_g", &"fall_flare_g", &"fall_safe_f", &"fall_updraft_h", &"fall_updraft_a", &"fall_wind_a"]:
		F2Tunables.mark_advanced(id)


## Puts `h` into a fall inside `area` (a rect the size of the screen).
func attach(h: Hero, area: Rect2) -> void:
	register_f2()
	hero = h
	box = area
	hero.fall_frame = self
	_old_leave = hero.platform_on_leave
	hero.platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING  # a jump off a rising slab is a jump, not a jump + the slab's speed
	flares_left = flare_max()
	process_physics_priority = -20  # before the hero and the debris each tick
	if not _wired:
		_wired = true
		Events.hit_landed.connect(_on_hit_landed)
		Events.parried.connect(_on_parried)
		Events.hero_pogo.connect(_on_bounce)
		Events.hero_landed.connect(_on_landed)
	if hero.state in Hero.GROUND_STATES and not hero.is_on_floor():
		hero.set_state(&"air")


## Takes him out of the fall: the hero is the plain hero again.
func detach() -> void:
	if hero != null and is_instance_valid(hero):
		hero.fall_frame = null
		hero.platform_on_leave = _old_leave
		if _safe_on:
			hero.invulnerable = false
		if String(hero.move_state).begins_with("fall_"):
			hero._set_move_state(&"")
	_safe_on = false
	hero = null


func _exit_tree() -> void:
	detach()
	for pair: Array in [[Events.hit_landed, _on_hit_landed], [Events.parried, _on_parried], [Events.hero_pogo, _on_bounce], [Events.hero_landed, _on_landed]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable):
			(pair[0] as Signal).disconnect(pair[1] as Callable)
	_wired = false


func allows(verb: StringName) -> bool:
	return not off_verbs.has(verb)


func _note(id: StringName) -> void:
	counts[id] = int(counts.get(id, 0)) + 1
	verb_used.emit(id)


func count(id: StringName) -> int:
	return int(counts.get(id, 0))


# ------------------------------------------------------------------ the hooks (Hero calls these)
## Right after the hero samples his input: the opening hides the verbs it has not taught yet, as if the key was never pressed.
func on_sampled() -> void:
	if off_verbs.is_empty():
		return
	var inp: InputSampler = hero.input
	for pair: Array in [[&"attack", &"attack_a"], [&"attack", &"attack_b"], [&"parry", &"parry"], [&"grapple", &"grapple"], [&"skill", &"skill"], [&"dash", &"dash"]]:
		if off_verbs.has(pair[0] as StringName):
			inp.consume(pair[1] as StringName)
			inp._down[pair[1] as StringName] = false
	if off_verbs.has(&"dash"):
		inp.consume_dash()


## Instead of the air's gravity. A rise dies at the normal gravity (a flare's more slowly); once falling he sinks, or dives with Down held.
func apply_gravity() -> void:
	var inp: InputSampler = hero.input
	var v: float = hero.velocity.y
	hero.gliding = false
	var rest: bool = rest_on() and not hero.is_on_floor()
	var below: float = hero.global_position.y - rest_line_y()  # > 0: he is under the rest line
	var ret: float = F2Tunables.get_f(&"fall_return_px_s", 45.0)
	var returning: bool = rest and below > 0.0 and not _flare_rising and v < 0.0 and v >= -(ret + 1.0)  # the gentle rise back to the line is not a jump
	if v < 0.0 and not returning:
		var g: float = F2Tunables.get_f(&"fall_flare_g", 700.0) if _flare_rising else hero.tuning.gravity
		hero.velocity.y = minf(v + g * Actor.DT, 0.0001)
		return
	_flare_rising = false
	var cap: float = F2Tunables.get_f(&"fall_sink_cap", 110.0)
	var g2: float = F2Tunables.get_f(&"fall_sink_g", 260.0)
	var dive: bool = inp.down_held() and not hero.is_on_floor()
	if rest and not dive:
		# Run 16 E, the rest line: above it the sink eases out over REST_SOFT_PX; under it he floats level with the world and drifts back up
		var want: float
		if below <= 0.0:
			want = cap * clampf(-below / REST_SOFT_PX, 0.0, 1.0)
			if below < -1.0:
				want = maxf(want, 12.0)  # never a crawl: the last pixels arrive
		else:
			want = -ret * clampf(below / RETURN_SOFT_PX, 0.0, 1.0)
			if below > 1.0 and ret > 0.0:
				want = minf(want, -18.0)
			if inp.held(&"jump") and _slow_sink_gear():
				hero.gliding = true
		_diving = false
		hero.velocity.y = move_toward(v, want, (900.0 if v > want else g2) * Actor.DT)
		hero._peak_fall = maxf(hero._peak_fall, hero.velocity.y)
		return
	if dive:
		cap = F2Tunables.get_f(&"fall_dive_cap", 280.0)
		g2 = cap * 4.0
		if not _diving:
			_note(&"dive")
	_diving = dive
	if not dive and inp.held(&"jump") and _slow_sink_gear():
		cap *= 0.6
		hero.gliding = true
	if v > cap:
		hero.velocity.y = move_toward(v, cap, 900.0 * Actor.DT)
	else:
		hero.velocity.y = minf(v + g2 * Actor.DT, cap)
	hero._peak_fall = maxf(hero._peak_fall, hero.velocity.y)


func _slow_sink_gear() -> bool:
	return hero.wears_wings() or hero.relics.has(&"wings") or hero.can_float()


## Left / right with weight. `dir` is the stick's sign; the facing has been set already.
func drift(dir: int) -> void:
	if hero.grapple.keeping() and absf(hero.velocity.x) > drift_top():
		return  # letting go of the rope keeps all its speed for a moment, as everywhere
	var top: float = drift_top()
	var acc: float = top / maxf(F2Tunables.get_f(&"fall_accel_f", 8.0), 1.0) * (1.3 if hero.wears_wings() else 1.0)
	var friction: float = top / maxf(F2Tunables.get_f(&"fall_stop_f", 10.0), 1.0)
	var v: float = hero.velocity.x
	if dir == 0:
		hero.velocity.x = move_toward(v, 0.0, friction)
	elif absf(v) > top and signf(v) == float(dir):
		hero.velocity.x = move_toward(v, float(dir) * top, friction)
	else:
		var turning: bool = absf(v) > 1.0 and signf(v) != float(dir)
		var step: float = maxf(acc, top / maxf(F2Tunables.get_f(&"fall_turn_f", 4.0), 1.0)) if turning else acc  # Run 16 E: a turn is quicker than a start
		hero.velocity.x = move_toward(v, float(dir) * top * absf(hero.input.move_x), step)


func drift_top() -> float:
	var top: float = F2Tunables.get_f(&"fall_top_px_s", 220.0)
	var m: float = hero.combat.accessories.speed_mult() if hero.combat != null and hero.combat.accessories != null else 1.0
	return top * (1.0 + (m - 1.0) * 0.5)


func flare_max() -> int:
	var n: int = int(F2Tunables.get_f(&"fall_flares", 2.0))
	if Inventory.stat(&"air_jumps", 0.0) > 0.0:
		n += 1
	return mini(n, 3)


## Jump in the air. False = no flare to spend (the press stays buffered for a landing).
func try_flare() -> bool:
	if flares_left <= 0 or not allows(&"flare"):
		return false
	hero.input.consume(&"jump")
	flares_left -= 1
	hero._end_rise()
	hero._hang = false
	hero._jump_cut_done = true
	hero._hop_since = -1
	hero.fast_falling = false
	hero._peak_fall = 0.0
	hero.velocity.y = -F2Tunables.get_f(&"fall_flare_px_s", 300.0)
	_flare_rising = true
	_flare_until = ticks + FLARE_CLIP_F
	_note(&"flare")
	_fx(&"fall_flare", hero.facing)
	Events.hero_jumped.emit(hero.global_position, &"double")
	return true


## A dash began: up or down held = one of the 8 directions; plain left / right runs the normal dash with dash_vec zero.
func begin_dash(d: int, in_air: bool) -> void:
	var inp: InputSampler = hero.input
	var y: int = 0
	if inp.move_y < -0.5:
		y = -1
	elif inp.down_held() and in_air:
		y = 1
	_flare_rising = false
	if y == 0:
		dash_vec = Vector2.ZERO
		if in_air:
			_note(&"dash_air")
		return
	dash_vec = Vector2(float(inp.dir_x()), float(y)).normalized()
	_note(&"dash_down" if y > 0 else &"dash_up")
	if y > 0:
		_fx(&"fall_dive", d)


## The picks in data/fx_picks.json (rows 69, 70), once their sheets are baked.
func _fx(id: StringName, dir: int) -> void:
	if FxSpawner.has_fx(id):
		var s: AnimatedSprite2D = FxSpawner.spawn_in(hero.get_tree(), id, hero.global_position + Vector2(0.0, -24.0), dir, -90.0)
		if s != null:
			s.z_index = -1  # effects stay behind him


## One tick of an 8-way dash. False = this is a plain dash: the hero's own code runs it.
func drive_dash(f: int, n: int) -> bool:
	if dash_vec == Vector2.ZERO:
		return false
	var speed: float = hero._dash_speed_at(f, n)
	var step: Vector2 = (dash_vec * speed).round()
	if dash_vec.y > 0.0:
		step.y = maxf(step.y, F2Tunables.get_f(&"fall_dive_cap", 280.0) * Actor.DT)  # the burst ends at dive speed, not at a stop
	hero.velocity = step * 60.0
	if hero.is_on_floor() and dash_vec.y > 0.0:
		hero.velocity.y = 10.0
	return true


## take_hit put him in a stagger: it is a tumble here. Returns the stagger's length.
func on_hurt(_default_f: int) -> int:
	var f: int = int(F2Tunables.get_f(&"fall_tumble_f", 24.0))
	_safe_until = ticks + f + int(F2Tunables.get_f(&"fall_safe_f", 24.0))
	_safe_on = true
	hero.invulnerable = true
	_flare_rising = false
	_note(&"tumble")
	return f


func refill(why: StringName) -> void:
	if ticks < _refill_ready or flares_left >= flare_max():
		return
	_refill_ready = ticks + REFILL_CD_F
	flares_left += 1
	counts[StringName("refill_" + String(why))] = int(counts.get(StringName("refill_" + String(why)), 0)) + 1
	verb_used.emit(&"refill")


func _on_hit_landed(attacker: Node, victim: Node, _pos: Vector2, _dmg: int) -> void:
	if hero != null and attacker == hero and victim != hero:
		refill(&"hit")


func _on_parried(_victim: Node, _hit: HitInfo, _perfect: bool) -> void:
	if hero != null:
		refill(&"parry")


func _on_bounce(_pos: Vector2) -> void:
	if hero != null:
		refill(&"bounce")


func _on_landed(_pos: Vector2, _fall_speed: float) -> void:
	if hero != null:
		refill(&"foothold")


# ------------------------------------------------------------------ the frame's own tick (before the hero's)
func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	ticks += 1
	if infinite_life:
		hero.hp = hero.max_hp
	hero.last_safe_pos = box.get_center()
	if _safe_on and ticks >= _safe_until and hero.state != &"stagger":
		_safe_on = false
		hero.invulnerable = false
	_ride_the_hook()
	_edges()
	_catch()
	_clip()


# ------------------------------------------------------------------ Run 16 lane E: the rest line, the catch, the look-ahead
func rest_on() -> bool:
	return F2Tunables.get_b(REST_ROW, true)


## The world y he settles on when he does nothing.
func rest_line_y() -> float:
	return roundf(box.position.y + box.size.y * F2Tunables.get_f(&"fall_rest_pct", 42.0) / 100.0)


## Where the middle of the view should be now (the camera asks every tick). A box the size of the screen: its middle, as ever. A bigger box:
## x follows him with his usual lead `lead_x`, y keeps the top of the view LOOK-AHEAD px above his feet, so most of the screen is below him;
## both clamped to the box.
func view_goal(view: Vector2, lead_x: float = 0.0) -> Vector2:
	var mid: Vector2 = box.get_center()
	if hero == null or not F2Tunables.get_b(LEAD_ROW, true):
		return mid
	var half: Vector2 = view * 0.5
	var goal: Vector2 = mid
	if box.size.x > view.x:
		goal.x = clampf(hero.global_position.x + lead_x, box.position.x + half.x, box.end.x - half.x)
	if box.size.y > view.y:
		var top: float = hero.global_position.y - F2Tunables.get_f(&"fall_lead_px", 144.0)
		goal.y = clampf(top + half.y, box.position.y + half.y, box.end.y - half.y)
	return goal


## A foothold that has risen to his feet takes him (rule E11). Without this a slab only takes a hero who is moving down onto it: one at rest
## on the line, or drifting back up to it, was passed through or carried a few px low. The test is against the slab's BODY (where the physics
## has it now; its node is one scroll step ahead between a tick and its frame): when the body's top line is within CATCH_PX under his feet he
## is put on it with a small downward speed, so the hero's own move finds the floor this same tick and rides it from then on.
## Never while he really rises (a jump, a flare, the rope), dashes, or drops through on purpose.
const CATCH_PX: float = 3.0


func _catch() -> void:
	if not F2Tunables.get_b(CATCH_ROW, true) or hero.is_on_floor() or _flare_rising:
		return
	if hero.velocity.y < -(F2Tunables.get_f(&"fall_return_px_s", 45.0) + 1.0):
		return  # a real rise passes through; the slow drift back to the rest line does not
	if hero.state != &"air" and hero.state != &"attack":
		return
	if hero._drop_until >= 0 or (Hero.down_drops() and hero.input.down_held()):
		return
	var feet: Vector2 = hero.global_position
	for n: Node in hero.get_tree().get_nodes_in_group(&"fall_debris"):
		var p: FallDebris = n as FallDebris
		if p == null or p.gone or p.thrown_f > 0 or not p.is_inside_tree():
			continue
		var at: Vector2 = (PhysicsServer2D.body_get_state(p.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM) as Transform2D).origin
		if feet.x < at.x - Hero.HALF_W + 2.0 or feet.x > at.x + float(p.size.x) + Hero.HALF_W - 2.0:
			continue
		if feet.y >= at.y - CATCH_PX and feet.y <= at.y + 0.5:
			hero.global_position.y = at.y
			hero.velocity.y = maxf(hero.velocity.y, 60.0)
			caught += 1
			return


## A hook on something that moves: the anchor rides with it, and a hold rides with the anchor. A piece gone = the rope is lost.
func _ride_the_hook() -> void:
	var g: Grapple = hero.grapple
	if not g.attached():
		_body_seen = null
		return
	var rider: Node2D = g.anchor_node if g.anchor_kind == &"ring" else g.anchor_body
	if g.anchor_kind == &"ring" and (rider == null or not is_instance_valid(rider) or not rider.is_inside_tree() or not rider.visible):
		g.release(&"lost")
		hero.leave_grapple()
		_body_seen = null
		return
	if rider == null or not is_instance_valid(rider):
		_body_seen = null
		return
	var at: Vector2 = rider.global_position.round()
	if rider != _body_seen:
		_body_seen = rider
		_body_last = at
	var d: Vector2 = at - _body_last
	_body_last = at
	if g.anchor_kind == &"ring":
		g.anchor = at
		g.hook_pos = at
	if g.phase == Grapple.PHASE_HOLD and d != Vector2.ZERO:
		hero.global_position += d


func _edges() -> void:
	var p: Vector2 = hero.global_position
	var free: bool = hero.state != &"grapple" and hero.state != &"dash"
	var left: float = box.position.x + EDGE_PX
	var right: float = box.end.x - EDGE_PX
	if free:
		var wind: float = F2Tunables.get_f(&"fall_wind_a", 1200.0) * Actor.DT
		if p.x < left + SOFT_PX:
			hero.velocity.x += wind * (1.0 - (p.x - left) / SOFT_PX)
		elif p.x > right - SOFT_PX:
			hero.velocity.x -= wind * (1.0 - (right - p.x) / SOFT_PX)
	if p.x < left:
		p.x = left
		hero.velocity.x = maxf(hero.velocity.x, 0.0)
	elif p.x > right:
		p.x = right
		hero.velocity.x = minf(hero.velocity.x, 0.0)
	var h: float = F2Tunables.get_f(&"fall_updraft_h", 64.0)
	var start: float = box.end.y - h
	if free and p.y > start and not hero.is_on_floor():
		var k: float = clampf((p.y - start) / h, 0.0, 1.0)
		hero.velocity.y -= F2Tunables.get_f(&"fall_updraft_a", 1400.0) * k * Actor.DT
		if not _in_updraft:
			_in_updraft = true
			_note(&"updraft")
			refill(&"updraft")
	elif p.y < start - 32.0:
		_in_updraft = false
	if p.y > box.end.y - FLOOR_PX:
		p.y = box.end.y - FLOOR_PX
		hero.velocity.y = minf(hero.velocity.y, -120.0)
	var top: float = box.position.y + CEIL_PX
	if p.y < top:
		p.y = top
		hero.velocity.y = maxf(hero.velocity.y, 0.0)
	if p != hero.global_position:
		hero.global_position = p


## The clip the visual should draw (contract 6). `state` stays air / attack / grapple, so every move works from these.
func _clip() -> void:
	if ticks < _hold_until:
		if hero.move_state != _hold_clip:
			hero._set_move_state(_hold_clip)
		return
	if hero.move_state in [&"wall_slide", &"wall_cling", &"wall_jump", &"grapple_hang_wall", &"grapple_hang_ledge"]:
		return
	var want: StringName = &""
	if hero.state == &"stagger":
		want = &"fall_tumble"
	elif hero.state == &"grapple":
		want = &"fall_reel" if hero.grapple.phase == Grapple.PHASE_PULL else &""
	elif hero.state == &"air" or hero.state == &"dash":
		if hero.state == &"dash" and dash_vec.y > 0.0:
			want = &"fall_dive"
		elif hero.state == &"dash":
			want = &""
		elif ticks < _flare_until:
			want = &"fall_flare"
		elif _diving:
			want = &"fall_dive"
		elif absf(hero.velocity.x) > 40.0 and hero.input.dir_x() != 0:
			want = &"fall_drift"
		elif hero.velocity.y >= 0.0:
			want = &"fall_idle"
	if want != hero.move_state and (want != &"" or String(hero.move_state).begins_with("fall_")):
		hero._set_move_state(want)
