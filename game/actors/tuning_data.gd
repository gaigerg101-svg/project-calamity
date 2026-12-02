class_name TuningData
extends Resource
## Hero movement + feel numbers. Units: pixels, pixels/second, 60 Hz frames.
## Written by tools/port_tuning.py from Demo 2 (see `sources` for every value).
## Gravity, jump speeds and air drift are NOT typed: derive() solves them from
## the airtimes and heights below, the same way Demo 2's Config did.
## The F1 panel edits these live; presets save a copy of this resource.

const DT: float = 1.0 / 60.0

## Which movement preset this is (data/tuning/presets/*.tres). Shown in the F1 panel.
@export var preset_name: String = ""

@export_group("Body")
@export_range(16.0, 96.0, 1.0) var body_px: float = 48.0

@export_group("Jump")
@export_range(20, 90) var fh_airtime_f: int = 42
@export_range(10, 70) var sh_airtime_f: int = 30
@export_range(0.8, 3.5, 0.0001) var fh_height_bodies: float = 1.6667
@export_range(1.0, 2.0, 0.01) var fall_gravity_mult: float = 1.45
@export_range(2, 60) var frames_to_max_fall: int = 19
@export_range(1.0, 2.5, 0.01) var fast_fall_mult: float = 1.45
@export_range(1.0, 3.0, 0.01) var fast_fall_gravity_mult: float = 1.5
@export_range(0, 10) var fast_fall_grace_f: int = 2
@export_range(0, 20) var fast_fall_ease_f: int = 0  ## Run 09 B4: ticks over which the fast-fall gravity and cap ease in (0 = at once, the old rule)
@export_range(0.0, 3.0, 0.05) var wing_flight_s: float = 1.0  ## Run 09 B2: seconds of wing rise per landing (x gear.json flight_time); GG: 0.6 felt short
@export_range(60.0, 400.0, 1.0) var wing_rise_px_s: float = 240.0  ## Run 09 B2: top climbing speed while the wings lift him
@export_range(1, 40) var wing_rise_ease_f: int = 10  ## Run 09 B2: ticks from standing still to the top climbing speed
@export_range(4, 20) var wing_beat_f: int = 8  ## Run 09 B2: ticks per wing beat while he flies (the double jump's single beat takes 10)
@export_range(0.1, 1.0, 0.01) var jump_cut_frac: float = 0.45
@export_range(0.0, 200.0, 0.1) var apex_hang_speed_px_s: float = 69.33
@export_range(0.3, 1.0, 0.01) var apex_hang_gravity_mult: float = 0.93
@export_range(0.4, 1.0, 0.01) var double_jump_frac: float = 0.8
@export_range(0, 10) var jumpsquat_f: int = 3
@export_range(0, 10) var short_hop_grace_f: int = 3
@export_range(0, 16) var landing_lag_f: int = 4
## Day 01 Classic (research_terraria R1): > 0 = while jump is held the hero rises at a CONSTANT jump_sustain_px_f for up to this
## many frames (no up-down judder), then plain gravity. 0 = the curved Demo 2 jump (Crisp, Momentum, D2 Port).
## In this mode gravity is solved from fh_height_bodies (the held jump's apex); the airtimes become outputs; releasing early
## only ends the constant rise (no jump cut, no short-hop grace, no apex hang).
@export_range(0, 30) var jump_sustain_f: int = 0
@export_range(1, 12) var jump_sustain_px_f: int = 5  ## whole px per frame during the sustained rise

@export_group("Air")
@export_range(0.2, 1.2, 0.01) var air_to_run_ratio: float = 0.7
@export_range(2, 60) var frames_to_full_drift: int = 13
@export_range(0.0, 1.5, 0.01) var air_friction_frac: float = 0.5
## Day 01 (research R2): reversing input in the air changes speed at this multiple of the air accel. 1.0 = the old presets.
@export_range(1.0, 4.0, 0.05) var air_brake_mult: float = 1.0

