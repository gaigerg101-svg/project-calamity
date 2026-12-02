class_name ForestRoom
extends Node2D
## Run 28 W: the Ichor Forest, one connected place (docs/goal28/ITER_W.md). The room is the resident part: the hero, the camera, the air
## and the far layers (one continuous strip each, the Greatwood on them), the LandSpot where he lands; the screens are chunks
## (rooms/forest/chunks/s<N>.tscn, data rooms/forest/forest.json) streamed by AreaStream round the camera. The far edge leads to the
## "Cairnspire" card (ForestRoute.leave). While the art is not in, the chunks and the far layers are greybox plates.

const DATA_PATH: String = "res://rooms/forest/forest.json"
@export var data_path: String = DATA_PATH  ## the join proof (rooms/forest/join_village.tscn) points at its own layout
const AIR: Color = Color("12242f")  ## hollow_2: the air colour behind the far layers (greybox)
const FAR_GREATWOOD: Color = Color("0c1823")
const FAR_HAZE: Color = Color("193340")
const FAR_TRUNKS: Color = Color("193340")
const LEAVES_SCENE: String = "res://game/fx/scenes/falling_leaves.tscn"
const FOG_COLOR: Color = Color("507a76")  ## art/palette.json hollow 7 (the shafts' mist, one step down)
const FOG_ALPHAS: Vector3 = Vector3(0.12, 0.2, 0.28)  ## lower than the town's dusk fog: the Forest's floor is already the darkest band

static var data_override: Dictionary = {}  ## tests: a layout instead of the file
const ART_ROW: StringName = &"r28w_forest_art"  ## F2 WORLD > R28 FOREST ART (ON by the lead's call, 01:30; OFF = greybox plates)


static func register_f2() -> void:
	ForestLevel.register_f2()
	ForestLevel.register_r31_f2()
	DeepForest.register_f2()
	ShowcaseRoute.register_f2()  # Run 30 F: the props rows the chunks read (a direct launch of the Forest registers them in setup too)
	DarkGlow.register_f2()  # Run 36 L (rule L1): F2 WORLD > R36 DARK GLOW
	LookLayers.register_f2()  # Run 36 L (rule L5): F2 WORLD > R36 LAYERS
	LookAtmosphere.register_f2()  # Run 36 L (rule L7): F2 WORLD > R36 ATMOSPHERE
	F2Tunables.add_toggle("WORLD", ART_ROW, "R28 FOREST ART", "ON (Run 28 W): the Ichor Forest painted: 7 layers (the sky sliver and the dead god's skull, the Greatwood far, far/mid/near trunks, brush, the dark front trunks), the play art per screen with drawn shafts and vein-lit bark. OFF: the same walkable place in greybox plates (the lead, 01:30: ON by default; the greybox fails the walk's placeholder check)", true)


static func art_on() -> bool:
	return F2Tunables.get_b(ART_ROW, true)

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
var _bot_keys: Dictionary[StringName, bool] = {}
var vein_layers: Array[Sprite2D] = []  ## the emissive strips (the vein pulse)
var grade_now: Color = Color.WHITE  ## the rear layers' grade this frame (tests)
static var enemy_cache: Dictionary[String, PackedScene] = {}
static var killed: Dictionary[String, bool] = {}  ## "s<chunk>:<index>" -> true: an enemy put down stays down while the Forest lasts
const ENEMY_SCENES: Array[String] = ["res://game/enemies/forest/mawroot.tscn", "res://game/enemies/forest/logroller.tscn",
	"res://game/enemies/forest/rot_crow.tscn", "res://game/enemies/forest/hanging_husk.tscn", "res://game/enemies/forest/rootcaller.tscn",
	"res://game/enemies/mote_moth/mote_moth.tscn", "res://game/enemies/forest/sporemoth.tscn", "res://game/enemies/forest/root_thrall.tscn",
	"res://game/enemies/forest/burrow_maw.tscn",  # Run 31 F: the Deep Forest's kinds (re-skins of the Trials' Moth, Lancer, Miner)
	"res://game/enemies/forest/sap_lurker.tscn",  # Run 43 lead: Run 42's Lurker in s3 (the chunk spawner skipped it: never in the cache)
	"res://game/enemies/forest/gold_bloom.tscn"]  # Run 45 lead: the Gold Bloom (the parry teacher, s2) was skipped the same way (final gate r43_lead_forest_spawn)
