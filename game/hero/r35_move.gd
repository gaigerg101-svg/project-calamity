class_name R35Move
extends RefCounted
## Run 35 lane M (docs/goal35/MOVE_RULES.md): the hero's movement hooks that are new this run. hero.gd keeps one-line calls into this file.
## The numbers live in data/config.json "r35m" (CombatConfig); every F2 row's description prints them. ON = new, OFF = v3-r34-final exactly.
##   R35 DASH   (rule M1, M2) ONE dash in hand at the start, a breath of `dash_cooldown_s` (1.0 s, GG: "like Terraria") before it is back, the
##              second charge an earned unlock (Kit key "dash2"; its HUD notch appears only once earned); the double-tap of A / D dashes too, as
##              Left Shift does: counted only on a fresh press after a release, within `double_tap_ticks` (12), and never when its first tap
##              turned him around. OFF: R34 DASH CHARGES' own rules (two charges, a double-tap that never dashes).

const SECTION: String = "r35m"
const TAB: String = "FEEL"
const DASH_ROW: StringName = &"r35m_dash"
const CALM_ROW: StringName = &"r35m_calm_walk"
const FORGIVE_ROW: StringName = &"r35m_forgiving"
static var approach_seen: bool = false  ## the Sapheart's approach has played on this road (a death reloads the fight: it must not replay)
const NONE: int = -1000

## One hero's double-tap state (Hero.r35). A pair = a first tap that did not turn him + a second press of the same key within the window.
var _last_dir: int = 0
var _last_press: int = NONE
var _armed: bool = false  ## the last press may be the first half of a pair (it did not turn him around)
var _dtap_dir: int = 0
var _dtap_tick: int = NONE
var _seen_max: int = 0  ## the charge ceiling last tick (a raise gives the new charge at once)
var earned_tick: int = NONE  ## the tick the second charge arrived (the HUD notch flashes)
var taps: int = 0  ## tests / the accident table: presses seen
var pairs: int = 0  ## tests: double-taps fired
# R64K begin
var r64k_jump_tick: int = NONE  ## the tick of the last fresh jump press (P6's jump guard)
var r64k_jump_blocked: int = 0  ## tests / probes: second presses refused by the jump guard
# R64K end


static func num(key: String, fallback: float) -> float:
	return CombatConfig.get_f(SECTION, key, fallback)


## Registered from R34Feel.register_f2 (setup, which HeroCombat.register_f2 calls), never lazily per frame.
static func register_f2() -> void:
	if F2Tunables.has(DASH_ROW):
		return
	F2Tunables.add_toggle(TAB, CALM_ROW, "R35 CALM WALK",
		"ON (Run 35, dropped twice before; the class playtest 18 Nov: movement is too fast in calm places, 'we need a walk system for these areas'): in BEGIN's home, town and evening street his top speed is x%.1f of the run (the speed only: the same acceleration, no new key, no new ramp); the yard, the Forest and everywhere else are untouched. Numbers: data/config.json r35m calm_walk_scale, calm_steps. OFF: Run 34 (the run everywhere)" % calm_walk_scale(), true)
	F2Tunables.add_toggle(TAB, FORGIVE_ROW, "R35 FORGIVING",
		"ON (Run 35, the brief: death costs seconds, and kind controls): (1) a death in the Sapheart's arena restarts at the FIGHT: the 4.2 s approach (camera pan, held hero, the heart's beats) plays once per road, never again after a death, so he is back in control about 2 s after the blow instead of 6; (2) the coyote window is %d ticks (was 5: Celeste's is 6). Forest and Deep deaths already return him in about 0.9 s at the last safe ground (measured). Numbers: data/config.json r35m coyote_bonus_ticks. OFF: Run 34 (the approach replays after every death, coyote 5)" % coyote_bonus_ticks(), true)
	F2Tunables.add_toggle(TAB, DASH_ROW, "R35 DASH",
		"ON (Run 35, GG 19 Nov: \"unlock the second dash but cooldown the same as Terraria, and pressing A or D twice should do it\"): you start with %d dash; one is back %.1f s after you spend it (on the ground; the notch by the mana bar fills); the second charge is earned later (the notch appears only then). Pressing A or D twice dashes too: a fresh press after a release, within %d ticks, and never when its first press turned you around. Numbers: data/config.json r35m dash_charges_start, dash_cooldown_s, double_tap_ticks. OFF: Run 34 (two charges, a recharge each 1.0 s, a double-tap that never dashes)"
			% [charges_start(), cooldown_s(), double_tap_ticks()], true)


