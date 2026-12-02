class_name MoodRoom
extends Node2D
## Run 13 lane D (K10): the mood presets on placeholder tiles: sunset, the grey wasteland under the dead god, vibrant fiery. F2 LIGHT > MOOD switches
## live (0 sunset, 1 wasteland, 2 fiery). Door: left, back to the glow room. Everything that makes the mood is light, sky bands and weather (game/world/post/mood.gd).

const ROWS: PackedStringArray = [
	"########################################",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#.................-------..............#",
	"#......................................#",
	"#......................................#",
	"#.........------..............------...#",
	"#......................................#",
	"#......................................#",
	"#......................................#",
	"#....................###...............#",
	"#....................###...............#",
	"#..1..P..........D.....................#",
	"########################################",
	"########################################",
]
const PITCH_SCENE: String = "res://rooms/light/pitch_room.tscn"

static var start_mood: int = -1  ## a still sets it (else the F2 row)

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var rig: LightRig = $Lighting
@onready var grade: PostGrade = $PostGrade

var sky: MoodSky = MoodSky.new()
var motes: AmbientMotes = null
var shown: int = -1


func _ready() -> void:
	F2Tunables.add_number("LIGHT", &"r13d_mood", "MOOD", "the mood room's preset: 0 sunset, 1 grey wasteland under the dead god, 2 vibrant fiery", 0.0, 2.0, 1.0, 0.0)
	if start_mood >= 0:
		F2Tunables.set_value(&"r13d_mood", float(start_mood))
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "Sky"
	l.layer = -100
	add_child(l)
	l.add_child(sky)
	var built: Dictionary = RoomKit.build(self, ROWS, hero)
	var rect: Rect2 = built["rect"]
	hero.position = built["start"]
	var marks: Dictionary = built["marks"]
	if marks.has("D"):
		var dummy: StrawDummy = StrawDummy.new()
		dummy.position = (marks["D"] as Array)[0]
		add_child(dummy)
	if marks.has("1"):
		var d: RoomDoor = RoomDoor.new()
		d.name = "Door_pitch"
		d.door_id = &"pitch"
		d.target_scene = PITCH_SCENE
		d.target_door = &"mood"
		d.mood = Color("766c98")
		d.title = "glow room"
		d.position = (marks["1"] as Array)[0]
		add_child(d)
	cam.room_rect = rect
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)
	if GameState.door_arrival == &"pitch" and marks.has("1"):
		hero.position = (marks["1"] as Array)[0]
	GameState.door_arrival = &""
	cam.reset()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _physics_process(_delta: float) -> void:
	var m: int = clampi(int(F2Tunables.get_f(&"r13d_mood", 0.0)), 0, Mood.IDS.size() - 1)
	if m != shown:
		shown = m
		var id: StringName = Mood.IDS[m]
		var p: Dictionary = Mood.PRESETS[id]
		sky.build(p["sky_top"] as Color, p["sky_low"] as Color, bool(p.get("sun", false)), bool(p.get("god", false)), p)
		if motes != null:
			motes.queue_free()
		motes = AmbientMotes.new()
		motes.name = "Weather"
		motes.kind = p["weather"] as StringName
		add_child(motes)
	Mood.apply(rig, grade, Mood.IDS[shown])