const VEIN_PULSE_F: int = 360  ## the veins' two-step pulse (6 s: ichor.md)
var _warm_hall: bool = false  ## the showcase route (the Forest, then the climb out): the Hall's one-time pictures, one every WARM_HALL_F ticks
const WARM_HALL_F: int = 40  ## ~19 pictures of 30-90 ms: one per 40 ticks keeps each stage's p95 (the join alone at 8 ticks: p95 86 ms)
var level: ForestLevel = null  ## Run 30 F (F2 WORLD > R30 FOREST LEVEL): the Forest's beats (the main layout only, never a join's)
var _climb: Array[Vector2] = []
var _jump_hold: int = 0  ## the bot's ledge path up screen 3 (rooms/forest/forest.json "climb")


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	R35Move.new_road()  # Run 35 M (item 7): the Forest / the Deep starts a road: the Sapheart's approach plays once more
	rd = data_override if not data_override.is_empty() else _load_data()
	var list: Array[Dictionary] = []
	for c: Variant in (rd.get("chunks", []) as Array):
		list.append(c as Dictionary)
	room_w = float(list[list.size() - 1].get("x1", 640.0)) if not list.is_empty() else 640.0
	room_top = float(rd.get("top", 0.0))
	if data_path == DATA_PATH and data_override.is_empty() and ForestLevel.tree_on():
		room_top = maxf(room_top, -40.0)  # Run 31 F (the lead's look note): on the crossing the camera saw past the paintings' top (a black band)
	room_bottom = float(rd.get("bottom", 360.0))
	_mark("data", t0)
	register_f2()
	_build_air()
	if (rd.get("layers", []) as Array).is_empty() or not art_on():
		_build_far()  # greybox: the Greatwood's far silhouette and plain trunks
	else:
		_build_layers()
	_mark("layers", t0)
	var amb: ForestAmbience = null
	if art_on():
		_build_rig()
		amb = ForestAmbience.new()
		amb.name = "Ambience"
		amb.cam = cam
		amb.floor_y = float(rd.get("floor_y", 320.0))
		add_child(amb)
	if art_on() and GroundFog.enabled():  # Run 30 F (A's GG-drop fog, F2 WORLD > R30 GROUND FOG): low hollow-teal fog over the walk line
		var fog: GroundFog = GroundFog.new()
		fog.name = "GroundFog"
		fog.x_from = -40.0
		fog.x_to = room_w + 40.0
		fog.floor_y = float(rd.get("floor_y", 320.0))
		fog.fog_color = FOG_COLOR
		fog.alphas = FOG_ALPHAS
		if ForestLevel.tree_on() or data_path == DeepForest.DATA_PATH:  # Run 31 F (the B1 critic: hard fog stripes): A's dithered band edges
			fog.set(&"soft_edges", true)  # set by name: the property lands with A's branch (a no-op before it)
			fog.set(&"dither_amp", 0.06)
		add_child(fog)
		var x: float = 0.0  # A's falling leaves (GG's drop): one rectangle per screen, its own seed; the ambience's drawn leaves stop
		var k: int = 0
		while x < room_w:
			var lv: FallingLeaves = (load(LEAVES_SCENE) as PackedScene).instantiate() as FallingLeaves
			lv.name = "Leaves%d" % k
			lv.position = Vector2(x, room_top + 20.0 if room_top > -100.0 else -80.0)
			lv.size = Vector2(640.0, 380.0)
			lv.count = 14
			lv.seed_n = 3.0 + float(k) * 1.7
			add_child(lv)
			x += 640.0
			k += 1
		if amb != null:
			amb.no_leaves = true
	if art_on() and DarkGlow.on():  # Run 36 L (rule L1, F2 WORLD > R36 DARK GLOW): the Forest and the Deep dark, every glow they draw a light
		var dg: DarkGlow = DarkGlow.new()
		dg.name = "DarkGlow"
		dg.room = self
		add_child(dg)
	if art_on() and LookAtmosphere.on():  # Run 36 L (rule L7, F2 WORLD > R36 ATMOSPHERE): mist bands, spores that carry light, the front leaves' sway
		LookAtmosphere.build(self, cam, "deep" if data_path == DeepForest.DATA_PATH else "forest")
	PlaceLights.build(self, cam, "forest", "deep" if data_path == DeepForest.DATA_PATH else "forest")  # Run 42 L: the place's light (data/light_forest.json): the hero's rim from the veins and caps; one-line hook
	if ForestLevel.on() and data_path == DATA_PATH and data_override.is_empty():
		level = ForestLevel.new()
		level.name = "Level"
		level.room = self
		level.hero = hero
		level.cam = cam
		level.amb = amb
		add_child(level)
	if rd.has("snow"):  # the Forest-to-Snow join proof: snow that starts light and thickens with x
		var sn: WeatherSnow = WeatherSnow.new()
		sn.name = "Snow"
		sn.keys = rd["snow"] as Array
		sn.cam = cam
		add_child(sn)
	_preload_enemies()
	Perch.register_f2()  # Run 45 W (F2 WORLD > R45 PERCHES): the drawn branches the crows sit on and the hive hangs from (rooms/forest/perches.json); one-line hook
	Perch.build(self, "deep" if data_path == DeepForest.DATA_PATH else ("forest" if data_path == DATA_PATH else ""))  # a join room (join_hall...) has no perches
	ForestSetPiece.build(self, "forest" if data_path == DATA_PATH else "")  # Run 45 W (F2 WORLD > R45 PERCHES): one set piece per bare screen (rooms/forest/set_pieces.json); one-line hook
	if data_path == DeepForest.DATA_PATH and data_override.is_empty():  # Run 31 F: the Deep's encounters (gates that wither) and finds
		encounters = DeepEncounters.new()
		encounters.name = "Encounters"
		encounters.room = self
		add_child(encounters)
	stream = AreaStream.new()
	stream.name = "Stream"
	stream.chunks = list
	stream.host = chunks_host
	stream.focus = cam
	stream.ahead = int(rd.get("stream_ahead", 1))  # a join: the next area's chunk requested a screen earlier
	stream.keep = maxi(stream.keep, stream.ahead + 1)
	add_child(stream)
	var walls: StaticBody2D = StaticBody2D.new()  # the place's two ends: nothing walks out of the world
	walls.name = "Ends"
	walls.collision_layer = Actor.L_WORLD
	for x: float in [-16.0, room_w + 16.0]:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var r: RectangleShape2D = RectangleShape2D.new()
		r.size = Vector2(32.0, room_bottom - room_top + 400.0)
		cs.shape = r
		cs.position = Vector2(x, (room_top + room_bottom) * 0.5)
		walls.add_child(cs)
	add_child(walls)
	var land: Vector2 = land_spot.global_position
	if rd.has("start_x"):
		land = Vector2(float(rd["start_x"]), float(rd.get("floor_y", 320.0)))
	hero.position = land - Vector2(0.0, float(rd.get("land_drop_px", 0.0)))
	# R57S begin
	if R57Scope.no_fall() and data_path == DATA_PATH and data_override.is_empty():
		hero.position = Vector2(R57_WALK_IN_X, float(rd.get("floor_y", 320.0)))  # Run 57 S (STORY > R57 NO FALL): he walks in from the left end on the floor (no drop: no fall)
		_r57_rope_foot(float(rd.get("floor_y", 320.0)))  # the foot of the way down: the bridge's own post and rope at the left end (he came down it)
	# R57S end
	hero.facing = 1
	hero.kill_y = room_bottom + 48.0
	GameState.door_arrival = &""
	cam.room_rect = Rect2(0.0, room_top, room_w, room_bottom - room_top)
	cam.limit_left = 0
	cam.limit_top = int(room_top)
	cam.limit_right = int(room_w)
	cam.limit_bottom = int(room_bottom)
	cam.reset()
	_mark("pre_warm", t0)
	stream.warm(land.x)  # the first frame: inside the landing beat, never mid-run (the spike: the first render costs 110-150 ms)
	if encounters != null:
		encounters.place_now()  # Run 32 L: the first screens' standing enemies are there on the first frame (never made in view)
	_mark("chunks", t0)
	# R61O begin: NEXT 4 (a CONTINUE into the Forest showed no goal plate and no way-lights: their watcher started only on the road) and
	# N13's mana hint watcher (the same reason): both also start at the Forest's entry with STORY > R61 YARD ON (each starts once)
	if R61Scope.yard() and data_path == DATA_PATH and data_override.is_empty():
		if R60Scope.opening():
			R60Goal.watch(get_tree())
		(load("res://rooms/story/r61/r61_mana_hint.gd") as GDScript).call(&"watch", get_tree())
	# R61O end
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	RelicSet.apply_live_defaults(hero)
	if Chain.active:
		Chain.where = &"forest"
	killed.clear()
	_warm_hall = ShowcaseRoute.on() or String(rd.get("exit", "")) == "hall"
	_mark("end", t0)
	Events.enemy_died.connect(_on_enemy_died)
	# R52 begin
	if JoinInk.row_on("forest"):
		JoinInk.forget()  # the scenes and pictures the last join warmed are in this room now
		cam.force_update_scroll()  # Camera2D applies a moved position at its next physics tick: the first frame was drawn from the scene's default (320, 180)
		_process(0.0)  # J-04: the first rendered frame already has the parallax and the grade (Godot draws a new scene once before its first _process: one tick of a bright, ungraded room)
	# R52 end
	# R53 begin
	R53Overlay.apply(self, "deep" if data_path == DeepForest.DATA_PATH else "forest", "deep" if data_path == DeepForest.DATA_PATH else "forest")  # Run 53 lead: the one R53 loader (BEGIN rows only here: R53Scope)
	# R53 end