@export_group("Ground")
@export_range(60.0, 400.0, 0.1) var run_speed_px_s: float = 208.0
@export_range(20.0, 240.0, 0.1) var walk_speed_px_s: float = 114.67
@export_range(200.0, 4000.0, 1.0) var ground_accel_px_s2: float = 1226.7
@export_range(200.0, 8000.0, 1.0) var ground_friction_px_s2: float = 1920.0
@export_range(1.0, 1.6, 0.01) var dash_speed_mult: float = 1.15
@export_range(0.2, 1.0, 0.01) var dash_start_frac: float = 0.45
@export_range(0, 24) var dash_f: int = 10
@export_range(0, 16) var skid_f: int = 7
@export_range(0.1, 1.0, 0.01) var run_threshold: float = 0.7
## Reversing input on the ground brakes at this multiple of the ground accel (Crisp 2.0). 1.0 = Demo 2.
@export_range(1.0, 4.0, 0.05) var brake_mult: float = 1.0
## Day 01 Classic: running FASTER than the run speed (after a dash, a dash slash, a run-start burst) bleeds back at least at
## the friction rate, not the slow accel (else a Classic dash slides on for 2 s). Off = the old rule (D2 Port stays ported).
@export var overspeed_bleed: bool = false

@export_group("Forgiveness")
@export_range(0, 12) var coyote_f: int = 5
@export_range(0, 12) var jump_buffer_f: int = 6
@export_range(0, 12) var input_buffer_f: int = 6
@export_range(0, 8) var corner_head_px: int = 4
@export_range(0, 8) var corner_lip_px: int = 3
@export_range(0, 16) var mantle_reach_px: int = 6
@export_range(4, 20) var mantle_f: int = 8
@export_range(0, 30) var drop_through_f: int = 10

## Retired (night 01: the dash replaced the roll). Plain exports (no slider) so data/tuning/hero.tres still loads.
@export var roll_distance_px: float = 120.0
@export var roll_f: int = 16
@export var roll_invuln_start_f: int = 3
@export var roll_invuln_end_f: int = 13
@export var roll_cooldown_f: int = 24

## The dash (night doc 6.3). Constant speed in WHOLE px/frame, then a blend into run speed.
@export_group("Dash")
@export_range(6, 20) var dash_speed_px_f: int = 12
@export_range(6, 20) var dash_len_f: int = 12
@export_range(0, 6) var dash_blend_f: int = 3
@export_range(0, 40) var dash_cd_f: int = 16  ## frames after the dash ends before the next one
@export_range(0, 12) var dash_invuln_f: int = 4
@export_range(6, 24) var dash_tap_f: int = 13  ## double-tap window
@export_range(0, 3) var dash_air_n: int = 1  ## air dashes per airtime
@export_range(4, 20) var dash_jump_px_f: int = 8  ## horizontal speed a dash-jump carries (cap)
@export_range(0, 30) var dash_ghost_f: int = 12  ## frames you keep passing through enemies after a dash attack starts

