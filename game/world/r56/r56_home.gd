class_name R56Home
extends Node
## Run 56 lane T (row r56_tutorial; docs/goal56/LESSONS.md H1-H3, RESEARCH2 3.8: home is the quiet stretch, control within seconds):
## home's three lessons in order, one at a time, never under words:
##   H1 MOVE: the MOVE plate (both arrows) ahead of him the moment he has control; nothing else asks for him (Talk's Q caps are off, his
##      wake thought waits); 40 px walked = one success, two = learnt: the plate sinks, then his wake thought (`mono_cot`) plays.
##   H2 JUMP: when the thought has ended, the JUMP plate stands at the chest (HomeChest); a jump = one success, two = learnt.
##   H3 LOOK: then the room's looks open (Talk), with the LOOK plate (Q + LOOK) under the nearest thing to look at; two looks = learnt (the
##      bare Q cap over each thing stays, as the town's Talk).
## The whisper (`home_whisper`, `mono_whisper`) plays at the FIRST of: 120 ticks after his second look; his first step into Corvin's range;
## 600 ticks after his second jump; always before Seren comes in (home28 waits for lesson "whisper", as today). No line is new or reworded.
## home28.gd's own lesson tick and its wake thought yield to this node (`# R56T` hunks in `_r31_tick` and `_r31_start`).

const MOVE_PX: float = 40.0
const CORVIN_PX: float = 70.0  ## a step wider than home28's Corvin range (40): the whisper comes before his first line
const WHISPER_LOOK_F: int = 120
const WHISPER_JUMP_F: int = 600
const LOOK_PX: float = 70.0
const PLATE_UP: float = 30.0  ## a plate's bottom stands this far above the floor (round-2 readers: low plates got lost on the floor's edge)

var room: Node2D = null
var hero: Hero = null
var layer: CanvasLayer = null
var move: R56Lesson = null
var jump: R56Lesson = null
var look: R56Lesson = null
var phase: StringName = &"wait"  ## wait (the ink), move, thought, jump, look, done
var f: int = 0
var log: Array[String] = []  ## tests: "move", "thought", "jump", "look", "whisper:<why>"
var _x0: float = 0.0
var _walked: float = 0.0
var _was_floor: bool = true
var _jumped_f: int = -1
var _looked_f: int = -1
var _seen0: int = 0
var _whispered: bool = false
var _bot_jumps: int = 0


func _ready() -> void:
	process_physics_priority = -10  # before the hero reads his scene input (the walk bot's scene_move_x) and before home28's own tick
	hero = room.get(&"hero") as Hero
	layer = CanvasLayer.new()
	layer.name = "R56Caps"
	layer.layer = 50
	add_child(layer)
	var fy: float = float(room.get(&"floor_y"))
	var chest: Vector2 = room.call(&"spot", "HomeChest", Vector2(319.0, fy)) as Vector2
	move = R56Lesson.new("H1", "drift", Vector2.INF, 2)
	jump = R56Lesson.new("H2", "jump", Vector2(chest.x - 46.0, fy - PLATE_UP), 2)  # beside the chest on his side (18:47: planted on it, the plate hid the chest: a baseline reader's complaint)
	look = R56Lesson.new("H3", "r56_look", Vector2.INF, 2)
	var talk: Node = room.get(&"talk") as Node
	if talk != null:
		talk.set_physics_process(false)  # no Q cap while MOVE and JUMP are taught


func _line_up() -> bool:
	return bool(room.get(&"_busy")) or StoryLines.busy()


func _physics_process(_d: float) -> void:
	if hero == null or not is_instance_valid(hero) or bool(room.get(&"done")):
		return
	f += 1
	var p: Vector2 = hero.global_position
	if R56Yard.DEBUG and f % 60 == 0:
		print("R56T HOME f=%d phase=%s x=%.0f smx=%.2f locked=%s line=%s busy=%s free=%s cap=%s succ=%d/%d/%d" % [f, phase, p.x, hero.input.scene_move_x,
			hero.input.is_locked(), StoryLines.busy(), room.get(&"_busy"), room.get(&"_free"), move.cap_up() or jump.cap_up() or look.cap_up(),
			move.successes, jump.successes, look.successes])
	var on: bool = hero.is_on_floor()
	var jumped: bool = _was_floor and not on and hero.velocity.y < 0.0
	_was_floor = on
	match phase:
		&"wait":
			if bool(room.get(&"_free")):
				phase = &"move"
				_x0 = p.x
				move.plant = Vector2(p.x + 70.0 * (1.0 if p.x < 300.0 else -1.0), float(room.get(&"floor_y")) - PLATE_UP)  # ahead of him, above the floor's edge
				log.append("move")
		&"move":
			_walked += absf(p.x - _x0)  # walked, either way (a wall or the chest in his way never holds the count)
			_x0 = p.x
			if _walked >= MOVE_PX:
				_walked -= MOVE_PX
				move.success()
			move.tick(layer, hero, _line_up(), true)
			if move.learnt():
				move.pass_on()
				phase = &"thought"
				log.append("thought")
				room.call(&"_say_free", "mono_cot", hero)  # his wake thought, now that he walks (no cap under it)
		&"thought":
			if not _line_up():
				phase = &"jump"
				log.append("jump")
		&"jump":
			if jumped:
				jump.success()
			jump.tick(layer, hero, _line_up(), true)
			if jump.learnt():
				jump.pass_on()
				_jumped_f = f
				phase = &"look"
				log.append("look")
				var talk: Node = room.get(&"talk") as Node
				if talk != null:
					talk.set_physics_process(not R56Lessons.novice)  # the novice walk: the looks open once the LOOK plate has stood 60 ticks (the walk's Talk reads a thing as it passes)
				_seen0 = (room.get(&"seen") as Array).size()
		&"look":
			var seen: int = (room.get(&"seen") as Array).size()
			while seen - _seen0 > look.successes and not look.learnt():
				look.success()
			var spot: Vector2 = _nearest_look(p)
			look.plant = spot
			if look.cap != null and is_instance_valid(look.cap):
				look.cap.plant_at = spot
			look.tick(layer, hero, _line_up(), spot.is_finite() and absf(spot.x - p.x) <= LOOK_PX and hero.is_on_floor())  # never while he is in the air
			if R56Lessons.novice and look.cap_f >= 60:
				var talk2: Node = room.get(&"talk") as Node
				if talk2 != null and not talk2.is_physics_processing():
					talk2.set_physics_process(true)
			if look.learnt() and _looked_f < 0:
				_looked_f = f
				look.pass_on()
				phase = &"done"
	_whisper_tick(p)
	if Story.botting():
		_bot()