var setup_marks: Dictionary[String, float] = {}  ## the probe: ms since _ready began at each step


func _mark(step: String, t0: int) -> void:
	setup_marks[step] = float(Time.get_ticks_usec() - t0) / 1000.0


func _on_enemy_died(e: Node2D, _pos: Vector2, _ichor: int) -> void:
	if e != null and e.has_meta(&"forest_key"):
		killed[String(e.get_meta(&"forest_key"))] = true


func _load_data() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	return v as Dictionary if v is Dictionary else {}


func _exit_tree() -> void:
	for a: StringName in _bot_keys.keys():
		Input.action_release(a)
	_bot_keys.clear()


## The air: one flat colour behind everything (greybox; the art's sky sliver and skull are layer 0).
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


## The far layers, resident (one strip each across the whole place). Greybox: the Greatwood's far silhouette at 0.12 (it starts near the
## right edge and comes in as he walks), far trunks at 0.32. Whole pixels: each layer's offset is rounded every tick.
func _build_far() -> void:
	var gw: Node2D = _far_layer(0.12, -90)
	var cx: float = 300.0  # layer px: on screen at x = cx + 320 - 0.12 * cam_x (about 562 at the start, about 178 at a 3840 px end)
	var base: float = 262.0
	_far_poly(gw, PackedVector2Array([Vector2(cx - 14, base), Vector2(cx - 9, base - 60), Vector2(cx - 30, base - 96), Vector2(cx - 52, base - 104),
		Vector2(cx - 40, base - 122), Vector2(cx - 12, base - 134), Vector2(cx + 16, base - 130), Vector2(cx + 46, base - 116), Vector2(cx + 58, base - 98),
		Vector2(cx + 30, base - 94), Vector2(cx + 10, base - 58), Vector2(cx + 16, base)]), FAR_GREATWOOD)
	_far_poly(gw, PackedVector2Array([Vector2(-400, base - 6), Vector2(1400, base - 6), Vector2(1400, base + 140), Vector2(-400, base + 140)]), FAR_HAZE)
	var tr: Node2D = _far_layer(0.32, -80)
	var x: float = -300.0
	var k: int = 0
	while x < room_w * 0.32 + 700.0:
		var w: float = 6.0 + float((k * 7) % 5) * 2.0
		_far_poly(tr, PackedVector2Array([Vector2(x, 0), Vector2(x + w, 0), Vector2(x + w, 300), Vector2(x, 300)]), FAR_TRUNKS)
		x += 70.0 + float((k * 13) % 4) * 18.0
		k += 1


