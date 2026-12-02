extends Node2D
## Movement lab (kickoff P1): a greybox room built from movement_lab_map.txt.
## Every move in kickoff 5.1 has a spot here, plus the relic strips (night 01 block E1): the Bottled Sigh shrine and its
## ledge (cols 246-270), the Rampart corridor with a turret, a cracked wall and a dummy (cols 282-327).
## Night 01 block E2 adds the Leviathan Line strips (cols 330-450): the ring gap, the high ledge and the combo gap (tools/make_lab_map.py).
## F1 opens the tuning panel, Esc / F2 / pad Start the playtest menu (paused, 6 tabs: game/ui/menus/playtest_menu.gd),
## F3 cycles the presets, F9 records an input tape.

const MAP_PATH: String = "res://rooms/test/movement_lab_map.txt"
const TILE: int = 16
const BG_COLOR: Color = Color(0.11, 0.12, 0.16)
const SOLID: Vector2i = Vector2i(0, 0)
const ONEWAY: Vector2i = Vector2i(1, 0)
const SPIKE: Vector2i = Vector2i(2, 0)

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var solid: TileMapLayer
var oneway: TileMapLayer
var hazards: TileMapLayer
var room_rect: Rect2
var menu: PlaytestMenu
var shrine: Shrine
var ceremony: UnlockCeremony
var turret: TurretDummy
var ram_dummy: RamDummy
var prize: LedgePrize
var walls: Array[CrackedWall] = []

var _wall_cells: Dictionary[Vector2i, bool] = {}
var _pattern_set: bool = false


