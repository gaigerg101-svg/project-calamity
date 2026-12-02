class_name SnowRoom
extends Node2D
## Run 37 W: the Snow pass (docs/goal37/MAP.md, WORLD_RULES.md). One class, one scene per piece (rooms/snow/<piece>.tscn, layout data/snow/<piece>.json
## written by rooms/snow/_build/build_snow.py): the room is the resident part (hero, camera, the air, the painted bands, the weather state), the
## screens are chunks (SnowChunk) streamed by AreaStream round the camera. The mechanics that are about the PLACE live here and in the SnowChunk items:
##   gusts      a cycle per zone (clear window, the flag goes taut SnowPole 120 ticks before, the whiteout): `gust` 0..1, `gust_warn` 0..1, `wind` -1..1 for
##              lane A's weather and light; a gust pushes him back (whole pixels, `move_and_collide`: no hero hook) unless he stands in a lee (`shelters`)
##   drifts     snow he wades through: 15% slower on the ground, never in a jump
##   checkpoints  `cps` in the data, taken by passing them; a lantern or the shrine is one too; a death returns him to the last (Hero.last_safe_pos)
## Group "snow_room". `sub` = the sub-area under him ("s1", "s2" ...). F2 WORLD: R37 SNOW GUSTS / HAZARDS / BLOCKOUT (the lead owns R37 SNOW PASS).

const SECTION: String = "r37w"  ## data/config.json
const GUST_ROW: StringName = &"r37w_gusts"
const HAZARD_ROW: StringName = &"r37w_hazards"
const BLOCKOUT_ROW: StringName = &"r37w_blockout"
const WHOLE_ROW: StringName = &"r38w_whole"  ## Run 38 W: the Snow made whole (shaped ground, rock by role, joins): OFF = Run 37 exactly
const WHITEOUT_AT: float = 0.6  ## a gust this thick hides the far rings and the far world
const RING_SHOW_PX: float = 220.0  ## in a whiteout only a ring this near shows
const AIR: Color = Color("1a2038")  ## behind the far band (the palette's belltower blues)
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"
const ENEMIES_PATH: String = "res://data/snow/enemies.json"

@export var data_path: String = "res://data/snow/trail.json"

static var data_override: Dictionary = {}  ## tests: a layout instead of the file
static var scene_handler: Callable = Callable()  ## tests: catch the scene change instead of doing it
static var killed: Dictionary[String, bool] = {}  ## "<chunk>:<id>" -> true: one put down stays down while the place lasts
static var enemy_cache: Dictionary[String, PackedScene] = {}
static var spawn_on: bool = true  ## the probe / tests: --noenemies
static var lit_braziers: Dictionary[String, bool] = {}  ## "b0" -> true: a brazier he struck stays lit while the place lasts
static var entry: Vector2 = Vector2.INF  ## where the next room puts him (JUMP TO and the joins): INF = the data's start
static var last_checkpoint: Vector2 = Vector2.INF  ## tests
static var _enemy_map: Dictionary = {}
static var _enemy_map_loaded: bool = false

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var chunks_host: Node2D = $Chunks

var rd: Dictionary = {}
var room_w: float = 640.0
var room_top: float = -360.0
var room_bottom: float = 360.0
var stream: AreaStream = null
var sub: String = ""
var gust: float = 0.0
var gust_warn: float = 0.0
var wind: float = 0.0
var cp_pos: Vector2 = Vector2.INF
var cp_id: String = ""
var cps_taken: Array[String] = []
var painted: bool = false  ## lane A's bands are in (else the palette plates draw)
var ticks: int = 0
var left: bool = false
var far_layers: Array[Node2D] = []
var far_factors: Array[float] = []
var drift_drag_px: float = 0.0  ## whole pixels owed to the drift this tick (tests)
var drifts_total: int = 0
var pushed_px: int = 0  ## whole pixels the wind has pushed him (tests)

var _zone: int = -1
var _zone_t: int = 0
var _push_acc: float = 0.0
var _drag_acc: float = 0.0
var _cp_list: Array[Dictionary] = []


