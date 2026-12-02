extends Node2D
## The Pitch-black room (Night 02 B1b): one screen wide (40 x 23 tiles), the movement lab's tiles, a CanvasModulate that is almost
## black. The only light: the hero's own faint banded radius, three lanterns (pixelfx candle flames with a stepped flicker), a few
## veins of Ichor in the walls (emissive gold cracks with a banded light that breathes) and whatever gold or violet effect is
## on screen (the effect-light watcher of LightRoom lights what is near: a parry, a bolt, a spark). The characters' rim comes from
## the nearest lantern or vein, and fades with distance. Doors: left = the rain room, right = the movement lab, a third one is
## Desire's arena (shut until that scene exists). F2 > LIGHT tunes every number (HERO LIGHT, LANTERN, VEIN rows).
## Run 13 lane D (GG: "the glow room looks weird and poor. No torches"; critic b1): no candles and no lamp on him. The light falls cold through two
## cracks in the ceiling (SkyShaft: a dithered column and a soft pool on the floor), the Ichor veins glow amber with a soft falloff, and he is shaped by
## a key only he receives (LightRig HERO KEY) plus a cool outline, so he reads first in the dark without lighting the room. F2 LIGHT > OLD GLOW ROOM.
const SHAFTS: Array[Vector3] = [Vector3(200, 16, 304), Vector3(462, 16, 304)]  ## x, y of the crack, px down to the floor

const ROWS: PackedStringArray = [
	"########################################",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##....................................##",
	"##.................-----..............##",
	"##....................................##",
	"##....................................##",
	"##..........------..........------....##",
	"##....................................##",
	"##....................................##",
	"##.....................###............##",
	"##.....................###............##",
	"##..1.P.4...L.........L..D...L....2.3.##",
	"########################################",
	"########################################",
]
const RAIN_SCENE: String = "res://rooms/light/rain_room.tscn"
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const DESIRE_SCENE: String = "res://rooms/boss/desire_arena.tscn"
## Veins: where each starts (room px), its seed, its length and its direction
const VEINS: Array[Dictionary] = [
	{"at": Vector2(150, 150), "seed": 3, "len": 46, "dir": Vector2i(0, 1)},
	{"at": Vector2(318, 40), "seed": 8, "len": 60, "dir": Vector2i(1, 1)},
	{"at": Vector2(500, 110), "seed": 5, "len": 52, "dir": Vector2i(0, 1)},
	{"at": Vector2(40, 120), "seed": 11, "len": 40, "dir": Vector2i(1, 0)},
]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var light: LightRoom
var dummy: StrawDummy
var hero_glow: BandedLight
var lanterns: Array[Lantern] = []
var shafts: Array[SkyShaft] = []
var veins: Array[IchorVein] = []
var doors: Dictionary[StringName, RoomDoor] = {}
var rect: Rect2 = Rect2()
var menu: PlaytestMenu
var void_layer: CanvasLayer
var _frame: int = 0


