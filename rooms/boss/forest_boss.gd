extends Node2D
## Run 28 lane B: the Sapheart's arena, the Greatwood's foot at the end of the Ichor Forest. One screen (640 x 360), a fixed camera (nothing
## comes from off screen), one floor at y 320, two root shelves 56 px up (tops at y 264, x 152-232 and 408-488: a plain jump), the trunk on
## the right running off the top with the heart hanging in front of its hollow (x 470, y 150). W paints the look (art/arenas/forest/arena_*.png,
## agreed by message: back, mid, play, emit, fg; all 640 x 360, screen-fixed); until those files exist the room is a greybox.
## No door (Run 28: its plate read as gold in the frames; Esc > BACK TO LAB leaves a boss room). From the Forest's road the choice leads on to
## the Cairnspire card (ForestRoute.to_card, W's hook). A finished fight (GameState.sapheart_result) holds the heart still.
## Hero death: the fight starts again after a moment (the scene reloads). F2 BOSSES > FOREST BOSS.

const W: int = 40
const H: int = 23
const FLOOR_ROW: int = 20
const SHELF_DY: float = 8.0  ## the one-way tiles sit at row 16 (y 256) and are moved down 8 px: their tops at y 264 (56 px up)
const SHELF_DX: float = 8.0  ## and right 8 px: x 152-232 and 408-488 (W's art)
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const ART_DIR: String = "res://art/arenas/forest/"
const RESTART_F: int = 110
const BG: Color = Color("12242f")
const BG_FAR: Color = Color("193340")
const TRUNK: Color = Color("1a1526")
const TRUNK_EDGE: Color = Color("2e2742")
const HOLLOW: Color = Color("0b0912")
## Run 30 F item 3 (GG note 24: "no single-screen arenas"; F2 WORLD > R30 SAPHEART WIDE, ON): the arena is 2 x 1.5 screens (x -320..960,
## y -180..360: the old screen is its middle, so the Sapheart's own numbers keep their meaning), root ledges on snapped trunks at three
## heights (tools/r30/f_arena_wide.py draws them; the same list), the camera following him inside it. OFF: Run 29's one screen exactly.
const WIDE_ROW: StringName = &"r30f_sapheart_wide"
const WIDE_DIR: String = "res://art/arenas/forest/sapheart_wide/"
const WIDE_RECT: Rect2 = Rect2(-320.0, -180.0, 1280.0, 540.0)
## Run 32 L (GG: "platform hitboxes just get cut off"): each branch as wide as its drawing (tools/r32/collide_from_art.py snap; was 7-11 px short each side).
const WIDE_PLATFORMS: Array[Rect2] = [Rect2(-257, 264, 101, 8), Rect2(142, 264, 101, 8), Rect2(399, 264, 100, 8), Rect2(799, 264, 100, 8),
	Rect2(-150, 196, 97, 8), Rect2(695, 196, 101, 8), Rect2(-279, 128, 100, 8), Rect2(821, 128, 100, 8)]