static func register_f2() -> void:
	SnowPass.register_f2()
	F2Tunables.add_toggle("WORLD", GUST_ROW, "R37 SNOW GUSTS", "ON (Run 37 W): the Cairn Trail's whiteout gusts: the wind-pole flag goes taut 120 ticks before, then a gust of 8-12 s (the far world and far rings vanish, only the rope shows) that pushes him back 70 px/s unless he stands in a cairn's lee; clear windows of 14-22 s between. OFF: no gusts, clear air", true)
	F2Tunables.add_toggle("WORLD", HAZARD_ROW, "R37 SNOW HAZARDS", "ON (Run 37 W): icicles that crack and drip 46 ticks before they fall, crumbling ledges that shake 20 ticks, thin ice over Ichor that glows from the first tick and cracks after 40 ticks of standing. OFF: they are plain ice, nothing falls or breaks", true)
	F2Tunables.add_toggle("WORLD", WHOLE_ROW, "R38 SNOW WHOLE", "ON (Run 38 W, GG 20 Nov: 'too square, clipping, not connected'): the Snow's ground with leaning faces, rounded shoulders and uneven tops (collision and paint share the polygons), rock by role (strata, slabs, ice-glazed), joins that overlap, the Falls' broken shelves and dash diagonal. OFF: Run 37's layout and pictures exactly", true)  # Run 38 lead: ON after the 1x before/after pairs
	F2Tunables.add_toggle("WORLD", BLOCKOUT_ROW, "R37 SNOW BLOCKOUT", "ON (Run 37 W): the Snow's palette plates (dusk-blue blocks with a lit lip) over the painted bands, for judging the layout. OFF: plates draw only where no painting exists yet", false)


## The layout file to read: Run 37's, or (F2 R38 SNOW WHOLE on, and the file exists) the shaped one beside it (same pieces, chunk ids + "_r38").
static func data_for(path: String) -> String:
	var alt: String = path.replace(".json", "_r38.json")
	if whole_on() and FileAccess.file_exists(alt):
		return alt
	return path


static func whole_on() -> bool:
	return F2Tunables.get_b(WHOLE_ROW, true)


static func hazards_on() -> bool:
	return F2Tunables.get_b(HAZARD_ROW, true)


static func gusts_on() -> bool:
	return F2Tunables.get_b(GUST_ROW, true)


static func blockout_on() -> bool:
	return F2Tunables.get_b(BLOCKOUT_ROW, false)


static func num_f(key: String, fallback: float) -> float:
	return CombatConfig.get_f(SECTION, key, fallback)


static func num_i(key: String, fallback: int) -> int:
	return CombatConfig.get_i(SECTION, key, fallback)


## The enemy scene E's data names for a kind ("pilgrim" ...), "" when none yet (the chunk then keeps a named marker).
static func enemy_scene_path(kind: String) -> String:
	if not _enemy_map_loaded:
		_enemy_map_loaded = true
		if FileAccess.file_exists(ENEMIES_PATH):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_PATH))
			_enemy_map = v as Dictionary if v is Dictionary else {}
	return String(_enemy_map.get(kind, ""))


static func reset_for_test() -> void:
	data_override = {}
	scene_handler = Callable()
	killed.clear()
	spawn_on = true
	lit_braziers.clear()
	entry = Vector2.INF
	last_checkpoint = Vector2.INF
	_enemy_map = {}
	_enemy_map_loaded = false