## Run 12 lane A (GG, 10 Nov: buttery, free movement). Presets inherit these defaults (no .tres lists them). F1 sliders.
@export_group("Run 12 movement")
@export_range(0, 20) var accel_ticks: int = 8  ## ticks from rest to full run speed (F2 MOVE > ACCEL BUILD-UP; 0 = the preset's own accel). Run 11: 3
@export_range(0.0, 1.0, 0.01) var accel_kick_frac: float = 0.25  ## share of the run speed on the first tick (0.25 x 240 = 1 px a tick: he moves on the press tick)
@export_range(1, 20) var turn_ticks: int = 4  ## Run 13 (GG: faster than a start): ticks for a full reversal at run speed (F2 MOVE > SNAP TURNAROUND). Run 12: 9
@export_range(0, 16) var bhop_window_f: int = 6  ## ticks after a landing in which a jump is a bunny hop
@export_range(0.0, 1.0, 0.01) var bhop_keep: float = 0.8  ## a bunny hop keeps this share of the dash-jump speed (and of the last hop's speed: it decays)
@export_range(0, 90) var bhop_after_dash_f: int = 45  ## a landing up to this many ticks after an air dash started counts as landing from it
@export_range(20.0, 200.0, 1.0) var wall_slide_px_s: float = 72.0  ## top fall speed while sliding down a wall
@export_range(0, 20) var wall_slide_ease_f: int = 8  ## ticks from the fall speed he hit the wall with down to the slide speed
@export_range(60.0, 400.0, 1.0) var wall_jump_out_px_s: float = 230.0  ## sideways speed of a wall jump (away from the wall)
@export_range(0.4, 1.2, 0.01) var wall_jump_up_frac: float = 0.9  ## a wall jump's upward speed as a share of the full jump's
@export_range(0, 20) var wall_jump_lock_f: int = 7  ## ticks after a wall jump in which pushing back toward the wall does not steer (never fights the stick)
@export_range(0, 12) var wall_coyote_f: int = 5  ## ticks after leaving a wall in which a jump is still a wall jump
@export_range(0.0, 60.0, 0.5) var wall_cling_slip_px_s: float = 10.0  ## wall-cling gear: slow slip while holding on
@export_range(0, 240) var wall_cling_hold_f: int = 90  ## wall-cling gear: ticks he holds still before the slip starts
@export_range(0, 120) var sprint_after_f: int = 48  ## ticks of running one way on the ground before the sprint (0.8 s)
@export_range(1.0, 1.5, 0.01) var sprint_mult: float = 1.25  ## the sprint's run speed lift (1.25 x 240 = 300 px/s = exactly 5 px a tick: no 4-5-4-5 judder)
@export_range(0, 30) var sprint_ease_f: int = 12  ## ticks the sprint's lift takes to come in
## Run 31 lane S (GG decision 1): walk first, then run, in BEGIN's story and the Forest only (WalkFirst; F2 FEEL > R31 WALK FIRST).
## Presets inherit these defaults (no .tres lists them). F1 sliders with GG's ranges.
@export_group("Run 31 walk first")
@export_range(96.0, 120.0, 1.0) var wf_walk_px_s: float = 120.0  ## the walk a held key starts at (research A: ~55-60 % of the run)
@export_range(180.0, 240.0, 1.0) var wf_run_px_s: float = 210.0  ## the run after the hold (3.5 px a tick; Run 30: 240)
@export_range(0.3, 0.8, 0.01) var wf_hold_s: float = 0.4  ## seconds a direction is held before the run starts
@export_range(0.0, 0.5, 0.01) var wf_ramp_s: float = 0.2  ## seconds from the walk up to the run
@export_range(0.0, 0.3, 0.01) var wf_keep_s: float = 0.15  ## a release or turn this short keeps the run (fights never drop him to walk)
@export_range(10.0, 120.0, 1.0) var float_fall_px_s: float = 36.0  ## the float ability: top fall speed while Jump is held
@export_range(0, 30) var float_ease_f: int = 10  ## ticks from the fall speed down to the float speed
@export_range(0.2, 1.0, 0.01) var float_air_mult: float = 0.6  ## sideways top speed while floating, as a share of the air speed

## Leviathan Line (night doc 9.1.3), whole px/frame like the dash: the hook flies fast, the pull is constant, the
## slingshot adds a small boost along the pull direction. Presets inherit these defaults (no .tres lists them).
@export_group("Grapple")
## Day 01 re-tune (research_terraria 4 and R10): hook 12, range 240 (15 tiles), pull 11, no boost, no cooldown, carry friction 360.
@export_range(6, 24) var grapple_hook_px_f: int = 12  ## hook flight speed
@export_range(64, 320) var grapple_range_px: int = 240  ## 15 tiles: a miss retracts past this
@export_range(6, 20) var grapple_pull_px_f: int = 11  ## constant pull speed (no gravity while pulling)
@export_range(0.0, 6.0, 0.1) var grapple_boost_px_f: float = 0.0  ## added along the pull direction on a jump release (Day 01: none)
@export_range(2, 24) var grapple_arrive_px: int = 8  ## the hand this close to the anchor = arrived (holds)
@export_range(0, 30) var grapple_cd_f: int = 0  ## frames after a throw before the next one (Day 01: a new throw replaces the old hook)
@export_range(0.0, 3600.0, 10.0) var grapple_carry_friction: float = 360.0  ## px/s^2 the release speed bleeds above air speed
@export_range(6, 40) var grapple_retract_px_f: int = 24  ## a missed hook flies home this fast
# Run 06 C (lane C): the BALANCED grapple (GG, 8 Nov: "a lot slower and more balanced"). F1 sliders for the F2 GRAPPLE preset BALANCED (the default).
# The defaults live here in code; data/tuning/hero.tres gets these keys when main allowlists them (see docs/reports/run06/C-s1.md).
@export_range(6.0, 30.0, 0.5) var grapple_throw_px_f: float = 14.0  ## the hook flies this fast, px per tick (14: the 240 px range in 17 ticks, it visibly travels)
@export_range(0.5, 8.0, 0.25) var grapple_pull_start_px_f: float = 2.0  ## the first pull tick, px per tick
@export_range(2.0, 12.0, 0.25) var grapple_pull_max_px_f: float = 5.5  ## the pull eases up to this, px per tick (330 px/s)
@export_range(0.05, 1.0, 0.05) var grapple_pull_accel_px_f: float = 0.25  ## px per tick the pull speeds up every tick
@export_range(0.0, 64.0, 2.0) var grapple_ease_out_px: float = 24.0  ## the pull slows down over the last this many px before the anchor
@export_range(0.5, 4.0, 0.25) var grapple_end_px_f: float = 1.0  ## the slowest the pull gets while easing down, px per tick
@export_range(0, 30) var grapple_keep_f: int = 12  ## ticks a release keeps all its speed (the old feel: 24)
@export_range(0.0, 20.0, 0.5) var grapple_release_cap_px_f: float = 7.0  ## a release never leaves faster than this, px per tick (0 = no cap)
@export_range(0.0, 6.0, 0.5) var grapple_jump_boost_px_f: float = 1.0  ## px per tick added when you jump off the rope (the old feel: 3)

