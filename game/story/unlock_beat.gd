class_name UnlockBeat
extends Node
## Run 34 lane U, item 4 (GG's brief: "every unlock is a moment"): when BEGIN hands him a power (Kit.unlock), he stops for a moment (data/ui/hints.json "unlocks" stop_ticks, at
## most config hints.unlock_stop_max_ticks = 90 = 1.5 s) while its name and key stand on the floor as a cap (KitMoment / the cap lane F placed). Only HE is held (his input,
## under the reason "unlock"): the world goes on, so a stop never starts inside a fight: with a live enemy within hints.unlock_safe_px there is no stop at all. The table
## (also docs/goal34/UNLOCKS.md) says per power where it is shown, where it is tried safely and where it is needed. F2 FEEL > R34 SHORT HINTS ON; OFF = no stop (Run 33).

const REASON: StringName = &"unlock"

static var enabled: bool = DisplayServer.get_name() != "headless"  ## the unit tests opt in
static var started: Array[String] = []  ## tests: "<key>:<ticks>" per stop

var hero: Hero = null
var left: int = 0
var key: StringName = &""
var actions: Array[StringName] = []  ## Run 35 U: the keys of the new power: a fresh press of any ends the stop early
var start_tick: int = 0
var ended_early: bool = false
static var early_ends: int = 0  ## tests: stops a key press ended


static func stop_ticks_for(key: StringName) -> int:
	var spec: Dictionary = HintTable.section("unlocks").get(String(key), {}) as Dictionary
	return clampi(int(spec.get("stop_ticks", 0)), 0, CombatConfig.get_i("hints", "unlock_stop_max_ticks", 90))


## True when a live enemy stands within the safe distance of `h` (a stop never starts near a threat).
static func threatened(h: Node2D, tree: SceneTree) -> bool:
	var safe: float = CombatConfig.get_f("hints", "unlock_safe_px", 160.0)
	for n: Node in tree.get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null or not is_instance_valid(e) or not e.is_inside_tree():
			continue
		var dead: Variant = e.get(&"dead")
		if dead != null and bool(dead):
			continue
		if e.global_position.distance_to(h.global_position) <= safe:
			return true
	return false


## Starts the stop for `key` on the current scene's hero. Returns the ticks held (0 = none).
static func start(key: StringName) -> int:
	if not enabled or not HintTable.on():
		return 0
	var ticks: int = stop_ticks_for(key)
	if ticks <= 0:
		return 0
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	var h: Hero = tree.get_first_node_in_group(&"hero") as Hero
	if h == null or not h.is_inside_tree() or threatened(h, tree):
		return 0
	var old: Node = h.get_node_or_null(^"UnlockBeat")
	if old != null:
		old.free()
	var b: UnlockBeat = UnlockBeat.new()
	b.name = "UnlockBeat"
	b.hero = h
	b.left = ticks
	b.key = key
	b.actions = _actions_of(key)
	b.start_tick = h.input.tick
	h.add_child(b)
	UnlockClip.attach_to(b, key)  # Run 36 K: the power's clip plays beside the cap
	if not PowerTeach.on():  # Run 45 W (F2 WORLD > R45 POWER TEACH ON): an unlock never pauses him: the cap, the clip and the icon's flight play over live play (GG: "doesn't halt the progress")
		h.input.set_lock(REASON, true)
	started.append("%s:%d" % [key, ticks])
	return ticks


static func reset_for_test() -> void:
	started.clear()
	early_ends = 0


## Run 35 U (item 3): the actions of the key cap that teaches `key` (data/ui/hints.json "unlocks" cap -> "caps" keys): "dash" -> [dash], "double_jump" -> [jump, jump], "grimoire" -> [skills].
static func _actions_of(key: StringName) -> Array[StringName]:
	var spec: Dictionary = HintTable.section("unlocks").get(String(key), {}) as Dictionary
	var out: Array[StringName] = []
	for a: StringName in HintTable.cap_keys(String(spec.get("cap", ""))):
		if not out.has(a):
			out.append(a)
	return out


func _physics_process(_d: float) -> void:
	if R38Tree.on() and not ended_early and hero != null and is_instance_valid(hero) and hero.input.tick > start_tick + 1:
		for a: StringName in actions:  # the new key pressed: he has seen it, the stop is over (GG kept the 0.9 s; the key ends it early)
			if Input.is_action_just_pressed(a):  # the device itself: the sampler is off while his input is locked (it hands out nothing)
				ended_early = true
				early_ends += 1
				left = 0
	left -= 1
	if left <= 0 or hero == null or not is_instance_valid(hero):
		queue_free()


func _exit_tree() -> void:
	if hero != null and is_instance_valid(hero) and hero.input != null:
		hero.input.set_lock(REASON, false)
		if key != &"" and hero.is_inside_tree() and not hero.is_queued_for_deletion():
			UnlockFly.go(hero, key)  # Run 35 U: its icon flies to the HUD (nothing for a power without an icon or with the row OFF)
