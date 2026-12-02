extends Node2D
## Desire's arena (Night 02 B3): a wide shallow hall (56 x 23 tiles) in the Pitch-black room's light: a near-black room, a dark brick
## wall, five lanterns, a few veins of Ichor and the hero's own faint radius, and Desire's halo, which is a banded gold light of its own
## (it brightens when she is about to strike and when she holds time). The lab's tiles and two side planks (the high plank went in Run 03 B2: phase 2 floats her through that air). Desire
## stands right of centre, the hero comes in from the left door. Door: back to the room the hero came from. Hero death: the fight
## starts again after a moment (the scene reloads). F2 > DESIRE tunes the fight, F2 > LIGHT the light.
## Tape keys: spawn [x, y], desire_queue ["tele", ...], desire_hp_pct, desire_stop (true: a time stop at the first chance), desire_x, desire_intro,
## desire_phase2 (true: she starts in the air, Run 03 B2), desire_transition_at (a frame: her phase change begins then).

const ROWS: PackedStringArray = [
	"########################################################",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",  # Run 03 B2: the high plank is gone (phase 2 floats her there; the anchors are the air platforms)
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##........------..................................----##",
	"##....................................................##",
	"##....................................................##",
	"##....................................................##",
	"##..1.P....L...................L..................L.B.##",
	"########################################################",
	"########################################################",
]
const TimeStopFxScript: GDScript = preload("res://game/world/lighting/time_stop_fx.gd")
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const RESTART_F: int = 110  ## frames after the hero's death before the fight starts over
const VEINS: Array[Dictionary] = [
	{"at": Vector2(180, 120), "seed": 4, "len": 50, "dir": Vector2i(0, 1)},
	{"at": Vector2(420, 60), "seed": 9, "len": 64, "dir": Vector2i(1, 1)},
	{"at": Vector2(700, 100), "seed": 6, "len": 56, "dir": Vector2i(0, 1)},
]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var light: LightRoom
var desire: Desire
var bar: BossBar
var door: RoomDoor
var hero_glow: BandedLight
var time_fx: Node2D
var lanterns: Array[Lantern] = []
var veins: Array[IchorVein] = []
var rect: Rect2 = Rect2()
var menu: PlaytestMenu
var ui: CanvasLayer
var _dead_f: int = -1
var _frame: int = 0
var _stop_at: int = -1  ## tape: the physics frame at which Desire stops time (desire_stop_at)
var _transition_at: int = -1  ## tape: the physics frame at which Desire's phase change starts (desire_transition_at, Run 03 B2)


func _ready() -> void:
	LightRoom.register_dark_f2()
	_void()
	_back_wall()
	var built: Dictionary = RoomKit.build(self, ROWS, hero)
	rect = built["rect"]
	hero.position = built["start"]
	var marks: Dictionary = built["marks"]
	_door(marks)
	_desire(marks)
	_light()
	_lanterns(marks)
	_veins()
	_hero_light()
	time_fx = TimeStopFxScript.install(self, desire, hero)  # the clock, the negative and the drained world of her stop
	_environment()
	cam.room_rect = rect
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)
	hero.kill_y = rect.end.y + 32.0
	if GameState.door_arrival != &"" and door != null:
		hero.position = door.position + Vector2(24.0, 0.0)
	GameState.door_arrival = &""
	cam.reset()
	cam.set_boss_focus(desire, 0.4)
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	Events.hero_died.connect(func(_p: Vector2) -> void: _dead_f = 0)
	Events.hero_jumped.connect(func(pos: Vector2, _kind: StringName) -> void:
		FxSpawner.spawn_in(get_tree(), &"dust_jump", pos, hero.facing))
	Events.hero_landed.connect(func(pos: Vector2, fall_speed: float) -> void:
		if fall_speed > 120.0:
			FxSpawner.spawn_in(get_tree(), &"dust_land", pos, hero.facing))
	ui = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	bar = BossBar.new()
	bar.boss = desire
	bar.title = "DESIRE"
	bar.notch = 0.0
	ui.add_child(bar)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if GameState.desire_result != &"":
		desire.visible = false
		desire.set_state(&"done")
	if Bridge.playing:
		apply_tape(Bridge.tape)


