class_name R56Novice
extends RefCounted
## Run 56 lane T (ANSWERS 7b): the novice walk on TODAY's yard (Run 31's course, the row OFF), for the baseline row of the meter. The old
## yard's own bot (rooms/story/training.gd bot_tick) asks hold() first (`# R56T` hunk, only while R56Lessons.novice: a walk's --novice):
## the bot waits while a cap has stood under 60 ticks, and 21 ticks at each step's try before its first action. Per step it records, in
## R56Lessons.funnel["old_<step>"]: cap (the tick the step's cap first showed, if it has one), try (the try's start), first_right, cap_to_right,
## done, idle_max (ticks in the try with no step done), lost (> 300). No other file changes: the OFF side is Run 55 when --novice is absent.

const CAP_F: int = 60
const WAIT_F: int = 21

static var _key_f: int = 0
static var _step: int = -99
static var _try_f: int = 0


static func hold(room: Node) -> bool:
	var keys: CanvasItem = room.get(&"keys") as CanvasItem
	var steps: Array = room.get(&"_steps") as Array
	var si: int = int(room.get(&"step"))
	var stage: StringName = room.get(&"tstage") as StringName
	var id: String = "old_" + (String(steps[si]) if si >= 0 and si < steps.size() else "intro")
	if si != _step:
		_step = si
		_key_f = 0
		_try_f = 0
	var up: bool = keys != null and keys.visible
	if up:
		_key_f += 1
		if not R56Lessons.funnel.has(id) or not (R56Lessons.funnel[id] as Dictionary).has("cap"):
			R56Lessons.funnel_set(id, "cap", Engine.get_physics_frames())
	if stage == &"try":
		_try_f += 1
		if _try_f == 1:
			R56Lessons.funnel_set(id, "try", Engine.get_physics_frames())
		R56Lessons.funnel_set(id, "idle_max", _try_f)
		R56Lessons.funnel_set(id, "lost", _try_f > 300)
		for a: StringName in [&"jump", &"attack_a"]:
			if Input.is_action_just_pressed(a) and not (R56Lessons.funnel[id] as Dictionary).has("first_right"):
				var t: int = Engine.get_physics_frames()
				R56Lessons.funnel_set(id, "first_right", t)
				var c: int = int((R56Lessons.funnel[id] as Dictionary).get("cap", (R56Lessons.funnel[id] as Dictionary).get("try", t)))
				R56Lessons.funnel_set(id, "cap_to_right", t - c)
	elif stage == &"done_line" and R56Lessons.funnel.has(id):
		R56Lessons.funnel_set(id, "done", Engine.get_physics_frames())
	var wait: bool = (up and _key_f < CAP_F) or (stage == &"try" and _try_f < WAIT_F)
	if wait:
		for a: StringName in [&"move_left", &"move_right", &"jump", &"attack_a"]:
			room.call(&"_bot_hold", a, false)
	return wait