## The art's resident strips (rooms/forest/forest.json "layers", art/arenas/forest/l*.png): one Sprite2D per layer across the whole place,
## placed every frame by its scroll (whole pixels, x and y). Emissive strips (the veins) glow through self_modulate > 1 (the source only).
## Run 43 A (T1 redone): the climb out for the Snow route also draws the join's `layers_t43` (the fir layer: the trunks thin and become firs). Every other place: its `layers` only.
func _layer_list() -> Array:
	var l: Array = (rd.get("layers", []) as Array).duplicate()
	if snow_arrival():
		l.append_array(rd.get("layers_t43", []) as Array)
	return l


func _build_layers() -> void:
	var y0: float = float(rd.get("art_y0", -360.0))
	var z_of: Dictionary = {"p0": -92, "gwf": -88, "l0": -90, "l1": -85, "l2": -80, "l3": -75, "l4": -70, "l5": -60, "fg": 30, "fgj": 30}
	for lv: Variant in _layer_list():
		var ld: Dictionary = lv as Dictionary
		var path: String = String(ld.get("path", ""))
		if not ResourceLoader.exists(path):
			continue
		var graded: String = path.get_basename() + "_r30.png"  # Run 30 F (F2 WORLD > R30 FOREST CLEAN): the blacks lifted (tools/r30/f_grade.py)
		if F2Tunables.get_b(ShowcaseRoute.CLEAN_ROW, true) and F2Tunables.get_b(ShowcaseRoute.PROPS_ROW, true) and ResourceLoader.exists(graded):
			path = graded
		var id: String = String(ld.get("id", ""))
		if snow_arrival():  # Run 42 A (T1): the climb out's vista for the Snow route: the village taken out of the dusk valley (join42_vb.png); its lantern glow layer is out
			if id == "vb_emit":
				continue
			if id == "vb" and ResourceLoader.exists("res://art/arenas/forest/join42_vb.png"):
				path = "res://art/arenas/forest/join42_vb.png"
		path = LookLayers.fg_override(id, path)  # Run 36 L (F2 WORLD > R36 LAYERS): the front band (Run 30 left the strip empty)
		var holder: Node2D = _far_layer(float(ld.get("scroll", 1.0)), int(z_of.get(id.get_slice("_", 0), -70)) + (1 if bool(ld.get("emit", false)) else 0))
		holder.name = "Layer_" + id
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = load(path) as Texture2D
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(float(ld.get("x", 0.0)), y0)  # a strip that starts further along (the join's threshold)
		if bool(ld.get("emit", false)):
			sp.self_modulate = Color(1.5, 1.5, 1.5, 1.0)
			vein_layers.append(sp)
		holder.add_child(sp)


