class_name PixelCamera
extends Camera2D
## Platformer camera at zoom (1, 1) that only ever sits on whole pixels (night doc 6.4).
## The camera position is an INTEGER that steps toward its goal by whole pixels per frame, so at a
## constant hero speed it moves a constant whole number of pixels per frame (no 1-0-1-0 or 3-4-3-4
## judder). Look-ahead leads in the facing direction (more during a dash), a vertical dead zone keeps
## ordinary jumps from bobbing the screen, and the view clamps to the room.
## Screen shake is whole pixels only and obeys `shake_enabled`.
##
## The smooth sub-pixel wrapper (render 2 px larger, shift the remainder at upscale time) was cut tonight
## and is logged in docs/night01/b2_move.md; this camera stays on plain whole pixels everywhere.

static var shake_enabled: bool = true

@export var target_path: NodePath
@export var look_ahead_px: int = 48  ## lead in the facing direction
@export var dash_lead_px: int = 32  ## extra lead while dashing
@export var look_step_px: int = 2  ## the lead itself eases in by whole pixels per frame
@export var dash_look_step_px: int = 4
@export var follow_x: float = 0.14  ## fraction of the remaining x distance closed per frame (then rounded)
@export var follow_y: float = 0.12
@export var follow_y_fast: float = 0.25  ## when falling fast
@export var max_step_x: int = 18
@export var max_step_y: int = 12
@export var dead_up_px: int = 64  ## in the air, y ignores the hero until it is this far above the anchor
@export var dead_down_px: int = 40  ## ... and this far below it (so falls show the ground early)
@export var settle_px: float = 1.5  ## inside this distance the camera does not move at all (no jitter at rest)
@export var room_rect: Rect2 = Rect2(0, 0, 640, 360)
## Run 13 lane C, camera for faster movement. Each has an F2 CAMERA row; OFF is the Run 12 camera.
@export var sprint_lead_px: int = 44  ## extra lead at full sprint (R13 SPRINT LEAD)
@export var tall_up_px: int = 120  ## on walls and wings the window is this tall above the anchor (R13 TALL WINDOW) ...
@export var tall_down_px: int = 72  ## ... and this far below it
@export var follow_y_tall: float = 0.06  ## slow alignment while climbing or flying
@export var max_step_y_tall: int = 6

var look_px: int = 0  ## current lead, signed (read by tests)
## Night 02 boss framing (fixed 02:30, main's request): with a focus set the camera aims at a point between the hero and the boss (the
## boss counts `focus_weight`, F2 BOSS FRAMING: 0.6 hero / 0.4 boss), then is clamped so that BOTH stay on screen: the hero at least
## `focus_margin_px` from an edge, the boss's body at least `boss_margin_px` from an edge. When the two are further apart than a
## screen allows, the hero wins (the boss shows as much as fits). Vertically the floor holds its screen height: the camera only
## moves when the hero is more than `boss_up_px` above the arena floor (a third of the screen) or `dead_down_px` below it.
## Whole pixels like everything else here; no focus = the old camera.
const BOSS_TAB: String = "CAMERA"
var focus: Node2D = null
var focus_weight: float = 0.4
var focus_margin_px: int = 56
var boss_margin_px: int = 64
var boss_up_px: int = 120

var _boss_base_y: float = 0.0
## Run 16 lane C (the arenas are taller and wider than the screen): with `frame_boss_y` the boss focus also frames the two of them VERTICALLY: the view
## keeps the boss's whole body inside it (`boss_body_margin_px` clear of the top and bottom) as long as the hero's body fits too; when they are further
## apart than a screen is tall, the hero wins. `tell_hold(n)`: for n ticks (a move's tell) the frame tightens: the boss counts at least half and its
## whole body stays `tell_margin_px` inside the sides, so a tell that began in the frame stays in it.
var frame_boss_y: bool = false
var base_band: Vector2 = Vector2.ZERO  ## Run 46 R (one hook, the frozen shaft): non-zero = the floor hold follows him: its base stays within [his chest - x, his chest + y] (a tall arena: he climbs, the view climbs)
var base_hard_px: int = 0  ## Run 46 R, with base_band: > 0 = the view's middle never trails his chest by more than this (a grapple pull outran the eased follow and left him at the top edge)
var boss_body_margin_px: int = 12
var hero_body_margin_px: int = 48  ## the HUD and the boss bar sit in the top 40 px
var tell_margin_px: int = 84  ## with the hero's 56: both fit up to 500 px apart (lane A's rule F8: a tell starts within 500 px of him)
var tell_f: int = 0  ## ticks left of the tell frame (tests)
## Run 16 C: the Hall's framing has its OWN saved row. The old row (BOSS FRAMING) was registered at 0.0 by the screen-sized Chamber and at 0.3 by
## the Ledge, so a saved file can hold 0.0 against a recorded default of 0.3, which reads as GG's own choice and would hide the Hall's 0.4 for
## ever. A new row cannot be hidden by an old saved value (the rule since Run 08; test: tests/r8_settings_migration_test.gd).
const HALL_ROW: StringName = &"r16c_hall_framing"
const HALL_WEIGHT: float = 0.4
var focus_row: StringName = &"camera_boss_weight"  ## the F2 row the framing weight is read from
var fall_lead_px: float = 60.0 ## in a fall box bigger than the screen the view's middle sits this far below his feet (his y minus 120 is the view's top)

