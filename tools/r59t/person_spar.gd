extends RefCounted
## Run 59 T (N14): a PERSON-PACED player for the spar with Seren (one command:
## `python tools/r58t/check.py c --bot=res://tools/r59t/person_spar.gd --from=9 --to=9 --r59=1`). Like a person who learns her: walk in,
## see her RED tell, back off (or jump) after a reaction of REACT_F ticks, step in while she recovers and land two blows a press apart
## (PRESS_GAP_F), poke her guard once now and then, keep a fencer's distance. It prints `R59T SPAR <s> hp <her bar> blows <open>/<guard>
## attacks <n> hero <hp>` every 5 s and `R59T SPAR END <s>` when the spar is won. Pace pinned here, never tuned after a reading.

const REACT_F: int = 14  ## a person sees the tell and moves this many ticks later
const PRESS_GAP_F: int = 20
const POKE_EVERY_F: int = 150  ## a poke at her guard now and then

var scene: Node2D = null
var hero: Hero = null
var t: int = 0
var _held: Dictionary = {}
var _seen_tell: int = -1
var _last_press: int = -1000
var _presses_open: int = 0
var _last_poke: int = 0
var _t0: int = -1
var _done: bool = false


func attach(s: Node2D) -> void:
	scene = s
	hero = s.get(&"hero") as Hero


func _hold(a: StringName, on: bool) -> void:
	if on:
		Input.action_press(a)
		_held[a] = true
	elif _held.has(a):
		Input.action_release(a)
		_held.erase(a)


func release() -> void:
	for a: StringName in _held.keys():
		Input.action_release(a)
	_held.clear()


func _press(a: StringName) -> void:
	_hold(a, true)
	_last_press = t


func tick() -> void:
	t += 1
	if scene == null or hero == null:
		return
	_hold(&"attack_a", false)
	_hold(&"jump", false)
	var stage: String = String(scene.get(&"t58"))
	var seren: SerenSpar = scene.get(&"seren") as SerenSpar
	if stage != "spar" or seren == null or seren.mode != &"spar":
		if stage == "lessons":  # walk into the ring
			_hold(&"move_right", true)
		else:
			_hold(&"move_right", false)
			_hold(&"move_left", false)
		return
	if _t0 < 0:
		_t0 = t
	if seren.r59_done():
		if not _done:
			_done = true
			print("R59T SPAR END %.1f s blows %d/%d attacks %d hero %d" % [float(t - _t0) / 60.0, seren.r59_open_blows, seren.r59_guard_blows, seren.r59_attacks, hero.hp])
		release()
		return
	if (t - _t0) % 300 == 0:
		print("R59T SPAR %.0f s hp %d/%d blows %d/%d attacks %d hero %d" % [float(t - _t0) / 60.0, seren.r59_hp, seren.r59_max, seren.r59_open_blows, seren.r59_guard_blows, seren.r59_attacks, hero.hp])
	var dx: float = seren.global_position.x - hero.global_position.x
	var dist: float = absf(dx)
	var toward: int = 1 if dx > 0.0 else -1
	hero.input.mouse_override = seren.global_position + Vector2(0.0, -28.0)
	match seren.state:
		&"tell", &"attack":
			if _seen_tell < 0:
				_seen_tell = t
			if t - _seen_tell >= REACT_F and dist < 90.0:  # back off out of her reach
				_hold(&"move_right", toward < 0)
				_hold(&"move_left", toward > 0)
			else:
				_hold(&"move_right", false)
				_hold(&"move_left", false)
			return
		&"recover", &"stagger":
			_seen_tell = -1
			if dist > 34.0:
				_hold(&"move_right", toward > 0)
				_hold(&"move_left", toward < 0)
				return
			_hold(&"move_right", false)
			_hold(&"move_left", false)
			if hero.facing != toward:
				_hold(&"move_right", toward > 0)
				_hold(&"move_left", toward < 0)
				return
			if t - _last_press >= PRESS_GAP_F and _presses_open < 2:
				_press(&"attack_a")
				_presses_open += 1
			return
	_seen_tell = -1
	_presses_open = 0
	if seren.get(&"_open_f") as int > 0 and dist <= 40.0 and t - _last_press >= PRESS_GAP_F:
		_press(&"attack_a")
		return
	# keep a fencer's distance (~70 px): close in slowly, let her come
	if dist > 80.0:
		_hold(&"move_right", toward > 0)
		_hold(&"move_left", toward < 0)
	elif dist < 50.0:
		_hold(&"move_right", toward < 0)
		_hold(&"move_left", toward > 0)
	else:
		_hold(&"move_right", false)
		_hold(&"move_left", false)
		if t - _last_poke >= POKE_EVERY_F and dist < 60.0:
			_last_poke = t
			_hold(&"move_right", toward > 0)
			_hold(&"move_left", toward < 0)
			_press(&"attack_a")
