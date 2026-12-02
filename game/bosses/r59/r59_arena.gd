class_name R59Arena
extends Node2D
## Run 59 lane H: the last fight's arena at Cairnspire (rooms/boss/cairnspire_r59.tscn, written by tools/r59h/arena_build.py; the contract
## docs/goal59/BOSS_DESIGN.md section 2). A THIN base of its own (the critic's finding 6): the hero, the camera, the ground chunks (the
## Wasteland's WastelandChunk greybox plates, all four built at once: no stream), the two end walls, the Esc menu. It is NOT the Wasteland: no
## `wasteland_room` group (R55Scope.where() = 0 here, no Snow / Wasteland / BEGIN row acts), no ash, no Wasteland light, no R53 overlay.
## The mouth (x 0-240, he arrives from the Cairnspire card or CONTINUE), the WEST SEAL that rises behind him when the entrance starts, the hall
## (x 272-2112: 1840 px, 2.9 screens; three one-way galleries 88 px up), the EAST SEAL shut until the boss's fight_ended, the corridor (x 2144-2560):
## the SIDE DOOR (the Hall, by data/story/paths.json) and the far edge (the route's end: R59Route.end). A lid at the view's top closes the box.
## A death reloads the scene after R58Flow.restart_f(RESTART_F) ticks (60 with FEEL > R58 FLOW ON, 110 OFF); the fight then starts at once (no
## entrance). Reached only with BOSSES > R59 FINAL BOSS ON (R59Route.take, from the Cairnspire card) or by JUMP TO > CAIRNSPIRE.

@export var data_path: String = "res://rooms/boss/cairnspire_r59.json"
@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var land_spot: Marker2D = $LandSpot
@onready var chunks_host: Node2D = $Chunks

const AIR: Color = Color("1a1526")  ## the hall's dark (palette night) behind the grey box, until its bands are painted
const RESTART_F: int = 110
const ENTRANCE_F: int = 180  ## <= 4 s: the seal rises, the pan to him at the hall's far end, the pan home, the bar's name card
const SEAL_RISE_F: int = 20
const SEAL_SINK_F: int = 40
const DOOR_REACH_PX: float = 26.0
const GREY: Color = Color("2e2a38")
const DOOR_RIM: Color = Color("f8f2e0")  ## opal / white family: what is to be touched is highlighted, never gold
const DOOR_RIM_LO: Color = Color("b5b4d0")
const PLANK: Color = Color("4a4166")  ## palette cloth_mid: a gallery's plank (grey box)
const PLANK_TOP: Color = Color("766c98")  ## palette lavender: its walk line, one px lighter
const POST: Color = Color("2e2742")  ## palette dusk: the posts it stands on

signal fight_ended(result: StringName)

static var skip_entrance: bool = false  ## a stage / the soak: the fight starts on the first tick
static var seed: int = -1  ## a stage: the boss's RNG seed (-1 = the data's)
static var hero_spawn: Vector2 = Vector2.INF  ## a stage: where he stands at the start (INF = the mouth / a JUMP TO spot)
static var result_memory: StringName = &""  ## killed / spared: a re-entry shows the fight's end (the east seal open)
static var from_death: bool = false  ## the reload a death makes is a retry: no entrance
static var no_auto_reload: bool = false  ## a stage: a death keeps the scene
static var log: Array[String] = []