func _ready() -> void:
	add_to_group(&"snow_room")
	rd = data_override if not data_override.is_empty() else _load_data()
	var list: Array[Dictionary] = []
	for c: Variant in (rd.get("chunks", []) as Array):
		list.append(c as Dictionary)
	room_w = float(list[list.size() - 1].get("x1", 640.0)) if not list.is_empty() else 640.0
	room_top = float(rd.get("top", -360.0))
	room_bottom = float(rd.get("bottom", 360.0))
	register_f2()
	_build_air()
	_build_layers()
	for v: Variant in (rd.get("checkpoints", []) as Array):
		_cp_list.append(v as Dictionary)
	stream = AreaStream.new()
	stream.name = "Stream"
	stream.chunks = list
	stream.host = chunks_host
	stream.focus = cam
	stream.ahead = 1
	stream.keep = 2
	add_child(stream)
	var look: Script = load("res://game/world/look/snow_look.gd") as Script if ResourceLoader.exists("res://game/world/look/snow_look.gd") else null
	if look != null and look.has_method(&"build"):
		look.call(&"build", self, cam, String(rd.get("id", "trail")))  # lane A: the painted play pictures, snowfall, aurora, lights from rd["lights"] (before the first chunks load)
	PlaceLights.build(self, cam, "snow", String(rd.get("id", "trail")))  # Run 42 L: the place's light (data/light_snow.json): ground pools, the hero's rim; one-line hook
	RingIndicator.attach(self)  # Run 45 W (F2 WORLD > R45 POWER TEACH): the hook rings' far / locked / in reach / aimed marks; one-line hook
	SnowLock.attach(self)  # Run 45 W (F2 WORLD > R45 ARENA LOCKS): a locked arena of ice spires where data/snow/locks.json says; one-line hook
	FrontDrift.attach(self)  # Run 45 W (data/config.json r45w front_drift, default off): a front layer of dark drifts along the bottom of the screen on the trail and the ridge; one-line hook
	var walls: StaticBody2D = StaticBody2D.new()  # the place's two ends: nothing walks out of the world
	walls.name = "Ends"
	walls.collision_layer = Actor.L_WORLD
	for x: float in [-16.0, room_w + 16.0]:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var r: RectangleShape2D = RectangleShape2D.new()
		r.size = Vector2(32.0, room_bottom - room_top + 800.0)
		cs.shape = r
		cs.position = Vector2(x, (room_top + room_bottom) * 0.5 - 200.0)
		walls.add_child(cs)
	add_child(walls)
	# R63W begin: W3 (WORLD > R63 SNOW): the kept part's left end (a START cut): the left wall stands there
	var x_lo: float = R63Snow.start_of(rd)
	if x_lo > 0.0:
		(walls.get_child(0) as CollisionShape2D).position.x = x_lo - 16.0
	# R63W end
	var land: Vector2 = Vector2(float(rd.get("start_x", 96.0)), float(rd.get("start_y", rd.get("floor_y", 320.0))))
	if entry != Vector2.INF:
		land = entry
		entry = Vector2.INF
	# R63W begin: an entry inside a cut part lands at the piece's new start
	land = R63Snow.entry_ok(rd, land)
	# R63W end
	hero.position = land
	hero.facing = 1
	hero.kill_y = room_bottom + 48.0
	hero.last_safe_pos = land
	GameState.door_arrival = &""
	cam.room_rect = Rect2(0.0, room_top, room_w, room_bottom - room_top)
	cam.limit_left = 0
	cam.limit_top = int(room_top)
	cam.limit_right = int(room_w)
	cam.limit_bottom = int(room_bottom)
	# R63W begin: the camera's left limit at the kept part's left end
	if x_lo > 0.0:
		cam.room_rect = Rect2(x_lo, room_top, room_w - x_lo, room_bottom - room_top)
		cam.limit_left = int(x_lo)
	# R63W end
	cam.reset()
	stream.warm(land.x)
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	RelicSet.apply_live_defaults(hero)
	# R52 begin
	JoinInk.forget()  # the scenes and pictures the last join warmed are in this room now
	RoomWarm.warm("snow")  # J-06: every Snow kind's drawings built on worker threads from the first Snow room on (R52 SNOW ROOMS), not on the main thread at a chunk-in
	# R52 end
	killed.clear()
	cp_pos = land
	Events.enemy_died.connect(_on_enemy_died)
	Events.hero_died.connect(_on_hero_died)
	_update_sub()
	# R52 begin
	if JoinInk.row_on("snow"):
		cam.force_update_scroll()  # J-04: the first frame is drawn where the room starts (the Mountain's was at the scene's default y 180, 965 px from its start)
	# R52 end
	# R53 begin
	R53Overlay.apply(self, "snow", String(rd.get("id", "trail")))  # Run 53 lead: the one R53 loader (F, V, A in that order; rows OFF = nothing)
	# R53 end
	# R57S begin
	var r57_hook: String = String(R57_SNOW_HOOKS.get(String(rd.get("id", "")), ""))
	if r57_hook != "":
		StoryHook.fire_in(StringName(r57_hook), hero, 1.5)  # Run 57 S: the partner's words (an empty line key: nothing is said or added until data/story/lines.json has it)
	# R57S end


func _exit_tree() -> void:
	if Events.enemy_died.is_connected(_on_enemy_died):
		Events.enemy_died.disconnect(_on_enemy_died)
	if Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.disconnect(_on_hero_died)


