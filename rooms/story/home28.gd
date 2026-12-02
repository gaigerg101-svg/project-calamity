extends StoryScene
## Run 28 O, beat 2 (docs/goal28/OPENING.md): home, PLAYABLE. He wakes on his cot and walks the room (run and jump only). Three things
## to look at, one line each, said as he comes to them (obj_cot, obj_portrait, obj_sword). Corvin by the lamp says his three lines as he
## comes near (home_corvin, _2, _3). When Corvin has said his piece (or after IDLE_SEREN_F), Seren comes in the door, two lines, and they
## go out together: a walk-cut on the doorframe into the town. Esc skips the scene. Run 27's home (home.tscn) is R28 ROUTE OFF.

const NEAR_PX: float = 22.0  ## he is "at" a thing this close (its marker's x)
const IDLE_SEREN_F: int = 2400  ## Seren comes in at the latest after this (40 s), whatever he has seen
const OBJECTS: Array = [["obj_cot", "ObjCot", 96.0], ["obj_portrait", "ObjPortrait", 250.0], ["obj_sword", "ObjSword", 470.0]]
const CORVIN_LINES: Array[String] = ["home_corvin", "home_corvin_2", "home_corvin_3"]

var seren: Node2D = null
var corvin: Node2D = null
var done: bool = false
var beats: Array[String] = []  ## tests: the beats as they ran
var seen: Array[String] = []  ## the objects he has looked at
var corvin_said: int = 0
var _obj_x: Dictionary[String, float] = {}
var _free: bool = false  ## he walks the room (after the ink, before Seren)
var _busy: bool = false  ## a line is being said
var _seren_in: bool = false


func _ready() -> void:
	build_space(Story.place_id("home28") if Story.scale28() else "home")  # the home at the hero's scale (R28 SCALE, a look: OFF until judged)
	var hs: Vector2 = spot("HeroSpot", Vector2(116.0, floor_y))
	build_hero(hs, 1)
	hide_hud(hero)
	corvin = build_npc(Story.corvin_id(), spot("CorvinSpot", Vector2(380.0, floor_y)), 1)  # seated, facing the lamp (right)
	npc_play(corvin, &"sit")
	for o: Array in OBJECTS:
		_obj_x[String(o[0])] = spot(String(o[1]), Vector2(float(o[2]), floor_y)).x
	build_camera(spot("CamLeft", Vector2(320.0, 180.0)))
	if Story.route30():
		_r30_look_spots()
	# R56 begin
	R56Places.apply(self, "home")  # Run 56 lead: the ONE first-minutes hook (lane B's bands, lane T's lessons, lane A's motion), after the space, the hero and the people are built; rows OFF = nothing is added
	# R56 end
	# R62T begin
	if R63Scope.beacons():
		_r62_door_mark()  # Run 62 T (the readers, round 2: "which door?"): the way out marked in the world (Run 63 W: the home's way-on mark, behind WORLD > R63 BEACONS)
	# R62T end
	_play()


# ------------------------------------------------------------------ Run 31 S: movement taught in the home's first 30 s (GG note 1)
## F2 STORY > R31 HOME LESSON (ON): control the moment the ink clears; MOVE caps by his feet; his wake thought plays as he walks; the
## window over the cot (a look at the dead god, Q), the chest to hop (JUMP caps by his feet as he nears it), the portrait (Q: the
## "touched" beat). The whisper waits until he has moved and jumped. OFF = Run 30 (the wake, the whisper, then the room).
const F2_LESSON: StringName = &"r31s_home_lesson"
const CHEST_NEAR_PX: float = 90.0
const WHISPER_AFTER_F: int = 120  ## ticks after the jump (or JUMP_LATE_F) before the whisper
const JUMP_LATE_F: int = 1500  ## 25 s: the jump cap shows by then even if he never nears the chest
var lesson: Array[String] = []  ## tests: "control", "move_cap", "moved", "jump_cap", "jumped", "whisper"
var _caps: FootCaps = null
var _lesson_f: int = -1
var _jumped_f: int = -1