var rd: Dictionary = {}
var room_w: float = 2560.0
var exit_x: float = 2560.0
var left: bool = false
var cp_pos: Vector2 = Vector2.INF
var arena: Dictionary = {}
var floor_y: float = 296.0
var hall: Vector2 = Vector2(272.0, 2112.0)
var boss: R59Boss = null
var west_seal: StaticBody2D = null
var east_seal: StaticBody2D = null
var lid: StaticBody2D = null
var bar: BossBar = null
var door: Node2D = null
var door_rect: Rect2 = Rect2()
var entrance_f: int = -1
var seal_open_f: int = -1
var west_up: bool = false
var east_open: bool = false
var result: StringName = &""
var door_shown: bool = false
var _dead_f: int = -1
var _start_now: bool = false
var _door_f: int = 0
const HALL_ART_PATH: String = "res://game/bosses/r59/r59_art_arena.gd"  ## lane D's hall (R59ArtArena.dress(arena)), by path
const WALK_BOT: String = "res://tools/r60b/person_bot.gd"  ## Run 60 B (X6): the walk's fight bot (the balance stage's person bot, by path: Run 23 lesson 4)
const WALK_READER: String = "res://tools/r60b/reader.gd"
var _walk: Node = null
var _walk_bot: RefCounted = null
var _walk_reader: RefCounted = null
var _walk_boss: Node = null
var _corridor_noted: bool = false
var _door_noted: bool = false


static func reset_for_test() -> void:
	skip_entrance = false
	seed = -1
	hero_spawn = Vector2.INF
	result_memory = &""
	from_death = false
	no_auto_reload = false
	log.clear()


func _ready() -> void:
	add_to_group(&"r59_arena")
	rd = _load_data()
	arena = rd.get("arena", {}) as Dictionary
	floor_y = float(arena.get("floor_y", 296.0))
	var hl: Array = arena.get("hall", [272, 2112]) as Array
	hall = Vector2(float(hl[0]), float(hl[1]))
	room_w = float(rd.get("room_w", 2560.0))
	exit_x = room_w
	if skip_entrance:
		result_memory = &""
		from_death = false
	_build_air()
	_build_chunks()
	_build_ends()
	var land: Vector2 = Vector2(float(rd.get("start_x", 96.0)), float(rd.get("start_y", floor_y)))
	if WastelandRoom.entry != Vector2.INF:  # JUMP TO (WastelandJump puts the beat's spot here)
		land = WastelandRoom.entry
		WastelandRoom.entry = Vector2.INF
		result_memory = &""  # Run 60 B (the critic's H6): a JUMP TO is a fresh fight, never the last one's end (a static outlives the scene)
		from_death = false
		R59Route.result = &""
		R59Route.final_done = false
	if hero_spawn != Vector2.INF:
		land = hero_spawn
	hero.position = land
	hero.facing = 1
	hero.kill_y = 360.0 + 48.0
	hero.last_safe_pos = land
	cp_pos = land
	GameState.door_arrival = &""
	cam.room_rect = Rect2(0.0, 0.0, room_w, 360.0)
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(room_w)
	cam.limit_bottom = 360
	cam.reset()
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	RelicSet.apply_live_defaults(hero)
	_build_seals()
	_build_dressing()
	_build_door()
	_build_boss()
	if ResourceLoader.exists(HALL_ART_PATH):
		(load(HALL_ART_PATH) as Script).call(&"dress", self)  # lane D's painted hall (X5): only with F2 ARENA ART ON and its data "on"; adds no collider
	Events.hero_died.connect(_r59_on_died)
	var retry: bool = from_death
	from_death = false
	log.append("ready")
	if result_memory != &"":
		boss.set_done(result_memory)
		result = result_memory
		cam.set_boss_focus(null)
		_open_east(true)
		return
	if skip_entrance or retry or hero.position.x >= hall.x:
		_raise_west(true)
		_start_now = true  # the first tick begins the fight (a stage, a death's retry, a JUMP TO into the hall)


func _load_data() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	return v as Dictionary if v is Dictionary else {}


func _build_air() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	bg.name = "Air"
	var rect: ColorRect = ColorRect.new()
	rect.color = AIR
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)


## All four grey chunks at once (2560 px: no stream needed).
func _build_chunks() -> void:
	for c: Variant in (rd.get("chunks", []) as Array):
		var cd: Dictionary = c as Dictionary
		var ps: PackedScene = load(String(cd.get("path", ""))) as PackedScene
		if ps == null:
			continue
		var n: Node2D = ps.instantiate() as Node2D
		n.position = Vector2(float(cd.get("x0", 0.0)), 0.0)
		chunks_host.add_child(n)
	for ch: Node in chunks_host.get_children():  # the greybox plates are the grey box (the walk counts them, never a fail)
		for g: Node in ch.get_children():
			if g is Polygon2D and (g as Polygon2D).texture == null:
				g.set_meta(&"r56_grey", true)


