extends Node2D
## The Rain and gloom room (Night 02 B1b): one screen wide (40 x 23 tiles), the movement lab's tiles, a night storm sky made of palette
## bands, a darker and cooler CanvasModulate, pixelfx rain (two layers, three leans and the mirror for the other wind), drops that
## splash where they really land, puddles with rings and a wet-floor mirror, leaves blown by the wind and lightning that lights the
## whole room for 2 frames (and the characters' rim). Doors: left = the movement lab, right = the pitch-black room.
## F2 > WEATHER tunes the rain, wind, puddles and lightning; F2 > LIGHT the light. Esc / F2 opens the playtest menu like the lab.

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
	"##..1.P.......L............D.......2..##",
	"########################################",
	"########################################",
]
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const PITCH_SCENE: String = "res://rooms/light/pitch_room.tscn"
const PUDDLES: Array[Vector2] = [Vector2(104, 184), Vector2(250, 352), Vector2(412, 492)]  ## world x ranges on the floor

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var light: LightRoom
var sky: StormSky
var weather: RainWeather
var wet: WetFloor
var ripples: PuddleRipples
var dummy: StrawDummy
var lantern: Lantern
var doors: Dictionary[StringName, RoomDoor] = {}
var rect: Rect2 = Rect2()
var menu: PlaytestMenu
var floor_y: float = 336.0
var _strike_at: int = -1  ## tape: the physics frame of a forced lightning strike
var _frame: int = 0


func _ready() -> void:
	sky = StormSky.new()
	sky.name = "Sky"
	add_child(sky)
	move_child(sky, 0)
	var built: Dictionary = RoomKit.build(self, ROWS, hero)
	rect = built["rect"]
	hero.position = built["start"]
	var marks: Dictionary = built["marks"]
	if marks.has("1"):
		var m1: Vector2 = (marks["1"] as Array)[0]
		floor_y = m1.y
	_doors(marks)
	_dummy(marks)
	_light()
	_ripples()
	_lantern(marks)
	_weather()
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
			FxSpawner.spawn_in(get_tree(), &"dust_land", pos, hero.facing)
		if absf(pos.y - floor_y) < 3.0:  # landing in a puddle rings it
			for i: int in PUDDLES.size():
				if pos.x > PUDDLES[i].x and pos.x < PUDDLES[i].y:
					ripples.spawn_ring(i, pos.x))
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if Bridge.playing:
		apply_tape(Bridge.tape)


## Tape keys for proofs and tests: spawn [x, y] (the hero), wind (a fixed wind -1..1), strike_at (a physics frame: a lightning strike),
## no_lightning (true: the random strikes are off).
func apply_tape(t: Dictionary) -> void:
	if t.has("spawn"):
		var sp: Array = t["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(t.get("facing", 1))
		cam.reset()
	if t.has("wind"):
		F2Tunables.set_value(&"weather_wind_auto", false)
		F2Tunables.set_value(&"weather_wind", float(t["wind"]))
	if t.has("strike_at"):
		_strike_at = int(t["strike_at"])
	if bool(t.get("no_lightning", false)):
		F2Tunables.set_value(&"weather_lightning", false)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if Bridge.playing:
		RoomKit.tape_fx(self, Bridge.tape, _frame, hero)
	if _strike_at >= 0 and _frame == _strike_at:
		weather.strike(320.0)


func _doors(marks: Dictionary) -> void:
	var specs: Dictionary = {
		"1": {"id": &"lab", "scene": LAB_SCENE, "to": &"rain", "mood": Color("8f80f0"), "title": "movement lab"},
		"2": {"id": &"pitch", "scene": PITCH_SCENE, "to": &"rain", "mood": Color("2e2742"), "title": "pitch-black room"},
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
	light.ambient = Color(0.42, 0.46, 0.62)  # darker and cooler than the Bright room
	light.key_color = Color("9ab8ff")
	light.rim_color = Color("d0c8ff")          # arcanum_4: a cold moon rim
	light.key_dir = Vector2(-0.4, -0.9)
	light.has_sun = false
	add_child(light)
	hero.add_to_group(LightRoom.LIT_GROUP)


func _ripples() -> void:
	ripples = PuddleRipples.new()
	ripples.name = "Puddles"
	ripples.floor_y = floor_y
	ripples.puddles = PUDDLES.duplicate()
	add_child(ripples)
	move_child(ripples, hero.get_index())  # the water is behind the hero's feet


func _lantern(marks: Dictionary) -> void:
	if not marks.has("L"):
		return
	# Run 13 (GG: no torches; critic b3: a candle still in the shot): a break in the clouds instead (Run 22 R22-L12: the lantern side retired)
	var at: Vector2 = (marks["L"] as Array)[0]
	var s: SkyShaft = SkyShaft.new()
	s.name = "Moonbreak"
	s.position = Vector2(at.x, rect.position.y + 16.0)
	s.drop = int(at.y - rect.position.y - 16.0)
	s.lean = -18
	s.add_to_group(&"wet_lamps")
	add_child(s)
	move_child(s, hero.get_index())


func _weather() -> void:
	weather = RainWeather.new()
	weather.name = "Weather"
	weather.light = light
	weather.sky = sky
	weather.rect = rect
	add_child(weather)
	wet = WetFloor.new()
	wet.name = "WetFloor"
	wet.floor_world_y = floor_y
	wet.puddles = PUDDLES.duplicate()
	add_child(wet)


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