func _ready() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = BG_COLOR
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)
	var ts: TileSet = _make_tileset()
	solid = _layer("Solid", ts, false)
	oneway = _layer("OneWay", ts, false)
	oneway.add_to_group(&"oneway")
	hazards = _layer("Hazards", ts, true)
	hazards.add_to_group(&"hazard_tiles")
	_build_from_map()
	_build_walls()
	_add_environment()
	cam.room_rect = room_rect
	cam.limit_left = int(room_rect.position.x)
	cam.limit_top = int(room_rect.position.y)
	cam.limit_right = int(room_rect.end.x)
	cam.limit_bottom = int(room_rect.end.y)
	hero.kill_y = room_rect.end.y + 32.0
	# a tape may start the hero anywhere: {"spawn": [x, y], "facing": -1}
	if Bridge.playing and Bridge.tape.has("spawn"):
		var sp: Array = Bridge.tape["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(Bridge.tape.get("facing", 1))
	_add_sampler_door()
	_arrive_by_door()
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	# feedback: pixelfx dust on jumps and landings, a hit flash on pogo bounces
	Events.hero_jumped.connect(func(pos: Vector2, _kind: StringName) -> void:
		FxSpawner.spawn_in(get_tree(), &"dust_jump", pos, hero.facing))
	Events.hero_landed.connect(func(pos: Vector2, fall_speed: float) -> void:
		if fall_speed > 120.0:
			FxSpawner.spawn_in(get_tree(), &"dust_land", pos, hero.facing))
	Events.hero_pogo.connect(func(pos: Vector2) -> void:
		FxSpawner.spawn_in(get_tree(), &"hit_impact", pos + Vector2(0, 8), hero.facing, 90.0))
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	var panel: TuningPanel = TuningPanel.new()
	panel.hero = hero
	ui.add_child(panel)
	RelicSet.apply_live_defaults(hero)  # Day 02: the Leviathan Line (E) starts ON for live play
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if shrine != null:
		ceremony = UnlockCeremony.new()
		ceremony.name = "UnlockCeremony"
		add_child(ceremony)
		ceremony.setup(hero, shrine, self)


func _physics_process(_delta: float) -> void:
	# the turret only fires while you are within reach of its corridor (a tape may force it: {"turret": true/false})
	if turret != null:
		if Bridge.playing and Bridge.tape.has("turret_pattern") and not _pattern_set:
			_pattern_set = true  # a tape picks the shot kinds: ["red", "red"]
			var pat: Array[StringName] = []
			for k: Variant in (Bridge.tape["turret_pattern"] as Array):
				pat.append(StringName(String(k)))
			turret.pattern = pat
		if Bridge.playing and Bridge.tape.has("turret"):
			turret.enabled = bool(Bridge.tape["turret"])
		else:
			turret.enabled = absf(hero.global_position.x - turret.global_position.x) < 700.0
	# a tape drives the playtest menu with "menu_events" (PlaytestMenu._drive_tape: it runs while the game is paused)


func _layer(n: String, ts: TileSet, front: bool) -> TileMapLayer:
	var l: TileMapLayer = TileMapLayer.new()
	l.name = n
	l.tile_set = ts
	add_child(l)
	move_child(l, hero.get_index() + (1 if front else 0))
	return l


## Greybox tiles drawn in code: solid stone, one-way plank, spike.
func _make_tileset() -> TileSet:
	var img: Image = Image.create(TILE * 3, TILE, false, Image.FORMAT_RGBA8)
	var stone: Color = Color(0.27, 0.29, 0.36)
	var stone_hi: Color = Color(0.38, 0.41, 0.5)
	var stone_lo: Color = Color(0.18, 0.19, 0.25)
	img.fill_rect(Rect2i(0, 0, TILE, TILE), stone)
	img.fill_rect(Rect2i(0, 0, TILE, 1), stone_hi)
	img.fill_rect(Rect2i(0, TILE - 1, TILE, 1), stone_lo)
	img.fill_rect(Rect2i(TILE - 1, 0, 1, TILE), stone_lo)
	img.set_pixel(5, 6, stone_lo)
	img.set_pixel(11, 10, stone_hi)
	var wood: Color = Color(0.52, 0.38, 0.24)
	img.fill_rect(Rect2i(TILE, 0, TILE, 4), wood)
	img.fill_rect(Rect2i(TILE, 0, TILE, 1), wood.lightened(0.3))
	img.fill_rect(Rect2i(TILE, 4, TILE, 1), wood.darkened(0.5))
	# Run 16 D (the polish sweep: "platforms with table legs"): no legs. A board joint at the tile's end and a 1 px dithered shadow under the plank.
	img.fill_rect(Rect2i(TILE + 15, 1, 1, 3), wood.darkened(0.3))
	for sx: int in range(0, TILE, 2):
		img.set_pixel(TILE + sx, 5, wood.darkened(0.72))
	var spike: Color = Color(0.78, 0.8, 0.86)
	var spike_lo: Color = Color(0.42, 0.44, 0.52)
	for k: int in 4:
		var cx: int = TILE * 2 + 2 + k * 4
		for h: int in 8:
			var half: int = h / 4
			for dx: int in range(-half, half + 1):
				img.set_pixel(cx + dx, TILE - 8 + h, spike if dx <= 0 else spike_lo)
	img.fill_rect(Rect2i(TILE * 2, TILE - 1, TILE, 1), spike_lo)
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, Actor.L_WORLD)
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(1, Actor.L_ONEWAY)
	ts.set_physics_layer_collision_mask(1, 0)
	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	for c: Vector2i in [SOLID, ONEWAY, SPIKE]:
		src.create_tile(c)
	var h: float = TILE * 0.5
	var sd: TileData = src.get_tile_data(SOLID, 0)
	sd.add_collision_polygon(0)
	sd.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
	var od: TileData = src.get_tile_data(ONEWAY, 0)
	od.add_collision_polygon(1)
	od.set_collision_polygon_points(1, 0, PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, -h + 4), Vector2(-h, -h + 4)]))
	od.set_collision_polygon_one_way(1, 0, true)
	return ts