func _load_data() -> Dictionary:
	var dp: String = data_for(data_path)
	if not FileAccess.file_exists(dp):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(dp))
	# R61D begin
	if v is Dictionary and R61Snow.on():
		# R63W begin: W3 (WORLD > R63 SNOW): the trail starts at s2_a, the ridge runs s5_a .. s5_j (docs/goal63/W3_SNOW_CUT.md), on Run 61's cut
		return R63Snow.trim(R61Snow.trim(v as Dictionary))
		# R63W end
	# R61D end
	return v as Dictionary if v is Dictionary else {}


func _on_enemy_died(e: Node2D, _pos: Vector2, _ichor: int) -> void:
	if e != null and e.has_meta(&"snow_key"):
		killed[String(e.get_meta(&"snow_key"))] = true


## A death returns him to the last checkpoint (full health: the hero's own death path), not to wherever he last stood.
func _on_hero_died(_pos: Vector2) -> void:
	if cp_pos != Vector2.INF and hero != null:
		hero.last_safe_pos = cp_pos


## The palette plates stand in for the play band (the walk line, the cairns, the ledges) until lane A's play pictures are in (rd["play_art"] true).
func needs_plates() -> bool:
	return blockout_on() or not bool(rd.get("play_art", false))


## A checkpoint: here, from now on (a lantern, the shrine, or one passed in the data).
func set_checkpoint(at: Vector2, id: String) -> void:
	cp_pos = at
	cp_id = id
	last_checkpoint = at
	if not cps_taken.has(id):
		cps_taken.append(id)
	if hero != null:
		hero.last_safe_pos = at
	# R58F begin
	R58Flow.note_lantern(self, at, id)  # Run 58 F (FEEL > R58 FLOW): a lit lantern is where CONTINUE starts after a quit (OFF: memory only)
	# R58F end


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


## The painted bands: rd["bands"] = [{sub, x0, json}] and each json (art/arenas/snow/<id>/layers.json, lane A) a list of {id, path, scroll, x, y, flip}.
## A band of a sub-area that starts at world x0 sits x0 * scroll along (the strip's first pixel is on screen when the camera reaches x0).
func _build_layers() -> void:
	var z_of: Dictionary = {"sky": -95, "far": -92, "mid": -85, "near": -75, "front": 30}
	var holders: Dictionary = {}
	for bv: Variant in (rd.get("bands", []) as Array):
		var band: Dictionary = bv as Dictionary
		var jp: String = String(band.get("json", ""))
		# R58Y begin
		jp = R58Ridge.layers_json(jp)  # Run 58 Y: the ridge's new far and mid with WORLD > R58 RIDGE ON (today's json otherwise, untouched)
		# R58Y end
		if jp == "" or not FileAccess.file_exists(jp):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
		var layers: Array = []
		if parsed is Array:
			layers = parsed as Array
		elif parsed is Dictionary:
			layers = (parsed as Dictionary).get("layers", []) as Array
		var x0: float = float(band.get("x0", 0.0))
		for lv: Variant in layers:
			var ld: Dictionary = lv as Dictionary
			var path: String = String(ld.get("path", ""))
			if not ResourceLoader.exists(path):
				continue
			var id: String = String(ld.get("id", ""))
			var f: float = float(ld.get("scroll", 1.0))
			var kind: String = id.get_slice("_", 0)
			var key: String = "%s|%s" % [kind, str(f)]
			if not holders.has(key):
				var h: Node2D = _far_layer(f, int(z_of.get(kind, -70)))
				h.name = "Band_%s_%d" % [kind, holders.size()]
				holders[key] = h
			var sp: Sprite2D = Sprite2D.new()
			sp.name = "%s_%s" % [String(band.get("sub", "")), id]
			sp.texture = load(path) as Texture2D
			sp.centered = false
			sp.flip_h = bool(ld.get("flip", false))
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.position = Vector2(float(ld.get("x", 0.0)) + roundf(x0 * f), float(ld.get("y", 0.0)))
			(holders[key] as Node2D).add_child(sp)
			painted = true


func _far_layer(f: float, z: int) -> Node2D:
	var n: Node2D = Node2D.new()
	n.z_index = z
	add_child(n)
	far_layers.append(n)
	far_factors.append(f)
	return n


