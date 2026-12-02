extends Node2D
## Run 11 lane B: the ENEMY HALL, a copy of the combat lab (same greybox floor and planks, no new background) for the Ichor-warped
## enemies. Reached by the door "ENEMIES" at the start of the movement lab (Q in front of it); its own door at the left goes back.
## Keys (shown on screen, top right):
##   5 Warded Pilgrim   6 Bloat Hound   7 Gullet Miner   8 Gilt Duelist   Z Mote Swarm (6 moths)   X Lens Warden   C Ox-Carrier
##   V Hollow Acolyte (it wards the others: kill it first)
##   9 a mixed group of 3-5 (each press the next group)   0 clear the hall   F1 tuning, F2 / Esc the lab menu as in the lab.
## A tape may set {"spawn": [x, y], "facing": 1, "enemies": [["bloat_hound", x], ...]} (tests and the bot use it).

const TILE: int = 16
const FLOOR_Y: int = 320
const ROOM: Rect2 = Rect2(0, 0, 1600, 360)
const BG_COLOR: Color = Color(0.11, 0.12, 0.16)
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const MENU_PATHS: Array[String] = ["res://game/ui/menus/playtest_menu.gd", "res://game/ui/lab_menu.gd"]
## id -> [scene, key label]
const ENEMIES: Dictionary[StringName, String] = {
	&"warded_pilgrim": "res://game/enemies/warded_pilgrim/warded_pilgrim.tscn",
	&"bloat_hound": "res://game/enemies/bloat_hound/bloat_hound.tscn",
	&"gullet_miner": "res://game/enemies/gullet_miner/gullet_miner.tscn",
	&"gilt_duelist": "res://game/enemies/gilt_duelist/gilt_duelist.tscn",
	&"mote_moth": "res://game/enemies/mote_moth/mote_moth.tscn",
	&"lens_warden": "res://game/enemies/lens_warden/lens_warden.tscn",
	&"ox_carrier": "res://game/enemies/ox_carrier/ox_carrier.tscn",
	&"hollow_acolyte": "res://game/enemies/hollow_acolyte/hollow_acolyte.tscn",
}
const SWARM_SIZE: int = 6
const KEYS: Dictionary[int, StringName] = {KEY_5: &"warded_pilgrim", KEY_6: &"bloat_hound", KEY_7: &"gullet_miner", KEY_8: &"gilt_duelist",
	KEY_Z: &"mote_swarm", KEY_X: &"lens_warden", KEY_C: &"ox_carrier", KEY_V: &"hollow_acolyte"}
const NAMES: Dictionary[StringName, String] = {
	&"warded_pilgrim": "WARDED PILGRIM", &"bloat_hound": "BLOAT HOUND", &"gullet_miner": "GULLET MINER", &"gilt_duelist": "GILT DUELIST",
	&"mote_swarm": "MOTE SWARM", &"lens_warden": "LENS WARDEN", &"ox_carrier": "OX-CARRIER", &"hollow_acolyte": "HOLLOW ACOLYTE",
}
## ENEMIES.md section 2 "good mixes": a group needs two answers at once. [id, x offset from the spawn point]
const GROUPS: Array[Array] = [
	[[&"warded_pilgrim", 0], [&"gullet_miner", 150], [&"bloat_hound", 60]],
	[[&"gilt_duelist", 0], [&"bloat_hound", 90], [&"bloat_hound", 130], [&"gullet_miner", 220]],
	[[&"warded_pilgrim", 0], [&"gilt_duelist", 50], [&"bloat_hound", 120], [&"gullet_miner", 200], [&"bloat_hound", 160]],
	[[&"bloat_hound", 0], [&"bloat_hound", 40], [&"bloat_hound", 80]],
	[[&"gilt_duelist", 0], [&"mote_swarm", 40]],
	[[&"ox_carrier", 0], [&"bloat_hound", 80], [&"bloat_hound", 120]],
	[[&"bloat_hound", 0], [&"lens_warden", 160], [&"bloat_hound", 50]],
	[[&"warded_pilgrim", 0], [&"gilt_duelist", 40], [&"hollow_acolyte", 200]],
]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
var door: RoomDoor
var legend: Label
var _group_i: int = 0
var spawned: Array[IchorEnemy] = []
var deaths: int = 0
var ichor_dropped: int = 0