## The nearest thing to look at that he has not looked at yet (Talk's spots: the window, the portrait, the sword), on the floor under it.
func _nearest_look(p: Vector2) -> Vector2:
	var best: Vector2 = Vector2.INF
	var seen: Array = room.get(&"seen") as Array
	for n: Node in room.get_children():
		if not String(n.name).begins_with("Look_"):
			continue
		var id: String = String(n.name).trim_prefix("Look_")
		if seen.has(id):
			continue
		var x: float = (n as Node2D).global_position.x
		if not best.is_finite() or absf(x - p.x) < absf(best.x - p.x):
			best = Vector2(x, float(room.get(&"floor_y")) - PLATE_UP)  # under the thing itself (round 2: "look at what?")
	return best


func _whisper_tick(p: Vector2) -> void:
	if _whispered or _line_up():
		return
	var lesson: Array = room.get(&"lesson") as Array
	if lesson.has("whisper"):
		_whispered = true
		return
	var why: String = ""
	if _looked_f >= 0 and f - _looked_f >= WHISPER_LOOK_F:
		why = "looks"
	elif _jumped_f >= 0 and f - _jumped_f >= WHISPER_JUMP_F:
		why = "jumps"
	else:
		var corvin: Node2D = room.get(&"corvin") as Node2D
		if corvin != null and phase != &"wait" and phase != &"move" and absf(p.x - corvin.global_position.x) <= CORVIN_PX:
			why = "corvin"
	if why == "":
		return
	_whispered = true
	log.append("whisper:" + why)
	lesson.append("whisper")  # home28 lets Seren in once the whisper is in its lesson list (as today)
	room.call(&"_r31_whisper")


## home28's walk bot yields to this one while MOVE and JUMP are taught (its own _bot_step walks him to the things after).
func drives_bot() -> bool:
	return phase in [&"wait", &"move", &"thought", &"jump"]


## The walk's bot: a walk right for MOVE, then to the chest and two jumps (home28's _bot_step takes him to the things for LOOK).
func _bot() -> void:
	var bj0: int = int(room.get(&"_bot_jump_f"))
	if phase != &"jump" and bj0 > 0 and bj0 < 40:
		room.call(&"_bot_jump")  # let home28's jump helper run to its end: it locks his input again (the walk drives him by scene_move_x)
	elif phase in [&"look", &"done"] and (bj0 == 0 or bj0 >= 40) and hero.is_on_floor() and absf(hero.velocity.x) < 1.0 			and absf(hero.input.scene_move_x) > 0.0 and absf(hero.global_position.x - (jump.plant.x + 46.0)) < 36.0:
		room.set(&"_bot_jump_f", 0)  # the chest in his way: hop it, as a person does (home28's own rule, in its yielded lesson tick)
		room.call(&"_bot_jump")
	match phase:
		&"thought":
			hero.input.scene_move_x = 0.0
		&"jump":
			var chest: float = jump.plant.x + 46.0
			var dx: float = chest - 30.0 - hero.global_position.x
			if jump.cap_up() and (not R56Lessons.novice or jump.cap_f >= 60):
				if absf(dx) > 6.0 and _bot_jumps == 0:
					hero.input.scene_move_x = 0.55 if dx > 0.0 else -0.55
				else:
					hero.input.scene_move_x = 0.0
					var bj: int = int(room.get(&"_bot_jump_f"))
					if bj == 0 or bj >= 40:
						if bj >= 40:
							room.set(&"_bot_jump_f", 0)
						_bot_jumps += 1
					room.call(&"_bot_jump")
			else:
				hero.input.scene_move_x = 0.0
		&"move":  # toward the room's middle, away from the chest (a wall on his way would hold him)
			var dir: float = -0.55 if hero.global_position.x > 200.0 else 0.55
			hero.input.scene_move_x = 0.0 if R56Lessons.novice and move.cap_f < 60 else dir
