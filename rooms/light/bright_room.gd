extends Node2D
## The Bright room (Night 02 B1a): one screen wide (40 x 23 tiles), the movement lab's tiles, a sunset sky made of palette
## bands, pixelfx god rays, a warm banded key light, and a warm rim on the hero and on a dummy. Doors: left = the movement
## lab, right = the Forest boss's arena (Run 28 B: the Golem is gone). F2 > LIGHT tunes every number. Esc / F2 opens the playtest menu like the lab.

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
	"##..1.P....................D.......2..##",
	"########################################",
	"########################################",
]
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const ARENA_SCENE: String = "res://rooms/boss/forest_boss.tscn"  ## Run 28 B: the Golem is gone (GG 16 Nov); the Forest boss
const SUN_POS: Vector2 = Vector2(150.0, 120.0)  ## the banded key light (a wide warm pool; the sun disc itself is in the sky image)

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var light: LightRoom
var sky: SunsetSky
var dummy: StrawDummy
var rays: AnimatedSprite2D
var doors: Dictionary[StringName, RoomDoor] = {}
var rect: Rect2 = Rect2()
var menu: PlaytestMenu
var _frame: int = 0


func _ready() -> void:
	sky = SunsetSky.new()
	sky.ground_haze = true
	sky.name = "Sky"
	add_child(sky)
	move_child(sky, 0)
	var built: Dictionary = RoomKit.build(self, ROWS, hero)
	rect = built["rect"]
	hero.position = built["start"]
	_doors(built["marks"] as Dictionary)
	_dummy(built["marks"] as Dictionary)
	_light()
	_rays()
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
	if Bridge.playing and Bridge.tape.has("spawn"):
		var sp: Array = Bridge.tape["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(Bridge.tape.get("facing", 1))
		cam.reset()


func _doors(marks: Dictionary) -> void:
	var specs: Dictionary = {
		"1": {"id": &"lab", "scene": LAB_SCENE, "to": &"bright", "mood": Color("8f80f0"), "title": "movement lab"},
		"2": {"id": &"arena", "scene": ARENA_SCENE, "to": &"bright", "mood": Color("e08a14"), "title": "forest boss"},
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
	light.ambient = Color(0.62, 0.56, 0.74)
	light.key_color = Color("ffb870")
	light.rim_color = Color("ffc890")
	light.key_dir = Vector2(-0.5, -0.85)
	light.sun_pos = SUN_POS
	light.sun_color = Color("ff9a52")
	add_child(light)
	hero.add_to_group(LightRoom.LIT_GROUP)  # lane A adds the hero to this group itself; harmless twice


## pixelfx weather/god-rays (world_god_rays in data/fx_catalog_world.json) behind the characters, added over the scene.
func _rays() -> void:
	if not FxSpawner.has_fx(&"world_god_rays"):
		return
	var pv: Array = FxSpawner.fx_entry(&"world_god_rays").get("pivot", [160, 170])
	var origin: Vector2 = Vector2(float(pv[0]), float(pv[1]))  # the sheet's top-left lands on the room's (0, 0)
	rays = FxSpawner.spawn_in(get_tree(), &"world_god_rays", origin, 1, 0.0)
	if rays == null:
		return
	rays.reparent(self, false)
	move_child(rays, hero.get_index())
	rays.global_position = origin
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rays.material = add
	# Run 14 C (GG: the glow room "looks weird and poor"): the rays were thick blood-red bars across the sky. Now a faint pale-gold wash: light, not paint.
	rays.modulate = Color(0.42, 0.34, 0.2)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if Bridge.playing:
		RoomKit.tape_fx(self, Bridge.tape, _frame, hero)
	if rays != null:
		rays.visible = true


func _environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.8
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
