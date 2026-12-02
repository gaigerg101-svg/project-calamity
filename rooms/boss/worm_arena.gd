extends Node2D
## The Veinwyrm's arena (Run 03 B4): a tall shaft (48 x 34 tiles) in the vein under the academy cliff. A deep floor of stone for the worm to
## tunnel in (8 tiles), three tiers of one-way scaffold planks (64, 128 and 192 px above the floor), four grapple rings high up, and a low
## stone ledge on the right where the worm rests its chin in the plea. The hero comes in from the door on the left.
## Door: back to the room the hero came from. If the plea was already answered (GameState.worm_result) the arena holds an empty hole and no fight.
## Hero death: the fight starts again after a moment (the scene reloads). F2 > WORM tunes the fight.

const W: int = 48
const H: int = 34
const FLOOR_ROW: int = 26
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const RESTART_F: int = 110  ## frames after the hero's death before the fight starts over
const RING_CELLS: Array[Vector2i] = [Vector2i(11, 11), Vector2i(36, 11), Vector2i(24, 7), Vector2i(24, 15)]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var worm: Veinwyrm
var bar: BossBar
var door: RoomDoor
var rect: Rect2 = Rect2()
var menu: PlaytestMenu
var ui: CanvasLayer
var rings: Array[GrappleRing] = []
var built: Dictionary = {}
var _dead_f: int = -1
var _frame: int = 0
var _plea_at: int = -1  ## tape: the physics frame at which the worm is brought down to its plea (worm_plea_at)
var _p2_at: int = -1  ## tape: the physics frame at which its phase-2 break-out starts (worm_p2_at)


## The map: '#' stone, '-' one-way plank, 'P' the hero, '1' the door, 'B' the worm, 'O' a grapple ring (the centre of its cell).
static func rows() -> PackedStringArray:
	var g: Array = []
	for y: int in H:
		var row: Array = []
		for x: int in W:
			row.append(".")
		g.append(row)
	for y: int in H:
		for x: int in W:
			if x < 2 or x >= W - 2 or y < 2 or y >= FLOOR_ROW:
				(g[y] as Array)[x] = "#" if (x < 2 or x >= W - 2 or y < 2 or y >= FLOOR_ROW) else "."
	# the scaffold: three tiers of planks
	for x: int in range(8, 16):
		(g[22] as Array)[x] = "-"
	for x: int in range(32, 40):
		(g[22] as Array)[x] = "-"
	for x: int in range(18, 30):
		(g[18] as Array)[x] = "-"
	for x: int in range(6, 12):
		(g[14] as Array)[x] = "-"
	for x: int in range(36, 42):
		(g[14] as Array)[x] = "-"
	# the ledge on the right (the chin rests on it)
	for x: int in range(40, 46):
		for y: int in range(24, 26):
			(g[y] as Array)[x] = "#"
	(g[25] as Array)[4] = "1"
	(g[25] as Array)[12] = "P"
	(g[25] as Array)[30] = "B"
	for c: Vector2i in RING_CELLS:
		(g[c.y] as Array)[c.x] = "O"
	var out: PackedStringArray = PackedStringArray()
	for y: int in H:
		out.append("".join(PackedStringArray(g[y] as Array)))
	return out


func _ready() -> void:
	_backdrop()
	built = RoomKit.build(self, rows(), hero)
	rect = built["rect"]
	hero.position = built["start"]
	var marks: Dictionary = built["marks"]
	_door(marks)
	_rings(marks)
	_worm(marks)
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
	bar.boss = worm
	bar.title = "THE VEINWYRM"
	ui.add_child(bar)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if GameState.worm_result != &"":
		worm.set_done(GameState.worm_result)
	if Bridge.playing:
		apply_tape(Bridge.tape)


## Tape keys for proofs and tests: spawn [x, y] (the hero), worm_queue ["arch", "vine_whip", ...] (move ids of data/bosses/worm.json) (its next moves, in order), worm_hp_pct (its health),
## worm_phase2 (true: start in phase 2), worm_p2_at / worm_plea_at (frame: the break-out / the plea starts), worm_intro (frames before it wakes).
func apply_tape(t: Dictionary) -> void:
	if t.has("spawn"):
		var sp: Array = t["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(t.get("facing", 1))
		cam.reset()
	if t.has("worm_intro"):
		worm.intro_f = int(t["worm_intro"])
	if t.has("worm_queue"):
		for a: Variant in (t["worm_queue"] as Array):
			worm.forced_queue.append(StringName(String(a)))
	if bool(t.get("worm_phase2", false)):
		worm.phase = 2
		worm.health.hp = mini(worm.health.hp, worm.phase2_hp)
	if t.has("worm_plea_at"):
		_plea_at = int(t["worm_plea_at"])
	if t.has("worm_p2_at"):
		_p2_at = int(t["worm_p2_at"])
	if t.has("worm_hp_pct"):
		worm.health.hp = clampi(roundi(float(worm.health.max_hp) * float(t["worm_hp_pct"]) / 100.0), worm.plea_hp, worm.health.max_hp)
		worm._check_thresholds()


## A dark brick wall for the vein (behind everything: the worm is drawn above it and under the tiles).
func _backdrop() -> void:
	var img: Image = RoomKit.brick_wall(W * 16, H * 16)
	var spr: Sprite2D = Sprite2D.new()
	spr.name = "Backdrop"
	spr.texture = ImageTexture.create_from_image(img)
	spr.centered = false
	spr.z_index = -20
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
	move_child(spr, 0)


func _door(marks: Dictionary) -> void:
	if not marks.has("1"):
		return
	door = RoomDoor.new()
	door.name = "Door_back"
	door.door_id = &"back"
	door.target_scene = GameState.last_room if GameState.last_room != "" else LAB_SCENE
	door.target_door = GameState.last_door if GameState.last_door != &"" else &"worm"
	door.mood = Color("e8823a")
	door.title = "back"
	door.position = (marks["1"] as Array)[0]
	add_child(door)


func _rings(marks: Dictionary) -> void:
	if not marks.has("O"):
		return
	for p_var: Variant in (marks["O"] as Array):
		var p: Vector2 = p_var
		var ring: GrappleRing = GrappleRing.new()
		ring.name = "Ring%d_%d" % [int(p.x), int(p.y)]
		ring.position = p - Vector2(0.0, 8.0)
		add_child(ring)
		rings.append(ring)


func _worm(marks: Dictionary) -> void:
	worm = Veinwyrm.new()
	worm.name = "Veinwyrm"
	worm.floor_y = float(FLOOR_ROW * 16)
	var at: Vector2 = (marks["B"] as Array)[0] if marks.has("B") else Vector2(488.0, worm.floor_y)
	worm.position = Vector2(at.x, worm.floor_y)
	worm.solid = built["solid"]
	worm.bounds = Vector2(rect.position.x + 64.0, rect.end.x - 64.0)
	worm.plea_rest = Vector2(43.0 * 16.0 + 8.0, 24.0 * 16.0 - 14.0)
	add_child(worm)


func _physics_process(_delta: float) -> void:
	_frame += 1
	var busy: Array[StringName] = [&"plea", &"plea_in", &"kill", &"spare", &"done"]
	if _plea_at >= 0 and _frame == _plea_at and worm.state not in busy:
		worm.health.hp = worm.plea_hp
		worm._check_thresholds()
	if _p2_at >= 0 and _frame == _p2_at and worm.phase == 1 and worm.state not in busy:
		worm.pending_phase2 = true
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
	env.glow_intensity = 0.8
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