## ON in the game (the row is registered in setup, default ON); a suite that never registered it runs today's (Run 34) rules.
static func dash_on() -> bool:
	return F2Tunables.has(DASH_ROW) and F2Tunables.get_b(DASH_ROW, true)


## ON in the game; a suite that never registered the row runs the plain run.
static func calm_on() -> bool:
	return F2Tunables.has(CALM_ROW) and F2Tunables.get_b(CALM_ROW, true)


static func calm_walk_scale() -> float:
	return clampf(num("calm_walk_scale", 0.6), 0.3, 1.0)


## The story steps that are calm places (data/config.json r35m calm_steps): the home, the town, the town at nightfall.
static func calm_steps() -> Array:
	var v: Variant = CombatConfig.section(SECTION).get("calm_steps", ["home", "town", "evening"])
	return v as Array if v is Array else ["home", "town", "evening"]


## x of the run speed he is held to right now: calm_walk_scale in a calm place of BEGIN's story, else 1.
static func calm_scale() -> float:
	if not calm_on() or not Story.active:
		return 1.0
	return calm_walk_scale() if calm_steps().has(String(Story.step)) else 1.0


static func forgiving_on() -> bool:
	return F2Tunables.has(FORGIVE_ROW) and F2Tunables.get_b(FORGIVE_ROW, true)


## Extra ticks of coyote time with R35 FORGIVING ON (Celeste: 6 ticks, ours 5; GG's locked feel numbers do not list it).
static func coyote_bonus_ticks() -> int:
	return clampi(roundi(num("coyote_bonus_ticks", 1.0)), 0, 3)


func coyote_extra() -> int:
	return (coyote_bonus_ticks() if forgiving_on() else 0) + R38Nodes.coyote_bonus()  # Run 38 U: the LEDGE node (+4 ticks once bought)


## The Sapheart room asks before it plays the approach: only the first time on a road.
static func skip_approach() -> bool:
	return forgiving_on() and approach_seen


static func approach_played() -> void:
	approach_seen = true


## A new road (the Forest or the Deep loads, a JUMP TO starts): the approach will play again once.
static func new_road() -> void:
	approach_seen = false


static func charges_start() -> int:
	return maxi(1, roundi(num("dash_charges_start", 1.0)))


static func charges_unlocked() -> int:
	return maxi(charges_start(), roundi(num("dash_charges_unlocked", 2.0)))


## Charges he can hold now: one, plus the earned second one (Kit "dash2"; every key is his outside BEGIN's story).
static func charges_max() -> int:
	return charges_unlocked() if Kit.has(&"dash2") else charges_start()


static func cooldown_s() -> float:
	return maxf(0.1, num("dash_cooldown_s", 1.0))


static func double_tap_ticks() -> int:
	return clampi(roundi(num("double_tap_ticks", 12.0)), 2, 24)


## GG 19 Nov ("pressing A or D to dash ... much faster in terms of how it responds"): the first press of a pair may be the one that turns him
## (tap-tap the other way dashes that way; before, it took three presses). data/config.json r35m double_tap_turn_counts.
static func turn_counts() -> bool:
	return bool(CombatConfig.section(SECTION).get("double_tap_turn_counts", false))


