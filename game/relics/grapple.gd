class_name Grapple
extends Node
## Leviathan Line (night doc 9.1.3), Terraria-like. The relic id is "line".
##   * press the grapple key (E, middle mouse, right trigger; Day 01: E, was U): the hook flies from the chest at 12 px/f toward the MOUSE
##     (Day 02: always, the hero's InputSampler says where the mouse or the right stick points, live or from a tape's "mouse" spans);
##     before the mouse has ever moved: one of 8 directions from the held keys (none held = up and forward). It shape-casts every tick
##     and latches on a solid tile or a node in group "grapple_ring"; a miss retracts past `grapple_range_px` (240 = 15 tiles).
##     A new throw REPLACES the old hook, also while it is still flying (Day 01, research R10; no cooldown).
##   * latched: hero.state == &"grapple". Latching gives back the air dash and the Bottled Sigh air jump and resets the fall (R10).
##     PULL = no gravity, a constant `grapple_pull_px_f` (11, as whole pixels per frame) toward the anchor. HOLD (hang) at the anchor
##     until you jump, drop (down) or throw again. Dash and attack cancel the pull and hand over the momentum.
##   * release with JUMP: from a pull the current velocity is kept (`grapple_boost_px_f`, now 0, adds nothing); from a hold it is a
##     plain full jump. THE JUMP OFF A HOOK IS FREE: it never uses up the Bottled Sigh air jump (rule, night 01 E2).
##   * after a release the speed bleeds at `grapple_carry_friction` (not the air friction) until it is back to air speed, a landing,
##     a wall or a dash: the momentum is kept (no dead stop, the night doc's "grapple into fall").
## The rope is a 1 px Bresenham line from the hand socket to the hook (GrappleRope, whole pixels, palette colours, never rotated),
## the hook head is one of 16 pre-rendered angle drawings, the latch is a small pixelfx spark.
## Night 02 A2 (GG note 7): tiles and one-way platforms are anchors too, and a hook up in the air is a SWING: the pull stops when the
##     hand is `grapple_swing_len` px from the anchor, then the hero swings on a rope of that length (a pendulum under the fall gravity;
##     left / right pump it), and a jump lets go with the swing's speed. Rings keep the exact hang. `grapple_swing_len` 0 = no swing.
## `phase`: none | throw (hook flying) | pull | hold | retract (a miss flying home) | release (a few ticks after, for the art).

signal thrown(from: Vector2, dir: Vector2)
signal latched(anchor: Vector2, kind: StringName)
signal missed(at: Vector2)
signal released(how: StringName, v: Vector2)

const PHASE_NONE: StringName = &"none"
const PHASE_THROW: StringName = &"throw"
const PHASE_PULL: StringName = &"pull"
const PHASE_HOLD: StringName = &"hold"
const PHASE_RETRACT: StringName = &"retract"
const PHASE_RELEASE: StringName = &"release"
const RELEASE_F: int = 6  ## ticks `phase` reads "release" after a release (the art's 2-3 drawings)
const HOOK_R: float = 2.0
const RING_GROUP: StringName = &"grapple_ring"
const PULL_OFFSET: Vector2 = Vector2(0.0, -30.0)  ## the chest: where the hook starts and what "the hand reaches the anchor" measures
const FX_LATCH: StringName = &"relic_hook_latch"
const FX_LATCH_STEEL: StringName = &"dash_hook_latch"  # Run 22 (GG: gold means parry only): the steel and white latch the hook dash already uses; the old sheet is Ichor gold
const SFX_THROW: StringName = &"sfx_swing_light_01"
const SFX_LATCH: StringName = &"sfx_block_chip_01"
const SFX_RELEASE: StringName = &"sfx_move_jump_01"
## Night 02 A2 (GG note 7): the hook catches solid tiles AND one-way platforms (a one-way shape is solid to a shape query from any side),
## so a platform, its underside or its edge is an anchor like any tile. A moving platform carries the anchor with it.
const HOOK_MASK: int = Actor.L_WORLD | Actor.L_ONEWAY
const THROW_STATES: Array[StringName] = [&"idle", &"walk", &"run_start", &"run", &"skid", &"land", &"air", &"pogo", &"grapple"]
## Run 03 A3 (GG, 8 Nov: "grapple like Terraria, and you must be able to grapple while attacking"): the throw also goes off in the middle of a move.
const THROW_STATES_V2: Array[StringName] = [&"idle", &"walk", &"run_start", &"run", &"skid", &"land", &"air", &"pogo", &"grapple", &"attack"]
## Run 03 A3: the ways of letting go that keep ALL the speed for `keep_f` frames (a hit or a hazard keeps its own knockback).
const KEEP_HOW: Array[StringName] = [&"jump", &"drop", &"lost", &"rehook"]
const TAB: String = "GRAPPLE"
## Run 06 C0 (GG, 8 Nov: "the grapple needs to be a lot slower and more balanced", the pull "is way too fast"): F2 GRAPPLE > GRAPPLE PRESET.
##   BALANCED (the default): the hook flies 14 px/tick (it visibly travels), the pull starts at 2 px/tick and eases up to 5.5 px/tick, eases
##     down over the last 24 px, and letting go keeps its speed for 12 ticks, capped at 7 px/tick (the numbers are TuningData fields, F1).
##   SLOW: the same shape, slower (all numbers in PRESET_SLOW below).   OLD: the Run 03 A3 feel (30 / 8 -> 20 px/tick), its numbers are the
##   a3_* rows of this tab. The A/B switch NEW GRAPPLE FEEL (a3_grapple_v2) still picks the even older Night 02 grapple.
const PRESET_SLOW: int = 0
const PRESET_BALANCED: int = 1
const PRESET_OLD: int = 2
const PRESET_TERRARIA: int = 3
const PRESET_NAMES: Array[String] = ["SLOW", "BALANCED", "OLD", "TERRARIA"]
## Run 07 main (GG, 9 Nov: "grapple needs to function and feel exactly like terraria grapple ... similar snappy feel but also let go and it
## maintains momentum"). F2 GRAPPLE > GRAPPLE STYLE, default TERRARIA (a new row, so GG's saved GRAPPLE PRESET does not hide it). The numbers
## are Terraria's documented hook stats in its own units, which are ours too (16 px tiles, 60 ticks a second): the base Grappling Hook flies
## 11.5 px/tick with an 18.75-tile (300 px) reach, mid hooks 13-14; the pull is a constant ~11 px/tick straight at the hook (no ramp, no ease),
## you hang still at the hook (no swing), a jump lets go with a normal jump and keeps the sideways speed, letting go mid-pull keeps ALL the
## speed (no cap). Behaviour only; no Terraria code (CLAUDE.md guardrail). Sources: terraria.wiki.gg Hooks table.
const TERRARIA_SET: Dictionary[StringName, float] = {&"start": 11.0, &"max": 11.0, &"accel": 0.0, &"ease": 0.0, &"end": 1.0,
	&"keep": 20.0, &"cap": 0.0, &"boost": 0.0}
