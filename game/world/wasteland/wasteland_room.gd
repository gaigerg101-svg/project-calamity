class_name WastelandRoom
extends Node2D
## Run 31 W: the Wasteland, the world after the Snow (docs/goal31/WASTELAND.md, ROUTE.md §4.5). One connected place like the Forest
## (Run 28's method): the room is the resident part (the hero, the camera, the air, the painted depth bands, one continuous strip each);
## the screens are chunks (rooms/wasteland/chunks/c<N>.tscn, data rooms/wasteland/wasteland.json) streamed by AreaStream round the camera.
## Rooms 1-4 this run: W1 the Ash Line (0-1280), W2 the Wire Field (1280-2560), W3 the Bleeding Pipe (2560-3840), W4 the Trench (3840-5120). Not on BEGIN: reached
## from F2 WORLD > R31 WASTELAND and the title's TRIALS row (the Snow isn't built yet). The far edge returns to the title.

const DATA_PATH: String = "res://rooms/wasteland/wasteland.json"
@export var data_path: String = DATA_PATH
const AIR: Color = Color("383345")  ## gate 3: the dusk air behind the far band (the sky picture covers it where it's painted)
const ART_ROW: StringName = &"r31w_wasteland_art"  ## F2 WORLD > R31 WASTELAND ART (ON; OFF = greybox plates)
const TITLE_SCENE: String = "res://rooms/showcase/title.tscn"
const DEFAULT_SCENE: String = "res://rooms/wasteland/wasteland.tscn"
const PLACE_PATH: String = "res://rooms/wasteland/place41.json"  ## Run 41 B: the rebuilt place (the same scene, this layout)
const PLACE_SCENE: String = "res://rooms/wasteland/place41.tscn"
const PLACE44_SCENE: String = "res://rooms/wasteland/place44.tscn"  ## Run 44 D: the hard Wasteland (tools/r44d/wl_build44.py, docs/goal44/WL_ROOMS.md)
const HARD_ROW: StringName = &"r44d_hard_wasteland"  ## F2 WORLD > R44 HARD WASTELAND (OFF = Run 43's place41 exactly)
const REBUILT_ROW: StringName = &"r41b_wasteland_rebuilt"  ## F2 WORLD > R41 WASTELAND REBUILT (OFF = Run 31's four rooms exactly)
const TITLE_ROW: StringName = &"r31w_wasteland_title"  ## F2 WORLD > R31 WASTELAND ON TITLE (ON; OFF = the Run 30 title)

static var data_override: Dictionary = {}  ## tests: a layout instead of the file
static var scene_handler: Callable = Callable()  ## tests: catch the scene change instead of doing it
static var entry: Vector2 = Vector2.INF  ## Run 41 B: where the next load puts him (JUMP TO, the Rib Gate's hand-over): INF = the data's start
static var last_checkpoint: Vector2 = Vector2.INF  ## tests
static var killed: Dictionary[String, bool] = {}  ## "c<N>:<index>" -> true: one put down stays down while the place lasts
static var enemy_cache: Dictionary[String, PackedScene] = {}


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", TITLE_ROW, "R31 WASTELAND ON TITLE", "ON (Run 31 W): the title lists WASTELAND under TRIALS (when there is no CONTINUE): straight into the world after the Snow, rooms 1-3. Not on BEGIN. OFF: the Run 30 title", true)
	WastelandPass.register_f2()
	F2Tunables.add_toggle("WORLD", ASSETS_ROW, "R42 NEW ASSETS", "ON (Run 42 A): new pictures in the places he already walks. The Wasteland's walk band: a darker, drier ground with ash drifts, ruts and loose stones on its lip, cliff faces with seeps and joints, a thick-beamed gantry with real chains, trench shoring with a ragged top and corrugated bays (art/arenas/wasteland/r42/). OFF: Run 41's pictures", true)
	F2Tunables.add_toggle("WORLD", T1_ROW, "R43 CLIMB-OUT SNOW", "ON (Run 43 A, T1 redone with drawn art): with the Snow in the route the climb out of the Forest ends at the pass, not at Cairnspire's village: the bare trunks thin and become snow-laden firs (a drawn fir layer), the road takes drifts that grow to a full cover, snow lies in the roots and at the lamps' feet, the grade cools. OFF (Run 42): the warm dusk with the village as before", true)
	F2Tunables.add_toggle("WORLD", GRADE_ROW, "R42 ARRIVALS", "ON (Run 42 A): the screens that carry him between areas: the first Wasteland screen answers the Rib Gate (it starts in the Rib Gate's cold dusk and warms; the rib's fallen tip lies in the ash), and a rest + a view of the dark mast after the last trench (the approach to the Warden's Eye). OFF: Run 41's place exactly (the far edge is at the Railhead Rise)", true)
	F2Tunables.add_toggle("WORLD", REBUILT_ROW, "R41 WASTELAND REBUILT", "ON (Run 41 B): the Wasteland rebuilt as the Snow was: shaped ground, the updraft (hot vents that lift him while Jump is held, and from the second area that breathe), hook rings and dash lines over the pipeline, rest lamps. The title's WASTELAND and the pass go through it. OFF: Run 31's four rooms exactly", true)
	F2Tunables.add_toggle("WORLD", HARD_ROW, "R44 HARD WASTELAND", "ON (Run 44 D): the Wasteland made hard by design (place44): the Grenadier and the Kite each met alone first, the second crater breathes shorter with a soldier on its lip, the Long Swing on three rings, a new room (a gunner on a shelf over a breathing vent), the Bellows' hops at the edge of a dash and a double jump, the trench an exam (a lamp at its door; the Mule, a Trooper and the Kite; the way out breathes). OFF: Run 43's Wasteland exactly", true)
	F2Tunables.add_toggle("WORLD", ART_ROW, "R31 WASTELAND ART", "ON (Run 31 W): the Wasteland painted (the dusk sky with the Fortress on its mesa, the mid and near bands, the play art per screen). OFF: the same walkable place in greybox plates", true)