## The hero's light in the Forest (the judge: "a rim on the hero's lit side"): the room LightRig (as RoomLights makes one for a Trials
## room) with the ambient left on the pictures (its CanvasModulate stays white: the danger marks never dim), no back wall (the strips
## are), his 1 px rim in the shafts' pale teal on the side toward the canopy's light (up and to the left, the shafts' one angle).
func _build_rig() -> void:
	var rig: LightRig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	rig.hero_rim = Color("8ab8a8")
	rig.rim_color = Color("8ab8a8")
	rig.hero_rim_strength = 1.0
	rig.key_dir = Vector2(-0.22, -1.0)
	add_child(rig)


## F's enemy scenes the chunks name, loaded once here (inside the landing beat), so a chunk coming in never loads one on the main thread.
func _preload_enemies() -> void:
	for c: Variant in (rd.get("chunks", []) as Array):
		var path: String = String((c as Dictionary).get("path", ""))
		if not ResourceLoader.exists(path):
			continue
	for p: String in ENEMY_SCENES:
		if ResourceLoader.exists(p) and not enemy_cache.has(p):
			enemy_cache[p] = load(p) as PackedScene
	_warm_enemies.call_deferred()


## Each enemy kind instanced once far below the world during the landing (one a frame) and freed: its first instance and first draw
## (art bake, shaders) happen inside the landing beat, never at a chunk join (the probe: the Mawroot's first draw cost 506 ms at s0 -> s1).
func _warm_enemies() -> void:
	for p: String in enemy_cache:
		var ps: PackedScene = enemy_cache[p]
		if ps == null or not is_inside_tree():
			continue
		var n: Node2D = ps.instantiate() as Node2D
		if n == null:
			continue
		n.position = Vector2(land_spot.global_position.x, room_bottom + 4000.0)
		add_child(n)
		if n.is_in_group(&"enemies"):
			n.remove_from_group(&"enemies")
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(n):
			n.queue_free()