const TERRARIA_RANGE_PX: float = 300.0
const TERRARIA_RETRACT_PX_F: float = 16.0
const SLOW_SET: Dictionary[StringName, float] = {&"throw": 11.0, &"start": 1.5, &"max": 3.5, &"accel": 0.15, &"ease": 24.0, &"end": 1.0,
	&"keep": 8.0, &"cap": 4.5, &"boost": 0.0}

var hero: Hero
var phase: StringName = PHASE_NONE
var hook_pos: Vector2 = Vector2.ZERO
var hook_dir: Vector2 = Vector2.RIGHT
var anchor: Vector2 = Vector2.ZERO
var anchor_kind: StringName = &""  ## tile | platform (a one-way platform) | ring
var anchor_node: Node2D = null
var _ring_node_held: bool = false  ## Run 24 A3: latched on a ring node (it can be freed under him: the Pilgrim's ward hook)
var swinging: bool = false  ## the hold is a pendulum around the anchor (Night 02 A2)
var swing_theta: float = 0.0  ## radians from straight down, + = hand to the right of the anchor
var swing_omega: float = 0.0  ## rad/s
var swing_len_now: float = 0.0  ## the rope length of this swing, px
var swings: int = 0  ## swings started (tests)
var anchor_body: Node2D = null  ## the body the hook is stuck in (a moving platform carries the anchor): null for a still tile
## Run 12 A3 (GG shots 6-7: "to a wall it bugs out, with no wall-hug animation. On a platform it still looks wonky"): what a still HOLD hangs
## from: &"wall" (the hook is in a wall's side face: he hugs the wall upright, hand up on the rope, facing it), &"ledge" (under a platform or a
## ledge: he hangs BELOW it, hands up at the hook, never with his head through the plank), &"" (pulling, swinging, a ring).
## Hero.move_state = grapple_hang_wall / grapple_hang_ledge. F2 GRAPPLE > HANG POSES OFF = the Run 11 hold.
var hang_kind: StringName = &""
var hang_side: int = 0  ## the wall's side for a wall hang (+1 = the wall is to his right)
var _anchor_off: Vector2 = Vector2.ZERO
var pull_dir: Vector2 = Vector2.UP
var carry: bool = false  ## after a release: the speed bleeds at the carry friction
var slings_launched: int = 0  ## Run 13 E: real slingshots (`slingshots` counts every jump off the rope)
var _arrive_tick: int = -1000  ## Run 13 E: the hero tick he reached the hook
var keep_until: int = -1  ## Run 03 A3: until this hero tick a release keeps ALL its velocity (no friction, no air control)
var pull_speed_now: float = 0.0  ## Run 03 A3: px per tick of this tick's pull (the pull accelerates; tests read it)
var pulled_px: float = 0.0  ## px the hand has been pulled since the latch (tests: the time to cover 120 px)
var aim_point: Variant = null  ## a world point a test or a tape aims at (null = keys / mouse / stick)
var throws: int = 0
var latches: int = 0
var misses: int = 0
var releases: int = 0
var rehooks: int = 0
var slingshots: int = 0
var last_release: Dictionary = {}  ## {how, from, vx, vy, speed, boost, tick}
var rope: GrappleRope
var sfx_log: Array[StringName] = []

var _skip_ring: Node2D = null  ## a re-hook from a ring must not latch the same ring again
# R63K begin
var r63k_pend: int = 0  ## Run 63 K: ticks a press of E still waits for a ring coming into reach (R63Grapple.buffer)
# R63K end
var _travelled: float = 0.0
var _ready_tick: int = 0
var _release_until: int = -1
var _prev_pos: Vector2 = Vector2.ZERO
var _pulled: int = 0
var _still: int = 0
var _best_d: float = INF  ## the closest the hand has been to the anchor this pull
var _stall: int = 0  ## ticks the hand has not got closer (a ceiling the head hit: the pull used to wobble 1 px for ever)
var _base_step: Vector2 = Vector2.ZERO  ## the whole-pixel pull step in force: kept until the hero drifts REAIM_OFF_PX off its line
var _seg_start: Vector2 = Vector2.ZERO  ## the pull point where _base_step was chosen
var _seg_dir: Vector2 = Vector2.UP  ## the straight line from _seg_start to the anchor
var step_changes: int = 0  ## how often the pull step changed after the first one, this latch (tests and the arrive event read it)
var _shape: CircleShape2D = CircleShape2D.new()

const REAIM_OFF_PX: float = 2.0  ## the pull step is re-aimed only when the next step would end this far off its straight line
const STEP_LEN_TOL: float = 0.75  ## a whole-pixel pull step is within this many px of grapple_pull_px_f


func setup(h: Hero) -> void:
	hero = h
	_shape.radius = HOOK_R
	F2Tunables.add_number(TAB, &"grapple_swing_len", "SWING ROPE LENGTH", "px of rope when you swing from a tile or platform (0 = no swing, you just hang)", 0.0, 120.0, 8.0, 48.0)
	F2Tunables.add_number(TAB, &"grapple_swing_push", "SWING PUSH", "how hard left and right pump the swing", 0.0, 16.0, 1.0, 6.0)
	register_f2()