## The title's WASTELAND entry (under TRIALS, only when there's no CONTINUE): the row ON and the scene there.
static func title_on() -> bool:
	return F2Tunables.get_b(TITLE_ROW, true) and ResourceLoader.exists(DEFAULT_SCENE)


static func assets_on() -> bool:
	return F2Tunables.get_b(ASSETS_ROW, true)


static func t1_on() -> bool:
	return F2Tunables.get_b(T1_ROW, true)


static func arrivals_on() -> bool:
	return F2Tunables.get_b(GRADE_ROW, true)


static func art_on() -> bool:
	return F2Tunables.get_b(ART_ROW, true)


## Run 44 D: the hard place is picked by its row (the route and JUMP TO); OFF or not built = place41.
static func hard_on() -> bool:
	return F2Tunables.get_b(HARD_ROW, true) and ResourceLoader.exists(PLACE44_SCENE)  # ON since Run 44 (the lead 06:15; MIGRATIONS[6] r44d_hard_wasteland [false, true])


static func place_scene() -> String:
	return PLACE44_SCENE if hard_on() else PLACE_SCENE


static func rebuilt_on() -> bool:
	return F2Tunables.get_b(REBUILT_ROW, true) and ResourceLoader.exists(PLACE_PATH)


@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var land_spot: Marker2D = $LandSpot
@onready var chunks_host: Node2D = $Chunks

var rd: Dictionary = {}
var room_w: float = 640.0
var room_top: float = 0.0
var room_bottom: float = 360.0
var stream: AreaStream = null
var far_layers: Array[Node2D] = []
var far_factors: Array[float] = []
var left: bool = false
var ticks: int = 0
var beats: WastelandBeats = null
var sub: String = ""  ## Run 41 B: the sub-area under him ("w1".."w4"), from rd["subs"]
var gust: float = 0.0  ## the Snow bot reads it; the Wasteland has no gusts
var gust_warn: float = 0.0
var cp_pos: Vector2 = Vector2.INF
var cp_id: String = ""
var cps_taken: Array[String] = []
var _cp_list: Array[Dictionary] = []
const PLAIN_VIEW_BOTTOM: float = 360.0  ## Run 41 B: the view's lower edge on the plain; a pit lowers it to its floor + 52 (4 px a tick, so it never snaps)
var _exit_wait: int = 0
var grade_now: Color = Color.WHITE  ## Run 42 A: the rear bands' colour this frame (tests)
const ASSETS_ROW: StringName = &"r42a_new_assets"  ## F2 WORLD > R42 NEW ASSETS (ON since Run 42, the lead 12:25): the new pictures of the places he walks (the Wasteland's own near band: ground, faces, gantries, shoring; the exam yard's ice seal); OFF = Run 41's pictures
const T1_ROW: StringName = &"r42a_t1_climb"  ## F2 WORLD > R42 CLIMB-OUT SNOW (T1, OFF: the lead 12:25, at 1x the snow caps do not read and the warm village is lost): the climb out's top ends at the pass
const GRADE_ROW: StringName = &"r42a_arrivals"  ## F2 WORLD > R42 ARRIVALS: ON = the transition screens (the cool grade out of the Rib Gate, its rib tip, the approach to the trench); OFF = Run 41's place exactly
var exit_x: float = 640.0  ## where the far edge fires (Run 42 A: with ARRIVALS OFF the approach screens past rd["exit_off"] are not walked)