func _ready() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = BG_COLOR
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)
	EnemyFx.register_f2()  # the F2 row is there before the menu is built
	_build_room()
	_add_environment()
	hero.position = Vector2(80, FLOOR_Y)
	hero.kill_y = ROOM.end.y + 64.0
	_door()
	if GameState.door_arrival != &"" and door != null:
		hero.position = door.position + Vector2(24.0, 0.0)
	GameState.door_arrival = &""
	if Bridge.playing:
		apply_tape(Bridge.tape)
	cam.room_rect = ROOM
	cam.limit_left = int(ROOM.position.x)
	cam.limit_top = int(ROOM.position.y)
	cam.limit_right = int(ROOM.end.x)
	cam.limit_bottom = int(ROOM.end.y)
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	Events.enemy_died.connect(_on_enemy_died)
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	if not Bridge.playing or not Bridge.tape.has("no_ui"):
		var panel: TuningPanel = TuningPanel.new()
		panel.hero = hero
		ui.add_child(panel)
		legend = Label.new()
		legend.add_theme_font_override(&"font", DamageNumber.pixel_font())
		legend.add_theme_font_size_override(&"font_size", 16)
		legend.add_theme_color_override(&"font_color", Color("b5b4d0"))
		legend.position = Vector2(470, 4)
		ui.add_child(legend)
		_refresh_legend()
	RelicSet.apply_live_defaults(hero)
	var menu_path: String = MENU_PATHS[0] if ResourceLoader.exists(MENU_PATHS[0]) else MENU_PATHS[1]
	if ResourceLoader.exists(menu_path):
		var menu: Node = (load(menu_path) as GDScript).new() as Node
		menu.name = "PlaytestMenu"
		if "hero" in menu:
			menu.set("hero", hero)
		ui.add_child(menu)


