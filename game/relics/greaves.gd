class_name Greaves
extends RefCounted
## Run 10 lane B (B2, docs/design/FEEL_SPECS.md): the Ember Greaves are speed boots. GG: "should feel like the Hermes boots: satisfying
## to use and run with". Run one way on the ground for BUILD_F ticks and the run cap climbs from the preset's run speed to the boots'
## top speed (run speed x the item's run_speed_mult in data/gear.json, 1.5 = 360 px/s on Crisp) over RISE_F ticks: top speed at
## 42 ticks (0.7 s). The built speed is kept in the air, through attacks (GG: no attack stops or slows him) and through a dash (a dash
## fills it). Reversing, letting go for more than GRACE_F ticks, running into a wall or getting hurt drops it.
## Events.greaves_top_speed(true / false) when the top speed is reached / left (lane D plays one kick-in on true; no step sound here).
## F2 MOVE > GREAVES BUILD-UP (default ON). OFF: the Run 09 greaves (the item's speed at once, no build-up).
## The look (dust at the feet at top speed only) is AccessoryFx's.

const BUILD_F: int = 18  ## ticks of running before the cap starts to climb
const RISE_F: int = 24  ## ticks the climb takes
const GRACE_F: int = 6  ## ticks with no direction held before the built speed is lost
const ITEM: StringName = &"ember_greaves"

var build_f: int = 0  ## ticks counted toward the climb (BUILD_F + RISE_F = full)
var dir: int = 0  ## the way the speed was built
var at_top: bool = false  ## running at the top speed (the signal's state)
var _idle_f: int = 0


static func register_f2() -> void:
	F2Tunables.add_toggle("MOVE", &"r10b_greaves", "GREAVES BUILD-UP", "ON (Run 10): Ember Greaves are speed boots: run 0.3 s and the speed climbs to +50% over 0.4 s, dust at the feet only at top speed, no fire. OFF: the Run 09 greaves (the speed at once)", true)


static func on() -> bool:
	return F2Tunables.get_b(&"r10b_greaves", true)


static func worn() -> bool:
	if Inventory.wears(ITEM):
		return true
	var l: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Loadout") if Engine.get_main_loop() is SceneTree else null
	return l != null and l.has_method(&"has_accessory") and bool(l.call(&"has_accessory", ITEM))


## 0..1: how far the climb has gone.
func charge() -> float:
	return clampf(float(build_f - BUILD_F) / float(RISE_F), 0.0, 1.0)


## The run cap now: `base` (the preset's run speed) up to base x `mult` (the item's run_speed_mult).
func cap(base: float, mult: float) -> float:
	return base + base * (mult - 1.0) * charge()


func reset() -> void:
	build_f = 0
	_idle_f = 0
	_set_top(false)


## Fill it at once (a dash in the running direction, like a dash jump-starting the boots).
func fill(d: int) -> void:
	dir = d
	build_f = BUILD_F + RISE_F


## Once per hero tick (Hero._tick, after the input is sampled). `top` = the boosted cap in px/s.
func tick(h: Hero, top: float) -> void:
	if h.state == &"hurt" or h.state == &"stagger":
		reset()
		return
	var d: int = h.input.dir_x()
	var grounded: bool = h.is_on_floor()
	if d == 0:
		_idle_f += 1
		if _idle_f > GRACE_F:
			reset()
		return
	_idle_f = 0
	if d != dir:
		dir = d
		build_f = 0
		_set_top(false)
	if h.is_on_wall() and signf(h.get_wall_normal().x) == -float(d):
		build_f = 0  # running into a wall
		_set_top(false)
		return
	var moving: bool = absf(h.velocity.x) >= h.tuning.run_speed_px_s * 0.8 and signf(h.velocity.x) == float(d)
	if grounded and moving:
		build_f = mini(build_f + 1, BUILD_F + RISE_F)
	elif grounded and not moving and h.state != &"attack" and h.state != &"dash":
		build_f = mini(build_f, BUILD_F)  # walking or starting: no climb yet
	_set_top(build_f >= BUILD_F + RISE_F and absf(h.velocity.x) >= top - 1.0)


func _set_top(v: bool) -> void:
	if v == at_top:
		return
	at_top = v
	Events.greaves_top_speed.emit(v)
