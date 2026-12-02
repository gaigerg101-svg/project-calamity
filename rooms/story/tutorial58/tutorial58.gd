extends "res://rooms/story/training.gd"
## Run 58 T (WORLD > R58 TUTORIAL; GG 30 Nov 08:14: "it needs to be completley redone, much longer and you cant just run through it it should
## teach how to attack jump do almost all o fthe movements"): the yard's story slot (after the town, before the evening) as fourteen gated
## lessons, one 640 x 360 room each (docs/goal58/TUTORIAL_DESIGN.md is the contract; data/story/r58_tutorial.json the grey box).
## Story.scene_path(&"training") loads this scene only while R58Scope.tutorial(); OFF = rooms/story/training.tscn exactly (not edited).
##
## It EXTENDS training.gd so the spar with Seren, the Run 57 waking at the spar's end, the pick (Story.pick) and the ink to the evening are
## the same code, inherited (never copied, never moved). It replaces _ready (StorySpar's set-up without the old yard's space, targets, course
## and without R56Places.apply: no R56 band or Mill Yard piece lands here) and drives its own stages:
##   lessons (rooms 0-10, R58Lessons) -> spar (room 11: the inherited stages from _next_step(), step "spar") -> the waking (inherited) ->
##   class lessons (rooms 12-13) -> end (the inherited ink, Story.next(training)).
## Every gate opens only on its lesson's counter (R58Gate.add_rep). A fall or HP 0 inside a lesson restarts THAT lesson's place (restart()).

const LAYOUT_PATH: String = "res://data/story/r58_tutorial.json"
# R59T begin
const LAYOUT_PATH_R59: String = "res://data/story/r59_tutorial.json"  ## WORLD > R59 TUTORIAL PASS ON: the 11-room table (docs/goal59/TUTORIAL_PASS.md)
# R59T end
# R60O begin
const LAYOUT_PATH_R60: String = "res://data/story/r60_tutorial.json"  ## STORY > R60 OPENING ON (with R59 TUTORIAL PASS): docs/goal60/OPENING_PAPER.md section 2
const R60_ENTRY_IN: float = 28.0  ## his feet this far inside a room he walks into (the final readers: "only a sliver of my character at the far left edge")
const NOVICE_BOT: String = "res://tools/r58t/novice_bot.gd"  ## the pinned novice (Run 58), for a walk's --novice=1
const R60_CHECKPOINT: String = "res://game/world/r58/flow/r60_checkpoint.gd"  ## lane F's R60Checkpoint, by path (either lane lands first)
# R60O end
const SKILLED_BOT: String = "res://tools/r58t/skilled_bot.gd"
# R61O begin
const R61_MANA_HINT: GDScript = preload("res://rooms/story/r61/r61_mana_hint.gd")
# R61O end  ## the walk's tutorial player, by path (Run 23 lesson 4)
const ROOM_W: float = 640.0
const FLOOR: float = 320.0
const MUD_DEPTH: float = 32.0  ## a pit's mud floor lies this far under the room's floor: his feet there = the safe return
const LAYER_H: float = 8.0
const DOOR_W: float = 48.0
const T58_FALL_PX: float = 24.0  ## feet this far under the floor line (in a pit) = a fall
const RESTART_BLACK_F: int = 8  ## the cut's black frames before and after the move (16 ticks in all; the bar is 120)
const RESTART_LOCK: StringName = &"r58t_restart"
const CAM_SLIDE_PX: int = 40  ## px a tick the camera slides to the next room (640 px in 16 ticks)
const SEREN_WAIT_X: float = 590.0  ## room-local x where Seren waits for him in each lesson room (in front of its gate)
const GREY_FLOOR: Color = Color("3c3a44")
const GREY_SOLID: Color = Color("55525e")
const GREY_EDGE: Color = Color("6e6a78")
const GREY_ONEWAY: Color = Color("7a6a58")
const GREY_MUD: Color = Color("2e2a24")
const SKY: Color = Color("2a2238")

var layout: Dictionary = {}
var rooms: Array[Dictionary] = []
var gates: Array[R58Gate] = []
var room_nodes: Array[Node2D] = []
var plates: Array[R58Plate] = []
var cur_room: int = -1
var t58: StringName = &"lessons"  ## lessons, spar, class, end
var restarts: Array[int] = []  ## per room: restarts inside that lesson (the novice bot's "loses no lesson" reads it)
var restart_log: Array[Dictionary] = []  ## {room, tick, back_at} per restart (tests: control back in < 120 ticks)
var room_enter_f: Array[int] = []  ## the tick he first entered each room (the bots' timelines)
var room_open_f: Array[int] = []  ## the tick each room's gate opened
var lessons: R58Lessons = null  ## the counters (game/world/r58/tutorial/r58_lessons.gd)
var bot: RefCounted = null  ## the skilled bot (by path) while a walk plays the scene
var ticks: int = 0
var _restart_f: int = -1  ## > -1 while a restart cut runs
var _restart_room: int = -1
var _black: ColorRect = null
var _entry_hp: Array[int] = []
var _greeted: int = 0
var _spar_started: bool = false
var _class_started: bool = false


# ------------------------------------------------------------------ set-up (StorySpar._ready + training.gd._ready, without the old yard)
func _enter_tree() -> void:
	HeroHud.card_seen = true  # before the hero's own _ready builds his HUD: the old KEYS card never shows in the yard (the lead's gate-1 look)