## Run 03 A3, F2 tab GRAPPLE (section PLAYER). The first switch is the A/B: ON = the Terraria feel, OFF = the Night 02 grapple exactly.
static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"grapple_style", "GRAPPLE STYLE", "0 TERRARIA (default, GG 9 Nov: a fast throw, a constant snappy pull straight to the hook, you hang still at the hook, jump or let go mid-pull and you keep ALL your speed), 1 RUN 06 (the GRAPPLE PRESET row below picks SLOW / BALANCED / OLD)", 0.0, 1.0, 1.0, 0.0)
	F2Tunables.add_number(TAB, &"grapple_t_throw", "TERRARIA THROW SPEED", "px per tick the hook flies (Terraria: 11.5 for the first hook, 13-14 for the mid hooks)", 8.0, 24.0, 0.5, 14.0)
	F2Tunables.add_number(TAB, &"grapple_t_pull", "TERRARIA PULL SPEED", "px per tick of the constant pull (Terraria: about 11 for most hooks, faster for late ones)", 6.0, 20.0, 0.5, 11.0)
	F2Tunables.add_number(TAB, &"grapple_preset", "GRAPPLE PRESET", "0 SLOW, 1 BALANCED (default: starts at 2 px/tick, eases up to 5.5, eases down over the last 24 px, keeps some speed on release), 2 OLD (the fast Run 03 grapple, its numbers are the rows below)", 0.0, 2.0, 1.0, 1.0)
	F2Tunables.add_toggle(TAB, &"a3_grapple_v2", "NEW GRAPPLE FEEL", "ON: a fast throw, a pull that speeds up, and letting go keeps ALL your speed. OFF: the Night 02 grapple", true)
	F2Tunables.add_number(TAB, &"a3_throw_px_f", "THROW SPEED", "px per tick the hook flies (30 = 120 px away in 4 ticks; the old hook flew 12)", 8.0, 48.0, 2.0, 30.0)
	F2Tunables.add_number(TAB, &"a3_pull_accel", "PULL ACCEL", "px per tick that the pull speeds up every tick (higher = snaps harder)", 0.0, 10.0, 0.5, 4.0)
	F2Tunables.add_number(TAB, &"a3_pull_max", "MAX PULL SPEED", "px per tick the pull tops out at (20 = 1200 px/s; the old pull was a flat 11)", 8.0, 40.0, 1.0, 20.0)
	F2Tunables.add_number(TAB, &"a3_keep_f", "KEEP SPEED AFTER LETTING GO (F)", "frames after a jump, drop or lost hook where your speed is not touched at all (24 = 0.4 s), then normal air control", 0.0, 60.0, 2.0, 24.0)
	F2Tunables.add_number(TAB, &"a3_jump_boost", "JUMP RELEASE BOOST", "px per tick added along your movement when you jump off the rope", 0.0, 8.0, 0.5, 3.0)
	F2Tunables.add_toggle(TAB, &"a3_attack_hooked", "ATTACK WHILE HOOKED", "ON: attack, aim, cast and throw the hook again while pulling or swinging, and the hook stays. OFF: an attack lets go (old)", true)
	F2Tunables.add_number(TAB, &"a3_pull_start", "PULL START SPEED", "px per tick of the first pull tick, before it speeds up", 2.0, 24.0, 1.0, 8.0)
	F2Tunables.mark_advanced(&"a3_pull_start")
	F2Tunables.mark_advanced(&"a3_keep_f")


static func v2() -> bool:
	return F2Tunables.get_b(&"a3_grapple_v2", true)


## True when a move may run while the rope holds (the new switch pair is on).
static func hooked_attacks() -> bool:
	return F2Tunables.get_b(&"a3_grapple_v2", true) and F2Tunables.get_b(&"a3_attack_hooked", true)


## The grapple preset in force: 3 TERRARIA (default, GRAPPLE STYLE 0), else GRAPPLE PRESET's 0 SLOW, 1 BALANCED, 2 OLD.
static func preset() -> int:
	if roundi(F2Tunables.get_f(&"grapple_style", 0.0)) == 0:
		return PRESET_TERRARIA
	return clampi(roundi(F2Tunables.get_f(&"grapple_preset", 1.0)), PRESET_SLOW, PRESET_OLD)


static func terraria() -> bool:
	return preset() == PRESET_TERRARIA


## How far the hook flies before it comes back, px.
func range_px() -> float:
	return (TERRARIA_RANGE_PX if (terraria() and v2()) else float(hero.tuning.grapple_range_px)) * R38Nodes.reach_mult()  # Run 38 U: the REACH node (x1.3 once bought)


## One number of the active preset (keys: throw, start, max, accel, ease, end, keep, cap, boost). BALANCED reads the hero's TuningData (F1),
## OLD the a3_* rows of this F2 tab, SLOW the table above.
func num(key: StringName) -> float:
	return _num_base(key) * (R38Nodes.pull_mult() if (key == &"start" or key == &"max") else 1.0)  # Run 38 U: the PULL node (x1.35 once bought)


func _num_base(key: StringName) -> float:
	match preset():
		PRESET_TERRARIA:
			match key:
				&"throw": return F2Tunables.get_f(&"grapple_t_throw", 14.0)
				&"start", &"max": return F2Tunables.get_f(&"grapple_t_pull", 11.0)
			return float(TERRARIA_SET.get(key, 0.0))
		PRESET_SLOW:
			return SLOW_SET[key]
		PRESET_OLD:
			match key:
				&"throw": return F2Tunables.get_f(&"a3_throw_px_f", 30.0)
				&"start": return F2Tunables.get_f(&"a3_pull_start", 8.0)
				&"max": return F2Tunables.get_f(&"a3_pull_max", 20.0)
				&"accel": return F2Tunables.get_f(&"a3_pull_accel", 4.0)
				&"ease": return 0.0
				&"end": return 1.0
				&"keep": return F2Tunables.get_f(&"a3_keep_f", 24.0)
				&"cap": return 0.0
				&"boost": return F2Tunables.get_f(&"a3_jump_boost", 3.0)
	var t: TuningData = hero.tuning
	match key:
		&"throw": return t.grapple_throw_px_f
		&"start": return t.grapple_pull_start_px_f
		&"max": return t.grapple_pull_max_px_f
		&"accel": return t.grapple_pull_accel_px_f
		&"ease": return t.grapple_ease_out_px
		&"end": return t.grapple_end_px_f
		&"keep": return float(t.grapple_keep_f)
		&"cap": return t.grapple_release_cap_px_f
		&"boost": return t.grapple_jump_boost_px_f
	return 0.0


## Speed of the hook in flight, px per tick.
func hook_speed() -> float:
	return num(&"throw") if v2() else float(hero.tuning.grapple_hook_px_f)


## The pull speed on the n-th pull tick (0-based), px per tick: start + accel * n up to the max (new), else the flat tuning value (old).
func pull_speed_at(n: int) -> float:
	if not v2():
		return float(hero.tuning.grapple_pull_px_f)
	return minf(num(&"max"), num(&"start") + num(&"accel") * float(n))


## Run 06 C0: the pull slows down over the last `ease` px before the stop: the speed falls in proportion to the distance left (never under
## `end`, never above `speed`). OLD has no ease (0).
func eased(speed: float, left: float) -> float:
	var ease_px: float = num(&"ease")
	if not v2() or ease_px <= 0.0 or left >= ease_px:
		return speed
	return minf(speed, maxf(num(&"end"), speed * maxf(left, 0.0) / ease_px))


## True for `a3_keep_f` ticks after a release: Hero._air_drift leaves the velocity alone.
func keeping() -> bool:
	return hero != null and hero.tick < keep_until


func enabled() -> bool:
	# R63H begin
	if R63Hex.sealed() == &"grapple":
		return false  # Run 63 H (B4): the Headmaster's hex seals the grapple for 12 s (&"" outside his fight)
	# R63H end
	return hero != null and hero.relics.has(&"line") and Progression.unlocked(&"grapple")  # Run 11 D: Chapter 1 gate (FREE MODE ON = open)


## True while the rope holds the hero (pull or hold): hero.state is &"grapple".
func attached() -> bool:
	return phase == PHASE_PULL or phase == PHASE_HOLD


func flying() -> bool:
	return phase == PHASE_THROW or phase == PHASE_RETRACT


func pull_point() -> Vector2:
	return hero.global_position + PULL_OFFSET