func _build_ends() -> void:
	var walls: StaticBody2D = StaticBody2D.new()
	walls.name = "Ends"
	walls.collision_layer = Actor.L_WORLD
	for x: float in [-16.0, room_w + 16.0]:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var r: RectangleShape2D = RectangleShape2D.new()
		r.size = Vector2(32.0, 1160.0)
		cs.shape = r
		cs.position = Vector2(x, -20.0)
		walls.add_child(cs)
	add_child(walls)


func _exit_tree() -> void:
	if Events.hero_died.is_connected(_r59_on_died):
		Events.hero_died.disconnect(_r59_on_died)
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(&"r59_entrance", false)


# ------------------------------------------------------------------ the pieces
func _wall(name_: String, r: Rect2) -> StaticBody2D:
	var b: StaticBody2D = StaticBody2D.new()
	b.name = name_
	b.collision_layer = Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.position = r.position + r.size * 0.5
	b.add_child(cs)
	add_child(b)
	return b


func _seal_rect(key: String) -> Rect2:
	var xs: Array = arena.get(key, [0, 32]) as Array
	var lid_y: Array = arena.get("lid_y", [0, 16]) as Array
	return Rect2(float(xs[0]), float(lid_y[0]), float(xs[1]) - float(xs[0]), floor_y - float(lid_y[0]))


func _seal_h() -> float:
	return floor_y - float((arena.get("lid_y", [0, 16]) as Array)[0])


func _build_seals() -> void:
	west_seal = _wall("WestSeal", _seal_rect("west_seal"))
	east_seal = _wall("EastSeal", _seal_rect("east_seal"))
	var lid_y: Array = arena.get("lid_y", [0, 16]) as Array
	var ws: Array = arena.get("west_seal", [240, 272]) as Array
	var es: Array = arena.get("east_seal", [2112, 2144]) as Array
	lid = _wall("Lid", Rect2(float(ws[0]), float(lid_y[0]), float(es[1]) - float(ws[0]), float(lid_y[1]) - float(lid_y[0])))
	for b: StaticBody2D in [west_seal, east_seal]:
		var r: Rect2 = _seal_rect("west_seal" if b == west_seal else "east_seal")
		var p: Polygon2D = Polygon2D.new()
		p.name = "Art"
		p.color = GREY
		p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		p.z_index = -3
		p.set_meta(&"r56_grey", true)  # the grey box (the walk counts it, never a fail)
		b.add_child(p)
	west_seal.collision_layer = 0  # down in the floor until the entrance (or the first tick of a stage / a retry / a JUMP TO into the hall)
	west_seal.visible = false
	west_seal.position.y = _seal_h()


func _raise_west(instant: bool) -> void:
	if west_up:
		return
	west_up = true
	west_seal.collision_layer = Actor.L_WORLD
	west_seal.visible = true
	west_seal.position.y = 0.0 if instant else _seal_h()
	log.append("west_seal")


func _open_east(instant: bool) -> void:
	if east_open:
		return
	east_open = true
	seal_open_f = SEAL_SINK_F if instant else 0
	if instant:
		east_seal.collision_layer = 0
		east_seal.visible = false
	log.append("east_open")


