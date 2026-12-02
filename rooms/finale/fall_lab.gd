class_name FallLab
extends Node2D
## Run 13 lane A: the fall's test room, on placeholder tiles (door "fall" on the lab's start strip). One screen, the debris scrolling up, a gold turret on a
## still ledge to parry, a door back on the top-left ledge. Everything in the real fall is here: drift, sink, dive, flare and refills, dash in 8 directions,
## footholds, the hook on moving debris, parry, shooting, the skill key, tumble, the soft edges, the updraft.

const BOX: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var frame: FallFrame = FallFrame.new()
var field: FallDebrisField = FallDebrisField.new()
var sky: FallSky = FallSky.new()
var door: RoomDoor = null
var turret: TurretDummy = null
var menu: PlaytestMenu = null
var ui: CanvasLayer = null


func _ready() -> void:
	sky.name = "Sky"
	sky.box = BOX
	add_child(sky)
	move_child(sky, 0)
	field.name = "Debris"
	field.box = BOX
	field.hero = hero
	field.load_file("res://data/fall/lab.json", 13)
	add_child(field)
	move_child(field, 1)
	_ledge(Rect2(16, 120, 136, 12))
	_ledge(Rect2(528, 200, 96, 12))
	door = RoomDoor.new()
	door.name = "Door_back"
	door.door_id = &"back"
	door.target_scene = GameState.last_room if GameState.last_room != "" else LAB_SCENE
	door.target_door = GameState.last_door if GameState.last_door != &"" else &"fall"
	door.mood = Color("766c98")
	door.title = "lab"
	door.position = Vector2(48, 120)
	add_child(door)
	GameState.door_arrival = &""
	turret = TurretDummy.new()
	turret.name = "Turret"
	turret.pattern = [&"gold"]
	turret.period_f = 120
	turret.position = Vector2(600, 200)
	add_child(turret)
	hero.position = Vector2(100, 120)
	frame.name = "FallFrame"
	add_child(frame)
	frame.attach(hero, BOX)
	cam.room_rect = BOX
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 640
	cam.limit_bottom = 360
	cam.reset()
	ui = CanvasLayer.new()
	ui.name = "UI"
	ui.layer = 50
	add_child(ui)
	RelicSet.apply_live_defaults(hero)
	hero.relics.set_on(&"line", true)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if Bridge.playing and Bridge.tape.has("spawn"):
		var sp: Array = Bridge.tape["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		cam.reset()


## A still one-way ledge, drawn with the debris's stone.
func _ledge(r: Rect2) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY
	body.add_to_group(&"oneway")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rs: RectangleShape2D = RectangleShape2D.new()
	rs.size = r.size
	cs.shape = rs
	cs.position = r.get_center()
	cs.one_way_collision = true
	body.add_child(cs)
	add_child(body)
	move_child(body, 2)
	var c: ColorRect = ColorRect.new()
	c.color = FallDebris.STONE
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(c)