static func lesson_on() -> bool:
	if not F2Tunables.has(F2_LESSON):
		F2Tunables.add_toggle("STORY", F2_LESSON, "R31 HOME LESSON", "ON (Run 31, GG note 1: movement taught in the first 30 s): the home gives control the moment the ink clears, the MOVE caps by his feet; JUMP by his feet at the chest; Q at the window (the dead god outside) and the portrait; the whisper waits until he has walked and jumped. OFF: Run 30 (his thought and the whisper first, then the room)", true)
	return F2Tunables.get_b(F2_LESSON, true)


func _r31_on() -> bool:
	return Story.route30() and lesson_on()


## The lesson's beats, one tick at a time (from _physics_process while he is free).
func _r31_tick() -> void:
	if _lesson_f < 0:
		return
	# R56T begin
	if get_node_or_null(^"R56Home") != null:
		return  # Run 56 T (WORLD > R56 TUTORIAL): MOVE, then JUMP, then LOOK, no cap under words (game/world/r56/r56_home.gd)
	# R56T end
	_lesson_f += 1
	if not lesson.has("move_cap") and _lesson_f >= 12:
		lesson.append("move_cap")
		_caps = FootCaps.show_for(hero, "move")
	if lesson.has("move_cap") and not lesson.has("moved") and (_caps == null or not is_instance_valid(_caps) or _caps.is_done()):
		lesson.append("moved")
	var chest: Vector2 = spot("HomeChest", Vector2.INF)
	var near_chest: bool = chest != Vector2.INF and absf(hero.global_position.x - chest.x) <= CHEST_NEAR_PX
	if lesson.has("moved") and not lesson.has("jump_cap") and (near_chest or _lesson_f >= JUMP_LATE_F):
		if _caps == null or not is_instance_valid(_caps):
			lesson.append("jump_cap")
			_caps = FootCaps.show_for(hero, "jump")
	if Story.botting() and lesson.has("jump_cap") and _bot_jump_f < 40:
		_bot_jump()  # (runs to its end: the lock comes back after the jump)
	elif Story.botting() and lesson.has("jumped") and _bot_jump_f >= 40 and hero.is_on_floor() and absf(hero.velocity.x) < 1.0 and absf(hero.input.scene_move_x) > 0.0 and chest != Vector2.INF and absf(hero.global_position.x - chest.x) < 36.0:
		_bot_jump_f = 0  # the chest in his way: hop it, as a person does
		_bot_jump()
	if lesson.has("jump_cap") and not lesson.has("jumped") and (_caps == null or not is_instance_valid(_caps) or _caps.is_done()):
		lesson.append("jumped")
		_jumped_f = _lesson_f
	if not lesson.has("whisper") and not _busy and not StoryLines.busy() and ((_jumped_f >= 0 and _lesson_f - _jumped_f >= WHISPER_AFTER_F) or _lesson_f >= JUMP_LATE_F + 600):
		lesson.append("whisper")
		_r31_whisper()


var _bot_jump_f: int = 0
var _bot_dir: StringName = &""


## A walk's bot (input locked, walked by scene_move_x): one held jump where the cap asks for it.
func _bot_jump() -> void:
	_bot_jump_f += 1
	if _bot_jump_f == 1:
		_bot_dir = &"move_right" if hero.input.scene_move_x > 0.0 else (&"move_left" if hero.input.scene_move_x < 0.0 else &"")
		hero.input.set_lock(LOCK, false)
		Input.action_press(&"jump")
		if _bot_dir != &"":
			Input.action_press(_bot_dir)  # over the chest, not straight up
	elif _bot_jump_f == 16:
		Input.action_release(&"jump")
	elif _bot_jump_f >= 40:
		if _bot_dir != &"":
			Input.action_release(_bot_dir)
		hero.input.set_lock(LOCK, true)


func _r31_whisper() -> void:
	_busy = true
	beats.append("whisper")
	await line("home_whisper", hero)
	await wait_f(20)
	await line("mono_whisper", hero)
	_busy = false