## The galleries and the lid DRAWN (BUGS_H H3: a chunk builds a platform's collider, never its picture, so a gallery stood invisible): each plank
## (8 px, its walk line one px lighter) stands on two posts down to the floor (nothing floats); the lid is a grey band at the view's top.
func _build_dressing() -> void:
	var host: Node2D = Node2D.new()
	host.name = "GreyDressing"
	host.z_index = -4
	add_child(host)
	for g: Variant in (arena.get("galleries", []) as Array):
		var gd: Dictionary = g as Dictionary
		var xs: Array = gd.get("x", [0, 0]) as Array
		var y: float = float(gd.get("y", 208))
		var x0: float = float(xs[0])
		var x1: float = float(xs[1])
		_plate(host, Rect2(x0, y, x1 - x0, 8.0), PLANK)
		_plate(host, Rect2(x0, y, x1 - x0, 1.0), PLANK_TOP)
		for px: float in [x0 + 6.0, x1 - 12.0]:
			_plate(host, Rect2(px, y + 8.0, 6.0, floor_y - y - 8.0), POST)
	var lid_y: Array = arena.get("lid_y", [0, 16]) as Array
	var ws: Array = arena.get("west_seal", [240, 272]) as Array
	var es: Array = arena.get("east_seal", [2112, 2144]) as Array
	_plate(host, Rect2(float(ws[0]), float(lid_y[0]), float(es[1]) - float(ws[0]), float(lid_y[1]) - float(lid_y[0])), GREY)


func _plate(host: Node2D, r: Rect2, col: Color) -> void:
	var p: Polygon2D = Polygon2D.new()
	p.color = col
	p.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	p.set_meta(&"r56_grey", true)  # the grey box (the walk counts it, never a fail)
	host.add_child(p)


## The side door off the corridor (paths.json "hall"): a drawn frame in the back wall, shown only when its rule says so, with an opal / white rim
## (what is to be touched is highlighted; never gold) and the interact cap when he stands in it.
func _build_door() -> void:
	var sd: Dictionary = arena.get("side_door", {}) as Dictionary
	var xs: Array = sd.get("x", [2280, 2328]) as Array
	var h: float = float(sd.get("h", 72))
	door_rect = Rect2(float(xs[0]), floor_y - h, float(xs[1]) - float(xs[0]), h)
	door = Node2D.new()
	door.name = "SideDoor"
	door.z_index = -2
	door.visible = false
	door.draw.connect(_draw_door)
	add_child(door)


func _draw_door() -> void:
	var r: Rect2 = door_rect
	# R61B begin
	var r61b_drawn: bool = R61Scope.route() and door.get_node_or_null(^"R60DDoor") != null  # NEXT 11: D's drawn door shows (the fills hid all but its lintel); the rim and ENTER stay
	if not r61b_drawn:
		door.draw_rect(r, Color("0b0912"), true)
		door.draw_rect(Rect2(r.position + Vector2(4.0, 4.0), r.size - Vector2(8.0, 4.0)), Color("1a1526"), true)
	# R61B end
	var lit: bool = _hero_at_door()
	var rim: Color = DOOR_RIM if (lit or (_door_f / 20) % 2 == 0) else DOOR_RIM_LO  # a slow pulse; steady white while he stands in it
	door.draw_rect(Rect2(r.position - Vector2(1.0, 1.0), r.size + Vector2(2.0, 1.0)), rim, false, 1.0)
	if lit:
		UiStyle.prompt(door, Vector2(r.get_center().x, r.position.y - 6.0), _key("interact"), "ENTER")


static func _key(action: String) -> String:
	if not InputMap.has_action(action):
		return action.to_upper()
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code).to_upper()
	return action.to_upper()


func _hero_at_door() -> bool:
	if hero == null:
		return false
	var p: Vector2 = hero.global_position
	return absf(p.x - door_rect.get_center().x) <= DOOR_REACH_PX and absf(p.y - floor_y) <= 4.0


func _build_boss() -> void:
	boss = R59Boss.new()
	boss.name = "R59Boss"
	add_child(boss)
	if seed >= 0:
		boss.rng.seed = seed
	var bs: Array = arena.get("boss_spawn", [1500, 296]) as Array
	boss.global_position = Vector2(float(bs[0]), floor_y)
	boss.facing = -1
	boss.setup(self, hero)
	boss.fight_ended.connect(_on_fight_ended)
	cam.set_boss_focus(boss, 0.4)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	layer.name = "R59BossUI"
	add_child(layer)
	bar = BossBar.new()
	bar.boss = boss
	bar.title = String(R59Boss.data().get("name", ""))
	bar.notch = float(R59Boss.data().get("phase_line", 0.5))
	layer.add_child(bar)