func _ready() -> void:
	if keys != null and not keys.is_inside_tree():
		keys.free()  # the base's default prompt (built with the object, never added): freed, not orphaned (lane Y's orphan count, 14:33)
	keys = StoryKeyPrompt.new()
	HeroHud.card_seen = true  # the lead's gate-1 look: the old KEYS card never shows in the yard; the rooms' drawn plates are the only prompts
	data = StorySpar._load_json(StorySpar.DATA_PATH)
	StorySpar.last_pick = &""
	GameState.door_arrival = &""
	EnemyFx.register_f2()
	_build_space()
	walk_in = false
	_steps = ["spar"]  # the inherited stages run only the spar (its spot: the ring room's SackSpot marker + 90)
	hero.kill_y = 360.0 + 48.0
	_set_room_camera(0, true)
	cam.look_ahead_px = 0
	cam.dash_lead_px = 0
	cam.sprint_lead_px = 0
	seren = (load(StorySpar.SEREN_SCENE) as PackedScene).instantiate() as SerenSpar
	seren.name = "Seren"
	_prepare_seren(seren)
	# R59T begin: N14: the spar as a short real fight (spar.json "r59"); her thirds light the ring's lamps and heal him
	seren.r59 = R58Lessons.pass59()
	if seren.r59:
		seren.r59_third.connect(_on_seren_third)
	# R59T end
	add_child(seren)
	move_child(seren, hero.get_index())
	ui = CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 50
	add_child(ui)
	keys.name = "KeyPrompt"
	keys.avoid = hero
	ui.add_child(keys)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	_black = ColorRect.new()
	_black.name = "R58Black"
	_black.color = Color.BLACK
	_black.size = Vector2(640.0, 360.0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.visible = false
	ui.add_child(_black)
	RelicSet.apply_live_defaults(hero)
	Beats.finished.connect(_on_beat_finished)
	Beats.marked.connect(_on_beat_marked)
	_set_stage(&"open")
	var e: Vector2 = entry_of(0)
	hero.global_position = e
	hero.facing = 1
	seren.global_position = Vector2(_marker_x(&"SerenSpot", e.x + 150.0), FLOOR)
	seren.guide_to(seren.global_position.x)
	cam.reset()
	if Story.scale28():
		ContactShadow.attach(hero, 16)
		ContactShadow.attach(seren, 16)
	if StoryInk.up():
		StoryInk.focus_open = Vector2(320.0, 220.0)
	hero.input.set_lock(INPUT_LOCK, false)
	for i: int in rooms.size():
		restarts.append(0)
		room_enter_f.append(-1)
		room_open_f.append(-1)
		_entry_hp.append(0)
	lessons = R58Lessons.new()
	lessons.setup(self)
	var art: Script = _global_class_script(&"R58TutorialArt")
	if art != null:
		art.call(&"dress", self)  # lane Y's art (game/world/r58/tutorial_art/): it reads only our groups and metas
	if r57_spar_jump():
		_jump_to_spar_end()
	else:
		var jl: int = jump_room()
		# R60O begin
		if jl <= 0 and R60Scope.checkpoints():
			jl = _r60_start_lesson()  # CONTINUE: the lesson lane F stored, by its id
		# R60O end
		if jl > 0:
			jump_to_room(jl)
	# R60O begin
	if R60Scope.opening():
		R60Chevron.show_over.call_deferred(hero)  # the readers: "which of the tiny figures is ME?" (3 s, opal) as the yard opens
	# R60O end
	# R61O begin
	R61_MANA_HINT.watch(get_tree(), cur_room <= 0)  # N13: the mana hint's watcher (STORY > R61 YARD ON only); a yard from its first room counts afresh
	# R61O end


static func _global_class_script(n: StringName) -> Script:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if StringName(String(c.get("class", ""))) == n:
			return load(String(c.get("path", ""))) as Script
	return null


## The rooms from data/story/r58_tutorial.json: floors (with their pits cut out and a mud floor under each), solids, one-way layers, the
## gates and the walls under raised gates, the markers, a Node2D per room (group r58t_lesson: index, x0, x1) and the plates.
func _build_space() -> void:
	# R59T begin
	layout = StorySpar._load_json(LAYOUT_PATH_R59 if R58Lessons.pass59() else LAYOUT_PATH)
	# R59T end
	# R60O begin
	if R60Scope.opening() and R58Lessons.pass59() and ResourceLoader.exists(LAYOUT_PATH_R60):
		layout = StorySpar._load_json(LAYOUT_PATH_R60)  # Run 60 O: the same 11 rooms re-ordered (the first blow, the first living foe early)
	# R60O end
	# R61O begin: N18 (GG 1 Dec: "the tutorial after you chose your first weapons should tell you to click tab and explain how that works"):
	# THE WEAPON's 4th lamp = the Tab book opened and closed (the tables' files untouched: the step is laid on here)
	if R61Scope.yard() and R58Lessons.pass59():
		layout = _r61_tab_step(layout)
		layout = _r61_readers(layout)  # the readers' round 1: the spar's plates, the parry room's first shot sooner
		layout = _r61_reasons(layout)  # NEXT 1: a reason in the DASH room (one room first)
	# R61O end
	# R63W begin: W1 (WORLD > R63 YARD): nine rooms (TOUCH out, HOLD JUMP folded into JUMP as its third lamp), docs/goal63/W1_YARD_TABLE.md
	if R63Yard.on() and R58Lessons.pass59():
		layout = R63Yard.shape(layout)
	# R63W end
	floor_y = float(layout.get("floor_y", FLOOR))
	rooms.clear()
	for r: Variant in layout.get("rooms", []) as Array:
		rooms.append(r as Dictionary)
	room_w = ROOM_W * float(rooms.size())
	space = Node2D.new()
	space.name = "Space"
	add_child(space)
	move_child(space, 0)
	space.set_meta(&"floor_y", floor_y)
	space.set_meta(&"room_w", room_w)
	var sky: CanvasLayer = CanvasLayer.new()
	sky.name = "Sky"
	sky.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = SKY
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_to_group(&"r58t_grey")
	sky.add_child(rect)
	space.add_child(sky)
	_solid(Rect2(-32.0, -480.0, 32.0, 840.0), false)  # the outer walls (sealed above the view)
	_solid(Rect2(room_w, -480.0, 32.0, 840.0), false)
	for i: int in rooms.size():
		_build_room(i, rooms[i])


func _build_room(i: int, r: Dictionary) -> void:
	var x0: float = ROOM_W * float(i)
	var node: Node2D = Node2D.new()
	node.name = "Room%02d_%s" % [i, String(r.get("id", ""))]
	node.position = Vector2(x0, 0.0)
	node.add_to_group(&"r58t_lesson")
	node.set_meta(&"index", i)
	node.set_meta(&"id", String(r.get("id", "")))
	node.set_meta(&"lesson", int(r.get("lesson", i + 1)))
	node.set_meta(&"x0", x0)
	node.set_meta(&"x1", x0 + ROOM_W)
	space.add_child(node)
	room_nodes.append(node)
	# the floor: x 0-640 minus the pits; a mud floor under each pit
	var pits: Array = r.get("pits", []) as Array
	var cuts: Array[Vector2] = []
	for p: Variant in pits:
		var pa: Array = p as Array
		cuts.append(Vector2(float(pa[0]), float(pa[1])))
	cuts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var fy: float = float(r.get("floor", FLOOR))
	node.set_meta(&"floor", fy)
	var gx: float = 0.0
	for c: Vector2 in cuts:
		if c.x > gx:
			_ground(node, Rect2(gx, fy, c.x - gx, 400.0 - fy))
		_mud(node, Rect2(c.x, fy + MUD_DEPTH, c.y - c.x, 400.0 - fy - MUD_DEPTH))
		gx = c.y
	if gx < ROOM_W:
		_ground(node, Rect2(gx, fy, ROOM_W - gx, 400.0 - fy))
	for s: Variant in r.get("solids", []) as Array:
		var sa: Array = s as Array
		_ground(node, Rect2(float(sa[0]), float(sa[1]), float(sa[2]), float(sa[3])))
	for o: Variant in r.get("oneway", []) as Array:
		var oa: Array = o as Array
		_oneway(node, Rect2(float(oa[0]), float(oa[1]), float(oa[2]), float(oa[3])))
	for l: Variant in r.get("layers", []) as Array:  # a layer: SOLID except its 48 px trapdoor (finding 5: a drop is possible only there)
		var ld: Dictionary = l as Dictionary
		var ly: float = float(ld.get("y", 0))
		var lx0: float = float(ld.get("x0", 0))
		var lx1: float = float(ld.get("x1", ROOM_W - 24.0))
		var door: float = float(ld.get("door", -1))
		if door < 0.0:
			_ground(node, Rect2(lx0, ly, lx1 - lx0, LAYER_H)).set_meta(&"kind", "layer")
			continue
		if door > lx0:
			_ground(node, Rect2(lx0, ly, door - lx0, LAYER_H)).set_meta(&"kind", "layer")
		var td: StaticBody2D = _oneway(node, Rect2(door, ly, DOOR_W, LAYER_H))
		td.set_meta(&"kind", "trapdoor")
		td.name = "Trapdoor_%d" % int(ly)
		if door + DOOR_W < lx1:
			_ground(node, Rect2(door + DOOR_W, ly, lx1 - door - DOOR_W, LAYER_H)).set_meta(&"kind", "layer")
	var g: Dictionary = r.get("gate", {}) as Dictionary
	var gate: R58Gate = R58Gate.new()
	gate.name = "Gate"
	gate.reps_needed = int(g.get("lamps", 3))
	gate.bottom_y = float(g.get("bottom", FLOOR))
	gate.lamp_mid_y = minf(180.0, gate.bottom_y - 60.0)
	gate.lesson_index = i
	gate.position = Vector2(ROOM_W - gate.width, 0.0)
	node.add_child(gate)
	gates.append(gate)
	if bool(g.get("wall_below", false)):
		_ground(node, Rect2(ROOM_W - gate.width, gate.bottom_y, gate.width, fy - gate.bottom_y))
	var mk: Dictionary = r.get("markers", {}) as Dictionary
	for m: String in mk.keys():
		var ma: Array = mk[m] as Array
		var marker: Marker2D = Marker2D.new()
		marker.name = m
		marker.position = Vector2(x0 + float(ma[0]), float(ma[1]))
		space.add_child(marker)
	var pls: Array = []
	var pl: Dictionary = r.get("plate", {}) as Dictionary
	if not pl.is_empty():
		pls.append(pl)
	# R59T begin
	for extra: Variant in r.get("plates", []) as Array:  # a merged room shows each key's plate (the R59 table only)
		pls.append(extra as Dictionary)
	# R59T end
	for k: int in pls.size():
		var pd: Dictionary = pls[k] as Dictionary
		var pa2: Array = pd.get("at", [320, 320]) as Array
		var plate: R58Plate = R58Plate.make(String(pd.get("cap", "")), String(pd.get("action", "")), String(pd.get("picto", "")), Vector2(float(pa2[0]), float(pa2[1])))
		plate.name = "Plate" if k == 0 else "Plate%d" % (k + 1)
		plate.set_meta(&"room", i)
		node.add_child(plate)
		plates.append(plate)


## A solid the hero stands on (group r58t_ground for lane Y), drawn grey (r58t_grey).
func _ground(parent: Node2D, r: Rect2) -> StaticBody2D:
	var b: StaticBody2D = _body(parent, r, Actor.L_WORLD, false)
	b.add_to_group(&"r58t_ground")
	_grey_rect(parent, r, GREY_SOLID if r.position.y < floor_of_parent(parent) - 1.0 else GREY_FLOOR, true)
	return b


func _oneway(parent: Node2D, r: Rect2) -> StaticBody2D:
	var b: StaticBody2D = _body(parent, r, Actor.L_ONEWAY, true)
	b.add_to_group(&"r58t_oneway")
	b.add_to_group(&"oneway")  # the hero's Down drops only through a floor in this group (Hero._on_oneway)
	_grey_rect(parent, r, GREY_ONEWAY, true)
	return b


func _mud(parent: Node2D, r: Rect2) -> void:
	var b: StaticBody2D = _body(parent, r, Actor.L_WORLD, false)
	b.add_to_group(&"r58t_ground")
	b.set_meta(&"kind", "pit")
	_grey_rect(parent, r, GREY_MUD, false)


func _solid(r: Rect2, draw: bool) -> void:
	_body(space, r, Actor.L_WORLD, false)
	if draw:
		_grey_rect(space, r, GREY_SOLID, true)


func _body(parent: Node2D, r: Rect2, layer: int, one_way: bool) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.one_way_collision = one_way
	cs.position = r.position + r.size * 0.5
	b.add_child(cs)
	parent.add_child(b)
	return b


func _grey_rect(parent: Node2D, r: Rect2, c: Color, edge: bool) -> void:
	var cr: ColorRect = ColorRect.new()
	cr.color = c
	cr.position = r.position
	cr.size = r.size
	cr.z_index = -5
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.add_to_group(&"r58t_grey")
	parent.add_child(cr)
	if edge:
		var top: ColorRect = ColorRect.new()
		top.color = GREY_EDGE
		top.position = r.position
		top.size = Vector2(r.size.x, 2.0)
		top.z_index = -4
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_to_group(&"r58t_grey")
		parent.add_child(top)


# ------------------------------------------------------------------ rooms, the camera, Seren
func room_at(x: float) -> int:
	return clampi(int(floorf(x / ROOM_W)), 0, maxi(0, rooms.size() - 1))


func room_x0(i: int) -> float:
	return ROOM_W * float(i)


## Room i's floor top (320; the HOLD JUMP and DROP rooms 344).
func floor_of(i: int) -> float:
	return float(rooms[i].get("floor", FLOOR)) if i >= 0 and i < rooms.size() else FLOOR


func floor_of_parent(parent: Node) -> float:
	return float(parent.get_meta(&"floor", FLOOR)) if parent != null else FLOOR


## Full heal (DESIGN rule 10: as each gate opens and at each restart).
func heal_full() -> void:
	if hero == null:
		return
	hero.hp = hero.max_hp


func entry_of(i: int) -> Vector2:
	var e: Array = (rooms[i].get("entry", [40, 320]) as Array) if i >= 0 and i < rooms.size() else [40, 320]
	return Vector2(room_x0(i) + float(e[0]), float(e[1]))


func room_id(i: int) -> String:
	return String(rooms[i].get("id", "")) if i >= 0 and i < rooms.size() else ""


func index_of(id: String) -> int:
	for i: int in rooms.size():
		if room_id(i) == id:
			return i
	return -1


## The view = room i, whole (its limits); a cut at set-up, a CAM_SLIDE_PX slide after a gate.
func _set_room_camera(i: int, cut: bool) -> void:
	var r: Rect2 = Rect2(room_x0(i), 0.0, ROOM_W, 360.0)
	cam.room_rect = r
	cam.limit_left = int(r.position.x)
	cam.limit_right = int(r.end.x)
	cam.limit_top = 0
	cam.limit_bottom = 360
	cam.max_step_x = CAM_SLIDE_PX
	cam.follow_x = 1.0
	if cut:
		cam.reset()


func view_rect() -> Rect2:
	return Rect2(room_x0(maxi(cur_room, 0)), 0.0, ROOM_W, 360.0)


func _enter_room(i: int) -> void:
	var was: int = cur_room
	cur_room = i
	if room_enter_f[i] < 0:
		room_enter_f[i] = ticks
		Story.log.append("r58t_room:%d:%s" % [i, room_id(i)])
		# R60O begin
		_r60_mark_lesson(room_id(i), i)  # lane F's checkpoint by ROOM ID (first entry only: never on a restart or a reload)
		# R60O end
		# R60S begin
		if (rooms[i].get("plates", []) as Array).size() > 0 or rooms[i].has("plate"):
			R60Sfx.play(&"plate_show")  # lane S: the room's plates come on screen as its camera arrives (first entry)
		# R60S end
	_entry_hp[i] = hero.hp if hero != null else 0
	# R60O begin
	if R60Scope.opening() and was >= 0 and was != i and _restart_f < 0:
		R60Chevron.show_over(hero, 120)  # the readers (b1): "I can barely find my character at the far left edge": 2 s over him at every room's entry
		if i == was + 1 and hero.global_position.x < room_x0(i) + R60_ENTRY_IN:
			hero.global_position.x = room_x0(i) + R60_ENTRY_IN  # the final readers: his whole body clear of the wall on the first frame (inside the camera's slide)
	# R60O end
	# R61O begin: the readers of Run 61 (round 1: "which figure is me", rooms with a second figure): the chevron also when the yard opens in a
	# room by a jump or a CONTINUE (2 s; the yard's own start shows it 3 s)
	if R61Scope.yard() and was < 0 and i > 0:
		R60Chevron.show_over.call_deferred(hero, 120)
	# R61O end
	_set_room_camera(i, was < 0)
	if lessons != null:
		lessons.enter(i)


## Seren waits in the NEXT room before its camera arrives (no pop-in on screen): called when a gate opens.
func _seren_to_room(i: int) -> void:
	if seren == null or i < 0 or i >= rooms.size():
		return
	if i <= index_of("spar"):  # before and at the ring she waits in the ring (he is alone in every lesson room)
		var ring: int = index_of("spar")
		seren.global_position = Vector2(_marker_x(&"SerenSpot", room_x0(ring) + 470.0), floor_of(ring))
		seren.guide_to(seren.global_position.x)
		return
	if i > index_of("spar"):
		return  # the class rooms: she stays in the ring (the readers, 13:30: "which figure is me": he is alone at his start)
	seren.global_position = Vector2(room_x0(i) + SEREN_WAIT_X, floor_of(i))
	seren.guide_to(seren.global_position.x)
	seren.face_hero()


func gate_opened(i: int) -> void:
	if room_open_f[i] < 0:
		room_open_f[i] = ticks
	heal_full()
	Story.log.append("r58t_open:%d" % i)
	if i + 1 < rooms.size():
		if i + 1 > index_of("spar"):
			_seren_to_room(i + 1)  # the class rooms: at the side (before the spar he is alone in every lesson room; she waits in the ring)
	else:
		_finish_tutorial()


# ------------------------------------------------------------------ the restart (a fall or HP 0 inside a lesson: THAT lesson's place)
func fell() -> bool:
	if hero == null or cur_room < 0:
		return false
	return hero.global_position.y >= floor_of(cur_room) + T58_FALL_PX or hero.hp <= 0 or trapped()


## "Can he always get out" (the lead, 12:32): pressing left or right for TRAP_F ticks without moving TRAP_PX, away from the gate's side,
## with no lamp lit meanwhile = a place that holds him (a pocket, a wall he cannot climb): the lesson restarts (lamps kept). Standing still
## by choice (no direction held) is never a trap.
const TRAP_F: int = 300
const TRAP_PX: float = 6.0
var _trap_x: float = NAN
var _trap_f: int = 0
var _trap_lamps: int = -1
var traps: int = 0


func trapped() -> bool:
	var pressing: bool = Input.is_action_pressed(&"move_left") or Input.is_action_pressed(&"move_right")
	var lamps: int = 0
	if lessons != null:
		for r: int in lessons.reps:
			lamps += r
	var near_gate: bool = hero.global_position.x - room_x0(cur_room) > ROOM_W - 64.0 and not gates[cur_room].is_open()  # pressing into a SHUT gate is waiting, not a trap
	if not pressing or near_gate or lamps != _trap_lamps or is_nan(_trap_x) or absf(hero.global_position.x - _trap_x) > TRAP_PX:
		_trap_x = hero.global_position.x
		_trap_f = 0
		_trap_lamps = lamps
		return false
	_trap_f += 1
	if _trap_f >= TRAP_F:
		_trap_f = 0
		_trap_x = NAN
		traps += 1
		Story.log.append("r58t_trap:%d" % cur_room)
		return true
	return false


func restart() -> void:
	if _restart_f >= 0 or cur_room < 0:
		return
	# R59T begin: N12: the restart through lane F's fade (ChainVeil.fade_then; FEEL > R59 FADES OFF = at once, Run 58 exactly). ONE site.
	if R58Lessons.pass59() and _fade_restart():
		return
	# R59T end
	_restart_f = 0
	_restart_room = cur_room
	restarts[cur_room] += 1
	hero.input.set_lock(RESTART_LOCK, true)
	_black.visible = true
	restart_log.append({"room": cur_room, "tick": ticks, "back_at": -1})


func _tick_restart() -> void:
	if _restart_f < 0:
		return
	# R59T begin
	if _fading:
		return  # lane F's fade runs the move at full ink (_restart_body)
	# R59T end
	_restart_f += 1
	if _restart_f == RESTART_BLACK_F:
		_restart_move()
	elif _restart_f >= RESTART_BLACK_F * 2:
		_black.visible = false
		hero.input.set_lock(RESTART_LOCK, false)
		(restart_log.back() as Dictionary)["back_at"] = ticks
		_restart_f = -1


# R59T begin: the restart's move as one function (the lines _tick_restart ran), so the fade can run it at full ink
## The restart's move: his lesson's spot (or the crossing's near lip), HP full, the room's hazards back to their first phase, lamps kept.
func _restart_move() -> void:
	var at: Vector2 = entry_of(_restart_room)
	if lessons != null:
		var v: Variant = lessons.restart_spot(_restart_room)
		if v is Vector2:
			at = v as Vector2
	hero.global_position = at
	hero.velocity = Vector2.ZERO
	hero.facing = 1
	heal_full()
	cam.reset()
	if lessons != null:
		lessons.reset_room(_restart_room)


# N12 (GG: "proper resswan and screen fade rather than a snappy black screen"): with the row ON the restart goes through lane
# F's ONE fade tool, ChainVeil.fade_then(tree, then) (rooms/showcase/chain_veil.gd; FEEL > R59 FADES OFF: then runs at once). The move
# runs at full ink; control comes back RESTART_BLACK_F ticks after it. Until F's helper exists: false (Run 58's 16 black ticks).
const CHAIN_VEIL: String = "res://rooms/showcase/chain_veil.gd"
var _fading: bool = false


func _fade_restart() -> bool:
	var s: GDScript = load(CHAIN_VEIL) as GDScript if ResourceLoader.exists(CHAIN_VEIL) else null
	if s == null or not _has_static(s, &"fade_then"):
		return false
	_restart_f = 0
	_fading = true
	_restart_room = cur_room
	restarts[cur_room] += 1
	hero.input.set_lock(RESTART_LOCK, true)
	restart_log.append({"room": cur_room, "tick": ticks, "back_at": -1})
	s.call(&"fade_then", get_tree(), _restart_body)
	return true


func _restart_body() -> void:
	if not is_inside_tree():
		return
	_restart_move()
	_fading = false
	_restart_f = RESTART_BLACK_F  # the old count runs on: control back RESTART_BLACK_F ticks later (the black stays hidden)


static func _has_static(s: GDScript, m: StringName) -> bool:
	for d: Dictionary in s.get_script_method_list():
		if StringName(String(d.get("name", ""))) == m:
			return true
	return false


# R59T end
# ------------------------------------------------------------------ the flow
func _physics_process(delta: float) -> void:
	ticks += 1
	_tick_restart()
	var here: int = room_at(hero.global_position.x)
	if here != cur_room and _restart_f < 0:
		_enter_room(here)
	match t58:
		&"lessons":
			_keep_eye_dark()
			_show_hud()
			_tick_fallback_line()
			if _restart_f < 0 and fell():
				restart()
			if lessons != null and _restart_f < 0:
				lessons.tick(cur_room)
			if room_id(cur_room) == "spar" and not _spar_started:
				_start_spar()
		&"spar":
			super(delta)  # training.gd's stages: to_station, line, try, stop, r57_wake (the waking + the pick); its "end" comes back here
			# R60O begin
			if R60Scope.opening() and not r57_waking:
				_show_hud()  # the readers: "no health bar for me" in the spar: his own HUD stays up while he fights
				if seren != null and seren.r59_blows > 0:
					R60Chevron.hide_on(hero)  # the chevron stands over him until his first blow lands (the readers: "which of the two is me")
			# R60O end
			# R61O begin: the spar's ATTACK / DASH plates go as the waking starts (the three selves rise where they stand)
			if R61Scope.yard() and r57_waking and not _r61_spar_plates_gone:
				_r61_hide_spar_plates()
			# R61O end
		&"greet":
			_keep_eye_dark()
			_tick_fallback_line()
			if _greet():
				t58 = &"spar"
				step = -1
				_next_step()
		&"class":
			_show_hud()
			_tick_fallback_line()
			# R60O begin
			if R60Scope.opening():
				r60_after_tick()  # the waking's last lines as he walks (training.gd)
			# R60O end
			if _restart_f < 0 and fell():
				restart()
			if lessons != null and _restart_f < 0:
				lessons.tick(cur_room)
		&"end":
			super(delta)


## Seren's existing greeting of today's yard ("Took your time. I counted." / "Father's yard. ..."), said in the ring where she waits (he is
## alone on screen in the lesson rooms: the slow film's critic, 10:08); true once both are said, then the inherited spar starts.
var _greet_f: int = 0


func _greet() -> bool:
	_greet_f += 1
	if _greeted == 0 and _greet_f >= 20:
		_greeted = 1
		_say("town_seren_wait", seren)
	elif _greeted == 1 and _greet_f >= 60 and not _line_busy():
		_greeted = 2
		_say("train_1", seren)
	elif _greeted == 2 and not _line_busy():
		return true
	return false


## The health bar shows in the lesson rooms (DESIGN: the slow film had no HUD for 290 s); the mana bar comes with the pick (Kit).
func _show_hud() -> void:
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud is CanvasItem and not (hud as CanvasItem).visible:
		(hud as CanvasItem).visible = true
	elif hud is CanvasLayer and not (hud as CanvasLayer).visible:
		(hud as CanvasLayer).visible = true


## He walked into the ring room: Seren's greeting, then the inherited spar (Seren at her spot, spar_start, the try).
func _start_spar() -> void:
	_spar_started = true
	# R59T begin: the spar is a minute of knockbacks now: the ring is closed behind him (a fight never spills into the last lesson's room)
	if R58Lessons.pass59():
		_seal_ring()
	# R59T end
	t58 = &"greet"
	_greet_f = 0


# R59T begin
var _ring_sealed: bool = false


func _seal_ring() -> void:
	var ring: int = index_of("spar")
	if _ring_sealed or ring < 0:
		return
	_ring_sealed = true
	_solid(Rect2(room_x0(ring) - 16.0, -480.0, 16.0, 840.0), false)


# R59T end
## JUMP TO > THE SPAR: the ring room at the spar's end (the inherited path), the lessons before it marked done.
func _jump_to_spar_end() -> void:
	var i: int = index_of("spar")
	hero.global_position = entry_of(i)
	_enter_room(i)
	_spar_started = true
	t58 = &"spar"
	_r57_start_at_spar_end()


## The inherited stages call _go(&"end") after the waking: with the class lessons still to come, they run first.
func _go(s: StringName) -> void:
	if s == &"end" and t58 == &"spar" and r57_woke and not _class_started:
		_start_class()
		return
	super(s)


func _start_class() -> void:
	_class_started = true
	t58 = &"class"
	hero.input.set_lock(INPUT_LOCK, false)
	hero.input.scene_move_x = 0.0
	var spar_i: int = index_of("spar")
	if spar_i >= 0 and spar_i < gates.size():
		gates[spar_i].add_rep()  # the ring's gate has one lamp: the spar won (3 blows on her, never a timer)
		# R59T begin
		while R58Lessons.pass59() and not gates[spar_i].is_open():  # the ring's three lamps (her thirds): the last lit as the class rooms start
			gates[spar_i].add_rep()
		# R59T end
	if lessons != null:
		lessons.place_class(index_of("weapon"))
	_seren_aside()
	Story.log.append("r58t_class")


## After the waking Seren stands at the side (the class rooms' left edge, still), as she stands by him today; no new line.
func _seren_aside() -> void:
	if seren == null:
		return
	seren.mode = &"guide"


## The last gate opened: the inherited end (the ink into the evening).
func _finish_tutorial() -> void:
	if t58 == &"end":
		return
	t58 = &"end"
	hero.input.set_lock(INPUT_LOCK, true)
	super._go(&"end")


# R59T begin: N14: her bar ends the spar (R59); a third gone = a lamp of the ring (2 in the fight; the 3rd as the class rooms start) + full HP
func lesson_ok(id: String) -> bool:
	if id == "spar" and seren != null and seren.r59:
		return seren.r59_done()
	return super(id)


func _on_seren_third(n: int) -> void:
	heal_full()
	var spar_i: int = index_of("spar")
	if spar_i >= 0 and spar_i < gates.size() and n <= 2 and gates[spar_i].reps_done < gates[spar_i].reps_needed - 1:
		gates[spar_i].add_rep()
	Story.log.append("r59t_spar_third:%d" % n)


# R59T end
## The spar ends ONLY on three blows (no time-out, no end at 1 HP: DESIGN row 12); never a dead end: the ATTACK cap after 8 s with no blow,
## Seren slower after 20 s (R58Lessons.spar_help).
func _try_tick() -> void:
	var id: String = _steps[step]
	if lesson_ok(id):
		_step_done(id)
		return
	if id == "spar" and lessons != null:
		lessons.spar_help(tf)


# ------------------------------------------------------------------ JUMP TO (one entry per lesson: data/test/jumps.json "T58 n ...")
static var jump_lesson: int = 0  ## set by JUMP TO before the scene loads: the room to open at (0 = the first)


static func set_jump_lesson(i: int) -> void:
	jump_lesson = i


static var _jumps_seen: int = 0  ## JumpTo.log's size when a T58 jump was last used (one jump = one start in its room)


## The room to open at: a tool's set_jump_lesson(), else JUMP TO > T58 NN (data/test/jumps.json "t58_NN"), else 0 (the first).
func jump_room() -> int:
	var j: int = jump_lesson
	jump_lesson = 0
	if j > 0:
		return j
	if JumpTo.last.begins_with("t58_") and JumpTo.log.size() != _jumps_seen:
		_jumps_seen = JumpTo.log.size()
		return clampi(int(JumpTo.last.trim_prefix("t58_")) - 1, 0, rooms.size() - 1)
	# R59T begin: JUMP TO > T59 NN (the 11-room table; with the row OFF it clamps into Run 58's table like any number)
	if JumpTo.last.begins_with("t59_") and JumpTo.log.size() != _jumps_seen:
		_jumps_seen = JumpTo.log.size()
		# R63W begin: with WORLD > R63 YARD's nine rooms, T59 NN names the eleven-room table's room: open that room by its id (a cut room opens
		# the room that took its lesson: HOLD JUMP -> JUMP, TOUCH -> THE SPAR)
		if bool(layout.get("r63_yard", false)):
			var ids11: Array[String] = ["move", "jump", "jump", "drop", "attack", "air_attack", "dash", "parry", "spar", "spar", "weapon"]
			var n11: int = clampi(int(JumpTo.last.trim_prefix("t59_")) - 1, 0, ids11.size() - 1)
			return maxi(index_of(ids11[n11]), 0)
		# R63W end
		return clampi(int(JumpTo.last.trim_prefix("t59_")) - 1, 0, rooms.size() - 1)
	# R59T end
	return 0


func jump_to_room(i: int) -> void:
	if i <= 0 or i >= rooms.size():
		return
	for k: int in i:
		if not gates[k].is_open():
			for _n: int in gates[k].reps_needed:
				gates[k].add_rep()
	if lessons != null:
		lessons.kit_for(i)
	var spar_i: int = index_of("spar")
	if i > spar_i and spar_i >= 0:  # a class room: the spar won, the waking over, the class picked (the jump's class, else the sword)
		var cls: String = JumpTo.class_override() if JumpTo.class_override() != "" else "sword"
		# R60O begin
		if R60Scope.checkpoints() and Story.picked != &"":
			cls = String(Story.picked)  # lane F's CONTINUE into a class room keeps the saved class (a bow save never comes back with the sword)
		# R60O end
		_spar_started = true
		_class_started = true
		r57_woke = true
		t58 = &"class"
		Story.pick(StringName(cls))
		if lessons != null:
			lessons.place_class(index_of("weapon"))
	hero.global_position = entry_of(i)
	_enter_room(i)
	_set_room_camera(i, true)
	_seren_to_room(i)


# ------------------------------------------------------------------ the walk's seam
func bot_tick(_bot: Node = null) -> void:
	if bot == null and ResourceLoader.exists(SKILLED_BOT):
		var s: Script = load(SKILLED_BOT) as Script
		# R60O begin
		if R56Lessons.novice and ResourceLoader.exists(NOVICE_BOT):
			s = load(NOVICE_BOT) as Script  # Run 60 O: a walk's --novice=1 plays the yard at the pinned novice pace (the person-paced film, M11)
		# R60O end
		if s != null:
			bot = s.new() as RefCounted
			bot.call(&"attach", self)
	# R59T begin: the R59 spar is a real fight: the skilled bot fights it (backs off her red tells, strikes her openings)
	if t58 == &"spar" and not r57_waking and seren != null and seren.r59 and seren.mode == &"spar" and bot != null:
		bot.call(&"spar_tick")
		return
	# R59T end
	if t58 == &"spar" and not r57_waking:
		super(_bot)  # the inherited spar bot (it lands three blows on her)
		return
	if t58 == &"spar" and r57_waking:
		super(_bot)
		return
	if bot != null:
		bot.call(&"tick")


func _exit_tree() -> void:
	if bot != null and bot.has_method(&"release"):
		bot.call(&"release")
	super()


# R60O begin
## Lane F's lesson checkpoint (STORY > R60 CHECKPOINTS decides inside it), by path: keyed by the room's id, never its index.
func _r60_mark_lesson(id: String, i: int) -> void:
	if id == "" or not ResourceLoader.exists(R60_CHECKPOINT):
		return
	var sc: Script = load(R60_CHECKPOINT) as Script
	if sc != null and _has_static(sc as GDScript, &"mark_lesson"):
		sc.call(&"mark_lesson", id, i)


## CONTINUE into the yard: lane F's stored lesson id ("" = from the start) -> that room with the Kit it expects.
func _r60_start_lesson() -> int:
	if not ResourceLoader.exists(R60_CHECKPOINT):
		return -1
	var sc: Script = load(R60_CHECKPOINT) as Script
	if sc == null or not _has_static(sc as GDScript, &"take_start_lesson"):
		return -1
	var id: String = str(sc.call(&"take_start_lesson"))
	return index_of(id) if id != "" else -1
# R60O end


# R61O begin
## Run 61 O for lane F's Esc > SKIP ROOM (N9; F calls it only with R61 MENU ON; no row of its own): "open the next room whatever the state".
## A lesson room: its steps done ("skipped"), its gate open, him at the next room's entry. The ring (before or in the spar): her bar empties
## (the spar ends as if won, into the waking and the pick where they come today: the pick stays his). A class room: its gate opens (the last
## one finishes the yard as today). False where a skip would break something: the waking or the pick running, a restart's cut, the end.
## Logs Story.log "r61o_skip:<room id>". r61_skip_ok(): the same conditions, acting on nothing (F shows SKIP ROOM only where a press acts).
func r61_skip_ok() -> bool:
	if cur_room < 0 or cur_room >= rooms.size() or _restart_f >= 0 or t58 == &"end" or r57_waking:
		return false
	if room_id(cur_room) == "spar":
		if t58 == &"spar" and r57_woke:
			return false  # past the spar: the waking / the pick are running
		return seren != null and seren.r59 and not seren.r59_done()
	return not gates[cur_room].is_open()  # an open gate: he only has to walk on


func r61_skip() -> bool:
	if not r61_skip_ok():
		return false
	var id: String = room_id(cur_room)
	if id == "spar":
		if not _spar_started:
			_start_spar()
		seren.r59_hp = 0  # her bar done: the try stage ends the spar on its next tick (lesson_ok "spar")
		Story.log.append("r61o_skip:spar")
		return true
	var i: int = cur_room
	var guard: int = 0
	while lessons != null and lessons.stepped(i) and not gates[i].is_open() and guard < 8:
		guard += 1
		lessons._step_done(i, "skipped")
	while not gates[i].is_open() and guard < 16:
		guard += 1
		gates[i].add_rep()
	Story.log.append("r61o_skip:%s" % id)
	if i + 1 < rooms.size():
		hero.global_position = entry_of(i + 1)
		hero.velocity = Vector2.ZERO
		hero.facing = 1
	return true
# R61O end

# R61O begin
## N18: THE WEAPON (the 11-room tables, STORY > R61 YARD ON) gets a 4th step ["tab", "tab"] (R58Lessons: Tab is given as he enters the room; the
## book opened and then closed lights the lamp, in any order of the room), a 4th lamp on its gate, and a TAB / GRIMOIRE plate by the gate.
const R61_TAB_PLATE_X: float = 528.0


static func _r61_tab_step(src: Dictionary) -> Dictionary:
	var out: Dictionary = src.duplicate(true)
	for r: Variant in out.get("rooms", []) as Array:
		var rd: Dictionary = r as Dictionary
		if String(rd.get("id", "")) != "weapon" or not rd.has("steps"):
			continue
		(rd["steps"] as Array).append(["tab", "tab"])
		var g: Dictionary = rd.get("gate", {}) as Dictionary
		g["lamps"] = int(g.get("lamps", 3)) + 1
		rd["gate"] = g
		var pls: Array = rd.get("plates", []) as Array
		pls.append({"cap": "grimoire", "action": "skills", "picto": "", "at": [R61_TAB_PLATE_X, float(rd.get("floor", FLOOR))]})
		rd["plates"] = pls
	return out


## NEXT 1 (the readers of Run 60: the rooms between the Thrall and the waking read as "key drills with no reason"), ONE room first: the DASH
## room's third lamp is a second Root Thrall standing in its ring ACROSS the pit (leashed to the far side, it never walks into the pit): the
## dash is how he reaches it. The first two lamps stay the two dashes.
const R61_DASH_THRALL: Dictionary = {"kind": "thrall", "id": "thrall", "at": [540, 320], "leash": [470, 600]}


## The readers' round 1 (Run 61): THE SPAR shows what to press at entry (ATTACK and DASH: her tells are red, dodged, never parried); the
## PARRY room's thrower throws its first slow shot sooner (a short first wind-up: the shot is in the air on the room's first second) and its
## plate shows a shot sent back (lane D's picto_parry_back, once it exists).
const R61_SPAR_PLATES: Array = [{"cap": "attack", "action": "attack_a", "picto": "attack", "at": [180, 320]}, {"cap": "dash", "action": "dash", "picto": "dash", "at": [272, 320]}]
const R61_PARRY_BACK_PICTO: String = "res://assets/world/tutorial58/picto_parry_back.png"


static func _r61_readers(src: Dictionary) -> Dictionary:
	var out: Dictionary = src.duplicate(true)
	for r: Variant in out.get("rooms", []) as Array:
		var rd: Dictionary = r as Dictionary
		match String(rd.get("id", "")):
			"spar":
				if not rd.has("plates") and not rd.has("plate"):
					rd["plates"] = R61_SPAR_PLATES.duplicate(true)
			"weapon":  # the readers' round 2 (2 of 3: "which of the three ends the room"): left to right in the steps' order: the target and its
				# ATTACK plate first (by the door he enters), the iron and its SPECIAL plate next, the TAB plate by the gate
				for t: Variant in rd.get("things", []) as Array:
					var td: Dictionary = t as Dictionary
					match String(td.get("kind", "")):
						"target":
							td["at"] = [100, 320]
						"iron":
							td["at"] = [320, 320]
				for pl: Variant in rd.get("plates", []) as Array:
					var pd: Dictionary = pl as Dictionary
					match String(pd.get("cap", "")):
						"attack":
							pd["at"] = [168, 320]
						"r58_special":
							pd["at"] = [388, 320]
			"parry":
				for t: Variant in rd.get("things", []) as Array:
					var td: Dictionary = t as Dictionary
					if String(td.get("kind", "")) == "thrower":
						td["first_gap_f"] = 0
						td["first_tell_f"] = 16
				if rd.has("plate") and ResourceLoader.exists(R61_PARRY_BACK_PICTO):
					(rd["plate"] as Dictionary)["picto"] = "parry_back"
	return out


## NEXT 1 spread (the lead 13:37 on GG's "iterate and polish"): the AIR ATTACK room's 3rd lamp is a Root Thrall too (the two sacks taught the
## blow from the air; the third is a living foe under the swinging sack: jump its lunge, strike it); the third sack stays, hanging.
const R61_AIR_THRALL: Dictionary = {"kind": "thrall", "id": "thrall", "at": [570, 320], "leash": [470, 600]}


static func _r61_reasons(src: Dictionary) -> Dictionary:
	var out: Dictionary = src.duplicate(true)
	for r: Variant in out.get("rooms", []) as Array:
		var rd: Dictionary = r as Dictionary
		if String(rd.get("id", "")) == "air_attack" and rd.has("steps"):
			var ast: Array = rd["steps"] as Array
			if ast.size() >= 3:
				ast[2] = ["thrall", "felled"]
			var ath: Array = rd.get("things", []) as Array
			ath.append(R61_AIR_THRALL.duplicate(true))
			rd["things"] = ath
			continue
		if String(rd.get("id", "")) != "dash" or not rd.has("steps"):
			continue
		var st: Array = rd["steps"] as Array
		if st.size() >= 3:
			st[2] = ["thrall", "felled"]
		var things: Array = rd.get("things", []) as Array
		things.append(R61_DASH_THRALL.duplicate(true))
		rd["things"] = things
	return out
# R61O end


# R61O begin
var _r61_spar_plates_gone: bool = false


## The ring's plates (and lane Y's drawn boards over them) hidden: the waking's selves stand where they stood.
func _r61_hide_spar_plates() -> void:
	_r61_spar_plates_gone = true
	var ring: int = index_of("spar")
	var mine: Array[Node] = []
	for p: R58Plate in plates:
		if is_instance_valid(p) and int(p.get_meta(&"room", -1)) == ring:
			p.visible = false
			mine.append(p)
	if mine.is_empty():
		return
	for n: Node in find_children("*", "R58PlateArt", true, false):
		if mine.has(n.get(&"plate")):
			(n as CanvasItem).visible = false
# R61O end