func _ready() -> void:
	add_to_group(&"wasteland_room")
	if data_path == DATA_PATH and rebuilt_on():
		data_path = PLACE_PATH
	rd = data_override if not data_override.is_empty() else _load_data()
	var list: Array[Dictionary] = []
	for c: Variant in (rd.get("chunks", []) as Array):
		list.append(c as Dictionary)
	room_w = float(list[list.size() - 1].get("x1", 640.0)) if not list.is_empty() else 640.0
	room_top = float(rd.get("top", 0.0))
	exit_x = room_w
	if rd.has("exit_off") and not arrivals_on():
		exit_x = float(rd["exit_off"])  # ARRIVALS OFF: Run 41's far edge (the Railhead Rise)
	room_bottom = float(rd.get("bottom", 360.0))
	register_f2()
	_build_air()
	if art_on():
		_build_layers()
		_build_rig()
		var ash: AshDrift = AshDrift.new()
		ash.name = "Ash"
		ash.cam = cam
		add_child(ash)
	_preload_enemies()
	stream = AreaStream.new()
	stream.name = "Stream"
	stream.chunks = list
	stream.host = chunks_host
	stream.focus = cam
	stream.ahead = 1
	stream.keep = 2
	add_child(stream)
	var walls: StaticBody2D = StaticBody2D.new()  # the place's two ends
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
	RingIndicator.attach(self)  # Run 45 W (F2 WORLD > R45 POWER TEACH): the hook rings' far / locked / in reach / aimed marks; one-line hook
	var land: Vector2 = land_spot.global_position
	if rd.has("start_x"):
		land = Vector2(float(rd["start_x"]), float(rd.get("start_y", rd.get("floor_y", 320.0))))
	if entry != Vector2.INF:
		land = entry
		entry = Vector2.INF
	hero.position = land
	hero.facing = 1
	hero.kill_y = room_bottom + 48.0
	hero.last_safe_pos = land
	GameState.door_arrival = &""
	cam.room_rect = Rect2(0.0, room_top, room_w, (PLAIN_VIEW_BOTTOM if rd.has("pits") else room_bottom) - room_top)  # Run 41: the plain keeps Run 31's framing (the walk line low on the screen, the painted bands aligned to it); pits open the view downward (_tick_view)
	cam.limit_left = 0
	cam.limit_top = int(room_top)
	cam.limit_right = int(room_w)
	cam.limit_bottom = int(room_bottom)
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
	killed.clear()
	cp_pos = land
	PlaceLights.build(self, cam, "wasteland", String(rd.get("id", "wasteland")))  # Run 42 L: the place's light (data/light_wasteland.json); one-line hook
	for cv: Variant in (rd.get("checkpoints", []) as Array):
		_cp_list.append(cv as Dictionary)
	Events.enemy_died.connect(_on_enemy_died)
	Events.hero_died.connect(_on_hero_died)
	_update_sub()
	if data_path == DATA_PATH:  # the join stub has no beats
		beats = WastelandBeats.new()
		beats.name = "Beats"
		beats.room = self
		add_child(beats)
	# R57S begin
	if R57Scope.lines() and String(rd.get("id", "")) == "place44":
		R57WastelandLines.attach(self, hero)  # Run 57 S (STORY > R57 WASTELAND LINES): the Wasteland's eight written lines said on place44 where each belongs
	# R57S end
	# R53 begin
	R53Overlay.apply(self, "wasteland", String(rd.get("id", "wasteland")))  # Run 53 lead: the one R53 loader (Snow-scope rows act here too: R53Scope)
	# R53 end
	# R63W begin: W4 (WORLD > R63 WASTELAND): three sealed gauntlets (data/wasteland/r63_gauntlets.json) and the foes added on his line
	R63Gauntlet.attach(self)
	# R63W end


func _exit_tree() -> void:
	if Events.enemy_died.is_connected(_on_enemy_died):
		Events.enemy_died.disconnect(_on_enemy_died)
	if Events.hero_died.is_connected(_on_hero_died):
		Events.hero_died.disconnect(_on_hero_died)


