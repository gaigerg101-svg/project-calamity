class_name R56Lesson
extends RefCounted
## Run 56 lane T: one lesson's count and its cap (ANSWERS 3, 4). The owner (R56Yard, R56Home, the Forest's lessons) says each tick whether
## a line is up and whether he is in the lesson's screen, and calls success() / fail() / progress(); this decides the cap:
##   shows when he is in its screen, no line is up and it is not learnt; hides while a line is up (never a cap under words);
##   learnt at `need` successes (the lesson's TWICE): the cap sinks and is gone; it comes back after 2 fails or IDLE_F ticks with no progress
##   (until the lesson is passed: `passed` = the owner moved on).
## R56Lessons.cap_log notes the tick the cap first shows (the reader grids of rounds 2-3 are cut from it; the walk notes it as "r56t cap").

const IDLE_F: int = 480  ## 8 s without progress: the cap comes back (ANSWERS 4)
const FAILS_BACK: int = 2
const LATE_F: int = 90
const LOST_F: int = 300

var id: String = ""
var cap_id: String = ""
var plant: Vector2 = Vector2.INF
var need: int = 2
var successes: int = 0
var fails: int = 0
var idle_f: int = 0
var cap_f: int = 0  ## ticks the cap has stood (the novice bot's whitelist reads it)
var first_cap_tick: int = -1
var passed: bool = false
var quiet: bool = false  ## no cap until he fails twice or idles IDLE_F (the spar, the recap: nothing new is taught there)
var late: bool = false  ## a repeat of an input he has (RESEARCH2 3.3): the obstacle speaks first; the cap only after LATE_F ticks in its screen without the move, or a fail
var cap: R56Cap = null
var idle_max: int = 0  ## the longest stretch in its screen without progress (> LOST_F = LOST: ANSWERS 7b)
var first_right: int = -1  ## the physics frame of his first press of its key after the cap showed
var _keys_cache: Array[StringName] = []
var _back: bool = false  ## the cap came back after fails / idling


func _init(lesson_id: String, cap_lesson: String, at: Vector2, n: int) -> void:
	id = lesson_id
	cap_id = cap_lesson
	plant = at
	need = n


func learnt() -> bool:
	return successes >= need


func success() -> void:
	successes += 1
	idle_f = 0
	fails = 0
	_back = false
	R56Lessons.note("success", id)
	R56Lessons.funnel_set(id, "done_%d" % successes, Engine.get_physics_frames())
	if learnt() and cap != null and is_instance_valid(cap):
		cap.learnt()


func fail() -> void:
	fails += 1
	R56Lessons.note("fail", id)
	R56Lessons.funnel_add(id, "fails")
	if fails >= FAILS_BACK:
		_back = true


func progress() -> void:
	idle_f = 0


## One tick. host = the CanvasLayer the cap lives on; hero = the cap's avoid.
func tick(host: Node, hero: Node2D, line_up: bool, in_zone: bool) -> void:
	if cap_id == "" or passed:
		_hide()
		return
	if in_zone:
		idle_f += 1
		if idle_f > idle_max:
			idle_max = idle_f
		if idle_f >= IDLE_F:
			_back = true
	if first_cap_tick >= 0 and first_right < 0:
		for k: StringName in _keys():
			if InputMap.has_action(k) and Input.is_action_just_pressed(k):
				first_right = Engine.get_physics_frames()
				R56Lessons.funnel_set(id, "first_right", first_right)
				R56Lessons.funnel_set(id, "cap_to_right", first_right - first_cap_tick)
				break
	var due: bool = not late or idle_f >= LATE_F or fails >= 1 or (cap != null and is_instance_valid(cap))
	var want: bool = in_zone and not line_up and ((not learnt() and not quiet and due) or _back)
	if want:
		if cap == null or not is_instance_valid(cap):
			cap = R56Cap.new()
			cap.name = "Cap_" + id
			cap.avoid = hero
			cap.plant_at = plant
			host.add_child(cap)
			cap.show_lesson(cap_id)
		elif not cap.visible or cap.sink_f >= 0:
			if cap.sink_f >= 0 and learnt() and not _back:
				return  # sinking: let it go
			cap.show_again()
		cap_f += 1
		if cap_f == 60:  # the novice walk's whitelist (ANSWERS 7b): a key whose cap has stood 60 ticks
			for k: StringName in _keys():
				if not R56Lessons.whitelist.has(k):
					R56Lessons.whitelist.append(k)
			if cap_id == "hold_jump" and not R56Lessons.whitelist.has(&"jump_hold"):
				R56Lessons.whitelist.append(&"jump_hold")
		if first_cap_tick < 0:
			first_cap_tick = Engine.get_physics_frames()
			R56Lessons.cap_shown(id, cap_id)
			R56Lessons.funnel_set(id, "cap", first_cap_tick)
	else:
		if cap != null and is_instance_valid(cap) and cap.visible and cap.sink_f < 0:
			if learnt() and not _back:
				cap.learnt()
			else:
				cap.visible = false
		if not in_zone or line_up:
			cap_f = 0 if not in_zone else cap_f


func pass_on() -> void:
	passed = true
	R56Lessons.funnel_set(id, "idle_max", idle_max)
	R56Lessons.funnel_set(id, "lost", idle_max > LOST_F)
	R56Lessons.funnel_set(id, "passed", Engine.get_physics_frames())
	_hide()


func _keys() -> Array[StringName]:
	if _keys_cache.is_empty() and HintTable.has_cap(cap_id):
		_keys_cache = HintTable.cap_keys(cap_id)
	return _keys_cache


func _hide() -> void:
	if cap != null and is_instance_valid(cap):
		cap.visible = false


## The cap is up now (the novice bot's whitelist and the reader grids).
func cap_up() -> bool:
	return cap != null and is_instance_valid(cap) and cap.visible and cap.sink_f < 0