# ------------------------------------------------------------------ the tick
func _physics_process(_d: float) -> void:
	if _start_now:
		_start_now = false
		if boss != null and not boss.started:
			boss.begin_fight()
			log.append("go")
	_tick_entrance()
	_tick_seals()
	_tick_door()
	if _dead_f >= 0:
		_dead_f += 1
		if _dead_f == R58Flow.restart_f(RESTART_F) - ChainVeil.R59_CLOSE_F and not Bridge.playing and not no_auto_reload:
			ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)  # lane F's fade (N12, FEEL > R59 FADES; OFF: nothing): the ink comes down before the reload, as at the other boss retries
		if _dead_f >= R58Flow.restart_f(RESTART_F) and not Bridge.playing and not no_auto_reload:
			GameState.door_arrival = &""
			from_death = true
			get_tree().reload_current_scene.call_deferred()
	# the far edge is the route's end (R59Route.end), never the base's title: it is taken here before the base looks at it
	# R60B begin: the route's end, noted for the walk (X6, the lead 03:33): the corridor, the side door seen (not taken), the far edge
	if hero != null and east_open and not _corridor_noted and hero.global_position.x >= float((arena.get("east_seal", [2112, 2144]) as Array)[1]):
		_corridor_noted = true
		_note("R60B NOTE corridor")
	if door_shown and not _door_noted and hero != null:
		var vc: Camera2D = get_viewport().get_camera_2d()
		var vr: Rect2 = Rect2(vc.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0)) if vc != null else Rect2()
		if vr.intersects(door_rect):
			_door_noted = true
			_note("R60B NOTE side_door_seen")
	# R60B end
	if not left and hero != null and hero.global_position.x >= exit_x - float(rd.get("exit_pad_px", 24.0)):
		left = true
		log.append("far_edge")
		_note("R60B NOTE end_of_chapter")  # R60B: the far edge (END OF CHAPTER 1 in a BEGIN chain, the title outside one)
		R59Route.end(get_tree())


func _tick_entrance() -> void:
	if boss == null or boss.started or result_memory != &"":
		return
	if entrance_f < 0:
		if hero != null and hero.global_position.x >= float(arena.get("entrance_x", 300)):
			entrance_f = 0
			_raise_west(false)
			hero.input.set_lock(&"r59_entrance", true)
			log.append("entrance")
			StoryHook.fire(&"hook_r59boss_entrance", hero, boss)  # the partner's words for the entrance (a no-op until a line is written)
		return
	var t: int = entrance_f
	entrance_f += 1
	if t == 20:
		cam.beat_pan(Vector2i(int(boss.global_position.x), 180), 60)
	elif t == 120:
		cam.beat_pan_home(40)
	elif t >= ENTRANCE_F:
		cam.beat_end()
		hero.input.set_lock(&"r59_entrance", false)
		boss.begin_fight()
		log.append("go")
		entrance_f = -1


func _tick_seals() -> void:
	if west_up and west_seal.position.y > 0.0:
		west_seal.position.y = maxf(0.0, west_seal.position.y - _seal_h() / float(SEAL_RISE_F))
	if east_open and seal_open_f >= 0 and seal_open_f < SEAL_SINK_F:
		seal_open_f += 1
		east_seal.position.y = roundf(_seal_h() * float(seal_open_f) / float(SEAL_SINK_F))
		if seal_open_f >= SEAL_SINK_F:
			east_seal.collision_layer = 0
			east_seal.visible = false


func _tick_door() -> void:
	var want: bool = east_open and R59Paths.open("hall", R59Route.final_done or result != &"", R59Paths.lean())
	if want != door_shown:
		door_shown = want
		door.visible = want
		if want:
			log.append("side_door_shown")
			R59Boss.sfx(&"boss_door")  # R60S: the side door with the white rim shows
	if not door_shown:
		return
	_door_f += 1
	door.queue_redraw()
	if _hero_at_door() and hero.input.pressed(&"interact") and hero.input.enabled:
		door_shown = false
		log.append("side_door")
		R59Route.side_door(get_tree(), hero)