var _x: int = 0
var _y: int = 0
var _anchor_y: float = 0.0
var _shake_px: int = 0
var _shake_f: int = 0
var _shake_total: int = 0  ## Run 11: the frames the current shake started with (its fall-off)
var shake_log: Array[Vector2i] = []  ## Run 11: (amplitude px, frames left) per shaking tick, the last 120 (tests, probes)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lead_dir: int = 0  ## Run 10 B1: the way the lead points (the last way he moved)
const LEAD_MIN_PX_S: float = 90.0
const SPRINT_ROW: StringName = &"r13c_sprint_lead"
const TALL_ROW: StringName = &"r13c_tall_window"
const FALL_ROW: StringName = &"r13c_fall_frame"
const SHAKE_ROW: StringName = &"r13c_shake_rules"
const SHAKE_MIN_PX: int = 2
const SHAKE_MAX_PX: int = 6
const SHAKE_GAP_F: int = 12
const TALL_MOVE_STATES: Array[StringName] = [&"wall_slide", &"wall_cling", &"wall_jump", &"float"]
var shake_refused: int = 0  ## requests the rules turned away (tests)
var _shake_last_t: int = -100000
var _shake_last_px: int = 0
## Run 13 lane C: a beat holds the view (game/beats/beats.gd). The follow carries on underneath, so the end of a beat lands where the camera would have been.
var _beat_on: bool = false
var _beat_pos: Vector2i = Vector2i.ZERO
var _beat_from: Vector2i = Vector2i.ZERO
var _beat_to: Vector2i = Vector2i.ZERO
var _beat_home: bool = false  ## panning back to the follow point, wherever it has got to
var _beat_n: int = 0
var _beat_i: int = 0
var _beat_free: bool = false
var beat_ease: StringName = &"inout"  ## Run 14 B: inout (smoothstep) | in (speeds up, like a fall) | out | linear; set by Beats before a pan
var _saved_limit_top: int = 0
var _saved_limit_bottom: int = 0


static func lead_by_move() -> bool:
	return true


func _ready() -> void:
	F2Tunables.add_toggle("CAMERA", AIM_ROW, "R14 AIM LOOK-AHEAD", "ON: while a charge is held (bow, beam) the view leans up to 28 px toward where he aims, 1 px a tick. OFF (default, Run 14: not proven against every tape yet): no lean", false)
	# R48 begin: F2 CAMERA > R48 SETTLE, at the camera's setup too (startup registers it in Loadout; one definition in F2Tunables)
	F2Tunables.register_r48_camera()
	# R48 end
	zoom = Vector2.ONE
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	process_physics_priority = 100
	_rng.seed = 7
	Events.camera_shake.connect(shake_request)
	Events.hero_landed.connect(_on_hero_landed)
	# R53 begin
	Events.hero_hurt.connect(_r53_on_hurt)  # Run 53 lane F (F-06): a hurt shakes the view where R53 FLOW acts
	# R53 end
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)
	reset()


## Frame a boss: lean toward it (0 = the hero only, 1 = the boss only); the hero stays on screen. Pass null to stop.
func set_boss_focus(n: Node2D, weight: float = 0.4, weight_row: StringName = &"camera_boss_weight") -> void:
	focus = n
	focus_weight = weight
	focus_row = weight_row
	_boss_base_y = _anchor_y
	if n != null:
		if weight_row == HALL_ROW:
			PixelCamera.register_hall_row()
		else:
			F2Tunables.add_number(BOSS_TAB, &"camera_boss_weight", "BOSS FRAMING", "how much the boss pulls the camera (0 = only the hero, 0.4 = 60/40, 0.8 = nearly the boss)", 0.0, 0.8, 0.05, weight)
		F2Tunables.add_number(BOSS_TAB, &"camera_boss_margin", "BOSS EDGE MARGIN", "the boss's middle stays at least this far (px) from a screen edge while the hero is on screen", 40.0, 160.0, 4.0, float(boss_margin_px))
		F2Tunables.add_number(BOSS_TAB, &"camera_boss_up", "FLOOR HOLD (px)", "in a boss arena the floor keeps its screen height until the hero is this far above it", 40.0, 200.0, 10.0, float(boss_up_px))


static func register_hall_row() -> void:
	if not F2Tunables.has(HALL_ROW):
		F2Tunables.add_number(BOSS_TAB, HALL_ROW, "ARENA FRAMING", "Run 16: in the Hall and the Cloister (wider and taller than the screen) how much Desire pulls the camera (0 = only the hero, 0.4 = 60/40, 0.8 = nearly Desire). Both always stay in the frame while they fit", 0.0, 0.8, 0.05, HALL_WEIGHT)


## Jump straight to the target (room start, respawns, teleports).
func reset() -> void:
	var t: Node2D = get_node_or_null(target_path) as Node2D
	if t != null:
		var face: int = int(t.get(&"facing")) if t.get(&"facing") != null else 1
		look_px = face * look_ahead_px
		_lead_dir = face
		_x = roundi(t.global_position.x) + look_px
		_y = roundi(t.global_position.y - 24.0)
		_anchor_y = float(_y)
		_boss_base_y = _anchor_y
	_gy_prev = NAN
	snap_now()


## Run 13 lane C: the one door every shake comes through (Events.camera_shake; Juice has already judged the hero's own moves). Big moves only: a shake under SHAKE_MIN_PX
## is refused, and within SHAKE_GAP_F ticks of the last one only a bigger shake starts, so a hail of small hits can never keep the screen moving. Returns true when it shook.
func shake_request(pixels: int, frames: int) -> bool:
	var now: int = Engine.get_physics_frames()
	if pixels < SHAKE_MIN_PX or (now - _shake_last_t < SHAKE_GAP_F and pixels <= _shake_last_px):
		shake_refused += 1
		return false
	_shake_last_t = now
	_shake_last_px = pixels
	shake(mini(pixels, SHAKE_MAX_PX), frames)
	return true


func shake(pixels: int, frames: int) -> void:
	if not shake_enabled:
		return
	if pixels >= _shake_px or frames > _shake_f:
		_shake_total = maxi(frames, 1) if pixels >= _shake_px else maxi(_shake_total, frames)
	_shake_px = maxi(_shake_px, pixels)
	_shake_f = maxi(_shake_f, frames)