# ------------------------------------------------------------------ aim
## Order: a tape's world point ("aim"), `aim_point` (tests), the mouse / right stick the InputSampler reports (Day 02), middle
## mouse, the raw right stick, then 8 directions from the held keys (none held = up and forward).
func aim_vector() -> Vector2:
	var origin: Vector2 = pull_point()
	var p: Variant = _tape_aim()
	if p == null:
		p = aim_point
	if p is Vector2:
		var d: Vector2 = (p as Vector2) - origin
		if d.length() > 1.0:
			return d.normalized()
	var smp: InputSampler = hero.input
	if smp.aim_analog:
		if smp.aim_source == &"mouse":
			var to_mouse: Vector2 = hero.global_position + InputSampler.CHEST + smp.aim_offset - origin
			if to_mouse.length() > 1.0:
				return to_mouse.normalized()
		elif smp.aim_offset.length() > 1.0:
			return smp.aim_offset.normalized()  # the right stick: a direction only
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		var m: Vector2 = hero.get_global_mouse_position() - origin
		if m.length() > 1.0:
			return m.normalized()
	var stick: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.5:
		return stick.normalized()
	var dx: int = hero.input.dir_x()
	var dy: int = 0
	if hero.input.move_y < -0.5:
		dy = -1
	elif hero.input.down_held():
		dy = 1
	if dx == 0 and dy == 0:
		return Vector2(hero.facing, -1.0).normalized()  # default: up and forward
	return Vector2(dx, dy).normalized()


# R61B begin
## Run 61 B (the ring snap): the world point he points at, when there is one (a tape's or a test's point, the mouse), else INF (keys, a stick).
func _r61b_cursor() -> Vector2:
	var p: Variant = _tape_aim()
	if p == null:
		p = aim_point
	if p is Vector2:
		return p as Vector2
	var smp: InputSampler = hero.input
	if smp.aim_analog and smp.aim_source == &"mouse":
		return hero.global_position + InputSampler.CHEST + smp.aim_offset
	return Vector2.INF
# R61B end


## A tape can aim: "aim": [[from_frame, to_frame, world_x, world_y], ...]
func _tape_aim() -> Variant:
	if not Bridge.playing or not Bridge.tape.has("aim"):
		return null
	for span: Array in (Bridge.tape["aim"] as Array):
		if Bridge.frame >= int(span[0]) and Bridge.frame < int(span[1]):
			return Vector2(float(span[2]), float(span[3]))
	return null


## Index 0..15 of the hook-head drawing for a direction: 0 = right, clockwise on screen in steps of 22.5 degrees.
static func angle_index(dir: Vector2) -> int:
	return posmod(roundi(atan2(dir.y, dir.x) / (TAU / 16.0)), 16)


# ------------------------------------------------------------------ per tick (hero._tick, before its state machine)
func tick() -> void:
	if hero == null:
		return
	if not enabled():
		# R63K begin
		r63k_pend = 0  # a sealed / lost hook drops a held press (it never fires 12 s later)
		# R63K end
		if phase != PHASE_NONE:
			cancel(&"relic_off")
			if hero.state == &"grapple":
				hero.set_state(&"air")
		return
	if phase == PHASE_RELEASE and hero.tick >= _release_until:
		phase = PHASE_NONE
	var want: bool = hero.input.buffered(&"grapple", hero.tuning.input_buffer_f)
	# R63K begin
	if R63Grapple.on():
		want = R63Grapple.buffer(self, want)  # Run 63 K (FEEL > R63 COMBAT): a press just before a ring comes into reach waits 8 ticks for it
	# R63K end
	# Day 01 (R10): a new throw replaces the old hook, even one still in flight (it simply starts again from the chest)
	var throw_states: Array[StringName] = THROW_STATES_V2 if hooked_attacks() else THROW_STATES
	if want and hero.tick >= _ready_tick and hero.state in throw_states:
		hero.input.consume(&"grapple")
		if attached():
			rehooks += 1
			_skip_ring = anchor_node
			release(&"rehook")
			hero.leave_grapple()
		_throw()
	if phase == PHASE_THROW:
		_fly()
	elif phase == PHASE_RETRACT:
		_reel_tick()
		if reel_target == null:
			_retract()
	else:
		_reel_tick()


func _throw() -> void:
	var d: Vector2 = aim_vector()
	# R61B begin
	d = R61BFeel.ring_snap(hero.get_tree(), pull_point(), d, _r61b_cursor(), range_px(), _skip_ring)  # GG 13:36: a little off a ring still takes it (R61 FEEL; OFF: d as is)
	# R61B end
	hook_dir = d
	hook_pos = pull_point().round()
	_travelled = 0.0
	phase = PHASE_THROW
	throws += 1
	_ready_tick = hero.tick + hero.tuning.grapple_cd_f
	_sfx(SFX_THROW)
	_event(&"throw", {"dx": snappedf(d.x, 0.001), "dy": snappedf(d.y, 0.001)})
	thrown.emit(hook_pos, d)
	_emit_events(&"hero_grapple_thrown", [hook_pos, d])
	_emit_events(&"hook_fired", [hook_pos, d])  # Run 16 (contract signal): the hook left his hand; lane B's throw pose starts on it
	_ensure_rope()
	_fly()  # the hook already moves on the tick it is thrown


