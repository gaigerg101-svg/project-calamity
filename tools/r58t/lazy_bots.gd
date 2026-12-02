extends RefCounted
## Run 58 T: the lazy bots of check (a) (docs/goal58/TUTORIAL_DESIGN.md v3 section 4). Each one presses keys the way the walk does
## (Input.action_press / release) and must be STOPPED by the gates it is listed against (section 5):
##   rt    the run-through bot: holds RIGHT; jump held 18 ticks every 36; dash every 30; never attack, special, parry, Down or left.
##   tap   rt with the jump held 4 ticks (a tap), holding toward the face (finding 1: a tap + mantle tops out ~87 px).
##   mash  every 4-8 ticks (seeded) a new set of held keys, each of left / right / jump / dash / attack / parry / Down with p = 0.3.
##   ma    rt + attack every 6 ticks (a lazy person hammering the mouse); ma2: + right click every 6 ticks.
## Used by tools/r58t/check_a.gd and tests/r58_t_*: `var b = load(PATH).new(kind, seed)`, then b.tick() once a physics tick, b.release() at the end.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"move_down"]

var kind: String = "rt"
var t: int = 0
var _held: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_mash: int = 0


func _init(k: String = "rt", seed_v: int = 58) -> void:
	kind = k
	_rng.seed = seed_v


func _hold(a: StringName, on: bool) -> void:
	if on and _held.has(a) and not Input.is_action_pressed(a):
		Input.action_press(a)  # R59T: a window that lost focus released every action: pressed again
	if on and not _held.has(a):
		Input.action_press(a)
		_held[a] = true
	elif not on and _held.has(a):
		Input.action_release(a)
		_held.erase(a)


func release() -> void:
	for a: StringName in _held.keys():
		Input.action_release(a)
	_held.clear()


func tick() -> void:
	t += 1
	match kind:
		"rt", "ma", "ma2":
			_hold(&"move_right", true)
			_hold(&"jump", t % 36 < 18)
			_hold(&"dash", t % 30 == 0)
			if kind != "rt":
				_hold(&"attack_a", t % 6 == 0)
			if kind == "ma2":
				_hold(&"attack_b", t % 6 == 3)
		"tap":
			_hold(&"move_right", true)
			_hold(&"jump", t % 36 < 4)
			_hold(&"dash", t % 30 == 0)
		"mash":
			if t >= _next_mash:
				_next_mash = t + _rng.randi_range(4, 8)
				for a: StringName in ACTIONS:
					if a == &"attack_b":
						continue
					_hold(a, _rng.randf() < 0.3)