func apply_tape(t: Dictionary) -> void:
	if t.has("spawn"):
		var sp: Array = t["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(t.get("facing", 1))
		cam.reset()
	if t.has("desire_x"):
		desire.position.x = float(t["desire_x"])
		desire._fx = desire.position.x
	if bool(t.get("desire_phase2", false)):
		desire.start_in_phase2 = true
	if t.has("desire_intro"):
		desire.intro_f = int(t["desire_intro"])
	if t.has("desire_queue"):
		for a: Variant in (t["desire_queue"] as Array):
			desire.forced_queue.append(StringName(String(a)))
	if t.has("desire_stop_at"):
		_stop_at = int(t["desire_stop_at"])
	if t.has("desire_transition_at"):
		_transition_at = int(t["desire_transition_at"])
	if bool(t.get("desire_stop", false)):
		desire.forced_stop = true
	if t.has("desire_hp_pct"):
		desire.health.hp = clampi(roundi(float(desire.health.max_hp) * float(t["desire_hp_pct"]) / 100.0), 1, desire.health.max_hp)
	if bool(t.get("no_ai", false)):
		F2Tunables.set_value(&"desire_ai", false)


func _void() -> void:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = "Void"
	l.layer = -100
	add_child(l)
	var r: ColorRect = ColorRect.new()
	r.color = Color("0b0912")
	r.size = Vector2(640, 360)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(r)


func _back_wall() -> void:
	var s: Sprite2D = Sprite2D.new()
	s.name = "BackWall"
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.texture = ImageTexture.create_from_image(RoomKit.brick_wall(56 * 16, 23 * 16))
	add_child(s)
	move_child(s, 0)


func _door(marks: Dictionary) -> void:
	if not marks.has("1"):
		return
	door = RoomDoor.new()
	door.name = "Door_back"
	door.door_id = &"back"
	door.target_scene = GameState.last_room if GameState.last_room != "" else LAB_SCENE
	door.target_door = GameState.last_door if GameState.last_door != &"" else &"desire"
	door.mood = Color("ffc94a")
	door.title = "back"
	door.position = (marks["1"] as Array)[0]
	add_child(door)


func _desire(marks: Dictionary) -> void:
	desire = Desire.new()
	desire.name = "Desire"
	desire.position = (marks["B"] as Array)[0] if marks.has("B") else Vector2(720.0, 336.0)
	desire.bounds = Vector2(rect.position.x + 96.0, rect.end.x - 96.0)
	add_child(desire)


func _light() -> void:
	light = LightRoom.new()
	light.name = "Light"
	light.ambient = Color(0.1, 0.1, 0.145)  # almost black (as the Pitch-black room)
	light.key_color = Color("f4ecff")  # a cool ivory tint: Desire's white hair stays white in the dark
	light.rim_color = Color("ffc890")
	light.key_dir = Vector2(-0.6, -0.4)
	light.has_sun = false
	light.unshaded_fx = true  # gold and violet effects are light in a dark room: the darkness does not dim them
	desire.add_to_group(LightRoom.LIT_GROUP)  # before the light room scans for actors
	hero.add_to_group(LightRoom.LIT_GROUP)
	add_child(light)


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
		move_child(iv, get_node(^"BackWall").get_index() + 1)
		veins.append(iv)


func _hero_light() -> void:
	hero_glow = BandedLight.make(int(F2Tunables.get_f(&"light_hero_radius", 56.0)), 3, Color("ffd9a0"), F2Tunables.get_f(&"light_hero_power", 0.55))
	hero_glow.name = "HeroLight"
	hero_glow.position = Vector2(0.0, -24.0)
	hero.add_child(hero_glow)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _stop_at >= 0 and _frame == _stop_at:
		desire.forced_stop = true
	if _transition_at >= 0 and _frame == _transition_at:
		desire.health.hp = mini(desire.health.hp, roundi(float(desire.health.max_hp) * 0.5) - 1)
		desire.begin_transition()
	# the banded key follows nothing here: the lanterns and the halo are the light. F2 rows of the dark room:
	hero_glow.base_energy = F2Tunables.get_f(&"light_hero_power", 0.55)
	hero_glow.energy = hero_glow.base_energy
	var r: int = int(F2Tunables.get_f(&"light_hero_radius", 56.0))
	if r != hero_glow.radius_px:
		hero_glow.rebuild(r, 3)
	var d: float = F2Tunables.get_f(&"light_dark_ambient", 0.1)
	light.ambient = Color(d, d, d * 1.45)
	if _dead_f >= 0:
		_dead_f += 1
		if _dead_f >= RESTART_F and not Bridge.playing:
			GameState.door_arrival = &""
			get_tree().reload_current_scene.call_deferred()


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