## One tick of hook flight: shape-cast the step against solid tiles and test it against the rings; latch on the nearer.
func _fly() -> void:
	var speed: float = hook_speed()
	var step: Vector2 = hook_dir * speed
	var left: float = range_px() - _travelled
	if left < speed:
		step = hook_dir * maxf(left, 0.0)
	var t_tile: float = INF  # fraction of the step where a tile stops the hook
	var space: PhysicsDirectSpaceState2D = hero.get_world_2d().direct_space_state
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _shape
	q.transform = Transform2D(0.0, hook_pos)
	q.motion = step
	q.collision_mask = Actor.L_WORLD
	if not space.intersect_shape(q, 1).is_empty():
		t_tile = 0.0  # the hook starts inside a tile (hugging a wall): it latches where it is
	else:
		var cast: PackedFloat32Array = space.cast_motion(q)
		if cast.size() >= 2 and cast[0] < 1.0:
			t_tile = cast[0]  # the last free position; _contact() walks it forward pixel by pixel to the surface
	# one-way platforms: a ray along the step (a ray ignores a plank the hook already starts inside, so a hero passing through one
	# does not latch on it), from any side. The plank's face is the anchor.
	var t_plank: float = INF
	var plank_at: Vector2 = Vector2.ZERO
	var plank_body: Node2D = null
	if step.length_squared() > 0.0001:
		var rq: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(hook_pos, hook_pos + step, Actor.L_ONEWAY)
		var rh: Dictionary = space.intersect_ray(rq)
		if not rh.is_empty():
			plank_at = rh["position"] as Vector2
			plank_body = rh["collider"] as Node2D
			t_plank = hook_pos.distance_to(plank_at) / step.length()
	var ring: Node2D = null
	var t_ring: float = INF
	var seg_len2: float = step.length_squared()
	for n: Node in hero.get_tree().get_nodes_in_group(RING_GROUP):
		var r: Node2D = n as Node2D
		if r == null or not r.is_inside_tree() or not r.visible:
			continue
		var rr: float = float(r.get(&"anchor_radius")) if "anchor_radius" in r else 8.0
		if r == _skip_ring:
			if hook_pos.distance_to(r.global_position) > rr + 1.0:
				_skip_ring = null  # the new hook has left the ring it was thrown from
			else:
				continue
		var t: float = 0.0 if seg_len2 < 0.0001 else clampf((r.global_position - hook_pos).dot(step) / seg_len2, 0.0, 1.0)
		if (hook_pos + step * t).distance_to(r.global_position) <= rr and t < t_ring:
			t_ring = t
			ring = r
	var reel: Node2D = null
	var t_reel: float = INF
	if reel_in_on():
		for g: StringName in REEL_GROUPS:
			for n2: Node in hero.get_tree().get_nodes_in_group(g):
				var b: Node2D = n2 as Node2D
				if b == null or b == hero or not b.is_inside_tree() or not b.visible:
					continue
				var c: Vector2 = b.global_position + REEL_CHEST
				var t2: float = 0.0 if seg_len2 < 0.0001 else clampf((c - hook_pos).dot(step) / seg_len2, 0.0, 1.0)
				if (hook_pos + step * t2).distance_to(c) <= REEL_R and t2 < t_reel:
					t_reel = t2
					reel = b
	if reel != null and t_reel <= minf(minf(t_tile, t_plank), t_ring):
		_reel(reel, hook_pos + step * t_reel)
		return
	if t_tile < INF or ring != null or t_plank < INF:
		if t_ring <= minf(t_tile, t_plank) and ring != null:
			_latch(ring.global_position.round(), &"ring", ring)
		elif t_plank < t_tile:
			_latch(plank_at.round(), &"platform", plank_body)
		else:
			_latch(_contact(hook_pos + step * t_tile, space).round(), &"tile", null)
		return
	hook_pos += step
	_travelled += step.length()
	if _travelled >= range_px() - 0.01:
		misses += 1
		phase = PHASE_RETRACT
		_event(&"miss", {"x": snappedf(hook_pos.x, 0.1), "y": snappedf(hook_pos.y, 0.1)})
		missed.emit(hook_pos)


## Walks the hook forward from its last free position one pixel at a time until the circle touches a tile: the surface point.
func _contact(from: Vector2, space: PhysicsDirectSpaceState2D) -> Vector2:
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _shape
	q.collision_mask = Actor.L_WORLD
	# Run 03 A3: walks as far as one step of the (now 30 px/tick) hook: the swept query says "touching" up to a whole step before the surface
	for k: int in range(0, maxi(24, ceili(hook_speed()) + 6)):
		var p: Vector2 = from + hook_dir * float(k)
		q.transform = Transform2D(0.0, p)
		if not space.intersect_shape(q, 1).is_empty():
			return p
	return from


# ------------------------------------------------------------------ Reel In (Run 10 lane B, for lane C's MOVE skill grapple_pull)
## With SkillNodes.has_mod(&"grapple_pull") the hook can latch a LIGHT body (group &"light", or a lab dummy): it does not pull him; it
## drags the body REEL_PX toward him over REEL_F ticks (REEL_PX_F a tick, never a teleport, stops REEL_STOP_PX from him), and the hook comes
## back. The hero is never moved back or stopped. Without the skill, bodies are not hook targets (as before).
const REEL_GROUPS: Array[StringName] = [&"light", &"dummies", &"dummy"]
const REEL_CHEST: Vector2 = Vector2(0.0, -20.0)
const REEL_R: float = 14.0
const REEL_PX: float = 48.0
const REEL_F: int = 8
const REEL_STOP_PX: float = 22.0
var reel_target: Node2D = null
var reels: int = 0  ## bodies reeled (tests)
var _reel_left: float = 0.0


## The burst where the hook bites: steel and white (Run 22, F2 BODY > R22 GEAR OFF GOLD ON); OFF is Run 21's Ichor-gold sheet.
static func latch_fx() -> StringName:
	if F2Tunables.get_b(PaperDoll.OFF_GOLD_ROW, true) and FxSpawner.has_fx(FX_LATCH_STEEL):
		return FX_LATCH_STEEL
	return FX_LATCH


static func reel_in_on() -> bool:
	return SkillNodes.has_mod(&"grapple_pull")