@export_group("Pogo")
@export_range(0.5, 3.0, 0.01) var pogo_height_bodies: float = 1.25

@export_group("Hazards")
@export_range(0, 5) var hazard_damage: int = 1
@export_range(0, 60) var hazard_freeze_f: int = 12

@export_group("Hit-stop")
@export_range(0.0, 20.0, 0.01) var hitstop_base: float = 5.0
@export_range(0.0, 2.0, 0.0001) var hitstop_k: float = 0.3846
@export_range(0, 10) var hitstop_min: int = 3
@export_range(1, 60) var hitstop_cap: int = 30
@export var hitstop_tier_mult: PackedFloat32Array = PackedFloat32Array([0.75, 1.0, 1.1, 1.25])

## property name -> where the value came from (port_tuning.py writes these).
@export var sources: Dictionary[StringName, String] = {}

# ---- derived (solved by derive(); never typed, never saved as tuning) ----
var gravity: float = 0.0  ## rise gravity, px/s^2
var fall_gravity: float = 0.0
var max_fall: float = 0.0
var jump_speed: float = 0.0  ## full hop takeoff speed, px/s (positive = up)
var short_hop_speed: float = 0.0
var double_jump_speed: float = 0.0
var pogo_speed: float = 0.0
var air_speed: float = 0.0
var air_accel: float = 0.0
var air_friction: float = 0.0
var apex_px: float = 0.0
var short_hop_px: float = 0.0
var rise_speed: float = 0.0  ## sustained rise speed px/s (jump_sustain_f > 0), else 0
var dj_sustain_f: int = 0  ## sustained-rise frames of the Bottled Sigh air jump (apex = double_jump_frac x the full apex)
var full_airtime_f: float = 0.0  ## airtime of the held full jump (an output in the sustained mode)
var derived_ok: bool = false


## Simulates one hop with the hero's exact integrator. Frame 1 moves by the
## takeoff speed; later frames add gravity first (rise g going up, fall g going
## down, x apex_hang near the apex while held), cap the fall, then move.
## Returns Vector2(airtime frames as a fraction, apex px).
static func sim_hop(v0: float, g: float, fg: float, cap: float, hang_v: float, hang_mult: float) -> Vector2:
	var y: float = 0.0
	var v: float = v0
	var apex: float = 0.0
	for n: int in range(1, 900):
		if n > 1:
			var grav: float = g if v > 0.0 else fg
			if absf(v) < hang_v:
				grav *= hang_mult
			v = maxf(v - grav * DT, -cap)
		var ny: float = y + v * DT
		if n > 1 and ny <= 0.0:
			return Vector2(float(n - 1) + y / maxf(y - ny, 0.000001), apex)
		y = ny
		apex = maxf(apex, y)
	return Vector2(900.0, apex)


## The sustained jump with the hero's exact integrator: frame 1 moves by v0, frames 2..min(sustain, held) keep v0 (no gravity),
## then gravity as in sim_hop (no apex hang in this mode). Returns Vector2(airtime frames as a fraction, apex px).
static func sim_sustain(v0: float, sustain: int, held: int, g: float, fg: float, cap: float) -> Vector2:
	var y: float = 0.0
	var v: float = v0
	var apex: float = 0.0
	var keep: int = mini(sustain, held)
	for n: int in range(1, 900):
		if n > 1:
			if n <= keep:
				v = v0
			else:
				v = maxf(v - (g if v > 0.0 else fg) * DT, -cap)
		var ny: float = y + v * DT
		if n > 1 and ny <= 0.0:
			return Vector2(float(n - 1) + y / maxf(y - ny, 0.000001), apex)
		y = ny
		apex = maxf(apex, y)
	return Vector2(900.0, apex)