func _physics_process(_delta: float) -> void:
	var t: Node2D = get_node_or_null(target_path) as Node2D
	if t == null:
		return
	var facing: int = int(t.get(&"facing")) if t.get(&"facing") != null else 1
	var dashing: bool = t.get(&"state") == &"dash"
	var vy: float = (t as CharacterBody2D).velocity.y if t is CharacterBody2D else 0.0
	var on_floor: bool = (t as CharacterBody2D).is_on_floor() if t is CharacterBody2D else true
	_fall_ticks = _fall_ticks + 1 if (not on_floor and vy > 0.0) else (0 if on_floor or vy < 0.0 else _fall_ticks)
	# lead: eases toward facing * (look + dash lead) by whole pixels per frame
	# Run 10 B1 (CAMERA LEAD BY MOVE, default ON): the lead follows the way he MOVES (faster than LEAD_MIN_PX_S), not the way he faces:
	# an attack, cast or parry faces the mouse, and with the old rule every turn to aim swung the whole screen 96 px
	var dir: int = facing
	if lead_by_move():
		var vx: float = (t as CharacterBody2D).velocity.x if t is CharacterBody2D else 0.0
		if absf(vx) > LEAD_MIN_PX_S:
			_lead_dir = 1 if vx > 0.0 else -1
		elif _lead_dir == 0:
			_lead_dir = facing
		dir = _lead_dir
	var want: int = dir * (look_ahead_px + (dash_lead_px if dashing else 0) + _sprint_lead(t))
	var step: int = dash_look_step_px if dashing else look_step_px
	look_px += clampi(want - look_px, -step, step)
	var goal_x: float = t.global_position.x + float(look_px) + float(_aim_lean(t).x)
	if _in_fall_frame(t):  # the frame stays still; the world moves
		# Run 16 E + C (merged by the lead): in a fall space bigger than the screen the frame says where the view goes (it leads the fall:
		# FallFrame.view_goal, lane E's rule E2); in a space the size of the screen that is its middle, as ever. Lane C: it then holds Desire in the
		# frame with him while both fit (he wins when they do not).
		var ff: FallFrame = t.get(&"fall_frame") as FallFrame  # a test's stand-in target may carry something else here: then the middle, as before
		var mid: Vector2 = ff.view_goal(get_viewport_rect().size, float(look_px) * 0.5) if ff != null else room_rect.get_center()
		if ff != null and focus != null and is_instance_valid(focus):
			mid.x = boss_goal_x(t.global_position.x, mid.x, focus.global_position.x)
			mid.y = boss_goal_y(t.global_position.y, mid.y)
			if tell_f > 0:
				tell_f -= 1
		_x = _follow(_x, mid.x, follow_x, max_step_x)
		_carry_y(mid.y)
		_y = _follow(_y, mid.y, follow_y, max_step_y)
		_beat_tick()
		snap_now()
		return
	var boss_mode: bool = focus != null and is_instance_valid(focus)
	if boss_mode:
		goal_x = boss_goal_x(t.global_position.x, goal_x, focus.global_position.x)
	_x = _follow(_x, goal_x, follow_x, max_step_x)
	# vertical: on the floor the anchor is the hero; in the air it only moves when the hero leaves the dead zone
	var hero_y: float = t.global_position.y - 24.0 + float(aim_px.y)
	var tall: bool = _in_tall_move(t, on_floor)
	if boss_mode:
		# a boss arena: the floor keeps its screen height. The anchor stays where the fight began unless the hero is more than
		# `boss_up_px` above it (a high plank) or `dead_down_px` below it (a pit): a jump never moves the camera.
		var up: float = F2Tunables.get_f(&"camera_boss_up", float(boss_up_px))
		if base_band != Vector2.ZERO:
			_boss_base_y = clampf(_boss_base_y, hero_y - base_band.x, hero_y + base_band.y)  # Run 46 R hook (see base_band)
		_anchor_y = clampf(_boss_base_y, hero_y - float(dead_down_px), hero_y + up)
		if frame_boss_y:
			_anchor_y = boss_goal_y(t.global_position.y, _anchor_y)
		tell_lift = frame_boss_y and tell_f > 0
		if tell_f > 0:
			tell_f -= 1
	elif on_floor:
		_anchor_y = hero_y
	elif hero_y < _anchor_y - float(tall_up_px if tall else dead_up_px):
		_anchor_y = hero_y + float(tall_up_px if tall else dead_up_px)
	elif hero_y > _anchor_y + float(tall_down_px if tall else dead_down_px):
		_anchor_y = hero_y - float(tall_down_px if tall else dead_down_px)
	# R53 begin
	var r53_y0: int = _y  # Run 53 F (J-09): where the view's y was before this tick's carry and follow
	if not boss_mode:
		_anchor_y += r53_frame_shift(hero_y, on_floor)  # Run 53 F: climbs and drops framed ahead (R53 FLOW only; 0 otherwise)
	# R53 end
	_carry_y(_anchor_y)
	if boss_mode and tell_lift:
		# Run 16 C s4 (critic B3: in the Cloister only Desire's feet showed at the top edge during its own Stoop, ticks 5 to 45): the tell's frame was
		# right but the view travelled to it at its floor-hold pace and arrived after the blow. During a tell it goes at TELL_STEP px a tick.
		_y = _follow(_y, _anchor_y, maxf(follow_y, TELL_FOLLOW), maxi(max_step_y, TELL_STEP))
	elif tall and vy <= 360.0:
		_y = _follow(_y, _anchor_y, follow_y_tall, max_step_y_tall)
	else:
		_y = _follow(_y, _anchor_y, follow_y_fast if vy > 360.0 else follow_y, max_step_y)
	if boss_mode and base_hard_px > 0:
		_y = clampi(_y, int(hero_y) - base_hard_px, int(hero_y) + base_hard_px)  # Run 46 R hook (see base_hard_px)
	# R53 begin
	_y = r53_cap_y(r53_y0, t.global_position.y, _anchor_y)
	# R53 end
	_beat_tick()
	snap_now()
	# R53 begin
	r53_glide()
	# R53 end


## Run 18 C (the lead: "the Cloister's fight camera keeps BOTH fighters on screen"): with the boss at or west of `mid_bias_x_max` (Desire on the
## tower face) or `mid_bias_dx` px or more from the hero (far along the deck), the frame aims at the midpoint between them (the boss counts at
## least half, its whole body inside the sides), and its body stays clear of the HUD at the top (HUD_TOP_PX). Still eased, whole pixels, inside
## the room's limits, never a zoom. Off (every other space): -INF / INF.
var mid_bias_x_max: float = -INF
var mid_bias_dx: float = INF
const HUD_TOP_PX: float = 40.0
const MID_BODY_MARGIN: float = 48.0


func mid_bias_on(hero_x: float, boss_x: float) -> bool:
	return boss_x <= mid_bias_x_max or absf(boss_x - hero_x) >= mid_bias_dx