func _r31_start() -> void:
	beats.append("wake")
	lesson.append("control")
	_lesson_f = 0
	hero.input.set_lock(LOCK, Story.botting())
	_free = true
	# R56T begin
	if get_node_or_null(^"R56Home") != null:
		return  # Run 56 T: the wake thought plays after MOVE, the looks open after JUMP (game/world/r56/r56_home.gd)
	# R56T end
	if talk != null:
		talk.set_physics_process(true)
	_busy = true  # the wake thought first (the bot waits for it; a person already walks)
	await wait_f(40)
	await line("mono_cot", hero)  # the wake thought as he already walks
	_busy = false


var talk: Talk = null


## Run 30 S (BEATS.md beat 2: "walk + interact taught by the room"): the cot, the portrait and the sword are read on Q (the key cap over
## each, the town's Talk), not said as he walks past; a walk's bot still reads each as it passes.
func _r30_look_spots() -> void:
	talk = Talk.attach(self, hero, func(id: String, who: Node2D) -> void: _look(id, who))
	talk.set_physics_process(false)  # after the wake (his first thought, the whisper): then the room is his
	if _r31_on():
		var cot_x: float = float(_obj_x.get("obj_cot", 96.0))
		_obj_x.erase("obj_cot")  # the cot is where he wakes (his thought): the window over it is the look
		_obj_x["obj_window"] = spot("HomeWindow", Vector2(cot_x, floor_y)).x
		_obj_x["obj_portrait"] = spot("HomePortrait", Vector2(float(_obj_x.get("obj_portrait", 250.0)), floor_y)).x
		if Lore.on() and space != null and space.find_child("LoreSpot_home", true, false) != null:
			_obj_x.erase("obj_portrait")  # the portrait is a lore object now (Lore: the "touched" beat, read with Q)
	for k: String in _obj_x.keys():
		var n: Node2D = Node2D.new()
		n.name = "Look_" + k
		add_child(n)
		n.global_position = Vector2(_obj_x[k], floor_y - 8.0)
		var ls: Array[String] = [k]
		talk.add(n, ls)


func _look(id: String, _at: Node2D) -> void:
	if not seen.has(id):
		seen.append(id)
	# R60O begin
	if _r60 and id.begins_with("home_corvin") and corvin != null:
		_say_free(id, corvin)  # Run 60 O: Corvin's own lines on Q (opt-in), said by him
		return
	# R60O end
	_say_free(id, hero)  # his own thought about it, under his feet


# R60O begin
## Run 60 O (STORY > R60 OPENING, docs/goal60/OPENING_PAPER.md section 1; the lead's ruling 1, 00:50): control from the first second and the
## door works from the first tick; every home line is opt-in (walk up + the talk key): Corvin's two lines and the wake thought (on the window
## over the cot) join the Q looks; the whisper pair and Seren's entrance (home_seren_1/2/3, home_corvin_3) are not said (listed in
## docs/goal60/LINES_MOVED.md). Only the MOVE caps by his feet (JUMP is the yard's second lesson). A walk's bot walks to the door and reads
## nothing (a skipper) unless it is the reader walk (Story.bot_reads_all: it talks to every spot, once each). OFF = the Run 59 home exactly.
const R60_DOOR_PX: float = 10.0  ## his centre this close to the door's x = out
var _r60: bool = false
var _r60_f: int = 0


func _r60_on() -> bool:
	return Story.route30() and R60Scope.opening()


func _r60_start() -> void:
	_r60 = true
	beats.append("wake")
	lesson.append("control")
	hero.input.set_lock(LOCK, Story.botting())
	_free = true
	R60Chevron.show_over(hero)  # the readers: "which of the tiny figures is ME?" (3 s, opal)
	lesson.append("move_cap")
	_caps = FootCaps.show_for(hero, "move")  # the readers: the A / D caps are the FIRST thing drawn when control starts
	if talk != null:
		var cl: Array[String] = ["home_corvin", "home_corvin_2"]
		if corvin != null:
			talk.add(corvin, cl)
		for s: Dictionary in talk.spots:
			if String((s.get("lines", []) as Array)[0]) == "obj_window":
				s["lines"] = ["mono_cot", "obj_window"]  # the wake thought on the window over his cot (Q), before its look
		talk.set_physics_process(not Story.botting() or Story.bot_reads_all)