const WIDE_START: Vector2 = Vector2(-270.0, 320.0)
const WIDE_REST: Vector2 = Vector2(320.0, 148.0)  ## the heart hangs in the middle, from the canopy (172 px over the floor: a jump-attack reaches it, as Run 29)
const WIDE_ANCHORS: Array[Vector2] = [Vector2(250.0, -60.0), Vector2(330.0, -72.0), Vector2(404.0, -56.0)]  ## into the canopy gloom (on screen whenever the camera rises; stubs ending in mid-air read worse)  ## in the canopy band the camera shows (the B1 critic: tubes from off screen)
var wide: bool = false
var ledge_bodies: Array[StaticBody2D] = []  ## Run 31 B: one body per WIDE_PLATFORMS rect (same order)
## The approach (GG note 22, beat 12): no bars, no zoom. He is held; the camera pans up the Greatwood to the heart in the canopy; it beats
## twice (its slit opens crimson, a 1 px shake each); roots tear out of the floor (2 px shake, bark rubble); the camera pans home; the fight
## starts. Desire's line (S: sap_before) over it. Ticks from the room's first.
const APPROACH_F: int = 250
const APPROACH_BEATS: Array[int] = [104, 134]
const APPROACH_TEAR: int = 168
var approach_f: int = -1
## The after-moment (GG note 7, beat 12): Desire's line on what he did (sap_kill / sap_spare), his own thought (mono_kill / mono_spare),
## then Desire's gift (sap_gift) WITH the double jump (Kit.unlock(&"double_jump")): a 1 px shake, the heart's spot as its source; S's
## KitMoment shows the JUMP TWICE cap. The road goes on (go_on) a breath after the gift's line, never before it.
var _result: StringName = &""
var _after_at: Array[int] = []  ## the after-moment's ticks: [desire's line, his thought, the gift, the road on]
var after_log: Array[String] = []  ## tests
var approach_log: Array[String] = []  ## tests: "pan", "beat", "tear", "home", "go"


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", WIDE_ROW, "R30 SAPHEART WIDE", "ON (Run 30 F, GG notes 22-24): the Sapheart's arena 2 screens wide and 1.5 high, cut from the Forest's own painting (the trunks rise into the canopy's gloom), root ledges grown from snapped trunks at three heights, the camera following him inside it; the heart hangs in the middle from the canopy. OFF: Run 29's one screen", true)


static func wide_on() -> bool:
	return F2Tunables.get_b(WIDE_ROW, true) and ResourceLoader.exists(WIDE_DIR + "arena_back.png")

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var boss: Sapheart
var bar: BossBar
var door: RoomDoor
var rect: Rect2 = Rect2()
var menu: PlaytestMenu
var ui: CanvasLayer
var built: Dictionary = {}
var art_layers: Array[Sprite2D] = []
var _dead_f: int = -1
var from_route: bool = false  ## the Forest's far edge brought him here (F2 R28 FOREST BOSS ON): after the choice the road goes on to the card
var _over_f: int = -1
const ROUTE_SCRIPT: String = "res://game/world/forest/forest_route.gd"
const AFTER_F: int = 150  ## ticks after the kill or spare before the road goes on


static func rows() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for y: int in H:
		var row: String = ""
		for x: int in W:
			var c: String = "."
			if x < 2 or x >= W - 2 or y >= FLOOR_ROW:
				c = "#"
			if y == 16 and ((x >= 9 and x <= 13) or (x >= 25 and x <= 29)):
				c = "-"
			if y == FLOOR_ROW - 1 and x == 7:
				c = "P"
			row += c
		out.append(row)
	return out


func _ready() -> void:
	Sapheart.register_f2()
	RotSerpent.register_r36()
	register_f2()
	wide = wide_on()
	built = RoomKit.build(self, rows(), hero)
	rect = built["rect"]
	if wide:
		_build_wide()
	var oneway: TileMapLayer = built["oneway"] as TileMapLayer
	if oneway != null:
		oneway.position = Vector2(SHELF_DX, SHELF_DY)
	hero.position = WIDE_START if wide else built["start"]
	_backdrop()
	_build_rig()
	_motes()
	BossArenaLight.build(self)  # Run 36 L (F2 WORLD > R36 DARK GLOW): a cool moon column + dark, readable pictures, the wounds as the warm sources
	_door(built["marks"] as Dictionary)
	# the road brought him here only if ForestRoute.leave sent him (its log ends in "boss"); the boss select, a lab door or a tool never does
	from_route = Sapheart.enabled() and not ForestRoute.log.is_empty() and ForestRoute.log[ForestRoute.log.size() - 1] == "boss"
	_boss()
	# R52 begin
	if JoinInk.row_on("forest") and from_route:
		JoinInk.warm(ShowcaseRoute.JOIN_SCENE)  # J-03: the climb out decodes while he fights (R52 FOREST ROOMS)
	# R52 end
	if wide and GameState.sapheart_result == &"" and not Bridge.playing and not R35Move.skip_approach():
		R35Move.approach_played()  # Run 35 M (item 7, R35 FORGIVING): once per road; a death reloads the room and the fight starts at once
		approach_f = 0
		boss.intro_f = APPROACH_F
		boss.beat_at.assign(APPROACH_BEATS)
		# R58B begin: R58 BOSS STANDARD: the entrance in 3 s (180 ticks, was 250): the same beats, pans and breach, each at 0.72 of its tick
		if R58Scope.boss_std() and RotSerpent.on():
			boss.intro_f = r58b_t(APPROACH_F)
			var bt: Array[int] = []
			for b0: int in APPROACH_BEATS:
				bt.append(r58b_t(b0))
			boss.beat_at.assign(bt)
		# R58B end
	boss.fight_over.connect(func(r: StringName) -> void:
		_over_f = 0
		_result = r)
	if wide and GroundFog.enabled():  # Run 30 F: the Forest's floor fog in the wide arena too (it parts round him)
		var fog: GroundFog = GroundFog.new()
		fog.name = "GroundFog"
		fog.x_from = WIDE_RECT.position.x
		fog.x_to = WIDE_RECT.end.x
		fog.floor_y = 320.0
		fog.fog_color = ForestRoom.FOG_COLOR
		fog.alphas = ForestRoom.FOG_ALPHAS
		add_child(fog)
		var lv: FallingLeaves = (load(ForestRoom.LEAVES_SCENE) as PackedScene).instantiate() as FallingLeaves
		lv.name = "Leaves"
		lv.position = Vector2(WIDE_RECT.position.x, WIDE_RECT.position.y + 60.0)
		lv.size = Vector2(WIDE_RECT.size.x, 400.0)
		lv.count = 28
		add_child(lv)
		var motes: Node = get_node_or_null(^"Motes")
		if motes != null:
			motes.queue_free()  # the leaves replace the spore motes (one ambient layer, not two)
	if wide:
		cam.set_boss_focus(boss, 0.35)  # Run 30 F: the wide arena frames him and the heart (the swing's arc stays on screen)
	var rr: Rect2 = WIDE_RECT if wide else Rect2(0, 0, 640, 360)
	cam.room_rect = rr
	cam.limit_left = int(rr.position.x)
	cam.limit_top = int(rr.position.y)
	cam.limit_right = int(rr.end.x)
	cam.limit_bottom = int(rr.end.y)
	hero.kill_y = rect.end.y + 32.0
	if GameState.door_arrival != &"" and door != null:
		hero.position = door.position + Vector2(24.0, 0.0)
	GameState.door_arrival = &""
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	Events.hero_died.connect(func(_p: Vector2) -> void: _dead_f = 0)
	ui = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	# R58B begin: R58 BOSS STANDARD: the Rot Serpent's bar is R57BossBar (its phase line as a stage mark, the plea's empty bar and blinking sliver); no parts
	if R58Scope.boss_std() and RotSerpent.on():
		var b57: R57BossBar = R57BossBar.new()
		b57.part_ids = []
		bar = b57
	else:
		bar = BossBar.new()
	# R58B end
	bar.boss = boss
	bar.title = RotSerpent.title() if RotSerpent.on() else String(Sapheart.data().get("name", "THE SAPHEART"))
	ui.add_child(bar)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if GameState.sapheart_result != &"":
		boss.set_done(GameState.sapheart_result)
	if Bridge.playing:
		apply_tape(Bridge.tape)
	# R53 begin
	R53Overlay.apply(self, "sapheart", "arena")  # Run 53 lead: the one R53 loader (BEGIN rows only here: R53Scope)
	# R53 end


## Tape keys (proofs, tests): spawn [x, y], boss_queue [move ids], boss_intro (ticks), boss_hp_pct.
func apply_tape(t: Dictionary) -> void:
	if t.has("spawn"):
		var sp: Array = t["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(t.get("facing", 1))
		cam.reset()
	if t.has("boss_intro"):
		boss.intro_f = int(t["boss_intro"])
	if t.has("boss_queue"):
		boss.opening_left.clear()
		for a: Variant in (t["boss_queue"] as Array):
			boss.forced_queue.append(StringName(String(a)))
	if t.has("boss_hp_pct"):
		boss.health.hp = clampi(roundi(float(boss.health.max_hp) * float(t["boss_hp_pct"]) / 100.0), 1, boss.health.max_hp)


## W's painted layers when they exist (screen-fixed, 640 x 360: the camera never moves), else a greybox: a dark wall, the trunk on the right
## running off the top with its hollow behind the heart, a slightly lighter far band. Nothing scaled; whole pixels.
func _backdrop() -> void:
	ShowcaseRoute.register_f2()  # Run 29 W: F2 WORLD > R29 SAPHEART ARENA (also registered at the title)
	var dir: String = ShowcaseRoute.arena_dir() if ShowcaseRoute.arena_dir() != "" else ART_DIR  # Run 29 W: the painted bands (ON) or Run 28's
	if wide:
		dir = WIDE_DIR
	var have_art: bool = ResourceLoader.exists(dir + "arena_back.png")
	if have_art:
		var z: Dictionary[String, int] = {"arena_back": -30, "arena_mid": -25, "arena_play": -6, "arena_emit": -24, "arena_fg": 40}
		for n: String in z.keys():
			if not ResourceLoader.exists(dir + n + ".png"):
				continue
			var s: Sprite2D = Sprite2D.new()
			s.name = "Art_" + n
			s.texture = load(dir + n + ".png") as Texture2D
			if wide and n == "arena_fg" and Sapheart.r31_on() and ResourceLoader.exists(dir + "arena_fg31.png"):
				s.texture = load(dir + "arena_fg31.png") as Texture2D  # Run 31 B (screenshot 19): without the two cut-off slabs at its edges
			s.centered = false
			s.z_index = z[n]
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if wide:
				s.position = WIDE_RECT.position
			if n == "arena_emit":
				s.self_modulate = Color(1.5, 1.5, 1.5, 1.0)
			add_child(s)
			art_layers.append(s)
		for k: String in ["solid", "oneway"]:
			var l: TileMapLayer = built.get(k) as TileMapLayer
			if l != null and ResourceLoader.exists(dir + "arena_play.png"):
				l.self_modulate = Color(1, 1, 1, 0)  # the painted floor and shelves are the look; the tiles stay the collision
		return
	var img: Image = Image.create(640, 360, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	img.fill_rect(Rect2i(0, 200, 640, 120), BG_FAR)
	img.fill_rect(Rect2i(512, 0, 128, 320), TRUNK)
	img.fill_rect(Rect2i(512, 0, 2, 320), TRUNK_EDGE)
	img.fill_rect(Rect2i(440, 96, 76, 112), HOLLOW)  # the hollow behind the heart
	img.fill_rect(Rect2i(500, 96, 20, 112), HOLLOW)
	var spr: Sprite2D = Sprite2D.new()
	spr.name = "Greybox"
	spr.texture = ImageTexture.create_from_image(img)
	spr.centered = false
	spr.z_index = -30
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
	move_child(spr, 0)


## The wide arena's solids: the one-screen tiles go (their floor and walls were 640 wide), a floor across 1280, two walls, the root ledges.
func _build_wide() -> void:
	for k: String in ["solid", "oneway"]:
		var l: TileMapLayer = built.get(k) as TileMapLayer
		if l != null:
			l.queue_free()
		built[k] = null
	rect = WIDE_RECT
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "WideSolids"
	body.collision_layer = Actor.L_WORLD
	for r: Rect2 in [Rect2(WIDE_RECT.position.x - 40.0, 320.0, WIDE_RECT.size.x + 80.0, 80.0), Rect2(WIDE_RECT.position.x - 32.0, WIDE_RECT.position.y - 200.0, 32.0, 640.0), Rect2(WIDE_RECT.end.x, WIDE_RECT.position.y - 200.0, 32.0, 640.0)]:
		_shape(body, r, false)
	add_child(body)
	ledge_bodies.clear()
	for r: Rect2 in WIDE_PLATFORMS:
		var b: StaticBody2D = StaticBody2D.new()
		b.collision_layer = Actor.L_ONEWAY
		b.add_to_group(&"oneway")
		_shape(b, r, true)
		add_child(b)
		ledge_bodies.append(b)


func _shape(b: StaticBody2D, r: Rect2, oneway: bool) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.one_way_collision = oneway
	cs.position = r.position + r.size * 0.5
	b.add_child(cs)


func _door(marks: Dictionary) -> void:
	if not marks.has("1"):
		return
	door = RoomDoor.new()
	door.name = "Door_back"
	door.door_id = &"back"
	door.target_scene = GameState.last_room if GameState.last_room != "" else LAB_SCENE
	door.target_door = GameState.last_door if GameState.last_door != &"" else &"forest_boss"
	door.mood = Color("3b666a")
	door.title = "back"
	door.position = (marks["1"] as Array)[0]
	add_child(door)


func _boss() -> void:
	if RotSerpent.on():  # Run 36 B (F2 R36 FOREST BOSS, ON): the rot-root serpent; OFF = the Sapheart below, exactly as before
		boss = RotSerpent.new()
		boss.name = "RotSerpent"
		boss.rest = Vector2(320.0, float(FLOOR_ROW * 16) - 30.0)
	else:
		boss = Sapheart.new()
		boss.name = "Sapheart"
	boss.floor_y = float(FLOOR_ROW * 16)
	boss.bounds = Vector2(32.0, 608.0)
	if wide:
		boss.bounds = Vector2(WIDE_RECT.position.x + 32.0, WIDE_RECT.end.x - 32.0)
		if not RotSerpent.on():
			boss.rest = WIDE_REST
		else:
			boss.rest = Vector2((WIDE_RECT.position.x + WIDE_RECT.end.x) * 0.5, float(FLOOR_ROW * 16) - 30.0)  # the serpent comes up in the arena's middle
		boss.anchors = WIDE_ANCHORS.duplicate()
		boss.canopy_y = WIDE_RECT.position.y + 30.0
		boss.top_y = WIDE_RECT.position.y
		boss.wide = true
		boss.ledges.assign(WIDE_PLATFORMS)  # Run 31 B: the withering ledge turns one of these off for a while
		boss.ledge_bodies.assign(ledge_bodies)
	add_child(boss)


func _after_tick() -> void:
	# R58F begin
	if R58Flow.after_fight_on():  # Run 58 F (FEEL > R58 FLOW): each step after the choice comes when its line is gone (read, or skipped with a press), not after a fixed wait
		_r58f_pull_steps()
	# R58F end
	if _over_f == 40:
		_after_at = [40]
		var killed: bool = _result == &"killed"
		after_log.append("desire")
		var s1: float = ForestLevel.say("sap_kill" if killed else "sap_spare", hero)
		_after_at.append(40 + roundi(maxf(s1, 2.0) * 60.0) + 20)
	if _after_at.size() == 2 and _over_f == _after_at[1]:
		after_log.append("thought")
		var s2: float = ForestLevel.say("mono_kill" if _result == &"killed" else "mono_spare", hero)
		_after_at.append(_over_f + roundi(maxf(s2, 2.0) * 60.0) + 20)
	if _after_at.size() == 3 and _over_f == _after_at[2]:
		after_log.append("gift")
		Kit.unlock(&"double_jump", boss.global_position)
		cam.shake(1, 8)
		var s3: float = ForestLevel.say("sap_gift", hero)
		_after_at.append(_over_f + roundi(maxf(s3, 2.0) * 60.0) + 60)
	# R61B begin
	if _r61b_hook_given and not _r61b_hook_used and is_instance_valid(_r61b_ring) and _r61b_ring.reached:
		_r61b_hook_used = true
		after_log.append("hook_used")
	if _after_at.size() == 4 and _over_f == _after_at[3] and _r61b_hold_road():
		_after_at[3] = _over_f + 1  # the road waits (WORLD > R61 ROUTE: the grapple's first safe use here, in the cleared arena)
		return
	# R61B end
	if _after_at.size() == 4 and _over_f == _after_at[3]:
		after_log.append("road")
		if from_route and not Bridge.playing:
			go_on()


# R61B begin
var _r61b_hook_given: bool = false
var _r61b_hook_used: bool = false
var _r61b_hook_until: int = -1
var _r61b_ring: R61BHookRing = null
const R61B_HOOK_WAIT_F: int = 900  ## at most 15 s for the first swing before the road goes on (it goes on 1 s after he hangs on the ring)
const R61B_RING_ANCHOR: Vector2 = Vector2(330.0, -72.0)  ## WIDE_ANCHORS[1]: the canopy root the cord hangs from
const R61B_RING_AT: Vector2 = Vector2(330.0, 60.0)  ## 260 px over the floor (320): no jump reaches it; the hook (300) does


## Run 61 B (N17, GG 1 Dec: "you should unlock grapple after wood snake boss"; WORLD > R61 ROUTE): after the double jump's gift, the grapple is
## GIVEN here (Kit.unlock: its HOOK cap and the unlock beat; Chain.grant: E works in the chain), a hook ring lowers on a cord from the canopy
## over the arena's middle, where no jump reaches, and the road waits for the first swing onto it (a safe use: the fight is over), or 15 s.
## The Snow's hook shrine then finds it owned and is a practice place (SnowShrine.taken from Kit.has). OFF: false (the road goes on as in
## Run 60; the grapple comes at the Snow's shrine).
func _r61b_hold_road() -> bool:
	if not R61Scope.route():
		return false
	if not _r61b_hook_given:
		_r61b_hook_given = true
		after_log.append("hook_given")
		Kit.unlock(&"grapple", hero.global_position if hero != null else boss.global_position)
		Chain.grant(&"grapple")
		_r61b_ring = R61BHookRing.new()
		_r61b_ring.name = "R61BHookRing"
		_r61b_ring.anchor = R61B_RING_ANCHOR
		_r61b_ring.rest = R61B_RING_AT
		_r61b_ring.hero = hero
		add_child(_r61b_ring)
		_r61b_hook_until = _over_f + R61B_HOOK_WAIT_F
		return true
	if _r61b_hook_used:
		_r61b_hook_until = mini(_r61b_hook_until, _over_f + 60)
	return _over_f < _r61b_hook_until
# R61B end


func _approach_tick() -> void:
	if approach_f < 0:
		return
	var t: int = approach_f
	approach_f += 1
	# R58B begin: the 3 s entrance: the timeline read at 1 / 0.72 speed (every beat at its own scaled tick, each once)
	if R58Scope.boss_std() and RotSerpent.on():
		t = r58b_untick(t)
		if t < 0:
			return
	# R58B end
	if t == 0:
		hero.input.set_lock(&"sapheart_approach", true)
		ForestLevel.say("sap_before", hero)
	elif t == 30:
		approach_log.append("pan")
		cam.beat_pan(Vector2i(roundi(boss.rest.x), roundi(boss.rest.y + 40.0)), 64)  # up the trunk to the heart in the canopy
	elif t in APPROACH_BEATS:
		approach_log.append("beat")
		cam.shake(1, 6)
	elif t == APPROACH_TEAR:
		approach_log.append("tear")
		cam.shake(2, 14)
		for x: float in [boss.rest.x - 150.0, boss.rest.x - 40.0, boss.rest.x + 90.0]:
			R29Fx.spawn(get_tree(), &"r29f_log_land", Vector2(x, 320.0), 1)
	elif t == APPROACH_TEAR + 30:
		approach_log.append("home")
		cam.beat_pan_home(40)
	elif t == APPROACH_F - 6:
		approach_log.append("go")
		cam.beat_end()
		hero.input.set_lock(&"sapheart_approach", false)
		approach_f = -1


func _physics_process(_delta: float) -> void:
	_approach_tick()
	if _over_f >= 0:
		_over_f += 1
		if wide:
			_after_tick()
		elif _over_f == AFTER_F and from_route and not Bridge.playing:
			go_on()
	if _dead_f >= 0:
		_dead_f += 1
		# R59F begin
		if _dead_f == R58Flow.restart_f(RESTART_F) - ChainVeil.R59_CLOSE_F and not Bridge.playing:  # Run 59 F (N12): the ink comes down over the 16 ticks before the reload (the reload's tick unchanged); FEEL > R59 FADES OFF: nothing
			ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
		# R59F end
		if _dead_f >= R58Flow.restart_f(RESTART_F) and not Bridge.playing:  # R58F: 60 ticks with FEEL > R58 FLOW (R58Flow), 110 OFF
			GameState.door_arrival = &""
			get_tree().reload_current_scene.call_deferred()


## The road goes on after the choice (W's hook, by message): ForestRoute.to_card closes the ink, shows "Cairnspire" and goes to the chain's rooms.
## Called by path so this room parses before W's route lands in main.
func go_on() -> bool:
	if not ResourceLoader.exists(ROUTE_SCRIPT):
		return false
	ForestRoute.log.append("boss_done")  # the road's hand-off is spent: a later boss-select visit never leaves to the card
	var s: GDScript = load(ROUTE_SCRIPT) as GDScript
	for m: Dictionary in s.get_script_method_list():
		if String(m.get("name", "")) == "to_card":
			s.call(&"to_card", get_tree())
			return true
	return false


## The room's light (W's Forest pattern, the critic: "light lands"): a LightRig with the ambient left on the pictures (the danger marks never
## dim), no back wall, his 1 px rim in the shafts' pale teal from the canopy's side. The heart's slit and the sap lance are glow sources
## (game/bosses/forest/glow_source.gd): a dim red-amber at rest, crimson on the trunk, the floor and his body when it opens or fires.
func _build_rig() -> void:
	var rig: LightRig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	rig.hero_rim = Color("8ab8a8")
	rig.rim_color = Color("8ab8a8")
	rig.hero_rim_strength = 1.0
	rig.key_dir = Vector2(-0.22, -1.0)
	add_child(rig)


## Ambient motion (the look rules; the critic: "falling spores"): dull spores drifting down through the arena, 1 x 2 px, moss-teal, a slow
## sway; never round, never bright (well under the danger colours), in front of the far layers and behind the fighters.
func _motes() -> void:
	var m: Node2D = Node2D.new()
	m.name = "Motes"
	m.z_index = -5
	m.set_script(MOTES_SCRIPT)
	add_child(m)


const MOTES_SCRIPT: Script = preload("res://rooms/boss/forest_boss_motes.gd")


# ------------------------------------------------------------------ the walkthrough's hook (W's WalkForest calls this every tick)
var _bt: int = 0


## The walk plays the fight like a person in a hurry (god mode and DAMAGE x10 are on in the walk): it walks under the heart, jumps and
## swings at it, and at the end strikes the fallen heart (the kill); the arena then sends the road on to the card by itself (go_on).
func bot_tick(_bot: Node = null) -> void:
	_bt += 1
	if boss == null or hero == null or not is_instance_valid(boss):
		return
	hero.input.mouse_override = boss.global_position + Vector2(0.0, 30.0)
	if boss.state in [&"kill", &"spare", &"done"]:
		# the fight is over: he walks to and fro in the open middle until the road takes him on (the walk fails on 3 s standing still)
		Input.action_release(&"attack_a")
		Input.action_release(&"jump")
		var to_right: bool = (_bt / 50) % 2 == 0
		Input.action_release(&"move_left" if to_right else &"move_right")
		Input.action_press(&"move_right" if to_right else &"move_left")
		return
	var target_x: float = boss.global_position.x - 36.0
	var dx: float = target_x - hero.global_position.x
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	if absf(dx) > 8.0:
		Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
	if boss.state == &"plea":
		if _bt % 6 < 2:
			Input.action_press(&"attack_a")
		else:
			Input.action_release(&"attack_a")
		Input.action_release(&"jump")
		return
	if _bt % 40 < 14 and absf(dx) < 60.0:
		Input.action_press(&"jump")
	else:
		Input.action_release(&"jump")
	if _bt % 4 < 2:
		Input.action_press(&"attack_a")
	else:
		Input.action_release(&"attack_a")


func _bot_release() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"attack_a"]:
		Input.action_release(a)
	if hero != null and is_instance_valid(hero):
		hero.input.mouse_override = null


func _exit_tree() -> void:
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(&"sapheart_approach", false)
	if _bt > 0:
		_bot_release()  # the walk's keys never ride into the next scene


# R58F begin
## Run 58 F: the after-fight steps (Desire's line, his thought, the gift's line, the road) come R58Flow.AFTER_GAP_F ticks after the line
## on screen is gone, instead of max(its listed seconds, 2 s) + 20-60 ticks; the first comes R58Flow.AFTER_FIRST_F ticks after the
## choice (was 40). The lines and their words are the same; a player who reads waits for each, one who presses moves on.
func _r58f_pull_steps() -> void:
	if _over_f >= 0 and _over_f < 40 and _after_at.is_empty() and _over_f >= R58Flow.AFTER_FIRST_F:
		_over_f = 39  # the first step runs on the next tick (_over_f == 40)
		return
	if _after_at.size() >= 2 and _after_at.size() <= 4:
		var nxt: int = int(_after_at[_after_at.size() - 1])
		if _over_f < nxt - R58Flow.AFTER_GAP_F and not StoryLines.busy():
			_after_at[_after_at.size() - 1] = _over_f + R58Flow.AFTER_GAP_F
# R58F end


# R58B begin
## Run 58 lane B (R58 BOSS STANDARD): the Rot Serpent's entrance in 3 s: the approach's 250 ticks read at 0.72 (180), every beat once.
const R58B_K: float = 0.72


static func r58b_t(t: int) -> int:
	return roundi(float(t) * R58B_K)


## The 250-tick timeline's tick that falls on the scaled tick `s` (or -1 when none does: the timeline only acts on its own ticks).
static func r58b_untick(s: int) -> int:
	for t: int in [0, 30, APPROACH_TEAR, APPROACH_TEAR + 30, APPROACH_F - 6] + APPROACH_BEATS:
		if r58b_t(t) == s:
			return t
	return -1
# R58B end