func _ready() -> void:
	LightRoom.register_dark_f2()
	_void()
	_back_wall()
	var built: Dictionary = RoomKit.build(self, ROWS, hero)
	rect = built["rect"]
	hero.position = built["start"]
	var marks: Dictionary = built["marks"]
	_doors(marks)
	_dummy(marks)
	_light()
	_shafts()  # Run 22 (R22-L12): OLD GLOW ROOM retired: the shafts always
	var rig: LightRig = get_node_or_null(^"Lighting") as LightRig
	if rig != null:
		rig.hero_key_energy = 0.4
		rig.hero_outline = 0.35
		rig.hero_outline_color = Color("4a4e5c")
		light.rim_color = Color("b5c8ff")  # lead (b2): the light here is cold now: a warm rim made gold-dyed gear read as a parry signal
		light.key_color = Color("c8d4ff")
	_veins()
	_environment()
	cam.room_rect = rect
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)
	hero.kill_y = rect.end.y + 32.0
	if GameState.door_arrival != &"" and doors.has(GameState.door_arrival):
		hero.position = doors[GameState.door_arrival].position
	GameState.door_arrival = &""
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	Events.hero_jumped.connect(func(pos: Vector2, _kind: StringName) -> void:
		FxSpawner.spawn_in(get_tree(), &"dust_jump", pos, hero.facing))
	Events.hero_landed.connect(func(pos: Vector2, fall_speed: float) -> void:
		if fall_speed > 120.0:
			FxSpawner.spawn_in(get_tree(), &"dust_land", pos, hero.facing))
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if Bridge.playing and Bridge.tape.has("spawn"):  # a tape key: spawn [x, y]
		var sp: Array = Bridge.tape["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(Bridge.tape.get("facing", 1))
		cam.reset()


## The back of the room: flat near-black (palette ink), behind everything.
func _void() -> void:
	void_layer = CanvasLayer.new()
	void_layer.name = "Void"
	void_layer.layer = -100
	add_child(void_layer)
	var r: ColorRect = ColorRect.new()
	r.color = Color("0b0912")
	r.size = Vector2(640, 360)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	void_layer.add_child(r)


## The wall behind the room: dark bricks in the world layer, so the lanterns, the veins and the hero's light have something to light
## (the near-black void behind it is a canvas layer of its own that no light reaches).
func _back_wall() -> void:
	var s: Sprite2D = Sprite2D.new()
	s.name = "BackWall"
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = ImageTexture.create_from_image(RoomKit.brick_wall(640, 368))
	s.z_index = -20  # Run 14 C: behind everything worn behind him (the aura at -3, wings at -2 were hidden by the wall)
	add_child(s)
	move_child(s, 0)


func _doors(marks: Dictionary) -> void:
	var specs: Dictionary = {
		"1": {"id": &"rain", "scene": RAIN_SCENE, "to": &"pitch", "mood": Color("4666e0"), "title": "rain room"},
		"2": {"id": &"lab", "scene": LAB_SCENE, "to": &"pitch", "mood": Color("8f80f0"), "title": "movement lab"},
		"3": {"id": &"desire", "scene": DESIRE_SCENE, "to": &"pitch", "mood": Color("ffc94a"), "title": "Desire's arena"},
		"4": {"id": &"mood", "scene": "res://rooms/light/mood_room.tscn", "to": &"pitch", "mood": Color("e8823a"), "title": "mood room"},
	}
	for k: String in specs.keys():
		if not marks.has(k):
			continue
		var s: Dictionary = specs[k]
		var d: RoomDoor = RoomDoor.new()
		d.name = "Door_%s" % String(s["id"])
		d.door_id = s["id"]
		d.target_scene = String(s["scene"])
		d.target_door = s["to"]
		d.mood = s["mood"]
		d.title = String(s["title"])
		d.position = (marks[k] as Array)[0]
		add_child(d)
		doors[d.door_id] = d


func _dummy(marks: Dictionary) -> void:
	if not marks.has("D"):
		return
	dummy = StrawDummy.new()
	dummy.name = "Dummy"
	dummy.position = (marks["D"] as Array)[0]
	dummy.add_to_group(LightRoom.LIT_GROUP)
	add_child(dummy)


func _light() -> void:
	light = LightRoom.new()
	light.name = "Light"
	light.ambient = Color(0.1, 0.1, 0.145)  # almost black; the F2 DARKNESS row sets it live
	light.key_color = Color("ffb860")
	light.rim_color = Color("ffc890")       # umbra_4: the lanterns' warm rim
	light.key_dir = Vector2(-0.6, -0.4)
	light.has_sun = false
	light.unshaded_fx = true  # gold and violet effects are light in a dark room: the darkness does not dim them
	add_child(light)
	hero.add_to_group(LightRoom.LIT_GROUP)


func _lanterns(marks: Dictionary) -> void:
	for at: Variant in (marks.get("L", []) as Array):
		var l: Lantern = Lantern.new()
		l.name = "Lantern%d" % lanterns.size()
		l.position = at as Vector2
		add_child(l)
		move_child(l, hero.get_index())
		lanterns.append(l)


func _veins() -> void:
	for v: Dictionary in VEINS:
		var iv: IchorVein = IchorVein.new()
		iv.name = "Vein%d" % veins.size()
		iv.position = v["at"]
		iv.seed_value = int(v["seed"])
		iv.length = int(v["len"])
		iv.direction = v["dir"]
		add_child(iv)
		move_child(iv, get_node(^"BackWall").get_index() + 1)  # on the wall: in front of the bricks, behind the tiles and the hero
		veins.append(iv)


## Run 13: the cold light from the ceiling cracks (no torches).
func _shafts() -> void:
	for v: Vector3 in SHAFTS:
		var s: SkyShaft = SkyShaft.new()
		s.name = "Shaft%d" % shafts.size()
		s.position = Vector2(v.x, v.y)
		s.drop = int(v.z) - int(v.y)
		s.lean = 14 if shafts.size() == 0 else -10
		add_child(s)
		move_child(s, get_node(^"BackWall").get_index() + 1)
		shafts.append(s)


## The hero's own faint light: a banded radius that follows him (child of the hero, so it moves with him on whole pixels).
func _hero_light() -> void:
	hero_glow = BandedLight.make(int(F2Tunables.get_f(&"light_hero_radius", 56.0)), 3, Color("ffd9a0"), F2Tunables.get_f(&"light_hero_power", 0.55))
	hero_glow.name = "HeroLight"
	hero_glow.position = Vector2(0.0, -24.0)
	hero.add_child(hero_glow)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if Bridge.playing:
		RoomKit.tape_fx(self, Bridge.tape, _frame, hero)
	var r: int = int(F2Tunables.get_f(&"light_hero_radius", 56.0))
	if hero_glow != null and r != hero_glow.radius_px:
		hero_glow.rebuild(r, 3)
	if hero_glow != null:
		hero_glow.base_energy = F2Tunables.get_f(&"light_hero_power", 0.55)
		hero_glow.energy = hero_glow.base_energy
	# DARKNESS is the room's own colour; LightRoom still multiplies it by the AMBIENT row of the LIGHT tab
	var d: float = F2Tunables.get_f(&"light_dark_ambient", 0.1)
	light.ambient = Color(d, d, d * 1.45)
	# the rim comes from the nearest lantern or vein and fades with the distance (full inside 70 px, none past 230 px)
	var best: Vector2 = Vector2.ZERO
	var best_d: float = INF
	var from: Vector2 = hero.global_position + Vector2(0.0, -24.0)
	var sources: Array[Node] = get_tree().get_nodes_in_group(&"lanterns")
	sources.append_array(get_tree().get_nodes_in_group(&"ichor_veins"))
	for s2: SkyShaft in shafts:  # the shaft lights him from where it falls, at his height
		sources.append(s2)
	for n: Node in sources:
		var at: Vector2 = (n as Node2D).global_position + Vector2(0.0, -30.0)
		if n is SkyShaft:
			at = Vector2((n as Node2D).global_position.x, from.y - 40.0)
		var dist: float = from.distance_to(at)
		if dist < best_d:
			best_d = dist
			best = at
	if best_d < INF:
		var dir: Vector2 = best - from
		if dir.length() > 1.0:
			light.key_dir = dir.normalized()
		light.rim_scale = clampf(1.0 - (best_d - 70.0) / 160.0, 0.0, 1.0)
	if shafts.size() > 0:
		light.rim_scale = maxf(light.rim_scale, 0.45)  # Run 13: some rim wherever he stands: he never goes to a black cut-out


func _environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.9
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