## Takeoff speed whose discrete apex equals height (bisection on sim_hop).
static func speed_for_apex(height: float, g: float, fg: float, cap: float, hang_v: float, hang_mult: float) -> float:
	var lo: float = 0.0
	var hi: float = sqrt(2.0 * g * maxf(height, 0.0)) * 2.0 + 1.0
	for i: int in 50:
		var mid: float = (lo + hi) * 0.5
		if sim_hop(mid, g, fg, cap, hang_v, hang_mult).y < height:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## Solves gravity + jump speeds from the airtimes and the apex height.
## Full hop: apex = fh_height_bodies x body_px and airtime = fh_airtime_f
## (the +0.5 makes the whole-frame count the one that is measured), with the
## apex hang on (jump held). Short hop: same gravity, airtime sh_airtime_f,
## no hang (jump released).
# R58F begin
## Run 58 F (lane F item 1: the hero's build at every room's cut): derive() is a pure function of this resource's values (bisection over
## sim_hop: ~25 ms, run by every new hero, i.e. at every scene change). Its result is kept by the values it started from and handed back
## whole (every script variable as derive_fresh() left it); the numbers are the same numbers (tests/r58_f_hero_cache_test.gd).
static var _r58f_memo: Dictionary = {}


func derive() -> void:
	var key: String = _r58f_key()
	var hit: Variant = _r58f_memo.get(key, null)
	if hit is Dictionary:
		for k: String in (hit as Dictionary):
			var v: Variant = (hit as Dictionary)[k]
			set(StringName(k), v.duplicate() if (v is Array or v is Dictionary or v is PackedFloat32Array) else v)
		return
	derive_fresh()
	var after: Dictionary = {}
	for pr: Dictionary in get_property_list():
		if int(pr.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v2: Variant = get(StringName(String(pr["name"])))
			after[String(pr["name"])] = v2.duplicate() if (v2 is Array or v2 is Dictionary or v2 is PackedFloat32Array) else v2
	_r58f_memo[key] = after


func _r58f_key() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for pr: Dictionary in get_property_list():
		if int(pr.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			parts.append("%s=%s" % [String(pr["name"]), var_to_str(get(StringName(String(pr["name"]))))])
	return "|".join(parts)


static func r58f_forget() -> void:
	_r58f_memo.clear()
# R58F end


func derive_fresh() -> void:  # R58F: was derive() (its body unchanged); derive() above hands back a kept result or calls this
	var h: float = fh_height_bodies * body_px
	rise_speed = 0.0
	dj_sustain_f = 0
	if jump_sustain_f > 0:
		_derive_sustained(h)
		_derive_common()
		return
	var target: float = float(fh_airtime_f) + 0.5
	var lo: float = 0.05
	var hi: float = 3.0
	var g: float = 0.0
	var fg: float = 0.0
	var cap: float = 0.0
	var v_full: float = 0.0
	for i: int in 48:
		var t: float = (lo + hi) * 0.5
		g = 2.0 * h / (t * t)
		fg = g * fall_gravity_mult
		cap = fg * float(frames_to_max_fall) * DT
		v_full = speed_for_apex(h, g, fg, cap, apex_hang_speed_px_s, apex_hang_gravity_mult)
		if sim_hop(v_full, g, fg, cap, apex_hang_speed_px_s, apex_hang_gravity_mult).x < target:
			lo = t
		else:
			hi = t
	gravity = g
	fall_gravity = fg
	max_fall = cap
	jump_speed = v_full
	apex_px = sim_hop(v_full, g, fg, cap, apex_hang_speed_px_s, apex_hang_gravity_mult).y
	var st: float = float(sh_airtime_f) + 0.5
	var vlo: float = 1.0
	var vhi: float = v_full
	for i: int in 48:
		var vm: float = (vlo + vhi) * 0.5
		if sim_hop(vm, g, fg, cap, 0.0, 1.0).x < st:
			vlo = vm
		else:
			vhi = vm
	short_hop_speed = (vlo + vhi) * 0.5
	short_hop_px = sim_hop(short_hop_speed, g, fg, cap, 0.0, 1.0).y
	double_jump_speed = speed_for_apex(h * double_jump_frac, g, fg, cap, apex_hang_speed_px_s, apex_hang_gravity_mult)
	full_airtime_f = sim_hop(v_full, g, fg, cap, apex_hang_speed_px_s, apex_hang_gravity_mult).x
	_derive_common()


## Pogo and air numbers (both jump modes).
func _derive_common() -> void:
	pogo_speed = speed_for_apex(pogo_height_bodies * body_px, gravity, fall_gravity, max_fall, 0.0, 1.0)
	air_speed = air_to_run_ratio * run_speed_px_s
	air_accel = air_speed / (maxf(float(frames_to_full_drift), 1.0) * DT)
	air_friction = air_accel * air_friction_frac
	derived_ok = true


## The sustained jump (Classic): rise speed = jump_sustain_px_f, gravity solved so the held jump's apex is `h`, max fall =
## fall gravity x frames_to_max_fall. A tap rises for 1 frame (short_hop_*). The air jump keeps the same rise speed for
## fewer frames so its apex is double_jump_frac of the full one.
func _derive_sustained(h: float) -> void:
	var v: float = float(jump_sustain_px_f) * 60.0
	var s: int = jump_sustain_f
	var lo: float = 10.0
	var hi: float = 40000.0
	for i: int in 64:
		var gm: float = (lo + hi) * 0.5
		var fgm: float = gm * fall_gravity_mult
		if sim_sustain(v, s, s, gm, fgm, fgm * float(frames_to_max_fall) * DT).y > h:
			lo = gm  # the apex is too high: more gravity
		else:
			hi = gm
	gravity = (lo + hi) * 0.5
	fall_gravity = gravity * fall_gravity_mult
	max_fall = fall_gravity * float(frames_to_max_fall) * DT
	rise_speed = v
	jump_speed = v
	short_hop_speed = v
	double_jump_speed = v
	var full: Vector2 = sim_sustain(v, s, s, gravity, fall_gravity, max_fall)
	apex_px = full.y
	full_airtime_f = full.x
	short_hop_px = sim_sustain(v, s, 1, gravity, fall_gravity, max_fall).y
	var best: int = 1
	var best_err: float = INF
	for k: int in range(1, s + 1):
		var err: float = absf(sim_sustain(v, k, k, gravity, fall_gravity, max_fall).y - apex_px * double_jump_frac)
		if err < best_err:
			best_err = err
			best = k
	dj_sustain_f = best


## Speed that reaches `height` px higher than here (Demo 2 _v0), for the
## short-hop grace conversion after takeoff.
func speed_for_height(height: float) -> float:
	return maxf(sqrt(2.0 * gravity * maxf(height, 0.0)) - 0.5 * gravity * DT, 0.0)


## Per-entity hit-stop frames for a hit (Demo 2 formula, ported).
func hitstop_frames(damage: float, tier: int) -> int:
	var t: int = clampi(tier, 1, hitstop_tier_mult.size())
	var f: float = (hitstop_base + damage * hitstop_k) * hitstop_tier_mult[t - 1]
	return clampi(int(floor(f)), hitstop_min, hitstop_cap)


## Distance of one dash in px for a given end speed (px/f), summed tick by tick like Hero._dash_speed_at.
func dash_distance_px(end_px_f: float) -> float:
	var n: int = maxi(dash_len_f, 2)
	var blend: int = clampi(dash_blend_f, 0, n - 1)
	var total: float = 0.0
	for f: int in n:
		var v: float = float(dash_speed_px_f)
		if f >= n - blend and blend > 0:
			v = lerpf(float(dash_speed_px_f), end_px_f, float(f - (n - blend) + 1) / float(blend))
		total += v
	return total


func derived_summary() -> Dictionary:
	return {
		"gravity": gravity, "fall_gravity": fall_gravity, "max_fall": max_fall,
		"jump_speed": jump_speed, "short_hop_speed": short_hop_speed,
		"double_jump_speed": double_jump_speed, "pogo_speed": pogo_speed,
		"air_speed": air_speed, "air_accel": air_accel, "air_friction": air_friction,
		"apex_px": apex_px, "short_hop_px": short_hop_px,
		"rise_speed": rise_speed, "dj_sustain_f": dj_sustain_f, "full_airtime_f": full_airtime_f,
	}