func _far_layer(f: float, z: int) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = "Far%d" % far_layers.size()
	n.z_index = z
	add_child(n)
	far_layers.append(n)
	far_factors.append(f)
	return n


func _far_poly(layer: Node2D, pts: PackedVector2Array, c: Color) -> void:
	var p: Polygon2D = Polygon2D.new()
	p.polygon = pts
	p.color = c
	layer.add_child(p)


func _process(_d: float) -> void:
	var c: Vector2 = cam.get_screen_center_position()
	var left: float = c.x - 320.0
	var top: float = c.y - 180.0
	for i: int in far_layers.size():
		var f: float = far_factors[i]
		far_layers[i].position = Vector2(roundf(left * (1.0 - f)), roundf(top * (1.0 - f)))
	_grade(c.x)
	var hi: bool = (ticks / (VEIN_PULSE_F / 2)) % 2 == 0  # two flat steps, never a smooth glow
	for v: Sprite2D in vein_layers:
		var k: float = 1.5 if hi else 1.25
		v.self_modulate = Color(k, k, k, 1.0)


## AreaGrade (joins.md): the rear layers' colour by camera x, from rooms/forest/*.json "grade" [[x, r, g, b], ...], smoothstep between
## keys (a multiply on each rear strip's modulate: no alpha, the hero and the danger marks untouched). No triggers: walking back undoes it.
## Run 42 A (T1, F2 WORLD > R42 ARRIVALS): the climb out (join_hall) with the Snow in the route ends at the pass, not at Cairnspire's village: its grade cools ("grade_snow"), its vista has no village, its road verge
## takes the first snow. False everywhere else and with either row OFF.
func snow_arrival() -> bool:
	return data_path == ShowcaseRoute.JOIN_SCENE.replace(".tscn", ".json") and WastelandRoom.t1_on() and SnowPass.on()


func _grade(x: float) -> void:
	var keys: Array = (rd.get("grade_snow", []) if snow_arrival() and rd.has("grade_snow") else rd.get("grade", [])) as Array
	if keys.is_empty():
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


## Run 35 M (lead, 10:20: on the Deep's canopy the camera held him at y ~ 40 under the HUD): a stretch of the room may lower the camera's top limit so
## the walk line sits in the middle third (rooms/forest/deep.json "top_zones": [{x0, x1, top}]). The limit eases 2 px a tick, the camera follows it.
const TOP_ZONE_STEP_PX: float = 2.0
var _top_now: float = NAN


func _top_zone_tick() -> void:
	var zones: Array = rd.get("top_zones", []) as Array
	if zones.is_empty() or hero == null or cam == null:
		return
	if is_nan(_top_now):
		_top_now = room_top
	var want: float = room_top
	for v: Variant in zones:
		var z: Dictionary = v as Dictionary
		var hx: float = hero.global_position.x
		if hx >= float(z.get("x0", 0.0)) and hx < float(z.get("x1", 0.0)):
			want = minf(want, float(z.get("top", room_top)))
	if is_equal_approx(_top_now, want):
		return
	_top_now = move_toward(_top_now, want, TOP_ZONE_STEP_PX)
	cam.room_rect = Rect2(0.0, _top_now, room_w, room_bottom - _top_now)
	cam.limit_top = int(_top_now)