## Where the camera aims in x in a boss arena: the point between the hero (lead included) and the boss that F2 BOSS FRAMING says, clamped
## so the hero stays `focus_margin_px` inside the screen and the boss `boss_margin_px` inside it. Hero and boss further apart than that
## allows: the hero's range alone decides.
func boss_goal_x(hero_x: float, hero_goal: float, boss_x: float) -> float:
	var w: float = F2Tunables.get_f(focus_row, focus_weight)
	var half: float = get_viewport_rect().size.x * 0.5
	var bm: float = F2Tunables.get_f(&"camera_boss_margin", float(boss_margin_px))
	if tell_f > 0:  # Run 16 C: a tell is on: the boss counts at least half, and its whole body stays inside the sides
		w = maxf(w, 0.5)
		bm = maxf(bm, float(tell_margin_px))
	if mid_bias_on(hero_x, boss_x):
		w = maxf(w, 0.5)
		bm = maxf(bm, MID_BODY_MARGIN)
	var goal: float = lerpf(hero_goal, boss_x, w)
	var lo: float = maxf(hero_x - (half - float(focus_margin_px)), boss_x - (half - bm))
	var hi: float = minf(hero_x + (half - float(focus_margin_px)), boss_x + (half - bm))
	if lo <= hi:
		return clampf(goal, lo, hi)
	return clampf(goal, hero_x - (half - float(focus_margin_px)), hero_x + (half - float(focus_margin_px)))


## Run 16 C: a move's tell began: hold the tighter two-fighter frame for `ticks`.
func tell_hold(ticks: int) -> void:
	tell_f = maxi(tell_f, ticks)


const TELL_FOLLOW: float = 0.3  ## Run 16 C s4: the view's vertical pace while a tell is on (share of the error a tick) ...
const TELL_STEP: int = 16  ## ... and its most px a tick: 200 px of lift in about 14 ticks
var tell_lift: bool = false  ## this tick the view is lifting (or dropping) to a tell's frame (tests)
const FAR_MARGIN: float = 24.0  ## Run 16 C s3: the least room kept over and under the hero when Desire is too far to fit with his usual margin (48)

## Run 16 C: where the camera aims in y in an arena taller than the screen: `want` (the floor-hold anchor), moved only as far as it takes to keep the
## boss's whole body in the view, and never so far that the hero's body leaves it (the hero wins when both cannot fit).
func boss_goal_y(hero_feet_y: float, want: float) -> float:
	var half: float = get_viewport_rect().size.y * 0.5
	var body: Rect2 = Rect2(focus.global_position + Vector2(-40.0, -110.0), Vector2(80.0, 110.0))
	if focus.has_method(&"body_rect"):
		body = focus.call(&"body_rect") as Rect2
	var bm: float = float(boss_body_margin_px)
	var hm: float = float(hero_body_margin_px)
	var b_lo: float = body.end.y + bm - half  # its feet inside the bottom edge
	var top_m: float = maxf(bm, HUD_TOP_PX + 2.0) if mid_bias_dx < INF else bm  # Run 18 C: in the Cloister its head stays under the HUD (+2: the follow settles within a px)
	var b_hi: float = body.position.y - top_m + half  # its head inside the top edge
	var h_lo: float = hero_feet_y + hm - half
	var h_hi: float = hero_feet_y - 48.0 - hm + half
	var lo: float = maxf(b_lo, h_lo)
	var hi: float = minf(b_hi, h_hi)
	if lo <= hi:
		return clampf(want, lo, hi)
	if tell_f > 0:
		# Run 16 C (critic B1: with the hero 330 px up Desire dropped off the bottom of the screen): while a tell is on, the view may not leave
		# Desire: its whole body stays in, and he shows as far as he fits (a tell is under a second; a blow he cannot see coming is not fair)
		return clampf(clampf(want, h_lo, h_hi), minf(b_lo, b_hi), maxf(b_lo, b_hi))
	# Run 16 C s3 (critic B2: "Desire off screen when he is high"): when both cannot fit with his full margin, he gives most of it up (his body
	# stays whole, FAR_MARGIN px from the edge), so as much of Desire as the screen can hold stays in
	var t_lo: float = hero_feet_y + FAR_MARGIN - half
	var t_hi: float = hero_feet_y - 48.0 - FAR_MARGIN + half
	return clampf(clampf(want, minf(b_lo, b_hi), maxf(b_lo, b_hi)), t_lo, t_hi)


## One whole-pixel step toward goal: round(error * k), at least 1 px once outside `settle_px`.
## Run 20 A (HeroFeel LANDING WEIGHT): a hard landing (a long or fast fall) dips the view a few whole pixels and lets it come back over
## DIP_SHAPE ticks, so the weight of the landing reads with the land_hard drawing and its dust. Soft landings never dip. On the offset, like the
## shake: the follow, the room limits and the beats are untouched.
const DIP_SHAPE: Array[float] = [1.0, 1.0, 0.67, 0.67, 0.34, 0.34, 0.0]
var _dip_px: int = 0
var _fall_ticks: int = 0  ## ticks the target has been falling (counted after his tick; the landing signal comes inside his next one)
var _dip_t: int = 99
var dips: int = 0  ## tests


func _on_hero_landed(_pos: Vector2, fall_speed: float) -> void:
	var t: Node = get_node_or_null(target_path)
	if t == null or not (t is Hero) or not HeroFeel.on(&"r20a_land_dip") or _beat_on:
		return
	if (t as Hero).fall_frame != null:
		return  # the Fall moves the world, not him
	# the hard-landing rule of the drawing and its dust (HeroPLVisual): a fast fall, or a long one
	var fast: bool = fall_speed >= HeroPLVisual.HARD_LAND_FALL
	if not fast and _fall_ticks < HeroPLVisual.HARD_LAND_FALL_TICKS:
		return
	_dip_px = HeroFeel.land_dip_px() + (1 if fast else 0)
	_dip_t = 0
	dips += 1


func _dip_step() -> int:
	if _dip_t >= DIP_SHAPE.size():
		return 0
	var v: int = roundi(float(_dip_px) * DIP_SHAPE[_dip_t])
	_dip_t += 1
	return v


