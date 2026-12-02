extends "res://tools/r58t/skilled_bot.gd"
## Run 58 T: the NOVICE bot (docs/goal58/TUTORIAL_DESIGN.md v3 section 4; its pace is PINNED by the paper, never changed after a reading):
##   * it presses ONLY keys whose plate it has SEEN DRAWN on screen (R58Plate.seen_by: visible, inside the room's view, not under his
##     body; a plate seen once stays known), and moves only after the MOVE plate;
##   * it reads each new plate for 2.0 s (120 ticks) before its first press; it waits 1.0 s (60 ticks) after each lamp;
##   * it moves in 40-tick holds with 15-tick gaps;
##   * at each lesson's pressure beat it presses its first timed key 20 ticks LATE, once (a novice's miss), then recovers.
## It plays each lesson with the skilled bot's solution under those limits (the solution is the room's; the hands are a beginner's).

const READ_F: int = 120
const REP_PAUSE_F: int = 60
const HOLD_F: int = 40
const GAP_F: int = 15
const LATE_F: int = 20
const TIMED: Array[StringName] = [&"jump", &"attack_a", &"attack_b", &"parry", &"dash", &"move_down"]

var known: Dictionary = {}  ## action -> true (from plates seen drawn)
var plates_seen: Dictionary = {}  ## plate instance id -> tick first seen
var _pause_until: int = 0
var _lamps_seen: int = 0
var _late_done: Dictionary = {}  ## room -> true once its late press was spent
var _late_queue: Dictionary = {}  ## action -> tick to press it
var _move_t0: int = 0
var log_lines: Array[String] = []


func _hold(a: StringName, on: bool) -> void:
	if on:
		if a in [&"move_left", &"move_right"]:
			if not known.has(&"move_right"):
				on = false
			elif hero != null and hero.is_on_floor() and (t - _move_t0) % (HOLD_F + GAP_F) >= HOLD_F:
				on = false  # the beginner's gap between holds (on the ground: nobody lets go of the direction in mid-jump)
		elif not known.has(a):
			on = false  # no plate has shown this key yet
		elif a in TIMED and scene != null:
			var i: int = int(scene.get(&"cur_room"))
			if lessons != null and i >= 0 and lessons.room_id(i) != "spar" and lessons.pressure(i) and not _late_done.has(i):
				_late_done[i] = true
				_late_queue[a] = t + LATE_F
				log_lines.append("%d late %s in room %d" % [t, a, i])
				on = false
	super(a, on)


func _see_plates() -> void:
	var view: Rect2 = scene.call(&"view_rect") as Rect2
	for p: Variant in scene.get(&"plates") as Array:
		var pl: R58Plate = p as R58Plate
		if pl == null or plates_seen.has(pl.get_instance_id()):
			continue
		if pl.seen_by(hero, view):
			plates_seen[pl.get_instance_id()] = t
			for k: StringName in pl.keys:
				known[k] = true
			if pl.cap_id == "move":
				known[&"move_left"] = true
				known[&"move_right"] = true
			_pause_until = t + READ_F
			log_lines.append("%d read plate %s %s" % [t, pl.cap_id, pl.keys])
	# the class pick's caps (1 / 2 / 3) and the spar need nothing new; after the pick his weapon's attack is the same key


func tick() -> void:
	t += 1
	if scene == null or lessons == null or hero == null:
		return
	_see_plates()
	var lamps: int = 0
	for r: int in lessons.reps:
		lamps += r
	if lamps > _lamps_seen:
		_lamps_seen = lamps
		_pause_until = maxi(_pause_until, t + REP_PAUSE_F)
	for a: StringName in _late_queue.keys():
		if t >= int(_late_queue[a]):
			_late_queue.erase(a)
			Input.action_press(a)
			_held[a] = true
	if t < _pause_until:
		release()
		_jump_f = 0
		_down_f = 0
		return
	t -= 1  # the skilled tick counts this tick itself
	super()


## A run that starts mid-yard (check b --from=N): the plates of the rooms before N count as already seen (he read them on his way).
func seed_known(upto_room: int) -> void:
	for p: Variant in scene.get(&"plates") as Array:
		var pl: R58Plate = p as R58Plate
		if pl != null and int(pl.get_meta(&"room", 99)) < upto_room:
			plates_seen[pl.get_instance_id()] = 0
			for k: StringName in pl.keys:
				known[k] = true
			if pl.cap_id == "move":
				known[&"move_left"] = true
				known[&"move_right"] = true
