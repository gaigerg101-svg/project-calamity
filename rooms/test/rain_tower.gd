extends Node2D
## Run 13 lane C (last wave): THE RAIN TOWER, a tall placeholder room off the lab for GG's "the camera starting high and tilting down as the rain comes down".
## Three screens high, the rain room's sky, light and rain; planks up its height so the climb back up reads. Door at the bottom left back to the lab.
## On the first visit the camera opens at the top of the tower and tilts down to him in whole pixels, eased (beat room_entry_rain; F2 BEATS row).
## Tape keys: spawn [x, y].

const W: int = 40
const H: int = 66
const FLOOR_ROW: int = 62
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera

var light: LightRoom
var sky: StormSky
var weather: RainWeather
var door: RoomDoor
var rect: Rect2 = Rect2()


static func rows() -> PackedStringArray:
	var g: Array = []
	for y: int in H:
		var row: Array = []
		for x: int in W:
			row.append("#" if x < 2 or x >= W - 2 or y >= FLOOR_ROW else ".")
		g.append(row)
	# planks up the tower, left and right in turn, and a stone shelf near the top
	for i: int in 8:
		var y: int = FLOOR_ROW - 6 - i * 6
		var x0: int = 6 if i % 2 == 0 else 22
		for x: int in range(x0, x0 + 10):
			(g[y] as Array)[x] = "-"
	for x: int in range(14, 26):
		(g[8] as Array)[x] = "#"
	(g[FLOOR_ROW - 1] as Array)[4] = "1"
	(g[FLOOR_ROW - 1] as Array)[8] = "P"
	var out: PackedStringArray = PackedStringArray()
	for y: int in H:
		out.append("".join(PackedStringArray(g[y] as Array)))
	return out


func _ready() -> void:
	sky = StormSky.new()
	sky.name = "Sky"
	add_child(sky)
	move_child(sky, 0)
	var built: Dictionary = RoomKit.build(self, rows(), hero)
	rect = built["rect"]
	hero.position = built["start"]
	var marks: Dictionary = built["marks"]
	_door(marks)
	_light()
	_weather()
	_environment()
	if Bridge.playing and Bridge.tape.has("spawn"):
		var sp: Array = Bridge.tape["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
	if GameState.door_arrival != &"" and door != null:
		hero.position = door.position + Vector2(24.0, 0.0)
	GameState.door_arrival = &""
	cam.room_rect = rect
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)
	hero.kill_y = rect.end.y + 32.0
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	RelicSet.apply_live_defaults(hero)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)


func _door(marks: Dictionary) -> void:
	var at: Array = marks.get("1", [])
	if at.is_empty():
		return
	door = RoomDoor.new()
	door.name = "Door_lab"
	door.door_id = &"lab"
	door.target_scene = LAB_SCENE
	door.target_door = &"tower"
	door.mood = Color("8f80f0")
	door.title = "lab"
	door.position = at[0] as Vector2
	add_child(door)


func _light() -> void:
	light = LightRoom.new()
	light.name = "Light"
	light.ambient = Color(0.42, 0.46, 0.62)
	light.key_color = Color("9ab8ff")
	light.rim_color = Color("d0c8ff")
	light.key_dir = Vector2(-0.4, -0.9)
	light.has_sun = false
	add_child(light)
	hero.add_to_group(LightRoom.LIT_GROUP)


func _weather() -> void:
	weather = RainWeather.new()
	weather.name = "Weather"
	weather.light = light
	weather.sky = sky
	weather.rect = rect
	add_child(weather)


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