## Run 20 A (HeroFeel CAMERA PIXEL CARRY): the y goal moved since last tick by whole pixels d (a fall at 6.5 px a tick moves the drawn hero
## 6, 7, 6, 7): while the camera chases it, it moves the same d first, then eases the rest. Before, the eased step alone (a constant 7) beat
## against his 6-7 and he wobbled 1 px on screen every tick of a long fall (the probe counted 19 wobbles in 70 ticks).
var _gy_prev: float = NAN
var carried_px: int = 0  ## tests


func _carry_y(goal: float) -> void:
	if is_nan(_gy_prev) or not HeroFeel.on(&"r20a_cam_carry"):
		_gy_prev = goal
		return
	var d: int = roundi(goal) - roundi(_gy_prev)
	_gy_prev = goal
	if d == 0 or absi(d) > max_step_y * 2:
		return
	var behind: int = roundi(goal) - (_y + d)  # what is left after riding along
	if behind != 0 and signi(behind) != signi(d) and absi(behind) > 1:
		return  # the camera is ahead of the goal: let the ease bring it back, never push it further
	_y += d
	carried_px += absi(d)


func _follow(cur: int, goal: float, k: float, max_step: int) -> int:
	var err: float = goal - float(cur)
	if absf(err) < settle_px:
		return cur
	var s: int = clampi(maxi(roundi(absf(err) * k), 1), 1, max_step)
	return cur + s * (1 if err > 0.0 else -1)


# ------------------------------------------------------------------ Run 14 lane B: look-ahead while aiming
const AIM_ROW: StringName = &"r14b_aim_look"
const AIM_MAX: Vector2i = Vector2i(28, 16)
const AIM_HOLD_F: int = 14  ## a tap never leans the view: the charge must be held this long
var aim_px: Vector2i = Vector2i.ZERO  ## the lean now (tests)
var _aim_held: int = 0


## While the special is held (a bow charge, a beam) the view leans toward the aim, 1 px a tick, and comes back the same way. Gameplay only: never in a beat.
func _aim_lean(t: Node2D) -> Vector2i:
	var want: Vector2i = Vector2i.ZERO
	var inp: Variant = t.get(&"input")
	if inp is InputSampler and F2Tunables.get_b(AIM_ROW, false) and not (Bridge.playing and not bool(Bridge.tape.get("beats", false))) and not _beat_on and not (inp as InputSampler).is_locked():
		_aim_held = _aim_held + 1 if bool((inp as InputSampler)._down.get(&"attack_b", false)) else 0  # through the sampler: tapes and live play match
		if _aim_held >= AIM_HOLD_F:
			var a: Vector2 = (inp as InputSampler).aim
			want = Vector2i(roundi(a.x * float(AIM_MAX.x)), roundi(a.y * float(AIM_MAX.y)))
	else:
		_aim_held = 0
	aim_px += Vector2i(clampi(want.x - aim_px.x, -1, 1), clampi(want.y - aim_px.y, -1, 1))
	return aim_px


# ------------------------------------------------------------------ Run 14 lane B: the trauma shake (docs/design/BEATS.md, "The camera kit")
## After Squirrel Eiserloh's GDC 2016 talk (read through the KidsCanCode and Bevy write-ups; no code copied): trauma 0..1 is added by blows and decays every
## tick; the shake is trauma SQUARED times a noise sample (not plain random), in whole pixels, never a rotation. A blow has a direction: the view is kicked
## along it (a blow from the left kicks the view right) and springs back. Profiles live in data/camera_kit.json.
const TRAUMA_ROW: StringName = &"r14b_trauma_shake"
const TRAUMA_CAP: float = 1.0
var trauma: float = 0.0
var shake_now: Vector2i = Vector2i.ZERO  ## Run 15 B: this tick's whole shake offset (old px shake + trauma), as applied to Camera2D.offset
var trauma_log: Array[Vector2i] = []  ## the offset of each shaking tick, the last 240 (tests, strips)
var _trauma_decay: float = 0.035
var _trauma_px: int = 6
var _trauma_axis: Vector2 = Vector2.ONE
var _kick: Vector2 = Vector2.ZERO
var _kick_decay: float = 0.6
var _trauma_t: int = 0
var _noise: FastNoiseLite = null
static var _kit: Dictionary = {}


static func kit() -> Dictionary:
	if _kit.is_empty():
		var f: FileAccess = FileAccess.open("res://data/camera_kit.json", FileAccess.READ)
		var v: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_kit = v as Dictionary if v is Dictionary else {"shake": {}}
	return _kit


## Adds a blow. `profile` names a row of data/camera_kit.json "shake" (trauma, px, decay, kick_px, axis); `dir` is the way the blow travels
## (ZERO = no kick); `amount` > 0 replaces the profile's trauma. Returns the trauma now. Never more than TRAUMA_CAP.
func add_trauma(profile: StringName, dir: Vector2 = Vector2.ZERO, amount: float = -1.0) -> float:
	if not shake_enabled:
		return trauma
	var d: Dictionary = (kit().get("shake", {}) as Dictionary).get(String(profile), {}) as Dictionary
	var add: float = amount if amount > 0.0 else float(d.get("trauma", 0.4))
	trauma = minf(trauma + add, TRAUMA_CAP)
	_trauma_px = clampi(int(d.get("px", 6)), 1, SHAKE_MAX_PX + 2)
	_trauma_decay = clampf(float(d.get("decay", 0.035)), 0.005, 1.0)
	var ax: Array = d.get("axis", [1, 1]) as Array
	_trauma_axis = Vector2(float(ax[0]), float(ax[1]))
	if dir.length() > 0.001:
		_kick = dir.normalized() * float(d.get("kick_px", 4)) * add
	return trauma