func _process(_d: float) -> void:
	var c: Vector2 = cam.get_screen_center_position()
	var l: float = c.x - 320.0
	var t: float = c.y - 180.0
	for i: int in far_layers.size():
		var f: float = far_factors[i]
		far_layers[i].position = Vector2(roundf(l * (1.0 - f)), roundf(t * (1.0 - f)))


func _physics_process(_d: float) -> void:
	ticks += 1
	if hero == null:
		return
	_update_sub()
	_tick_gust()
	_tick_drift()
	_tick_checkpoints()
	_tick_warm_next()  # R52
	if not left and rd.has("next") and exit_reached():
		left = true
		leave(get_tree(), String(rd.get("next", "")))


## The way on: the far edge of a flat piece, or rd["exit_rect"] = [x, y, w, h] (a tall piece: its top ledge, never its floor's edge).
func exit_reached() -> bool:
	var p: Vector2 = hero.global_position
	if rd.has("exit_rect"):
		var r: Array = rd["exit_rect"] as Array
		return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])).has_point(p)
	return p.x >= room_w - float(rd.get("exit_pad_px", 24.0))


## The sub-area under him (rd["subs"] = [{id, x0, x1}]).
func _update_sub() -> void:
	var x: float = hero.global_position.x
	for sv: Variant in (rd.get("subs", []) as Array):
		var s: Dictionary = sv as Dictionary
		if x >= float(s.get("x0", 0.0)) and x < float(s.get("x1", 0.0)):
			sub = String(s.get("id", ""))
			return


# ------------------------------------------------------------------ gusts
## rd["gusts"] = [{x0, x1, clear_s, taut_f, gust_s, dir, push}]: the zone he is in runs its cycle from the tick he entered it: a full clear window
## first, then the flag taut `taut_f` ticks, then the gust (its ramp 20 ticks each way). `dir` = the way it blows (-1 against a rightward walk).
func _tick_gust() -> void:
	var x: float = hero.global_position.x
	var zi: int = -1
	var zs: Array = rd.get("gusts", []) as Array
	if gusts_on():
		for i: int in zs.size():
			var z: Dictionary = zs[i] as Dictionary
			if x >= float(z.get("x0", 0.0)) and x < float(z.get("x1", 0.0)):
				zi = i
				break
	if zi != _zone:
		_zone = zi
		_zone_t = 0
	if zi < 0:
		gust = move_toward(gust, 0.0, 0.05)
		gust_warn = 0.0
		if gust <= 0.0:
			wind = 0.0
		return
	var zc: Dictionary = zs[zi] as Dictionary
	_zone_t += 1
	var clear_f: int = int(round(float(zc.get("clear_s", 18.0)) * 60.0))
	var taut_f: int = int(zc.get("taut_f", 120))
	var gust_f: int = int(round(float(zc.get("gust_s", 10.0)) * 60.0))
	var ph: int = _zone_t % (clear_f + taut_f + gust_f)
	wind = float(zc.get("dir", -1))
	if ph < clear_f:
		gust_warn = 0.0
		gust = move_toward(gust, 0.0, 0.05)
	elif ph < clear_f + taut_f:
		gust_warn = float(ph - clear_f) / float(taut_f)
		gust = move_toward(gust, 0.0, 0.05)
	else:
		gust_warn = 1.0
		gust = move_toward(gust, 1.0, 0.05)
		if gust > 0.5 and not _sheltered() and hero.state != &"grapple":
			_push_acc += wind * float(zc.get("push", num_f("gust_push_px_s", 70.0))) / 60.0 * gust
			var step: int = int(_push_acc)
			if step != 0:
				_push_acc -= float(step)
				pushed_px += absi(step)
				hero.move_and_collide(Vector2(float(step), 0.0))


func _sheltered() -> bool:
	var p: Vector2 = hero.global_position
	for sv: Variant in (rd.get("shelters", []) as Array):
		var s: Array = sv as Array
		if Rect2(float(s[0]), float(s[1]), float(s[2]), float(s[3])).has_point(p + Vector2(0.0, -4.0)):
			return true
	return false