func apply_tape(t: Dictionary) -> void:
	if t.has("spawn"):
		var sp: Array = t["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(t.get("facing", 1))
	if t.has("slot_a"):
		hero.combat.set_slot(&"a", StringName(String(t["slot_a"])))
	if t.has("enemies"):
		for e: Variant in (t["enemies"] as Array):
			var row: Array = e
			spawn_enemy(StringName(String(row[0])), float(row[1]))


## Puts one enemy on the floor at x (clamped inside the hall). Returns it (null for an unknown id or a missing scene).
## &"mote_swarm" puts SWARM_SIZE moths in the air around x, half on each side of the hero (returns the first).
func spawn_enemy(id: StringName, x: float) -> IchorEnemy:
	if id == &"mote_swarm":
		var first: IchorEnemy = null
		for i: int in SWARM_SIZE:
			var side: int = 1 if i % 2 == 0 else -1  # the cloud forms on BOTH sides of him (x only picks the first moth's side)
			if x < hero.global_position.x:
				side = -side
			var mx: float = hero.global_position.x + float(side) * (70.0 + float(i / 2) * 16.0)
			var m: IchorEnemy = _spawn_one(&"mote_moth", mx, -60.0 - float(i % 3) * 14.0, {"slot": i, "side": side})
			if first == null:
				first = m
		return first
	return _spawn_one(id, x, 0.0, {})


func _spawn_one(id: StringName, x: float, lift: float, props: Dictionary) -> IchorEnemy:
	var path: String = ENEMIES.get(id, "")
	# R55N begin: lane N: the new enemy types (the Rime Fencer and Run 55's kinds) exist only with F2 WORLD > R55 NEW ENEMIES ON (R55Hall)
	if R55Hall.scene(id) != "":
		path = R55Hall.scene(id)
	# R55N end
	if path == "" or not ResourceLoader.exists(path):
		return null
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(clampf(x, 40.0, ROOM.end.x - 40.0), float(FLOOR_Y) + lift)
	e.facing = -1 if x > hero.global_position.x else 1
	for k: Variant in props.keys():
		e.set(StringName(String(k)), props[k])
	add_child(e)
	_draw_behind_hero(e)
	spawned.append(e)
	_refresh_legend()
	return e


func _draw_behind_hero(e: Node) -> void:
	move_child(e, hero.get_index())


func _ahead_x(off: float) -> float:
	var x: float = hero.global_position.x + float(hero.facing) * (200.0 + off)
	if x > ROOM.end.x - 60.0 or x < 60.0:
		x = hero.global_position.x - float(hero.facing) * (200.0 + off)
	return x


func clear_enemies() -> void:
	for e: IchorEnemy in spawned:
		if is_instance_valid(e):
			e.queue_free()
	spawned.clear()
	_refresh_legend()


func _on_enemy_died(_e: Node2D, _pos: Vector2, ichor: int) -> void:
	deaths += 1
	ichor_dropped += ichor
	_refresh_legend.call_deferred()


func _refresh_legend() -> void:
	if legend == null:
		return
	var alive: int = 0
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and not e.dead:
			alive += 1
	legend.text = "ENEMY HALL\n5 PILGRIM  6 HOUND\n7 MINER  8 DUELIST\nZ SWARM X WARDEN\nC OX  V ACOLYTE\n9 GROUP %d/%d  0 CLEAR\nALIVE %d  KILLED %d" % [
		_group_i % GROUPS.size() + 1, GROUPS.size(), alive, deaths]
	# R55N begin: lane N: the new types' keys (row ON only)
	legend.text += R55Hall.legend()
	# R55N end


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if KEYS.has(k.physical_keycode):
		spawn_enemy(KEYS[k.physical_keycode], _ahead_x(0.0))
	# R55N begin: lane N: B = the Rime Fencer, then Run 55's kinds (R55Hall; F2 WORLD > R55 NEW ENEMIES ON only)
	elif R55Hall.kind_for_key(k.physical_keycode) != &"":
		spawn_enemy(R55Hall.kind_for_key(k.physical_keycode), _ahead_x(0.0))
	# R55N end
	elif k.physical_keycode == KEY_9:
		var g: Array = GROUPS[_group_i % GROUPS.size()]
		_group_i += 1
		for row: Variant in g:
			var r: Array = row
			spawn_enemy(r[0] as StringName, _ahead_x(float(r[1])))
	elif k.physical_keycode == KEY_0:
		clear_enemies()


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % 30 == 0:
		_refresh_legend()


func _door() -> void:
	door = RoomDoor.new()
	door.name = "Door_back"
	door.door_id = &"back"
	door.target_scene = GameState.last_room if GameState.last_room != "" else LAB_SCENE
	door.target_door = GameState.last_door if GameState.last_door != &"" else &"enemies"
	door.mood = Color("86e03a")
	door.title = "lab"
	door.position = Vector2(40, FLOOR_Y)
	add_child(door)


func _build_room() -> void:
	_block(Rect2(0, FLOOR_Y, ROOM.size.x, ROOM.size.y - FLOOR_Y), false)
	_block(Rect2(-32, 0, 32, ROOM.size.y), false)
	_block(Rect2(ROOM.size.x, 0, 32, ROOM.size.y), false)
	_block(Rect2(800, 256, 96, 8), true)
	_block(Rect2(944, 200, 96, 8), true)
	_block(Rect2(1090, 256, 96, 8), true)
	_block(Rect2(560, 288, 32, 32), false)  # a low crate: cover to shoot over, a step to jump a hound from


func _block(r: Rect2, oneway: bool) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY if oneway else Actor.L_WORLD
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.one_way_collision = oneway
	cs.position = r.position + r.size * 0.5
	body.add_child(cs)
	add_child(body)
	var art: _BlockArt = _BlockArt.new()
	art.rect = r
	art.oneway = oneway
	add_child(art)


func _add_environment() -> void:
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


class _BlockArt extends Node2D:
	var rect: Rect2 = Rect2()
	var oneway: bool = false

	func _draw() -> void:
		var stone: Color = Color(0.27, 0.29, 0.36)
		var hi: Color = Color(0.38, 0.41, 0.5)
		var lo: Color = Color(0.18, 0.19, 0.25)
		if oneway:
			var wood: Color = Color(0.52, 0.38, 0.24)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 4)), wood)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), wood.lightened(0.3))
			draw_rect(Rect2(rect.position + Vector2(0, 4), Vector2(rect.size.x, 1)), wood.darkened(0.5))
			return
		draw_rect(rect, stone)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), hi)
		var x: float = rect.position.x
		while x < rect.end.x:
			draw_rect(Rect2(x + float(TILE - 1), rect.position.y, 1, minf(rect.size.y, 96.0)), lo)
			x += float(TILE)
		var y: float = rect.position.y + float(TILE)
		while y < rect.end.y:
			draw_rect(Rect2(rect.position.x, y - 1.0, rect.size.x, 1), lo)
			y += float(TILE)