## This tick's trauma offset in whole pixels, and one tick of decay.
func _trauma_offset() -> Vector2:
	if trauma <= 0.0 and _kick.length() < 0.5:
		return Vector2.ZERO
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1414
		_noise.frequency = 0.35
	_trauma_t += 1
	var k: float = trauma * trauma
	var o: Vector2 = Vector2(_noise.get_noise_2d(float(_trauma_t), 0.0), _noise.get_noise_2d(0.0, float(_trauma_t))) * 2.0 * float(_trauma_px) * k * _trauma_axis
	o += _kick
	_kick *= -_kick_decay  # it springs back through the centre and dies
	if _kick.length() < 0.5:
		_kick = Vector2.ZERO
	trauma = maxf(trauma - _trauma_decay, 0.0)
	o = o.round().clamp(Vector2(-10, -10), Vector2(10, 10))
	trauma_log.append(Vector2i(o))
	if trauma_log.size() > 240:
		trauma_log.pop_front()
	return o


func clear_trauma() -> void:
	trauma = 0.0
	_kick = Vector2.ZERO


func snap_now() -> void:
	var half: Vector2 = get_viewport_rect().size * 0.5
	var lo_x: int = ceili(room_rect.position.x + half.x)
	var hi_x: int = maxi(floori(room_rect.end.x - half.x), lo_x)
	var lo_y: int = ceili(room_rect.position.y + half.y)
	var hi_y: int = maxi(floori(room_rect.end.y - half.y), lo_y)
	_x = clampi(_x, lo_x, hi_x)
	_y = clampi(_y, lo_y, hi_y)
	var offset_px: Vector2 = Vector2.ZERO
	if _shake_f > 0:
		var amp: int = shake_amp()
		_shake_f -= 1
		offset_px = Vector2(_rng.randi_range(-amp, amp), _rng.randi_range(-amp, amp))
		shake_log.append(Vector2i(amp, _shake_f))
		if shake_log.size() > 120:
			shake_log.pop_front()
		if _shake_f == 0:
			_shake_px = 0
	offset_px += _trauma_offset()
	offset_px.y += float(_dip_step())
	# Run 15 B: the shake rides on Camera2D.offset, which may pass the room limits. On the position (Run 11-14) the limits clamped it away in any room
	# the size of the screen (the Chamber, the kit room): the critic's "0 px". Whole pixels either way; the Void layer fills the few px past the room.
	global_position = Vector2(base_pos())
	offset = offset_px
	shake_now = Vector2i(offset_px)


## This frame's shake size in whole pixels: the full size on the first frame, falling linearly to 1 px on the last (R11 SHAKE FALLS OFF).
func shake_amp() -> int:
	if _shake_px <= 0 or _shake_f <= 0:
		return 0
	if _shake_total <= 1:
		return _shake_px
	return clampi(ceili(float(_shake_px) * float(_shake_f) / float(_shake_total)), 1, _shake_px)


# ------------------------------------------------------------------ Run 13 lane C: faster movement
## The extra lead for how far into a sprint he is, whole pixels.
func _sprint_lead(t: Node2D) -> int:
	if not t.has_method(&"sprint_share"):
		return 0
	return roundi(float(sprint_lead_px) * clampf(float(t.call(&"sprint_share")), 0.0, 1.0))


## On a wall or on wings: the tall window. (The ground always aligns as before.)
func _in_tall_move(t: Node2D, on_floor: bool) -> bool:
	if on_floor:
		return false
	return t.get(&"move_state") in TALL_MOVE_STATES or t.get(&"flying") == true or t.get(&"gliding") == true


func _in_fall_frame(t: Node2D) -> bool:
	return t.get(&"fall_frame") != null


# ------------------------------------------------------------------ Run 13 lane C: beats
## The middle of the view, without the shake, in whole pixels.
func base_pos() -> Vector2i:
	return _beat_pos if _beat_on else Vector2i(_x, _y)


## Pan to a world point over `f` ticks, eased, in whole pixels (0 = at once). The view stays there until beat_end or beat_pan_home.
func beat_pan(to: Vector2i, f: int, free: bool = false) -> void:
	_beat_start(f)
	_beat_home = false
	_beat_to = to if free else _clamp_view(to)
	if free and not _beat_free:  # a tilt from above the room: the sky is a layer of its own
		_beat_free = true
		_saved_limit_top = limit_top
		_saved_limit_bottom = limit_bottom  # Run 14 B: a free pan may also drop below the room (the fall past the edge)
		limit_bottom = 100000
		limit_top = -100000
	if f <= 0:
		_beat_pos = _beat_to


## Pan back to where the follow is now.
func beat_pan_home(f: int) -> void:
	_beat_start(f)
	_beat_home = true
	_beat_to = Vector2i(_x, _y)


func _beat_start(f: int) -> void:
	if not _beat_on:
		_beat_pos = Vector2i(_x, _y)
	_beat_on = true
	_beat_from = _beat_pos
	_beat_n = maxi(f, 0)
	_beat_i = 0


## A beat holds the view.
func beat_holding() -> bool:
	return _beat_on


## Still on its way?
func beat_moving() -> bool:
	return _beat_on and _beat_i < _beat_n


## A skip: to the end of the pan at once.
func beat_land() -> void:
	_beat_i = _beat_n
	if _beat_home:
		beat_end()
	else:
		_beat_pos = _beat_to


## The view goes back to the follow at once (the snap back).
func beat_end() -> void:
	if _beat_free:
		_beat_free = false
		limit_top = _saved_limit_top
		limit_bottom = _saved_limit_bottom
	_beat_on = false
	_beat_home = false
	_beat_n = 0
	_beat_i = 0


# R48 begin: THE CAMERA SETTLE (F2 CAMERA > R48 SETTLE, OFF until the lead's look; REDTEAM 13: scoped). The Run 47 motion audit's shiver: in the
# finale the goal's y wobbles by Desire's hover bob, the carry rides each 1 px wobble and `_follow` pulls back, so the view's y goes +1 -1 +1 -1
# for 4-5 ticks. A hysteresis on the rounded y, applied where both follow paths (the arena's and the fall frame's) pass right after their y step:
# a 1 px move that does not continue the last move (a reversal, or a start from rest) waits until it is asked R48_SETTLE_HOLD ticks in a row; a
# move of 2 px or more, or one continuing the last within R48_SETTLE_KEEP ticks, goes at once. Only in the finale's room (a FinaleRoom above the
# camera, by script name: no class dependency) and only with the row ON; every other room, a beat pan, and the row OFF: Run 47's camera exactly.
const R48_SETTLE_HOLD: int = 3
const R48_SETTLE_KEEP: int = 8
var r48_held: int = 0  ## tests: 1 px moves held back
var _r48_on_room: int = -1  ## -1 not looked up yet, 0 no, 1 inside the finale's room
var _r48_y: int = 0
var _r48_dir: int = 0
var _r48_since: int = 1000
var _r48_ask: int = 0
var _r48_ask_n: int = 0
var _r48_live: bool = false