func _physics_process(_d: float) -> void:
	ticks += 1
	_top_zone_tick()
	_warm_next()  # R52
	if _warm_hall and ticks % WARM_HALL_F == 0:
		_warm_hall = Chain.warm_finale_step()  # Run 29 W: the Hall's pictures built here (the Processional's p95 was 75-97 ms doing it in 3 s)
	if not left and hero != null and hero.global_position.x >= room_w - float(rd.get("exit_pad_px", 24.0)):
		left = true
		if String(rd.get("exit", "")) == "hall":
			ShowcaseRoute.join_done(get_tree())  # Run 29 W: the showcase route's climb out ends at the Hall's gate
		elif data_path == DATA_PATH and data_override.is_empty() and DeepForest.on():
			DeepForest.enter(get_tree())  # Run 31 F: the Forest's edge walks into the Deep Forest (its edge goes on to the Sapheart)
		else:
			ForestRoute.leave(get_tree())


## The walk's seam (tools/bots/walkthrough.gd calls it every tick while the Forest is the scene): run right; on screen 3 climb the ledges
## (forest.json "climb", in order: the next one above his feet), over the fallen giant, then on; jump when a wall stops him.
func bot_tick(_bot: Node = null) -> void:
	if hero == null or left:
		_bot_hold(&"move_right", false)
		_bot_hold(&"move_left", false)
		_bot_hold(&"jump", false)
		_bot_hold(&"attack_a", false)
		return
	if _climb.is_empty():
		for v: Variant in (rd.get("climb", []) as Array):
			var a: Array = v as Array
			_climb.append(Vector2(float(a[0]), float(a[1])))
		if ForestLevel.on() and not _climb.is_empty() and data_path != DeepForest.DATA_PATH:  # Run 30 F: the drawn climbing tree's shelves (s3 / j0 r30_platforms), bottom first
			var x0: float = 0.0 if _climb[0].x < 1000.0 else 1920.0
			_climb.clear()
			for c: Vector2 in (ForestLevel.CLIMB_TREE_R31 if ForestLevel.tree_on() else ForestLevel.CLIMB_TREE):
				_climb.append(Vector2(x0 + c.x, c.y))
	if _jump_hold > 0:
		_jump_hold -= 1
		if _jump_hold == 0:
			_bot_hold(&"jump", false)
	var p: Vector2 = hero.global_position
	_bot_hold(&"attack_a", _bot_lurker_ahead(p) and ticks % 12 < 6)  # Run 43 lead: the Sap Lurker at the climb's foot erupts under him; a person kills it (the walk stood in its pool, stuck)
	if data_path == DeepForest.DATA_PATH:  # Run 31 F: the Deep's log and canopy gaps
		if _deep_bot == null:
			_deep_bot = DeepBot.new()
			_deep_bot.room = self
		if _deep_bot.step(p):
			return
	var cx: Array = rd.get("climb_x", [0, 0]) as Array
	var target_x: float = 1.0e9
	if not _climb.is_empty() and p.x > float(cx[0]) and p.x < float(cx[1]):
		if hero.is_on_floor() or not ForestLevel.on() or _climb_x > 1.0e8:  # Run 30: the next shelf is picked only while he stands (mid-jump his
			_climb_x = 1.0e9                                           # feet pass the shelf he is landing on: it steered him off it)
			for c: Vector2 in _climb:
				if c.y < p.y - 4.0:
					_climb_x = c.x
					break
		target_x = _climb_x
	if target_x < 1.0e8:
		var dx: float = target_x - p.x
		_bot_hold(&"move_right", dx > 6.0 and ticks > 40)
		_bot_hold(&"move_left", dx < -6.0)
		if absf(dx) < float(rd.get("climb_jump_px", 92.0 if ForestLevel.on() else 24.0)) and hero.is_on_floor() and _jump_hold == 0:  # Run 31 F: the Deep's narrow root ledges: 40  # a running jump from shelf to shelf (Run 30: the drawn tree's shelves alternate sides, so jump from further out)
			_bot_hold(&"jump", true)
			_jump_hold = 16
		return
	_bot_hold(&"move_left", false)
	_bot_hold(&"move_right", ticks > 40)
	if level != null and _bot_pit(p):  # Run 30 F: the dash pit (a running jump at its lip, the dash at the jump's top)
		return
	if hero.is_on_floor() and hero.is_on_wall() and _jump_hold == 0:
		_bot_hold(&"jump", true)
		_jump_hold = 16