# ------------------------------------------------------------------ drifts
## rd["drifts"] = [[x0, x1], ...]: he wades: on the ground, moving, 15% of his move is taken back (a jump is never slowed).
func _tick_drift() -> void:
	if not hero.is_on_floor() or absf(hero.velocity.x) < 1.0:
		return
	var x: float = hero.global_position.x
	for dv: Variant in (rd.get("drifts", []) as Array):
		var d: Array = dv as Array
		if x >= float(d[0]) and x < float(d[1]):
			_drag_acc += -signf(hero.velocity.x) * absf(hero.velocity.x) * num_f("drift_drag", 0.15) / 60.0
			var step: int = int(_drag_acc)
			if step != 0:
				_drag_acc -= float(step)
				drifts_total += absi(step)
				hero.move_and_collide(Vector2(float(step), 0.0))
			return


# ------------------------------------------------------------------ checkpoints
func _tick_checkpoints() -> void:
	var p: Vector2 = hero.global_position
	for c: Dictionary in _cp_list:
		var id: String = String(c.get("id", ""))
		if cps_taken.has(id):
			continue
		var at: Vector2 = Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0)))
		var reached: bool = false
		if bool(c.get("pass", true)):  # passed it: his x is at or beyond, near its height
			reached = p.x >= at.x and absf(p.y - at.y) <= 260.0
		else:
			reached = p.distance_to(at) <= float(c.get("r", 100.0))
		if reached:
			set_checkpoint(at, id)


## Where the next piece goes: the scene change behind a short ink (the same ink the Forest's far edge uses), or the title for a piece with no next.
static func leave(tree: SceneTree, next: String) -> void:
	if next == "pass_end":  # the Rib Gate: the route goes on (SnowPass.done)
		if scene_handler.is_valid():
			scene_handler.call(next)
			return
		SnowPass.done(tree)
		return
	if next == SnowPass.BOSS and not scene_handler.is_valid():  # the mountain's door: the arena (or, without it, the Rib Gate)
		SnowPass.to_boss(tree)
		return
	var target: String = next if next != "" else TITLE_SCENE
	# R60F begin
	if R60Scope.checkpoints():  # Run 60 F (U2; the critic's B2): the Snow's place-to-place cuts do not pass ForestRoute._go: the next place is a CONTINUE point
		R60Checkpoint.mark_place(target)
	# R60F end
	if scene_handler.is_valid():
		scene_handler.call(target)
		return
	if tree != null and ResourceLoader.exists(target):
		# R52 begin
		if JoinInk.row_on(JoinInk.area_of(tree.current_scene)):
			JoinInk.warm(target)  # J-05: the next room decodes while the iris closes (a no-op when _tick_warm_next asked already)
		# R52 end
		StoryInk.close(tree, 40, func() -> void:
			JoinInk.collect()  # R52
			tree.change_scene_to_file.call_deferred(target), 30)


# R52 begin
var _warmed_next: bool = false


## Run 52 W (J-05; F2 WORLD > R52 SNOW ROOMS): the next room is asked of the loader on a thread while he is still 1600 px from the door, so the join's black finds the next room's pictures
## already decoded (Run 51's joins held 0.4-0.9 s of black for the load). Once a room; every 30 ticks.
func _tick_warm_next() -> void:
	if _warmed_next or ticks % 30 != 0 or not rd.has("next") or not JoinInk.row_on("snow"):
		return
	var next: String = String(rd["next"])
	var door: Vector2 = Vector2(room_w, hero.global_position.y)
	if rd.has("exit_rect"):
		var r: Array = rd["exit_rect"] as Array
		door = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])).get_center()
	if hero.global_position.distance_to(door) > 1600.0:
		return
	var targets: Array[String] = []
	if next == "pass_end":  # the Rib Gate: the Wasteland is next (WastelandPass.take; Build 1: its join held 386-416 ms of black for the load)
		if WastelandPass.on():
			targets.append(WastelandRoom.place_scene())
	elif next.begins_with("res://"):
		targets.append(SnowPass.boss_scene() if next == SnowPass.BOSS else next)
		if next == SnowPass.BOSS:
			targets.append(SnowPass.JOIN)  # the den's own join (den -> Rib Gate, snow_pass.gd) has no warm of its own: the Rib Gate decodes while he fights
	if targets.is_empty():
		return
	_warmed_next = true
	for t: String in targets:
		JoinInk.warm(t)
# R52 end
# R57S begin


const R57_SNOW_HOOKS: Dictionary = {"trail": "hook_snow_arrival", "falls": "hook_snow_falls", "ridge": "hook_snow_ridge", "mountain": "hook_snow_mountain"}  ## Run 57 S: the partner's Snow hooks by room id (data/story/hooks.json)
# R57S end
