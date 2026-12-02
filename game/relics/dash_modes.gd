class_name DashModes
extends RefCounted
## Run 06 C1: the dash modes (V3_RUN_06.md table C1). The hero's dash state machine stays what it is (i-frames, cooldown, air dash count,
## through enemies, jump and attack cancels); this class only changes WHAT the dash does, through small marked hooks in hero.gd:
##   begin(hero, dir)      the dash starts: pick the mode in force (Loadout.dash_mode_for), teleport (Blink) or find the target (Hook)
##   length(hero, n)       how many ticks the dash lasts (Blink and Hook are shorter than the plain dash)
##   drive(hero, f) -> bool  true = this class set hero.velocity for tick f (Blink holds still, Hook yanks), the plain dash does not run
##   ram_on() -> bool      Ram: the dash is a ram (Rampart.enabled() asks), also without the relic when Ram is unlocked by test mode
## Modes: dash (unchanged), blink (a short teleport that passes through enemies, stops short of a wall), hook (yanks him to the nearest
## grapple ring or enemy in front within HOOK_RANGE; with no target it is a plain dash), ram (the Rampart ram, always for the dash).
## The effects are the old ones until lane B's sheets land: umbra blink in / out for Blink, the hook latch spark for Hook.

const BLINK_PX: float = 96.0  ## 6 tiles
const BLINK_HOLD_F: int = 6  ## ticks he stays put after the jump (i-frames run as for the dash)
## Run 10 B3 (F2 MOVE > WARP NEW, WarpLook): the warp crosses WARP_PX in WARP_F ticks unseen (through enemies and shots: the dash's
## i-frames cover all 4), stops short of a wall, and he comes out at run speed when the direction is held (momentum rule: no hold).
const WARP_PX: float = 112.0
const WARP_F: int = 4
const HOOK_RANGE: float = 220.0
const HOOK_SPEED_PX_F: float = 14.0  ## the yank, px per tick
const HOOK_MAX_F: int = 24
const ARRIVE_KEEP: float = 0.2  ## of the yank's speed carried on when he arrives
const HOOK_STOP_RING: float = 6.0
const HOOK_STOP_BODY: float = 30.0  ## stops this far from an enemy's centre: next to it, never inside
const HOOK_GROUPS: Array[StringName] = [&"enemies", &"enemy", &"dummies", &"dummy"]
const CHEST: Vector2 = Vector2(0.0, -28.0)
const BODY_CHEST: Vector2 = Vector2(0.0, -24.0)  ## enemies stand with their origin at the feet
const FX_BLINK_OUT: StringName = &"umbra_blink_out"
const FX_BLINK_IN: StringName = &"umbra_blink_in"
const FX_HOOK: StringName = &"relic_hook_latch"

var mode: StringName = &"dash"  ## the mode of the dash that is running
var blinked_px: float = 0.0  ## how far the last Blink jumped (tests)
var hook_target: Node2D = null
var hook_kind: StringName = &""  ## ring | body (tests)
var yanks: int = 0
var blinks: int = 0
var _done_f: int = -1
var warping: bool = false  ## Run 10 B3: a warp is under way (he is hidden)
var warp_from: Vector2 = Vector2.ZERO
var _warp_left: float = 0.0  ## px of the warp still to cross
var _warp_dir: int = 1


func begin(hero: Hero, dir: int) -> void:
	mode = Loadout.dash_mode_for(hero)
	mode = &"dash" if mode == &"blink" and not Progression.unlocked(&"dash_warp") else mode  # Run 11 D: Chapter 1 gate
	if mode == &"dash" and HeroFeel.veil_dash() and Progression.unlocked(&"dash_warp"):
		mode = &"blink"  # Run 22 A (leftover, B2's simplest alternate): F2 FEEL > R22 DASH IS THE VEIL WARP: the plain dash is the Veil's warp
	_done_f = -1
	hook_target = null
	hook_kind = &""
	_tell_look(hero, Vector2.INF)  # lane B's dash look: INF = its own default latch point
	match mode:
		&"blink":
			if WarpLook.on():
				_warp_begin(hero, dir)
			else:
				_blink(hero, dir)
		&"hook":
			_pick_target(hero, dir)
			if hook_target == null:
				mode = &"dash"  # nothing to yank to: a plain dash, the button is never dead
			else:
				yanks += 1
				_tell_look(hero, _target_point())  # the real latch point, before DashTrail.begin() reads it (hero.gd calls it after this)
				if not DashLook.on() and FxSpawner.has_fx(FX_HOOK):  # the new look draws its own steel latch; the gold sheet is the old look's
					FxSpawner.spawn_in(hero.get_tree(), FX_HOOK, hook_target.global_position, hero.facing, 0.0)


func length(_hero: Hero, n: int) -> int:
	match mode:
		&"blink":
			return WARP_F if WarpLook.on() else mini(n, BLINK_HOLD_F)
		&"hook":
			return HOOK_MAX_F if _done_f < 0 else _done_f + 1
	return n