func _on_fight_ended(res: StringName) -> void:
	result = res
	result_memory = res
	log.append("ended_%s" % String(res))
	R59Route.fight_ended(res)
	cam.set_boss_focus(null)  # the fight is over: the camera is his again (the corridor and its door are east of the hall)
	_open_east(false)
	fight_ended.emit(res)


func _r59_on_died(_p: Vector2) -> void:
	if result_memory == &"":
		_dead_f = 0


# ------------------------------------------------------------------ Run 60 B (X6): the walk's hooks (this lane's names: never r57_*, which WalkWasteland calls)
func _note(s: String) -> void:
	if _walk != null and is_instance_valid(_walk) and _walk.has_method(&"_note"):
		_walk.call(&"_note", s)
	print(s)


## One walk tick (tools/bots/walkthrough.gd's # R60B seam): the person bot plays the fight from the screen (god mode, DAMAGE x10 in a walk),
## kills or spares as the walk's --choice says, then walks the corridor to the far edge; the fight's phases and end are noted.
func r59_bot_tick(bot: Node = null) -> void:
	_walk = bot
	if hero == null or boss == null or not is_instance_valid(boss):
		return
	if _walk_bot == null or _walk_boss != boss:
		_walk_boss = boss
		_walk_reader = (load(WALK_READER) as GDScript).new() as RefCounted
		_walk_bot = (load(WALK_BOT) as GDScript).new() as RefCounted
		_walk_bot.call(&"setup", hero, boss, _walk_reader, 60, hall)
		var ch: Variant = bot.get(&"choice") if bot != null else null
		_walk_bot.set(&"choice", "spare" if ch != null and String(ch).begins_with("spare") else "kill")
		if boss.started:
			_note("R60B NOTE fight_started")
		else:
			boss.fight_started.connect(func() -> void: _note("R60B NOTE fight_started"))
		boss.phase_changed.connect(func(p: int) -> void: _note("R60B NOTE phase %d" % p))
		boss.fight_ended.connect(func(r: StringName) -> void: _note("R60B NOTE fight_ended %s" % String(r)))
		_note("R60B NOTE fight_bot %s choice %s" % [WALK_BOT, String(_walk_bot.get(&"choice"))])
	var cam2: Camera2D = get_viewport().get_camera_2d()
	var c: Vector2 = cam2.get_screen_center_position() if cam2 != null else hero.global_position
	var fresh: Array[String] = _walk_reader.call(&"read", boss, Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0))) as Array[String]
	_walk_bot.call(&"tick", fresh)


## The walk's stage name: cairnspire:<state>, ":wait" while the entrance holds him, in the kill / spare beats and until the east seal has sunk.
func r59_walk_context() -> String:
	var st: String = String(boss.state) if boss != null and is_instance_valid(boss) else "none"
	var wait: bool = entrance_f >= 0 or st in ["kill", "spare"] or (st == "done" and (not east_open or seal_open_f < SEAL_SINK_F))
	return "cairnspire:%s%s" % [st, ":wait" if wait else ""]


## A stage's restart in place: the boss fresh, the hero back at his spot, the seed advanced by one.
func restart_fight() -> void:
	if boss != null and is_instance_valid(boss):
		boss.queue_free()
	boss = null
	if bar != null and is_instance_valid(bar):
		bar.get_parent().queue_free()
	bar = null
	if seed >= 0:
		seed += 1
	result = &""
	result_memory = &""
	_dead_f = -1
	if hero != null:
		hero.position = hero_spawn if hero_spawn != Vector2.INF else Vector2(float((arena.get("fight_spawn", [700, 296]) as Array)[0]), floor_y)
		hero.velocity = Vector2.ZERO
		hero.hp = hero.max_hp
	_build_boss()
	_start_now = true