func _r60_tick() -> void:
	_r60_f += 1
	if _r60_f == 1:
		R60OWarm.step(get_tree(), &"town")  # the door works from the first tick: the next scene is asked at once, on worker threads (H5, U10)
	if done:
		return
	var chest: Vector2 = spot("HomeChest", Vector2.INF)
	var near_chest: bool = chest != Vector2.INF and absf(hero.global_position.x - chest.x) <= CHEST_NEAR_PX
	if near_chest and not lesson.has("jump_cap") and (_caps == null or not is_instance_valid(_caps) or _caps.is_done()):
		lesson.append("jump_cap")
		_caps = FootCaps.show_for(hero, "jump")  # the chest is in his way: the hop's caps by his feet (the yard's JUMP lesson comes second)
	var door: Vector2 = spot("Door", Vector2(600.0, floor_y))
	if Story.botting():
		if _r60_f % 30 == 1:
			r60_bot_talks(self, talk)  # the lore's own Talk too (it attaches after the room)
		if _bot_jump_f > 0 and _bot_jump_f < 40:
			_bot_jump()  # the hop over the chest runs to its end
		else:
			var reading: bool = Story.bot_reads_all and talk != null and (StoryLines.busy() or _r60_unread_near())
			hero.input.scene_move_x = 0.0 if reading or _r60_f < 15 else 1.0  # a person's 250 ms, then he holds the way to the door
			if chest != Vector2.INF and hero.is_on_floor() and absf(hero.velocity.x) < 1.0 and hero.input.scene_move_x > 0.0 and absf(hero.global_position.x - chest.x) < 40.0:
				_bot_jump_f = 0
				_bot_jump()  # the chest in his way: hop it, as a person does
	if hero.global_position.x >= door.x - R60_DOOR_PX:
		if StoryLines.busy():
			StoryLines.skip()  # an opt-in line he walks away from ends at the door (never a wait)
		_leave()


## A walk's bot is a person who skips the optional lines: every Talk in `room` answers it only on the reader walk (Story.bot_reads_all).
static func r60_bot_talks(room: Node, _own: Talk) -> void:
	for c: Node in room.get_children():
		if c is Talk:
			(c as Talk).set_physics_process(Story.bot_reads_all)


## The reader walk: a spot in reach it has not finished (it stands until Talk has said every line of it).
func _r60_unread_near() -> bool:
	for s: Dictionary in talk.spots:
		var n: Node2D = s.get("node", null) as Node2D
		if n != null and is_instance_valid(n) and absf(n.global_position.x - hero.global_position.x) <= 26.0 and int(s.get("i", 0)) < (s.get("lines", []) as Array).size():
			return true
	return false
# R60O end


## Run 30 S (beat 2): he wakes on the cot with a thought; then, half-heard, the whisper (Desire's violet, three words: the awakening says the
## same words, so the player knows the voice); then he decides it was nothing. Corvin's last line waits for Seren (he lets them go).
func _r30_wake() -> void:
	beats.append("wake")
	await wait_f(30)
	await line("mono_cot", hero)
	await wait_f(50)
	beats.append("whisper")
	await line("home_whisper", hero)
	await wait_f(20)
	await line("mono_whisper", hero)


func corvin_lines() -> Array[String]:
	if Story.route30():
		return ["home_corvin", "home_corvin_2"]  # his third line answers Seren (_seren)
	return CORVIN_LINES


func _play() -> void:
	await ink_clear(4)  # (the critic: the opening second was frozen)
	# R60O begin
	if _r60_on():
		_r60_start()
		return
	# R60O end
	if _r31_on():
		await _r31_start()
		beats.append("free")
		return
	if Story.route30():
		await _r30_wake()
		if talk != null:
			talk.set_physics_process(true)
	beats.append("free")
	hero.input.set_lock(LOCK, Story.botting())  # he walks the room: run and jump (a walk's bot walks him by scene_move_x, locked)
	_free = true