func _r48_in_finale() -> bool:
	if _r48_on_room < 0:
		_r48_on_room = 0
		var n: Node = get_parent()
		while n != null:
			var s: Script = n.get_script() as Script
			if s != null and s.get_global_name() == &"FinaleRoom":
				_r48_on_room = 1
				break
			n = n.get_parent()
	return _r48_on_room == 1


func _r48_settle_y() -> void:
	if _beat_on or not F2Tunables.get_b(F2Tunables.R48_SETTLE, F2Tunables.R48_SETTLE_DEFAULT) or not _r48_in_finale():
		_r48_live = false
		return
	if not _r48_live:  # the row just came on, or a beat ended: start from where the view is
		_r48_live = true
		_r48_y = _y
		_r48_dir = 0
		_r48_since = 1000
		_r48_ask_n = 0
		return
	_r48_since += 1
	var d: int = _y - _r48_y
	if d == 0:
		_r48_ask_n = 0
		return
	var keep: bool = absi(d) >= 2 or (signi(d) == _r48_dir and _r48_since <= R48_SETTLE_KEEP)
	if not keep:
		_r48_ask_n = _r48_ask_n + 1 if signi(d) == _r48_ask else 1
		_r48_ask = signi(d)
		keep = _r48_ask_n >= R48_SETTLE_HOLD
	if keep:
		_r48_dir = signi(d)
		_r48_since = 0
		_r48_ask_n = 0
		_r48_y = _y
	else:
		_y = _r48_y
		r48_held += 1


func _beat_tick() -> void:
	_r48_settle_y()
# R48 end
	if not _beat_on or _beat_i >= _beat_n:
		return
	_beat_i += 1
	if _beat_home:
		_beat_to = Vector2i(_x, _y)
	var u: float = float(_beat_i) / float(_beat_n)
	var k: float = smoothstep(0.0, 1.0, u)
	match beat_ease:
		&"in":
			k = u * u
		&"out":
			k = 1.0 - (1.0 - u) * (1.0 - u)
		&"linear":
			k = u
	_beat_pos = _beat_from + Vector2i((Vector2(_beat_to - _beat_from) * k).round())
	if _beat_i >= _beat_n and _beat_home:
		beat_end()


func _clamp_view(p: Vector2i) -> Vector2i:
	var half: Vector2 = get_viewport_rect().size * 0.5
	var lo_x: int = ceili(room_rect.position.x + half.x)
	var lo_y: int = ceili(room_rect.position.y + half.y)
	return Vector2i(clampi(p.x, lo_x, maxi(floori(room_rect.end.x - half.x), lo_x)), clampi(p.y, lo_y, maxi(floori(room_rect.end.y - half.y), lo_y)))


func log_state() -> Dictionary:
	return {"x": global_position.x, "y": global_position.y, "look": look_px, "bx": _x, "by": _y}  # bx / by: the camera without the shake
# R53 begin


# Run 53 lane F (ANSWERS 2 / 4, J-09): the vertical framing in the Snow behind WORLD > R53 FLOW (R53Scope.flow(): a Snow room or a
# Wasteland place). Measured on step 0 (the observer, snow_s1): the view's y moved 16-24 px in ONE tick at the instant he landed on a higher or
# lower ledge (the landing re-baseline of the anchor, ridden in one tick by Run 20's pixel carry, which takes any goal move up to 24 px). ON, the
# view's y moves at most R53_STEP_Y px a tick beyond his own step (a fall the view follows at his speed, +1 px; a re-baseline eases at 8 px a
# tick): no one-tick move over 8 px that he did not make himself. Never in a beat (the beat owns the view), never with a boss focus (the Eye, the
# finale), never his lead (48 px), sprint or dash lead, and no movement number. OFF and everywhere else: Run 52 exactly.
const R53_STEP_Y: int = 8
const R53_HIS_MAX: int = 24  ## his own y step (a fall) widens the cap up to this; more in one tick is a warp, not a fall
const R53_FAR_PX: float = 72.0  ## a re-baseline is at most the dead zone (64 up / 40 down); a goal further than this (the climb framing's own offset left out) is not one
const R53_EASE: float = 0.7  ## after a capped tick the view keeps easing toward the goal at 0.7 of its last step (8, 6, 4, 3, 2): an ease-out, not 8 then 2
var r53_capped: int = 0  ## tests / probes: ticks the cap held the view back
var _r53_hy: float = NAN
var _r53_v: int = 0  ## the eased re-baseline in progress: last tick's y step (0 = none)


## y0: the view's y before this tick's carry and follow; hero_y: his y now; goal: the y the follow aims at (the anchor). Returns this tick's y.
func r53_cap_y(y0: int, hero_y: float, goal: float) -> int:
	var hy_prev: float = _r53_hy
	_r53_hy = hero_y
	if _beat_on or (focus != null and is_instance_valid(focus)) or is_nan(hy_prev) or not R53Scope.flow():
		_r53_v = 0
		return _y
	var his: int = absi(roundi(hero_y - hy_prev))
	if his > R53_HIS_MAX:
		his = 0  # a step over 24 px is a warp (a respawn, the bot's ASSIST): it never widens the cap
	var cap: int = maxi(R53_STEP_Y, his + 1)
	if absf(goal - float(r53_frame_off) - float(y0)) > R53_FAR_PX:
		# a goal this far (a respawn, a warp, a room's first ticks) catches up at most 8 px a tick beyond his own step (the lead's rule): the Build 1
		# look (trail t 10336, the hook up to the high road) had the carry ride his 6 px rise on top of the follow's 12 = 18-19 px a tick
		cap = his + R53_STEP_Y
	var y: int = clampi(_y, y0 - cap, y0 + cap)
	if y != _y:
		r53_capped += 1
		_r53_v = y - y0
		return y
	if _r53_v != 0:
		var err: int = roundi(goal) - y0
		var v: int = roundi(float(absi(_r53_v)) * R53_EASE)
		if signi(err) == signi(_r53_v) and v > absi(y - y0):
			y = y0 + signi(_r53_v) * mini(v, absi(err))
		_r53_v = y - y0 if signi(y - y0) == signi(_r53_v) and absi(y - y0) > 1 else 0
	return y