func _build_from_map() -> void:
	var f: FileAccess = FileAccess.open(MAP_PATH, FileAccess.READ)
	var rows: PackedStringArray = f.get_as_text().strip_edges().split("\n")
	var w: int = 0
	for y: int in rows.size():
		var row: String = rows[y]
		w = maxi(w, row.length())
		for x: int in row.length():
			var c: String = row[x]
			var cell: Vector2i = Vector2i(x, y)
			var at: Vector2 = Vector2(x * TILE, y * TILE)
			match c:
				"#":
					solid.set_cell(cell, 0, SOLID)
				"-":
					oneway.set_cell(cell, 0, ONEWAY)
				"^":
					hazards.set_cell(cell, 0, SPIKE)
				"P":
					hero.position = at + Vector2(TILE * 0.5, TILE)
				"L":
					var lantern: PogoLantern = PogoLantern.new()
					lantern.position = at + Vector2(TILE * 0.5, TILE * 0.5)
					add_child(lantern)
				"S":
					shrine = Shrine.new()
					shrine.name = "Shrine"
					shrine.position = at + Vector2(TILE * 0.5, TILE)
					add_child(shrine)
				"Q":
					prize = LedgePrize.new()
					prize.name = "Prize"
					prize.position = at + Vector2(TILE * 0.5, TILE)
					add_child(prize)
				"T":
					turret = TurretDummy.new()
					turret.name = "Turret"
					turret.position = at + Vector2(TILE * 0.5, TILE)
					add_child(turret)
				"D":
					ram_dummy = RamDummy.new()
					ram_dummy.name = "RamDummy"
					ram_dummy.position = at + Vector2(TILE * 0.5, TILE)
					add_child(ram_dummy)
				"X":
					_wall_cells[cell] = true
				"1", "2", "3", "4", "5", "6", "7", "8", "9", "0":
					_door(c, at + Vector2(TILE * 0.5, TILE))
				"O":
					var ring: GrappleRing = GrappleRing.new()
					ring.name = "Ring%d_%d" % [x, y]
					ring.position = at + Vector2(TILE * 0.5, TILE * 0.5)
					add_child(ring)
				"M":
					_platform(at + Vector2(0, TILE), Vector2i(TILE * 4, 0))
				"V":
					_platform(at + Vector2(0, TILE), Vector2i(0, -TILE * 18), true)
				"_":
					var lip: StaticBody2D = StaticBody2D.new()
					lip.collision_layer = Actor.L_WORLD
					var cs: CollisionShape2D = CollisionShape2D.new()
					var rs: RectangleShape2D = RectangleShape2D.new()
					rs.size = Vector2(TILE, 3)
					cs.shape = rs
					cs.position = Vector2(TILE * 0.5, TILE - 1.5)
					lip.add_child(cs)
					var vis: ColorRect = ColorRect.new()
					vis.color = Color(0.45, 0.48, 0.58)
					vis.position = Vector2(0, TILE - 3)
					vis.size = Vector2(TILE, 3)
					lip.add_child(vis)
					lip.position = at
					add_child(lip)
	room_rect = Rect2(0, 0, w * TILE, rows.size() * TILE)


## Night 02 (lane B): the five doors on the start strip. Press interact (Q) in front of one. The Rain and Pitch-black rooms
## are built later; a door whose scene is missing is drawn shut and does nothing.
const DOORS: Dictionary[String, Dictionary] = {
	"1": {"id": &"bright", "scene": "res://rooms/light/bright_room.tscn", "mood": Color("ffc890"), "title": "bright room"},
	"2": {"id": &"rain", "scene": "res://rooms/light/rain_room.tscn", "mood": Color("4666e0"), "title": "rain room"},
	"3": {"id": &"pitch", "scene": "res://rooms/light/pitch_room.tscn", "mood": Color("766c98"), "title": "pitch-black room"},
	"4": {"id": &"forest_boss", "scene": "res://rooms/boss/forest_boss.tscn", "mood": Color("e08a14"), "title": "forest boss"},  # Run 28 B: the Golem is gone (GG 16 Nov); its door leads to the Forest boss (shut until the scene exists)
	"5": {"id": &"desire", "scene": "res://rooms/boss/desire_arena.tscn", "mood": Color("ffc94a"), "title": "Desire's arena"},
	"6": {"id": &"worm", "scene": "res://rooms/boss/worm_arena.tscn", "mood": Color("e8823a"), "title": "Veinwyrm arena"},
	"7": {"id": &"enemies", "scene": "res://rooms/enemies/enemy_hall.tscn", "mood": Color("86e03a"), "title": "enemies"},  # Run 11 lane B: the Enemy Hall
	"8": {"id": &"gauntlet", "scene": "res://rooms/test/gauntlet.tscn", "mood": Color("e0583a"), "title": "gauntlet"},  # Run 12 lane A: the Gauntlet (GG answer 4)
	"9": {"id": &"fall", "scene": "res://rooms/finale/fall_lab.tscn", "mood": Color("766c98"), "title": "fall"},  # Run 13 lane A: the fall's test room
	"0": {"id": &"finale", "scene": "res://rooms/finale/finale.tscn", "mood": Color("f4eee0"), "title": "finale"},  # Run 13 lane A: Desire's finale
}
var doors: Dictionary[StringName, RoomDoor] = {}