func _reel(body: Node2D, at: Vector2) -> void:
	reel_target = body
	_reel_left = REEL_PX
	reels += 1
	hook_pos = at.round()
	phase = PHASE_RETRACT
	if FxSpawner.has_fx(latch_fx()):
		FxSpawner.spawn_in(hero.get_tree(), latch_fx(), hook_pos, hero.facing, 0.0)
	_sfx(SFX_LATCH)
	_event(&"reel", {"x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1)})


## One tick of the drag (Grapple.tick): the body steps toward him along x, through its own collision when it has a body.
func _reel_tick() -> void:
	if reel_target == null:
		return
	if not is_instance_valid(reel_target) or not reel_target.is_inside_tree() or _reel_left <= 0.0:
		reel_target = null
		return
	var dx: float = hero.global_position.x - reel_target.global_position.x
	if absf(dx) <= REEL_STOP_PX:
		reel_target = null
		return
	var step: float = minf(minf(REEL_PX / float(REEL_F), _reel_left), absf(dx) - REEL_STOP_PX)
	var mv: Vector2 = Vector2(signf(dx) * step, 0.0)
	if reel_target is CharacterBody2D:
		(reel_target as CharacterBody2D).move_and_collide(mv)
	else:
		reel_target.global_position += mv
	_reel_left -= step
	if phase == PHASE_RETRACT:
		hook_pos = reel_target.global_position + REEL_CHEST  # the hook rides back with the body


func _retract() -> void:
	var to: Vector2 = pull_point() - hook_pos
	var speed: float = TERRARIA_RETRACT_PX_F if (terraria() and v2()) else float(hero.tuning.grapple_retract_px_f)
	if to.length() <= speed:
		phase = PHASE_NONE
		return
	hook_pos += to.normalized() * speed


func _latch(at: Vector2, kind: StringName, node: Node2D) -> void:
	var s: StringName = hero.state
	if not (s in THROW_STATES or s == &"dash" or (s == &"attack" and hooked_attacks())):
		phase = PHASE_RETRACT  # hurt / attacking / mantling when the hook arrived: it just comes back
		hook_pos = at
		return
	if s == &"dash":
		hero.cancel_dash()
	hero.refresh_air_dash()  # Day 01 (R10): latching gives back the air dash and the Bottled Sigh air jump (the fall is reset in begin_grapple)
	anchor = at
	anchor_kind = kind
	anchor_node = node
	_ring_node_held = kind == &"ring" and node != null
	anchor_body = null
	swinging = false
	if kind != &"ring":
		var surf: Dictionary = _surface_at(at)
		if bool(surf.get("oneway", false)):
			anchor_kind = &"platform"
		var body: Node2D = surf.get("body") as Node2D
		if body is AnimatableBody2D:
			anchor_body = body  # a moving platform: the anchor rides with it
			_anchor_off = at - body.global_position
	hook_pos = at
	latches += 1
	phase = PHASE_PULL
	_base_step = Vector2.ZERO
	step_changes = 0
	_pulled = 0
	_still = 0
	_best_d = INF
	_stall = 0
	pulled_px = 0.0
	pull_speed_now = 0.0
	# R62B begin
	_r62b_from = pull_point()
	# R62B end
	_prev_pos = hero.global_position
	pull_dir = (anchor - pull_point()).normalized() if anchor.distance_to(pull_point()) > 0.5 else Vector2.UP
	carry = false
	hero.begin_grapple()
	if FxSpawner.has_fx(latch_fx()):
		FxSpawner.spawn_in(hero.get_tree(), latch_fx(), at, hero.facing, 0.0)
	_sfx(SFX_LATCH)
	_event(&"latch", {"anchor": String(kind), "x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1), "dist": snappedf(at.distance_to(pull_point()), 0.1)})
	latched.emit(at, kind)
	_emit_events(&"hero_grapple_latched", [at])


# ------------------------------------------------------------------ pulling (hero._tick_grapple)
## Sets hero.velocity for this tick: a constant pull toward the anchor (no gravity), or zero at the anchor. Enters HOLD when the hand
## is within `grapple_arrive_px` of a tile anchor (exactly on a ring), or when the body stops making progress (a ceiling or a wall).
func drive() -> void:
	var t: TuningData = hero.tuning
	if _ring_node_held and not (is_instance_valid(anchor_node) and anchor_node.is_inside_tree()):
		_ring_node_held = false  # Run 24 A3 (C's bot hung 200 s): a ring that belonged to a body (the Pilgrim's ward hook) died with it: let go, as a broken wall
		anchor_node = null
		release(&"lost")
		hero.leave_grapple()
		return
	if anchor_body != null:
		if is_instance_valid(anchor_body) and anchor_body.is_inside_tree():
			anchor = (anchor_body.global_position + _anchor_off).round()
			hook_pos = anchor
		else:
			anchor_body = null
	var p: Vector2 = pull_point()
	var to: Vector2 = anchor - p
	var d: float = to.length()
	if phase == PHASE_PULL:
		var moved: float = (hero.global_position - _prev_pos).length()
		if _pulled > 0 and moved < 1.0:
			_still += 1
		else:
			_still = 0
		_prev_pos = hero.global_position
		_pulled += 1
		if d < _best_d - 0.75:
			_best_d = d
			_stall = 0
		else:
			_stall += 1
		var swing_ok: bool = _can_swing(p)
		var arrive: float = 0.5 if anchor_kind == &"ring" else (swing_len() if swing_ok else float(t.grapple_arrive_px))
		if d <= arrive or _still >= 2 or _stall >= 4:
			phase = PHASE_HOLD
			_arrive_tick = hero.tick
			hero.velocity = Vector2.ZERO
			_pick_hang()
			if swing_ok and d > 6.0:
				_start_swing(p, d)
				return
			if anchor_kind == &"ring" and d > 0.01:
				hero.global_position += to  # snap the hand onto the ring (a whole-pixel ring, whole-pixel hero)
			_event(&"arrive", {"x": snappedf(hero.global_position.x, 0.1), "y": snappedf(hero.global_position.y, 0.1), "pulled": _pulled,
				"changes": step_changes})
			return
		pull_dir = to / d
		# Whole pixels per frame and ONE step for as long as possible (night doc 4.4: no 8-9-8-9 judder). Review fix (Day 01 wave
		# close): re-aiming every tick still alternated one axis (y -9,-9,-8,-9,-8 on gap ring B). Now the step is the whole-pixel
		# vector closest in DIRECTION to the anchor among those within STEP_LEN_TOL of the pull speed, and it is kept until the
		# next step would end REAIM_OFF_PX off its straight line (a wall or a ceiling that deflects the pull does that at once);
		# then it is re-aimed from where the hero is. The last step lands exactly on a ring.
		# Run 03 A3: the new pull SPEEDS UP every tick (start + accel * n, up to the max), so the step is picked again when the speed
		# moved off the step's length, and the last step is cut to end exactly `arrive` px from the anchor (no bump into the wall at 20 px/tick).
		var speed_now: float = pull_speed_at(_pulled - 1)
		if v2():
			var left_px: float = d if anchor_kind == &"ring" else d - arrive
			speed_now = maxf(1.0, minf(eased(speed_now, left_px), left_px))
		pull_speed_now = speed_now
		if _base_step == Vector2.ZERO or _off_line(p + _base_step) >= REAIM_OFF_PX or (v2() and absf(_base_step.length() - speed_now) > STEP_LEN_TOL):
			var fresh: Vector2 = whole_step(pull_dir, speed_now)
			if _base_step != Vector2.ZERO and fresh != _base_step:
				step_changes += 1
			_base_step = fresh
			_seg_start = p
			_seg_dir = pull_dir
		var step_v: Vector2 = _base_step
		if anchor_kind == &"ring" and d <= step_v.length():
			step_v = to
		pulled_px += step_v.length()
		hero.velocity = step_v * 60.0
		return
	if swinging:
		_swing_step(p)
	else:
		hero.velocity = Vector2.ZERO  # he hangs truly still; lane B's hang drawings lower themselves so the fist sits on the hook (head under the plank)
	if anchor_kind != &"ring" and not _anchor_solid():
		release(&"lost")  # the wall under the hook broke
		hero.leave_grapple()


# ------------------------------------------------------------------ Run 12 A3: the hang poses
static func hang_on() -> bool:
	return true


## Called when a pull turns into a still hold: is the hook in a wall's side, or under a ledge?
func _pick_hang() -> void:
	hang_kind = &""
	hang_side = 0
	if swinging or anchor_kind == &"ring" or not hang_on() or hero.is_on_floor():
		return  # (pulled along the floor he is standing, not hanging)
	var dx: float = anchor.x - hero.global_position.x
	var sx: int = 1 if dx >= 0.0 else -1
	var side_solid: bool = _solid_px(anchor + Vector2(float(sx) * 2.0, 0.0))
	var open_toward_him: bool = not _solid_px(anchor - Vector2(float(sx) * 3.0, 0.0))
	var above_solid: bool = _solid_px(anchor + Vector2(0.0, -3.0))
	var below_open: bool = not _solid_px(anchor + Vector2(0.0, 3.0))
	if anchor_kind != &"platform" and side_solid and open_toward_him and not (above_solid and below_open and absf(dx) < 6.0):
		hang_kind = &"wall"
		hang_side = sx
		hero.facing = sx  # he hugs the wall: faces it
	else:
		hang_kind = &"ledge"


func _solid_px(p: Vector2) -> bool:
	var q: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = HOOK_MASK
	return not hero.get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


# ------------------------------------------------------------------ the swing (Night 02 A2)
func swing_len() -> float:
	return F2Tunables.get_f(&"grapple_swing_len", 48.0)


## A swing needs a tile or platform anchor above the hand (a hook below you just hangs) and a rope length above zero.
func _can_swing(hand: Vector2) -> bool:
	if terraria() and v2():
		return false  # Run 07 main: a Terraria hook has no swing: you hang still at the hook
	return anchor_kind != &"ring" and swing_len() >= 16.0 and hand.y - anchor.y > 8.0


func _start_swing(hand: Vector2, d: float) -> void:
	swinging = true
	swings += 1
	swing_len_now = clampf(d, 16.0, swing_len() + 8.0)
	var rel: Vector2 = hand - anchor
	swing_theta = clampf(atan2(rel.x, rel.y), -1.45, 1.45)
	swing_omega = 0.0
	_event(&"swing", {"theta": snappedf(swing_theta, 0.001), "len": snappedf(swing_len_now, 0.1)})
	_swing_step(hand)


## One tick of the pendulum: the fall gravity pulls the hand back under the anchor, left / right push it, a little air drag. The hero is
## carried to the whole-pixel point on the circle by its velocity (so walls still stop it); if a wall moved it off the circle the swing
## starts again from where it really is.
func _swing_step(hand: Vector2) -> void:
	var dt: float = 1.0 / 60.0
	var rel: Vector2 = hand - anchor
	var want: Vector2 = anchor + swing_len_now * Vector2(sin(swing_theta), cos(swing_theta))
	if hand.distance_to(want) > 3.0 and rel.y > 4.0:  # something got in the way
		swing_theta = clampf(atan2(rel.x, rel.y), -1.45, 1.45)
		swing_omega *= 0.25
		swing_len_now = clampf(rel.length(), 16.0, swing_len() + 8.0)
	var g: float = hero.tuning.fall_gravity
	var push: float = F2Tunables.get_f(&"grapple_swing_push", 6.0)
	swing_omega += (-g / swing_len_now * sin(swing_theta) + float(hero.input.dir_x()) * push) * dt
	swing_omega *= 1.0 - 0.35 * dt
	swing_theta += swing_omega * dt
	if absf(swing_theta) > 1.45:  # never over the top of the anchor
		swing_theta = clampf(swing_theta, -1.45, 1.45)
		swing_omega = 0.0
	var next_hand: Vector2 = anchor + swing_len_now * Vector2(sin(swing_theta), cos(swing_theta))
	var next_origin: Vector2 = (next_hand - PULL_OFFSET).round()
	hero.velocity = (next_origin - hero.global_position) * 60.0
	if absf(swing_omega) > 0.2 and not (hooked_attacks() and hero.combat != null and hero.combat.is_busy()):
		hero.facing = 1 if swing_omega > 0.0 else -1  # (a move in progress keeps the facing it started with)


## The hand's velocity on the circle, px/s (what a jump lets go with).
func swing_velocity() -> Vector2:
	return swing_len_now * swing_omega * Vector2(cos(swing_theta), -sin(swing_theta))


## Distance of `q` from the straight line the current pull step was aimed along.
func _off_line(q: Vector2) -> float:
	return absf((q - _seg_start).cross(_seg_dir))


## The whole-pixel step closest in direction to `u` whose length is within STEP_LEN_TOL of `speed` (ties: the length closest
## to the speed). At 11 px/f about 100 vectors qualify, so the direction is off by about 2 degrees at most.
static func whole_step(u: Vector2, speed: float) -> Vector2:
	var best: Vector2 = (u * speed).round()
	if best == Vector2.ZERO:
		best = u.round()
	var best_dot: float = -2.0
	var best_err: float = INF
	var r: int = ceili(speed + STEP_LEN_TOL)
	for x: int in range(-r, r + 1):
		for y: int in range(-r, r + 1):
			var c: Vector2 = Vector2(float(x), float(y))
			var n: float = c.length()
			if n < 0.5 or absf(n - speed) > STEP_LEN_TOL:
				continue
			var dt: float = c.dot(u) / n
			var err: float = absf(n - speed)
			if dt > best_dot + 1e-6 or (absf(dt - best_dot) <= 1e-6 and err < best_err):
				best = c
				best_dot = dt
				best_err = err
	return best


## What the hook is stuck in at `at`: {body: the node (null when unknown), oneway: it sits on the one-way layer and not on the solid one}.
func _surface_at(at: Vector2) -> Dictionary:
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _shape
	q.transform = Transform2D(0.0, at)
	q.collision_mask = HOOK_MASK
	var hits: Array[Dictionary] = hero.get_world_2d().direct_space_state.intersect_shape(q, 4)
	var out: Dictionary = {"body": null, "oneway": false}
	var solid_found: bool = false
	for h: Dictionary in hits:
		var layer: int = PhysicsServer2D.body_get_collision_layer(h["rid"] as RID)
		if layer & Actor.L_WORLD:
			solid_found = true
			out["body"] = h["collider"]  # a solid tile or a moving platform wins over a one-way plank it overlaps
		elif not solid_found:
			out["body"] = h["collider"]
			out["oneway"] = true
	return out


func _anchor_solid() -> bool:
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = _shape
	q.transform = Transform2D(0.0, anchor)
	q.collision_mask = HOOK_MASK
	return not hero.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


# ------------------------------------------------------------------ releasing
## Lets go of the rope and sets hero.velocity for the new state. how: jump (the slingshot), drop, rehook, dash, attack, lost.
## From a PULL the velocity is kept (+ the boost on a jump). From a HOLD a jump is a full jump + the boost. The caller moves the hero
## to its new state (Hero.leave_grapple) after this.
func release(how: StringName) -> void:
	var t: TuningData = hero.tuning
	var from: StringName = phase
	var v: Vector2 = hero.velocity
	var boost: float = 0.0
	if how == &"jump" and _sling_ready(from):
		_slingshot(from)
		return
	if how == &"jump":
		boost = (num(&"boost") if v2() else t.grapple_boost_px_f) * 60.0
		if from == PHASE_HOLD and swinging:
			v = swing_velocity()  # let go of a swing: its speed, and at least half a jump up
			v.y = minf(v.y, -t.jump_speed * 0.55)
			hero.hop_from_grapple()
		elif from == PHASE_HOLD:
			v = Vector2(0.0, -t.jump_speed)  # a plain full jump from the anchor
			if hang_kind == &"ledge":
				v.x = float(hero.input.dir_x()) * t.air_speed  # Run 12 A3: off a ledge hang, Jump + a direction jumps that way
			hero.hop_from_grapple()
		elif terraria() and v2():
			v.y = minf(v.y, -t.jump_speed)  # Run 07 main: a jump mid-pull is a real jump that keeps the sideways speed (and a faster climb)
			hero.hop_from_grapple()
		# Run 03 A3: the boost goes along the way he is moving (the pull, the swing, or straight up out of a hold)
		var bdir: Vector2 = v.normalized() if (v2() and v.length() > 1.0) else pull_dir
		v += bdir * boost
		slingshots += 1
	var cap: float = num(&"cap") * 60.0 if v2() else 0.0
	if cap > 0.0 and v.length() > cap:
		v = v.normalized() * cap  # Run 06 C0: some momentum is kept, never a rocket
	hero.velocity = v
	_record_release(how, from, v, boost)
	# R63K begin
	R63Grapple.after_release(self, how, from)  # Run 63 K (FEEL > R63 COMBAT): a jump mid-pull gives the air back within 2 ticks (a slingshot returned above)
	# R63K end


## Run 13 E (GG: "the grapple can slingshot"): Jump near the end of a real pull, or a few ticks after arriving, throws him past the hook along the
## pull at SLINGSHOT SPEED x the pull. A short hop on the rope is not one (MIN PULL). F2 MANA > GRAPPLE SLINGSHOT OFF = the plain jump.
func _sling_ready(from: StringName) -> bool:
	if not ManaMomentum.slingshot_on() or swinging or pulled_px < F2Tunables.get_f(&"mom_sling_min_px", 48.0):
		return false
	if from == PHASE_PULL:
		return anchor.distance_to(pull_point()) <= F2Tunables.get_f(&"mom_sling_zone_px", 64.0)
	return from == PHASE_HOLD and hang_kind == &"" and hero.tick - _arrive_tick <= roundi(F2Tunables.get_f(&"mom_sling_grace_f", 10.0))


# R62B begin
var _r62b_from: Vector2 = Vector2.INF  ## where the hand was when the hook bit (the rope's line runs from here to the anchor)
static var r62b_slings_up: int = 0  ## tests / probes: slingshots thrown more up than across (|x| < 0.35 of the speed)


## Run 62 B (FEEL > R62 HOOK SLING, R62Scope.sling()): the slingshot's line. OFF: pull_dir, re-read every tick from the hand to the anchor:
## on a ring the last step is the 1-3 px remainder, and when x lands first it points straight UP (the walk's w3 crossing: vx 68, vy -820
## instead of vx 797; a person who jumps in the 10-tick grace after arriving gets the same). ON: the rope's line, from where the hand was when
## the hook bit to the anchor (the last full steps are no better: the eased arrival re-aims them onto the remainder too: tools/r62b/sling_probe.gd).
func _r62b_sling_along() -> Vector2:
	if R62Scope.sling() and _r62b_from.is_finite() and anchor.distance_to(_r62b_from) > 8.0:
		return (anchor - _r62b_from).normalized()
	return pull_dir
# R62B end


func _slingshot(from: StringName) -> void:
	var speed: float = maxf(pull_speed_now, num(&"max")) * 60.0 * F2Tunables.get_f(&"mom_sling_mult", 1.3)
	var v: Vector2 = _r62b_sling_along() * speed  # R62B: pull_dir with FEEL > R62 HOOK SLING OFF
	v.y = minf(v.y, -hero.tuning.jump_speed * 0.35)  # always a little lift, so a flat pull still arcs instead of skimming the floor
	hero.hop_from_grapple()
	hero.velocity = v
	# R62B begin
	if absf(v.x) < 0.35 * v.length():
		r62b_slings_up += 1
	# R62B end
	slingshots += 1
	slings_launched += 1
	_record_release(&"jump", from, v, speed)
	if hero.combat != null:
		hero.combat.momentum.on_slingshot()


## Dash / attack took over (the hero is already in its new state with its own velocity): the rope goes, the number is logged.
func release_external(how: StringName, v: Vector2) -> void:
	_record_release(how, phase, v, 0.0)


func _record_release(how: StringName, from: StringName, v: Vector2, boost: float) -> void:
	swinging = false
	hang_kind = &""
	hang_side = 0
	releases += 1
	phase = PHASE_RELEASE
	_release_until = hero.tick + RELEASE_F
	carry = absf(v.x) > hero.tuning.air_speed
	if v2() and how in KEEP_HOW:
		keep_until = hero.tick + roundi(num(&"keep"))  # Hero._air_drift leaves the speed alone until then
	else:
		keep_until = -1
	last_release = {"how": String(how), "from": String(from), "vx": snappedf(v.x, 0.001), "vy": snappedf(v.y, 0.001),
		"speed": snappedf(v.length(), 0.001), "boost": snappedf(boost, 0.001), "tick": hero.tick}
	_sfx(SFX_RELEASE)
	_event(&"release", last_release)
	released.emit(how, v)
	_emit_events(&"hero_grapple_released", [hero.global_position, how])


## A hit, a hazard or the relic switched off: the rope and the hook vanish, the hero keeps whatever the caller gives it.
func cancel(how: StringName) -> void:
	if phase == PHASE_NONE or phase == PHASE_RELEASE:
		return
	var from: StringName = phase
	if from == PHASE_PULL or from == PHASE_HOLD:
		_record_release(how, from, hero.velocity, 0.0)
	else:
		phase = PHASE_NONE
	swinging = false
	carry = false


# ------------------------------------------------------------------ slingshot carry (Hero._air_drift)
## Friction above air speed while the momentum is being carried (replaces the air friction).
func carry_friction() -> float:
	return hero.tuning.grapple_carry_friction


func end_carry() -> void:
	carry = false


# ------------------------------------------------------------------ helpers
func _ensure_rope() -> void:
	if rope != null and is_instance_valid(rope):
		return
	rope = GrappleRope.new()
	rope.name = "GrappleRope"
	rope.setup(self, hero)
	var layer: Node = FxSpawner.fx_root(hero.get_tree())
	layer.add_child(rope)


func _sfx(sfx_name: StringName) -> void:
	sfx_log.append(sfx_name)
	MoveRunner.play_sfx(hero.get_tree(), sfx_name)


func _event(what: StringName, data: Dictionary) -> void:
	if hero.has_node(^"/root/Bridge"):
		var row: Dictionary = {"what": String(what)}
		row.merge(data)
		hero.get_node(^"/root/Bridge").call("event", &"grapple", row)


## Events signals for HeroVisual and the sound, if the bus has them (the bus is not this lane's file; see the lane log).
func _emit_events(sig: StringName, args: Array) -> void:
	if Events.has_signal(sig):
		var all: Array = [sig]
		all.append_array(args)
		Events.callv(&"emit_signal", all)


func _exit_tree() -> void:
	if rope != null and is_instance_valid(rope):
		rope.queue_free()
