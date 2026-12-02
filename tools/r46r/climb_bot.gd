extends Node
## Run 46 lane R: the walk's climber in the frozen shaft (Arena46.bot_tick runs it while the fight's phase is above the segment he stands in). It plays the
## route a person takes (data `climb` in rooms/snow/boss46/arena46.json): walk to a spot, hook the listed anchors one after another (aim, press, hang),
## then jump (and jump again at the top) onto the new segment's footing. Through the input seam only (Input actions + hero.grapple.aim_point), never a move
## by hand; a step that fails twice is an ASSIST (he is put on the segment's checkpoint, counted and logged, never hidden). Every action it pressed is
## released on exit (Run 45 LEARNED 1).

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"grapple"]
const STEP_TIMEOUT_F: int = 300
const NEAR_PX: float = 22.0

var arena: Node = null
var hero: Hero = null
var target: int = 0
var step: int = 0
var tries: int = 0
var assists: int = 0
var hooks: int = 0
var log: Array[String] = []
var _route: Dictionary = {}
var _t_step: int = 0
var _press_f: int = 0
var _jumps: int = 0
var _held: Dictionary[StringName, bool] = {}


func setup(a: Node, h: Hero) -> void:
	arena = a
	hero = h


func climbing() -> bool:
	return target > 0


## Start the climb to segment `seg` (from the arena's data route).
func begin(seg: int) -> void:
	if target == seg:
		return
	release_all()  # start clean: a key another bot left held (move_left under our move_right) would stand him still
	target = seg
	step = 0
	tries = 0
	_t_step = 0
	_jumps = 0
	var d: Dictionary = arena.get(&"d") as Dictionary
	_route = ((d.get("climb", {}) as Dictionary).get(str(seg), {}) as Dictionary)
	log.append("begin %d" % seg)


func _hooks() -> Array:
	return _route.get("hooks", []) as Array


## One tick; false once he stands on the segment (or there is nothing to climb).
func tick() -> bool:
	if target <= 0 or hero == null or not is_instance_valid(hero):
		return false
	if int(arena.get(&"reached")) >= target:
		log.append("reached %d (step %d, assists %d)" % [target, step, assists])
		target = 0
		release_all()
		return false
	_t_step += 1
	if _t_step > STEP_TIMEOUT_F:
		_fail()
		return true
	var n: int = _hooks().size()
	if step == 0:
		_walk()
	elif step <= n:
		_hook_step(step - 1)
	else:
		_jump_step()
	return true


func _walk() -> void:
	if not hero.is_on_floor() and hero.grapple.phase == Grapple.PHASE_NONE:
		_hold_action(&"move_left", false)
		_hold_action(&"move_right", false)
		return
	var wx: float = float(_route.get("walk_x", hero.global_position.x))
	var dx: float = wx - hero.global_position.x
	if absf(dx) > 6.0 and hero.grapple.phase == Grapple.PHASE_NONE:
		_hold_action(&"move_right", dx > 0.0)
		_hold_action(&"move_left", dx < 0.0)
		return
	_hold_action(&"move_left", false)
	_hold_action(&"move_right", false)
	_next()


## The anchor nearest the route's point: a ring there (it may be swinging) or the point itself (a plank's underside, a solid).
func _aim_of(i: int) -> Vector2:
	var a: Array = _hooks()[i] as Array
	var want: Vector2 = Vector2(float(a[0]), float(a[1]))
	var best: Vector2 = want
	var best_d: float = 160.0
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r != null and r.visible and r.global_position.distance_to(want) < best_d:
			best_d = r.global_position.distance_to(want)
			best = r.global_position
	return best


func _hook_step(i: int) -> void:
	var aim: Vector2 = _aim_of(i)
	var g: Grapple = hero.grapple
	if g.phase == Grapple.PHASE_HOLD and g.anchor.distance_to(aim) <= NEAR_PX:
		_hold_action(&"grapple", false)
		_next()
		return
	if _press_f > 0:
		_press_f -= 1
		g.aim_point = aim
		if _press_f == 0:
			_hold_action(&"grapple", false)
		return
	var ready: bool = hero.is_on_floor() or g.phase == Grapple.PHASE_HOLD
	if ready and (g.phase == Grapple.PHASE_NONE or g.phase == Grapple.PHASE_HOLD):
		g.aim_point = aim
		_hold_action(&"grapple", true)
		_press_f = 8
		hooks += 1


func _jump_step() -> void:
	var dir: int = int(_route.get("jump_dir", 0))
	_hold_action(&"move_left", dir < 0)
	_hold_action(&"move_right", dir > 0)
	hero.grapple.aim_point = null
	if _jumps == 0:
		_hold_action(&"jump", true)
		_jumps = 1
		_press_f = 14
		return
	if _press_f > 0:
		_press_f -= 1
		if _press_f == 0:
			_hold_action(&"jump", false)
		return
	if _jumps == 1 and not hero.is_on_floor() and hero.velocity.y >= -20.0:
		_hold_action(&"jump", true)  # the second jump at the top of the first
		_jumps = 2
		_press_f = 12
		return
	if hero.is_on_floor() and _jumps >= 1 and _t_step > 30:
		_fail()  # landed but not on the new segment


func _next() -> void:
	step += 1
	_t_step = 0
	_press_f = 0


func _fail() -> void:
	tries += 1
	log.append("fail target %d step %d at (%d, %d) phase %s" % [target, step, int(hero.global_position.x), int(hero.global_position.y), String(hero.grapple.phase)])
	release_all()
	hero.grapple.cancel(&"bot")
	if tries >= 2:
		assists += 1
		var cp: Vector2 = arena.call(&"checkpoint", target) as Vector2
		hero.global_position = cp + Vector2(0.0, -2.0)
		hero.velocity = Vector2.ZERO
		log.append("ASSIST put on checkpoint %d" % target)
		tries = 0
	step = 0
	_t_step = 0
	_jumps = 0


func _hold_action(a: StringName, on: bool) -> void:
	if on and not bool(_held.get(a, false)):
		Input.action_press(a)
		_held[a] = true
	elif not on and bool(_held.get(a, false)):
		Input.action_release(a)
		_held[a] = false


func release_all() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
		_held[a] = false
	if hero != null and is_instance_valid(hero):
		hero.grapple.aim_point = null
	_press_f = 0


func _exit_tree() -> void:
	release_all()