var encounters: DeepEncounters = null  ## Run 31 F: the Deep only
var _deep_bot: DeepBot = null  ## Run 31 F: the Deep Forest's part of the walk bot
var _climb_x: float = 1.0e9  ## the bot's current shelf (x), kept through a jump
var _pit_f: int = -1  ## ticks since the bot's jump at the pit's lip (-1 = not jumping it)


func _bot_pit(p: Vector2) -> bool:
	if _pit_f < 0 and hero.is_on_floor() and p.x > ForestLevel.PIT_X0 - 34.0 and p.x < ForestLevel.PIT_X0 - 4.0:
		_pit_f = 0
		_bot_hold(&"jump", true)
	if _pit_f < 0:
		return false
	_pit_f += 1
	if _pit_f == 14:
		_bot_hold(&"jump", false)
	if _pit_f == 10:
		_bot_hold(&"dash", true)
	elif _pit_f == 13:
		_bot_hold(&"dash", false)
	if _pit_f > 16 and hero.is_on_floor():
		_pit_f = -1
	return true


## Run 43 lead (the walk bot only): a living Sap Lurker within 56 px ahead of him (or under him) on his own floor.
func _bot_lurker_ahead(p: Vector2) -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: SapLurker = n as SapLurker
		if e != null and not e.dead and e.global_position.x - p.x > -16.0 and e.global_position.x - p.x < 56.0 and absf(e.global_position.y - p.y) < 48.0:
			return true
	return false


func _bot_hold(a: StringName, on: bool) -> void:
	if on and not _bot_keys.has(a):
		Input.action_press(a)
		_bot_keys[a] = true
	elif not on and _bot_keys.has(a):
		Input.action_release(a)
		_bot_keys.erase(a)


# R52 begin
var _warmed_next: bool = false


## Run 52 W (J-01..J-03, J-05; F2 WORLD > R52 FOREST ROOMS): the room this one leads to is asked of the loader on a thread while he is still 1600 px from the edge (the join's ink then finds it decoded).
func _warm_next() -> void:
	if _warmed_next or ticks % 30 != 0 or hero == null or not JoinInk.row_on(JoinInk.area_of(self)) or hero.global_position.x < room_w - 1600.0:
		return
	_warmed_next = true
	if String(rd.get("exit", "")) == "hall":
		JoinInk.warm(SnowPass.FIRST if SnowPass.on() else ForestRoute.CARD_SCENE)
	elif data_path == DATA_PATH and data_override.is_empty() and DeepForest.on():
		JoinInk.warm(DeepForest.SCENE)
	else:
		JoinInk.warm(ForestRoute.BOSS_SCENE if ForestRoute.boss_on() else ForestRoute.CARD_SCENE)
# R52 end
# R57S begin


const R57_WALK_IN_X: float = 136.0  ## Run 57 S (STORY > R57 NO FALL): his start on the Forest's floor at the rope's foot, near its left end (OFF: the drop onto LandSpot)
const R57_POST_ART: String = "res://art/arenas/road/r57_rail_post.png"  ## the bridge's far anchor post (the road's trail uses the same)
const R57_ROPE_X: float = 112.0  ## the rope he came down hangs here (in the first light shaft: at x 20 the dark grade made it black), from over the frame's top to the post


## Run 57 S: the trail's foot at the Forest's left end (row ON only): the post on the floor and the rope down the gorge wall to it, the same
## kept pieces as the road's trail (no new drawing), behind him.
func _r57_rope_foot(fy: float) -> void:
	if not ResourceLoader.exists(R57_POST_ART):
		return
	var tex: Texture2D = load(R57_POST_ART) as Texture2D
	var post: Sprite2D = Sprite2D.new()
	post.name = "R57RopePost"
	post.texture = tex
	post.centered = false
	post.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	post.position = Vector2(R57_ROPE_X - float(tex.get_width()) * 0.5, fy - float(tex.get_height())).round()
	post.z_index = -9
	add_child(post)
	var rope: R57Rope = R57Rope.new()
	rope.name = "R57Rope"
	rope.z_index = -9
	rope.knots = 14
	rope.points = [Vector2(R57_ROPE_X, room_top - 8.0), Vector2(R57_ROPE_X, fy - float(tex.get_height()) + 4.0)]
	add_child(rope)
# R57S end