const FIRE_X: float = 573.0  ## the hearth (home28): its warm rim falls on the figures' fire side (the judge: "a warm rim on figures' fire side")
const FIRE_RIM: Color = Color("c26754")


## A 1 px warm rim on the figure's side toward the fire (rim_light.gdshader: whole pixels, no glow shape).
func _fire_rim(n: Node2D) -> void:
	if n == null or not Story.scale28() or not ResourceLoader.exists("res://game/story/rim_light.gdshader"):
		return
	var spr: Sprite2D = n.get(&"sprite") as Sprite2D if &"sprite" in n else null
	if spr == null:
		return
	if spr.material == null:
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://game/story/rim_light.gdshader") as Shader
		m.set_shader_parameter(&"rim_col", FIRE_RIM)
		spr.material = m
	var side: float = 1.0 if FIRE_X > n.global_position.x else -1.0
	var facing: int = int(n.get(&"facing")) if &"facing" in n else 1
	(spr.material as ShaderMaterial).set_shader_parameter(&"light_dir", Vector2(side * float(facing), 0.0))  # texture space flips with the drawing


func _physics_process(d: float) -> void:
	super(d)
	_fire_rim(corvin)
	_fire_rim(seren)
	# R60O begin: the R60 home asks the town on worker threads at its first tick (R60OWarm), never inside one frame
	if f == 30 and not _r60:
		Story.preload_step(&"town")
	# R60O end
	hide_hud(hero)
	if skipping and not done:
		_leave()
		return
	if cam != null and not cam_moving() and not done:  # the room is wider than the screen: the camera follows him, 1 px a tick at most
		var want: float = roundf(clampf(hero.global_position.x, 320.0, maxf(320.0, room_w - 320.0)))
		if HomeCamera.on():  # Run 34 U: it follows him (F2 FEEL > R34 HOME CAMERA FOLLOW); OFF = the 1 px a tick crawl below
			cam.global_position.x += HomeCamera.step(want - cam.global_position.x)
		else:
			cam.global_position.x += clampf(want - cam.global_position.x, -1.0, 1.0)
	# R60O begin
	if _r60:
		_r60_tick()
		return
	# R60O end
	if _free and not done and _r31_on():
		_r31_tick()
	if not _free or _busy or done:
		return
	if Story.botting():
		_bot_step()
	var hx: float = hero.global_position.x
	for k: String in (_obj_x.keys() if talk == null else []):
		if not seen.has(k) and absf(hx - _obj_x[k]) <= NEAR_PX:
			seen.append(k)
			_say_free(k, hero)
			return
	var cl: Array[String] = corvin_lines()
	if corvin_said < cl.size() and corvin != null and absf(hx - corvin.global_position.x) <= NEAR_PX + 18.0:
		corvin_said += 1
		_say_free(cl[corvin_said - 1], corvin)
		return
	if not _seren_in and (corvin_said >= cl.size() or f >= IDLE_SEREN_F) and (not _r31_on() or lesson.has("whisper")):
		_seren()


## A walk or a bot: he walks right through the room past everything (the objects and Corvin say their lines on the way).
func _bot_step() -> void:
	# R56T begin
	var h56: Node = get_node_or_null(^"R56Home")
	if h56 != null and bool(h56.call(&"drives_bot")):
		return  # Run 56 T: while MOVE and JUMP are taught, the lesson controller walks him (game/world/r56/r56_home.gd)
	# R56T end
	var next_x: float = INF
	for k: String in _obj_x.keys():
		if not seen.has(k):
			next_x = minf(next_x, _obj_x[k])
	if corvin_said < corvin_lines().size() and corvin != null:
		next_x = minf(next_x, corvin.global_position.x)
	if next_x == INF:
		hero.input.scene_move_x = 0.0
		return
	hero.input.scene_move_x = 0.55 if next_x > hero.global_position.x + 2.0 else (-0.55 if next_x < hero.global_position.x - 2.0 else 0.0)