## Run 41 B: a death returns him to the last checkpoint (the hero's own death path), never out of the area.
func _on_hero_died(_pos: Vector2) -> void:
	if cp_pos != Vector2.INF and hero != null:
		hero.last_safe_pos = cp_pos


## True when the palette plates should draw (the art is off).
func needs_plates() -> bool:
	return not art_on()


func _sheltered() -> bool:
	return false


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


func _update_sub() -> void:
	var x: float = hero.global_position.x
	for sv: Variant in (rd.get("subs", []) as Array):
		var s: Dictionary = sv as Dictionary
		if x >= float(s.get("x0", 0.0)) and x < float(s.get("x1", 0.0)):
			sub = String(s.get("id", ""))
			return


## The view's lower edge: 360 on the plain (the bands were painted for it), the pit's floor + 52 within 90 px of a pit (so a fall shows its floor early), eased 4 px a tick.
func _tick_view() -> void:
	if not rd.has("pits"):
		return
	var x: float = hero.global_position.x
	var want: float = PLAIN_VIEW_BOTTOM
	for pv: Variant in (rd.get("pits", []) as Array):
		var pa: Array = pv as Array
		if x >= float(pa[0]) - 90.0 and x <= float(pa[1]) + 90.0:
			want = maxf(want, minf(float(pa[2]) + 52.0, room_bottom))
	var cur: float = cam.room_rect.end.y
	var nxt: float = move_toward(cur, want, 4.0)
	if nxt != cur:
		cam.room_rect = Rect2(0.0, room_top, room_w, nxt - room_top)


func _tick_checkpoints() -> void:
	var p: Vector2 = hero.global_position
	for c: Dictionary in _cp_list:
		var id: String = String(c.get("id", ""))
		if cps_taken.has(id):
			continue
		var at: Vector2 = Vector2(float(c.get("x", 0.0)), float(c.get("y", 0.0)))
		if p.x >= at.x and absf(p.y - at.y) <= 260.0:
			set_checkpoint(at, id)


func _load_data() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	return v as Dictionary if v is Dictionary else {}


func _on_enemy_died(e: Node2D, _pos: Vector2, _ichor: int) -> void:
	if e != null and e.has_meta(&"wl_key"):
		killed[String(e.get_meta(&"wl_key"))] = true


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


## The painted bands (wasteland.json "layers": [{id, path, scroll, x, y, flip}]): one Sprite2D per piece, grouped by scroll, placed every
## frame on whole pixels. Several pieces may share a scroll (a band longer than one picture: the next picture, or one flipped: flip_h only).
func _build_layers() -> void:
	var z_of: Dictionary = {"sky": -95, "far": -92, "mid": -85, "near": -75, "arr": -12, "front": 30}  # "arr" (Run 42 A): a world-locked piece behind the play picture (the rib's fallen tip: the ash covers its foot)
	var holders: Dictionary = {}
	for lv: Variant in (rd.get("layers", []) as Array):
		var ld: Dictionary = lv as Dictionary
		var path: String = String(ld.get("path", ""))
		if not ResourceLoader.exists(path):
			continue
		if bool(ld.get("arrive", false)) and not arrivals_on():
			continue  # Run 42 A: the ARRIVALS-only layers (the rib tip, the approach's mid and near pieces)
		var id: String = String(ld.get("id", ""))
		var f: float = float(ld.get("scroll", 1.0))
		var key: String = "%s|%s" % [id.get_slice("_", 0), str(f)]
		if not holders.has(key):
			var h: Node2D = _far_layer(f, int(z_of.get(id.get_slice("_", 0), -70)))
			h.name = "Band_" + id.get_slice("_", 0) + "_%d" % holders.size()
			holders[key] = h
		var sp: Sprite2D = Sprite2D.new()
		sp.name = id
		sp.texture = load(path) as Texture2D
		sp.centered = false
		sp.flip_h = bool(ld.get("flip", false))
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(float(ld.get("x", 0.0)), float(ld.get("y", 0.0)))
		(holders[key] as Node2D).add_child(sp)


func _far_layer(f: float, z: int) -> Node2D:
	var n: Node2D = Node2D.new()
	n.z_index = z
	add_child(n)
	far_layers.append(n)
	far_factors.append(f)
	return n