## Climbs and drops (ANSWERS 4: vertical framing; FLOW_AUDIT): measured on step 0, S1: while he climbed a stair of ledges his feet sat at y 141 of 360
## (the view saw 93 px above his head: the air dead zone kept it on the floor he left), dropping at 227 (133 px below). ON: a landing 24+ px above the
## last floor he stood on means he is climbing, 24+ px below means dropping; the floor anchor then frames R53_CLIMB_PX ahead (up when climbing, down
## when dropping), eased 1 px a tick, and goes back to the middle after R53_LEVEL_F ticks on level ground. Never in a boss frame or a beat.
const R53_CLIMB_PX: int = 48
const R53_TREND_PX: float = 24.0
const R53_LEVEL_F: int = 120
var r53_frame_off: int = 0  ## tests / probes: the frame's offset now (- = the view looks up)
var _r53_trend: int = 0
var _r53_floor_y: float = NAN
var _r53_was_floor: bool = true
var _r53_level_t: int = 0


func r53_frame_shift(hero_y: float, on_floor: bool) -> float:
	var off0: int = r53_frame_off
	if _beat_on or not R53Scope.flow():
		_r53_trend = 0
		_r53_floor_y = NAN
		_r53_was_floor = on_floor
		r53_frame_off = 0
		return 0.0 if on_floor else float(r53_frame_off - off0)
	if on_floor:
		if not _r53_was_floor and not is_nan(_r53_floor_y):
			var d: float = hero_y - _r53_floor_y
			if d <= -R53_TREND_PX:
				_r53_trend = -1
				_r53_level_t = 0
			elif d >= R53_TREND_PX:
				_r53_trend = 1
				_r53_level_t = 0
		_r53_level_t += 1
		if _r53_level_t > R53_LEVEL_F:
			_r53_trend = 0
		_r53_floor_y = hero_y
	_r53_was_floor = on_floor
	r53_frame_off += clampi(_r53_trend * R53_CLIMB_PX - r53_frame_off, -1, 1)
	return float(r53_frame_off) if on_floor else float(r53_frame_off - off0)


## The lead's gate look (00:56, ridge t 6253, in step 0 too): he fell into an Ichor pit, the view held 32 ticks, and at the respawn a 0-tick beat pan
## put the view on him: 109 px in ONE tick (the respawn beat or a beat letting go do the same). ON: any one-tick jump of the view's base between
## R53_GLIDE_MIN and R53_GLIDE_MAX px is carried on Camera2D.offset (like the shake) and eased out over |jump| / 12 ticks (smoothstep, at most ~18 px
## a tick: the follow's own max step); the base position, the beats and the follow are unchanged, only what is drawn glides. A jump over
## R53_GLIDE_MAX (half a screen: a far checkpoint) stays a cut. A beat letting go of the view glides from R53_STEP_Y px (the BEGIN walk's Forest,
## t 377: a story beat's 12 px snap back). Where R53 FLOW (or R53 FLOW BEGIN) acts only.
const R53_GLIDE_MIN: float = 24.0
const R53_GLIDE_MAX: float = 320.0
var r53_glides: int = 0  ## tests / probes
var _r53_has_last: bool = false
var _r53_last_view: Vector2i = Vector2i.ZERO
var _r53_glide_from: Vector2 = Vector2.ZERO
var _r53_glide_n: int = 0
var _r53_glide_i: int = 0
var _r53_glide_now: Vector2 = Vector2.ZERO
var _r53_was_beat: bool = false


func r53_glide() -> void:
	var now: Vector2i = base_pos()
	if not R53Scope.flow():
		_r53_has_last = false
		_r53_glide_n = 0
		return
	var released: bool = _r53_was_beat and not _beat_on  # a beat let go of the view this tick (its snap back): glide from over R53_STEP_Y
	_r53_was_beat = _beat_on
	if _r53_has_last:
		var jump: Vector2 = Vector2(_r53_last_view - now)
		if jump.length() > (float(R53_STEP_Y) if released else R53_GLIDE_MIN) and jump.length() <= R53_GLIDE_MAX:
			_r53_glide_from = jump + (_r53_glide_now if _r53_glide_n > 0 else Vector2.ZERO)
			_r53_glide_n = maxi(ceili(_r53_glide_from.length() / 12.0), 4)
			_r53_glide_i = 0
			r53_glides += 1
	_r53_has_last = true
	_r53_last_view = now
	if _r53_glide_n <= 0:
		return
	var u: float = float(_r53_glide_i) / float(_r53_glide_n)
	_r53_glide_now = (_r53_glide_from * (1.0 - smoothstep(0.0, 1.0, u))).round()
	_r53_glide_i += 1
	if _r53_glide_i > _r53_glide_n:
		_r53_glide_n = 0
		return
	offset += _r53_glide_now
	shake_now = Vector2i(offset)


## F-06 (FLOW.md: a hit on him should be felt): a hurt shakes the view 2 px for 6 ticks, falling off (ANSWERS 2's budget: <= 4 px, <= 8 ticks),
## the player's SCREEN SHAKE setting scaling it; a bigger shake already running wins (shake() keeps the larger). Only where R53 FLOW acts.
const R53_HURT_SHAKE: Vector2i = Vector2i(2, 6)
var r53_hurt_shakes: int = 0  ## tests


func _r53_on_hurt(_pos: Vector2, damage: int) -> void:
	if damage <= 0 or not R53Scope.flow() or not is_inside_tree():
		return
	var n: int = clampi(floori(float(R53_HURT_SHAKE.x) * GameSettings.shake_strength() + 0.001), 0, 4)
	if n <= 0:
		return
	shake(n, R53_HURT_SHAKE.y)
	r53_hurt_shakes += 1
# R53 end