func _say_free(id: String, who: Node2D) -> void:
	_busy = true
	beats.append(id)
	if Story.botting():
		hero.input.scene_move_x = 0.0
	var talks: bool = who == corvin and corvin != null and corvin.has_method(&"has_clip") and bool(corvin.call(&"has_clip", &"sit_talk"))
	if talks:
		npc_play(corvin, &"sit_talk")  # he nods as he speaks (seated)
	await line(id, who)
	if talks and is_instance_valid(corvin):
		npc_play(corvin, &"sit")
	_busy = false


func _seren() -> void:
	_seren_in = true
	_free = false
	hero.input.scene_move_x = 0.0
	hero.input.set_lock(LOCK, true)
	beats.append("seren_in")
	var door: Vector2 = spot("Door", Vector2(600.0, floor_y))
	seren = build_npc("seren", door, -1)
	var stop_x: float = clampf(hero.global_position.x + 60.0, 120.0, door.x - 30.0)
	await walk_to(seren, stop_x, 240)
	if seren != null and seren.has_method(&"face"):
		seren.call(&"face", -1 if hero.global_position.x < seren.global_position.x else 1)
	await line("home_seren_1", seren)
	await wait_f(16)
	await line("home_seren_2", seren)
	if Story.route30():
		await wait_f(12)
		await line("home_seren_3", seren)
		await wait_f(16)
		if corvin != null:
			if corvin.has_method(&"has_clip") and bool(corvin.call(&"has_clip", &"sit_talk")):
				npc_play(corvin, &"sit_talk")
			await line("home_corvin_3", corvin)
			npc_play(corvin, &"sit")
	beats.append("out")
	if StoryScene.leaves_on():
		exit_npc(seren, door.x, 300)  # Run 31 S: through the door and gone (never parked past it, in view)
	else:
		walk_to(seren, door.x + 40.0, 300)  # she goes first; he follows a beat later
	await wait_f(24)
	cam_ease(spot("CamRight", Vector2(320.0, 180.0)), 60)
	await walk_to(hero, door.x - 4.0, 420)
	_leave()


## At the door: a ragged iris of ink closes on him as he walks out; the town opens out of it.
func _leave() -> void:
	if done:
		return
	done = true
	beats.append("leave")
	hero.input.set_lock(LOCK, true)
	hero.input.scene_move_x = 0.55
	var tree: SceneTree = get_tree()
	StoryInk.focus_close = hero_screen()  # the iris closes on him at the door
	StoryInk.close(tree, 30, func() -> void: Story.next(tree, &"home"), 40)


# R62T begin
## Run 62 T (STORY > R62 NO DIALOGUE; the readers, round 2: 1 of 3 could not tell which door GO OUTSIDE meant): a small opal chevron over
## the way-out door (the "Door" spot), pointing right, the eye's cycle (never gold), stepping 1 px up and down every 30 ticks (whole pixels).
## Written for the next run to look at (Run 62's machine was held for the final checks): NOT RUN YET.
func _r62_door_mark() -> void:
	var m: _R62DoorMark = _R62DoorMark.new()
	m.name = "R62DoorMark"
	m.position = (spot("Door", Vector2(600.0, floor_y)) + Vector2(-6.0, -64.0)).round()
	m.z_index = 20
	add_child(m)


class _R62DoorMark extends Node2D:
	const OPAL: Array[Color] = [Color("eef4ff"), Color("8fe8ff"), Color("b89cff"), Color("ffb3d6")]
	var f: int = 0

	func _physics_process(_d: float) -> void:
		f += 1
		if f % 30 == 0:
			position.y += 1.0 if (f / 30) % 2 == 1 else -1.0
		if f % 24 == 0:
			queue_redraw()

	func _draw() -> void:
		var c: Color = OPAL[(f / 24) % OPAL.size()]
		for k: int in 4:  # a 4-step chevron pointing right, 1 px ink under it
			draw_rect(Rect2(float(k), float(k) + 1.0, 1.0, 1.0), Color("0b0912"))
			draw_rect(Rect2(float(k), float(7 - k) + 1.0, 1.0, 1.0), Color("0b0912"))
			draw_rect(Rect2(float(k), float(k), 1.0, 1.0), c)
			draw_rect(Rect2(float(k), float(7 - k), 1.0, 1.0), c)
# R62T end