## True when this tick's velocity was set here (the dash's own horizontal run is skipped).
func drive(hero: Hero, _f: int) -> bool:
	match mode:
		&"blink":
			if warping:
				_warp_tick(hero, _f)
				return true
			hero.velocity = Vector2(0.0, 0.0 if not hero.is_on_floor() else 10.0)
			return true
		&"hook":
			if hook_target == null or not is_instance_valid(hook_target):
				_done_f = maxi(_done_f, _f)
				return false
			var to: Vector2 = _target_point() - (hero.global_position + CHEST)
			var stop: float = HOOK_STOP_RING if hook_kind == &"ring" else HOOK_STOP_BODY
			var d: float = to.length()
			if d <= stop:
				_done_f = _f
				hero.velocity *= ARRIVE_KEEP  # a little of the speed stays: he arrives, he does not fly past
				return true
			var step: float = minf(HOOK_SPEED_PX_F, d - stop)
			hero.velocity = to / d * step * 60.0
			return true
	return false


## Run 06 B's DashLook.begin() reads `hook_target` on the first dash tick (a global point; INF = its default 56 px ahead).
func _tell_look(hero: Hero, at: Vector2) -> void:
	if hero.trail != null and hero.trail.look != null:
		hero.trail.look.hook_target = at


func _target_point() -> Vector2:
	return hook_target.global_position + (BODY_CHEST if hook_kind == &"body" else Vector2.ZERO)


func ram_on(hero: Hero) -> bool:
	return Loadout.dash_mode_for(hero) == &"ram"


# ------------------------------------------------------------------ Blink
func _blink(hero: Hero, dir: int) -> void:
	var from: Vector2 = hero.global_position
	var dist: float = BLINK_PX
	# the body walks back from the full jump until the way is free (enemies are not in the dash's mask: he passes through them)
	while dist > 0.0 and hero.test_move(hero.global_transform, Vector2(float(dir) * dist, 0.0)):
		dist -= 4.0
	dist = maxf(dist, 0.0)
	blinked_px = dist
	blinks += 1
	if FxSpawner.has_fx(FX_BLINK_OUT):
		FxSpawner.spawn_in(hero.get_tree(), FX_BLINK_OUT, from, dir, 0.0)
	hero.global_position.x += float(dir) * dist
	if FxSpawner.has_fx(FX_BLINK_IN):
		FxSpawner.spawn_in(hero.get_tree(), FX_BLINK_IN, hero.global_position, dir, 0.0)


# ------------------------------------------------------------------ Warp (Run 10 B3)
func _warp_begin(hero: Hero, dir: int) -> void:
	var dist: float = WARP_PX
	while dist > 0.0 and hero.test_move(hero.global_transform, Vector2(float(dir) * dist, 0.0)):
		dist -= 4.0
	dist = maxf(dist, 0.0)
	blinked_px = dist
	blinks += 1
	warping = true
	warp_from = hero.global_position
	_warp_left = dist
	_warp_dir = dir
	WarpLook.vanish(hero, dir)  # the dissolve is made from the drawing on screen, so before he hides
	hero.visible = false


## One travel tick: the body's own velocity is the run speed when the direction is held (so every exit, a jump, a slash or the end,
## carries it), the rest of this tick's share of the path is crossed at once. The last tick crosses what is left.
func _warp_tick(hero: Hero, f: int) -> void:
	hero.visible = false
	var held: bool = hero.input.dir_x() == _warp_dir
	var vx: float = float(_warp_dir) * (hero.run_speed() if hero.is_on_floor() else hero.air_speed()) if held else 0.0
	var share: float = _warp_left / float(maxi(WARP_F - f, 1))
	var jump: float = maxf(share - absf(vx) * Hero.DT, 0.0)
	if f >= WARP_F - 1:
		jump = maxf(_warp_left - absf(vx) * Hero.DT, 0.0)
	hero.global_position.x += float(_warp_dir) * jump
	_warp_left = maxf(_warp_left - jump - absf(vx) * Hero.DT, 0.0)
	hero.velocity = Vector2(vx, 0.0 if not hero.is_on_floor() else 10.0)
	WarpLook.travel(hero, f)


## Hero._leave_dash (every way out of a dash): a warp under way ends here, he is seen again.
func on_leave(hero: Hero) -> void:
	if not warping:
		return
	warping = false
	WarpLook.arrive(hero, warp_from, _warp_dir)


# ------------------------------------------------------------------ Hook
## The nearest grapple ring or enemy within range, in front of him (or straight above / below: |dx| under 24).
func _pick_target(hero: Hero, dir: int) -> void:
	var origin: Vector2 = hero.global_position + CHEST
	var best: float = HOOK_RANGE
	for n: Node in hero.get_tree().get_nodes_in_group(Grapple.RING_GROUP):
		_consider(n as Node2D, &"ring", origin, dir, best)
		if hook_target == n:
			best = origin.distance_to(hook_target.global_position)
	for g: StringName in HOOK_GROUPS:
		for n2: Node in hero.get_tree().get_nodes_in_group(g):
			if n2 == hero:
				continue
			_consider(n2 as Node2D, &"body", origin, dir, best)
			if hook_target == n2:
				best = origin.distance_to(hook_target.global_position)


func _consider(n: Node2D, kind: StringName, origin: Vector2, dir: int, best: float) -> void:
	if n == null or not n.is_inside_tree() or not n.visible:
		return
	var to: Vector2 = n.global_position + (BODY_CHEST if kind == &"body" else Vector2.ZERO) - origin
	var d: float = to.length()
	if d >= best or d < (HOOK_STOP_RING if kind == &"ring" else HOOK_STOP_BODY):
		return
	if to.x * float(dir) < -24.0:
		return
	hook_target = n
	hook_kind = kind