## The light: the low sun behind the Rib Gate (left), a warm rim on his left side; the pictures keep their own light (white ambient).
func _build_rig() -> void:
	var rig: LightRig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	rig.hero_rim = Color("d4b496")
	rig.rim_color = Color("d4b496")
	rig.hero_rim_strength = 1.0
	rig.key_dir = Vector2(-1.0, -0.35)
	add_child(rig)


func _preload_enemies() -> void:
	for c: Variant in (rd.get("enemy_scenes", []) as Array):
		var p: String = String(c)
		if ResourceLoader.exists(p) and not enemy_cache.has(p):
			enemy_cache[p] = load(p) as PackedScene


func _process(_d: float) -> void:
	var c: Vector2 = cam.get_screen_center_position()
	_grade(c.x)
	var l: float = c.x - 320.0
	var t: float = c.y - 180.0
	for i: int in far_layers.size():
		var f: float = far_factors[i]
		far_layers[i].position = Vector2(roundf(l * (1.0 - f)), roundf(t * (1.0 - f)))


func _physics_process(_d: float) -> void:
	ticks += 1
	if hero != null:
		_tick_view()
	if hero != null and not _cp_list.is_empty():
		_update_sub()
		_tick_checkpoints()
	elif hero != null and rd.has("subs"):
		_update_sub()
	if not left and hero != null and hero.global_position.x >= exit_x - float(rd.get("exit_pad_px", 24.0)):
		if beats != null and beats.done.has("wl_rail") and StoryLines.busy() and _exit_wait < 240:
			_exit_wait += 1  # let his last line finish (at most 4 s)
			return
		left = true
		if String(rd.get("next", "")) == "pass_end":  # Run 41 B: the rebuilt place's far edge: the route goes on (WastelandPass.done)
			if scene_handler.is_valid():
				scene_handler.call("pass_end")
			else:
				WastelandPass.done(get_tree())
			return
		leave(get_tree())


## The far edge (rooms 4-6 aren't built): back to the title.
static func leave(tree: SceneTree) -> void:
	if scene_handler.is_valid():
		scene_handler.call(TITLE_SCENE)
		return
	if tree != null and ResourceLoader.exists(TITLE_SCENE):
		tree.change_scene_to_file.call_deferred(TITLE_SCENE)


## Run 42 A (T2, the Rib Gate -> the first Wasteland screen): AreaGrade as the Forest does it (rooms/forest/forest.gd): the rear bands' colour by camera x from the place's "grade" [[x, r, g, b], ...],
## smoothstep between keys, a multiply on each rear strip (no alpha; the hero and the danger marks untouched; walking back undoes it). The first screen starts in the Rib Gate's cold dusk and warms into the
## Wasteland's own by x ~1500. Only with F2 WORLD > R42 ARRIVALS ON.
func _grade(x: float) -> void:
	var keys: Array = rd.get("grade", []) as Array
	if keys.is_empty() or not F2Tunables.get_b(GRADE_ROW, true):
		if grade_now != Color.WHITE:
			grade_now = Color.WHITE
			for i: int in far_layers.size():
				far_layers[i].modulate = Color.WHITE
			for ch: Node in chunks_host.get_children():
				var pl0: Node = ch.get_node_or_null("Play")
				if pl0 is Sprite2D:
					(pl0 as Sprite2D).modulate = Color.WHITE
		return
	var col: Color = Color.WHITE
	var a0: Array = keys[0] as Array
	if x <= float(a0[0]):
		col = Color(float(a0[1]), float(a0[2]), float(a0[3]))
	else:
		col = Color(float((keys[keys.size() - 1] as Array)[1]), float((keys[keys.size() - 1] as Array)[2]), float((keys[keys.size() - 1] as Array)[3]))
		for i: int in range(1, keys.size()):
			var a: Array = keys[i - 1] as Array
			var b: Array = keys[i] as Array
			if x < float(b[0]):
				var t: float = smoothstep(float(a[0]), float(b[0]), x)
				col = Color(float(a[1]), float(a[2]), float(a[3])).lerp(Color(float(b[1]), float(b[2]), float(b[3])), t)
				break
	grade_now = col
	for i: int in far_layers.size():
		if far_factors[i] < 1.0:
			far_layers[i].modulate = col
	for ch: Node in chunks_host.get_children():  # the play pictures take the same grade (the ground must stay darker than the band behind it); enemies, items and the hero are not tinted
		var pl: Node = ch.get_node_or_null("Play")
		if pl is Sprite2D:
			(pl as Sprite2D).modulate = col