## Called every tick right after the input is sampled, before anything reads it: the double-tap detector and the charge ceiling.
func tick(hero: Hero) -> void:
	if not dash_on():
		_seen_max = 0
		return
	var mx: int = charges_max()
	if _seen_max > 0 and mx > _seen_max:
		hero.dash_charges = mini(hero.dash_charges + (mx - _seen_max), mx)  # the earned charge arrives full
		hero.dash_gain_tick = hero.tick
		earned_tick = hero.tick
	_seen_max = mx
	var inp: InputSampler = hero.input
	var d: int = 0
	if inp.pressed(&"move_left"):
		d -= 1
	if inp.pressed(&"move_right"):
		d += 1
	# R64K begin
	if inp.pressed(&"jump"):
		r64k_jump_tick = hero.tick
	if R64KDash.on():
		if d != 0:
			var f64: int = r64k_feed(hero.tick, d, hero.facing)
			if f64 != 0:
				_dtap_dir = f64
				_dtap_tick = hero.tick
		return
	# R64K end
	if d == 0:
		return
	var fired: int = feed(hero.tick, d, hero.facing, double_tap_ticks())
	if fired != 0:
		_dtap_dir = fired
		_dtap_tick = hero.tick


## The detector, pure: one fresh press of direction `dir` (-1 / +1) at `t` while he faced `facing_before` (before this press turned him).
## Returns the dash direction when this press completes a pair, else 0. (tests/r35_m_dash_test.gd feeds it the Run 32 accident grid.)
func feed(t: int, dir: int, facing_before: int, window: int) -> int:
	taps += 1
	if _armed and dir == _last_dir and t - _last_press <= window:
		_armed = false
		_last_press = NONE
		pairs += 1
		return dir
	_last_dir = dir
	_last_press = t
	_armed = facing_before == dir or turn_counts()  # GG 19 Nov ("respond much faster"): a press that turns him starts a pair too (data: double_tap_turn_counts)
	return 0


## The dash direction a double-tap asks for now (the second press made within `buffer` ticks and not used), else 0.
func dtap_dir(t: int, buffer: int) -> int:
	if _dtap_tick != NONE and t - _dtap_tick <= buffer:
		return _dtap_dir
	return 0


## The dash direction asked for now: the dash button (held direction, else his facing), else the guarded double-tap; 0 = none.
func dash_dir(hero: Hero, window: int) -> int:
	if hero.input.buffered(&"dash", window):
		var h: int = hero.input.dir_x()
		return h if h != 0 else hero.facing
	# R64K begin
	if R64KDash.on():
		return dtap_dir(hero.tick, window)  # Run 64 K (P6): the tight double-tap (r64k_feed) dashes beside the key
	# R64K end
	# R62B begin
	if R62Scope.dash_key():
		return 0  # Run 62 B (FEEL > R62 DASH KEY ONLY): the dash is on its key (Left Shift / L / the pad's button); two quick presses of a direction never dash (a person's two-tap correction dashed 20 of 20: tools/r62b/dtap_probe.gd)
	# R62B end
	return dtap_dir(hero.tick, window)


# R64K begin
## Run 64 K (P6): the tight detector (R64KDash). One fresh press of `dir` at `t` while he faced `facing_before`. A pair = a press that did NOT turn
## him + a second press of the same direction within R64KDash.window() ticks, and no jump pressed in the R64KDash.jump_guard() ticks before the
## second press (a refused second press may start a new pair). Returns the dash direction when this press completes a pair, else 0.
func r64k_feed(t: int, dir: int, facing_before: int) -> int:
	taps += 1
	if _armed and dir == _last_dir and t - _last_press <= R64KDash.window():
		if r64k_jump_tick != NONE and t - r64k_jump_tick <= R64KDash.jump_guard():
			r64k_jump_blocked += 1
		else:
			_armed = false
			_last_press = NONE
			pairs += 1
			return dir
	_last_dir = dir
	_last_press = t
	_armed = facing_before == dir  # a press that turns him around never starts a pair
	return 0
# R64K end


func eat() -> void:
	_dtap_tick = NONE
	_dtap_dir = 0


func reset() -> void:
	_last_dir = 0
	_last_press = NONE
	_armed = false
	eat()
	_seen_max = 0