func _door(c: String, feet: Vector2) -> void:
	var spec: Dictionary = DOORS[c]
	var d: RoomDoor = RoomDoor.new()
	d.name = "Door_%s" % String(spec["id"])
	d.door_id = spec["id"]
	d.target_scene = String(spec["scene"])
	d.target_door = &"lab"
	d.mood = spec["mood"]
	d.title = String(spec["title"])
	d.plate_row = doors.size() % 2  # doors are 48 px apart and the plates are wider: alternate two heights
	d.position = feet
	add_child(d)
	doors[d.door_id] = d


## Run 13 lane C: the door to the beat sampler, at the far end of the start strip (placed here, not in the map, so it never shares a map line with another lane's door).
func _add_sampler_door() -> void:
	var d: RoomDoor = RoomDoor.new()
	d.name = "Door_sampler"
	d.door_id = &"sampler"
	d.target_scene = "res://rooms/test/beat_sampler.tscn"
	d.target_door = &"lab"
	d.mood = Color("b5b4d0")
	d.title = "beats"
	d.position = Vector2(52 * TILE + TILE * 0.5, 28 * TILE)
	add_child(d)
	if GameState.door_arrival == d.door_id:
		hero.position = d.position
		GameState.door_arrival = &""
	# Run 13 C (last wave): the rain tower, three screens high, for the rain tilt
	var t: RoomDoor = RoomDoor.new()
	t.name = "Door_tower"
	t.door_id = &"tower"
	t.target_scene = "res://rooms/test/rain_tower.tscn"
	t.target_door = &"lab"
	t.mood = Color("4666e0")
	t.title = "rain tower"
	t.plate_row = 1
	t.position = Vector2(55 * TILE + TILE * 0.5, 28 * TILE)
	add_child(t)
	d = t
	if GameState.door_arrival == d.door_id:
		hero.position = d.position
		GameState.door_arrival = &""


## Coming back through a door puts the hero at the door he left by (GameState.door_arrival).
func _arrive_by_door() -> void:
	if GameState.door_arrival != &"" and doors.has(GameState.door_arrival):
		hero.position = doors[GameState.door_arrival].position
	GameState.door_arrival = &""


## Every rectangle of 'X' cells in the map is one cracked wall (the first free cell is its top-left corner).
func _build_walls() -> void:
	var done: Dictionary[Vector2i, bool] = {}
	var cells: Array[Vector2i] = []
	cells.assign(_wall_cells.keys())
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c: Vector2i in cells:
		if done.has(c):
			continue
		var w: int = 1
		while _wall_cells.has(c + Vector2i(w, 0)) and not done.has(c + Vector2i(w, 0)):
			w += 1
		var h: int = 1
		while _wall_cells.has(c + Vector2i(0, h)) and not done.has(c + Vector2i(0, h)):
			h += 1
		for dy: int in h:
			for dx: int in w:
				done[c + Vector2i(dx, dy)] = true
		var wall: CrackedWall = CrackedWall.new()
		wall.name = "CrackedWall%d" % walls.size()
		wall.size_px = Vector2i(w * TILE, h * TILE)
		wall.position = Vector2(float(c.x * TILE) + float(w * TILE) * 0.5, float((c.y + h) * TILE))
		add_child(wall)
		walls.append(wall)


func _platform(at: Vector2, travel: Vector2i, lift: bool = false) -> void:
	var p: MovingPlatform = MovingPlatform.new()
	p.wait_for_rider = lift
	p.step_px = 2 if lift else 1
	p.position = at.round()
	p.travel_px = travel
	p.size_px = Vector2i(TILE * 2, 8)
	add_child(p)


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
