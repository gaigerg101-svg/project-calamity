class_name TrialsRoom
extends Node2D
## Run 22 lane C: one room of the TRIALS (rooms/trials/trials.gd). The layout and the waves come from data/trials.json (the room at
## `Trials.room_index`; a room opened on its own plays room 0); tools/r22/c_rooms.py draws the same layout, so a picture can never drift from
## its floor. Names and numbers only: no story text.
##
## The room: the hero starts at the left, a wave starts when he passes its `at` and the wave before it is down (the loft's `at: 0` waves
## follow each other: an arena). When the last wave is down the way on opens (a lit door, an arrow); walking through it is `Trials.room_done`.
## A shrine stands before the door in the first two rooms (`shrine_x`): once the room is clear, Q on it opens the Grimoire (spend Ichor).
## Art (F2 DESIRE > ARENA ART turns it off): art/arenas/trials/<id>/{far,mid,play}.png. far and mid are parallax plates (the landing room's
## IntroBackdrop), play is the room's own 1 : 1 picture (floor, platforms, doors, props) drawn behind the hero.

const BG_COLOR: Color = Color(0.07, 0.07, 0.1)
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const ART_DIR: String = "res://art/arenas/trials/%s/%s.png"
const WAVE_GAP_F: int = 45  ## ticks of quiet between a cleared wave and the next
const SWARM_SIZE: int = 6
const ENEMY_SCENES: Dictionary[StringName, String] = {
	&"bloat_hound": "res://game/enemies/bloat_hound/bloat_hound.tscn",
	&"gilt_duelist": "res://game/enemies/gilt_duelist/gilt_duelist.tscn",
	&"gullet_miner": "res://game/enemies/gullet_miner/gullet_miner.tscn",
	&"hollow_acolyte": "res://game/enemies/hollow_acolyte/hollow_acolyte.tscn",
	&"ichor_thrall": "res://game/enemies/ichor_thrall/ichor_thrall.tscn",
	&"lens_warden": "res://game/enemies/lens_warden/lens_warden.tscn",
	&"mote_moth": "res://game/enemies/mote_moth/mote_moth.tscn",
	&"ox_carrier": "res://game/enemies/ox_carrier/ox_carrier.tscn",
	&"thrall_lancer": "res://game/enemies/thrall_lancer/thrall_lancer.tscn",
	&"warded_pilgrim": "res://game/enemies/warded_pilgrim/warded_pilgrim.tscn",
}

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
var room_i: int = 0
var rd: Dictionary = {}
var room_w: float = 1280.0
var floor_y: int = 320
var room_rect: Rect2 = Rect2(0, 0, 1280, 360)
var waves: Array = []
var wave: int = 0  ## waves spawned so far
var spawned: Array[IchorEnemy] = []
var exit_open: bool = false
var left: bool = false
var ticks: int = 0
var clear_f: int = 0  ## ticks the room has stood clear since the last wave
var kills: int = 0
var block_rects: Array[Rect2] = []  ## tests: every solid the room built
var platform_rects: Array[Rect2] = []
var shrine: _Shrine = null
var hooks: Array[Node2D] = []  ## Run 24 C: the room's hook rings (data "hooks": [[x, y], ...]), grapple anchors
var hint: Label = null
var _backdrops: Array[IntroBackdrop] = []
var _warm: Array[Resource] = []
var _warm_art: Array[EnemyArt] = []
var exit_glow: _ExitGlow = null
var unpins: int = 0  ## tests: px-steps an enemy took off the hero (Run 23 C)
## Run 24 C (the balance bot only; 0 in the game): a seed that moves each ground spawn up to SEED_JITTER_PX left or right, so the bot's seeds play
## different rooms (Run 23's critic: seeds 1-3 played identically).
static var spawn_seed: int = 0
const SEED_JITTER_PX: int = 28
## Run 25 C1 (GG: props "layered and not placed accurately"): the rooms re-composed from a props manifest (art/arenas/trials/<id>/props.json,
## tools/r25/c_props_check.py). F2 WORLD > R25 ROOM PROPS OFF = the Run 24 pictures (<layer>_r24.png), kept as they were.
const PROPS_ROW: StringName = &"r25c_room_props"
const SKY_ROW: StringName = &"r26c_yard_sky"  ## Run 26 C: the Yard's far plate without the flat black band and the spires' box (no judge left: OFF)
# R58 begin
const SKY_DEFAULT: bool = true  # R58: ON by default since Run 58 (docs/goal58/OFF_ROWS_READ.md), MIGRATIONS[21]
# R58 end
const POLISH_ROW: StringName = &"r26c_room_polish"  ## Run 26 C: the polished take of a room (<layer>_r26.png + props_r26.json); ON (the blind judge kept all six rooms' takes, 15 Nov)
## Run 25 C4 (Run 24's Q1, the length): the Cistern and the Chapel get one breather (the Loft's raised the bot's deaths: cut) (data "breather": {after, x, heal, gap_f}): when the wave
## `after` is down, the next wave waits gap_f ticks instead of WAVE_GAP_F and a mend mote rests at x (walk over it: +heal HP). F2 WORLD >
## R25 BREATHER OFF = Run 24.
const BREATHER_ROW: StringName = &"r25c_breather"
## Run 25 C (the Run 24 critic: the Gallery's hook ring "reads like a chandelier chain, with nothing that says hook here"): the hook rings read as
## grapple points in the grapple's own sea-green (lane A's ramp). F2 WORLD > R25 HOOK MARK OFF = the Run 24 ring. HOOK_STYLE is the take picked by eye
## of three (proofs/r25/c/hook_pick.png); hook_style_override (>= 0) is for the pick tool only.
const HOOK_ROW: StringName = &"r25c_hook_mark"
const HOOK_STYLE: int = 3  # C picked by eye (A: the chevron too faint; B: its bracket hangs from nothing in the Gallery)
static var hook_style_override: int = -1
var mend: Node2D = null
var _mended: bool = false
var _jit: RandomNumberGenerator = null


func _ready() -> void:
	process_physics_priority = 100  # after the hero and every enemy have moved this tick (the wall guard reads where they ended)
	room_i = clampi(Trials.room_index, 0, maxi(Trials.room_count() - 1, 0))
	rd = Trials.room(room_i)
	room_w = float(rd.get("width", 1280))
	floor_y = int(rd.get("floor_y", 320))
	room_rect = Rect2(0, 0, room_w, 360)
	waves = Trials.waves_for(room_i, Trials.run_no if Trials.active else 0)
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = BG_COLOR
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)
	EnemyFx.register_f2()
	Trials.register_f2()
	TrialsRoom.register_f2()
	_build_art()
	_build_solids()
	_build_air()
	hero.position = Vector2(float(rd.get("start_x", 72)), float(floor_y))
	hero.facing = 1
	hero.kill_y = room_rect.end.y + 48.0
	GameState.door_arrival = &""
	cam.room_rect = room_rect
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(room_w)
	cam.limit_bottom = 360
	cam.reset()
	for b: IntroBackdrop in _backdrops:
		b.cam = cam
	exit_glow = _ExitGlow.new()
	exit_glow.name = "ExitGlow"
	exit_glow.position = Vector2(float(rd.get("exit_x", room_w - 44.0)) + 8.0, float(floor_y))
	exit_glow.z_index = -9
	add_child(exit_glow)
	var hook_key: String = "hooks_r26" if props_on() and polish_on() and rd.has("hooks_r26") else "hooks"  # Run 26 C: rings whose chain crosses no chandelier or banner at the GG stops
	for hv: Variant in (rd.get(hook_key, []) as Array):
		var ha: Array = hv as Array
		var ring: _HookRing = _HookRing.new()
		ring.style = hook_style()
		ring.name = "Hook%d" % hooks.size()
		ring.position = Vector2(float(ha[0]), float(ha[1]))
		ring.z_index = -8
		add_child(ring)
		hooks.append(ring)
	if rd.has("shrine_x"):
		shrine = _Shrine.new()
		shrine.name = "Shrine"
		shrine.room = self
		shrine.position = Vector2(float(rd["shrine_x"]), float(floor_y))
		shrine.z_index = -9
		add_child(shrine)
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	hint = Label.new()
	hint.add_theme_font_override(&"font", DamageNumber.pixel_font())
	hint.add_theme_font_size_override(&"font_size", 16)
	hint.add_theme_color_override(&"font_color", Color("b5b4d0"))
	hint.position = Vector2(170, 4)
	hint.size = Vector2(300, 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hint)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	RelicSet.apply_live_defaults(hero)
	Events.enemy_died.connect(_on_enemy_died)
	Events.hero_died.connect(_on_hero_died)
	Events.hero_respawned.connect(_on_respawned)
	if Bridge.playing and Bridge.tape.has("no_enemies"):
		wave = waves.size()
	if Bridge.playing and Bridge.tape.has("hero_x"):
		hero.position.x = float(Bridge.tape["hero_x"])
	if Trials.active:
		Trials.stage = &"room"
	_reward_altar()  # Run 25 C3: the reward altar's pickup (lane A's node), chain only
	RoomLights.build(self, rd)  # Run 25 (the lead's seam): the room's light (lane L owns RoomLights)
	_open_doors()  # Run 25 (GG's cheat): OPEN DOORS on = the room is clear on entry
	_refresh_hint()
	_preload()
	Trials.on_room_entered(self)  # Run 24 (lane B's seam): in the chain, the checkpoint


## Run 25 C1: the room's F2 rows (setup: the title and every room call it before the menu is built).
static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", HOOK_ROW, "R25 HOOK MARK", "ON (Run 25 C, the Run 24 critic: the hook ring read as a chandelier chain): the rooms' grapple rings are drawn in the grapple's sea-green with a mark that says hook here. OFF: Run 24's steel ring on a chain", true)
	F2Tunables.add_toggle("WORLD", BREATHER_ROW, "R25 BREATHER", "ON (Run 25 C): the Cistern and the Chapel each give one pause mid-room: a longer quiet after a wave and a mend mote resting on the floor (+2 HP when he walks over it). OFF: Run 24 (no healing inside a room)", true)
	F2Tunables.add_toggle("WORLD", PROPS_ROW, "R25 ROOM PROPS", "ON (Run 25 C): fewer props, each once, each on a floor or a ledge, none under a ledge (a props manifest per room, lane L lights it). OFF: the Run 24 rooms' pictures", true)
	F2Tunables.add_toggle("WORLD", SKY_ROW, "R26 YARD SKY", "ON (Run 26 C, the Build 1 critic's worst frame 3): the Yard's sky band fades in softly (no flat near-black band with a hard top edge) and the low-left spires piece with its rectangular backing is gone (far_r26sky.png). Not judged (the run's judge budget was spent): GG's call. OFF: the Run 25 sky", SKY_DEFAULT)  # R58: was false
	F2Tunables.add_toggle("WORLD", POLISH_ROW, "R26 ROOM POLISH", "ON (Run 26 C, GG: \"be honest about asset placement\"): the rooms' placement pass on his frames and the Yard's gate braziers (lane L lights them): every room that has a polished take plays it (<layer>_r26.png, props_r26.json). Needs R25 ROOM PROPS. Kept by the blind judge (Yard, Gallery, Cistern, Loft, Processional). OFF: the Run 25 rooms", true)


static func hook_style() -> int:
	if hook_style_override >= 0:
		return hook_style_override
	return HOOK_STYLE if F2Tunables.get_b(HOOK_ROW, true) else 0


static func breather_on() -> bool:
	return F2Tunables.get_b(BREATHER_ROW, true)


static func props_on() -> bool:
	return F2Tunables.get_b(PROPS_ROW, true)


## The picture suffix of the art that is on ("" = Run 25, "_r24" = ROOM PROPS OFF, "_r26" = R26 ROOM POLISH: a room without that layer falls back to "").
static func art_suffix() -> String:
	if not props_on():
		return "_r24"
	return "_r26" if polish_on() else ""


static func polish_on() -> bool:
	return F2Tunables.get_b(POLISH_ROW, true)


## The props manifest of the art that is on (lane L anchors the room's lights on its `light` entries); "" with ROOM PROPS OFF (Run 24's rooms
## have no manifest: lane L keeps its own list for them).
static func props_path(id: String) -> String:
	if props_on() and polish_on() and FileAccess.file_exists("res://art/arenas/trials/%s/props_r26.json" % id):
		return "res://art/arenas/trials/%s/props_r26.json" % id
	var p: String = "res://art/arenas/trials/%s/props.json" % id
	return p if props_on() and FileAccess.file_exists(p) else ""


## Run 25 C3: the room's reward altar (drawn into play.png at data "reward_x" by tools/r22/c_rooms.py, 16 px tall): in the chain, lane A's pickup
## node goes on its foot point (Chain.add_reward_altar: the item floats over it once the room is clear; walking over it takes it). TRIALS has none.
var reward_node: Node = null
static var reward_calls: int = 0  ## tests: add_reward_altar calls made


func _reward_altar() -> void:
	if not (Trials.active and Trials.chain) or not rd.has("reward_x"):
		return
	reward_calls += 1
	reward_node = Chain.add_reward_altar(self, Trials.room_index, Vector2(float(rd["reward_x"]), float(floor_y)))


func _spawn_mend(br: Dictionary) -> void:
	var m: _Mend = _Mend.new()
	m.name = "Mend"
	m.room = self
	m.heal = int(br.get("heal", 2))
	m.position = Vector2(float(br.get("x", hero.global_position.x)), float(floor_y))
	m.z_index = -8
	add_child(m)
	mend = m


## The breather's mend mote: a small pale leaf of light resting a hand above the floor, bobbing a pixel; walking over it gives back `heal` HP
## (never over max) and it is gone. A light source for lane L's rig (group light_sources). No gold: pale bone with a steel core.
class _Mend:
	extends Node2D
	var room: TrialsRoom = null
	var heal: int = 2
	var t: int = 0
	var light_color: Color = Color("e8dcc4")
	var light_energy: float = 0.5
	var light_radius_px: float = 26.0

	func _ready() -> void:
		add_to_group(&"light_sources")

	func _physics_process(_delta: float) -> void:
		t += 1
		queue_redraw()
		if room == null or room.hero == null:
			return
		var d: Vector2 = room.hero.global_position - global_position
		if absf(d.x) <= 12.0 and absf(d.y) <= 28.0:
			room.hero.hp = mini(room.hero.hp + heal, room.hero.max_hp)
			room._mended = true
			room.mend = null
			queue_free()

	func _draw() -> void:
		var y: float = -12.0 - (1.0 if posmod(t, 40) >= 20 else 0.0)
		var bone: Color = Color("b8a58a")
		var pale: Color = Color("f8f2e0")
		var core: Color = Color("b5b4d0")  # (not the bow's teal, not the grapple's sea-green)
		draw_rect(Rect2(-1, y - 3, 2, 1), bone)
		draw_rect(Rect2(-2, y - 2, 4, 1), pale)
		draw_rect(Rect2(-2, y - 1, 4, 2), pale)
		draw_rect(Rect2(-1, y - 1, 2, 2), core)
		draw_rect(Rect2(-1, y + 1, 2, 1), bone)
		draw_rect(Rect2(0, y + 2, 1, 1), bone)
		draw_rect(Rect2(-3, -1, 6, 1), Color("383345"))  # its shadow on the floor


func _exit_tree() -> void:
	for pair: Array in [[Events.enemy_died, _on_enemy_died], [Events.hero_died, _on_hero_died], [Events.hero_respawned, _on_respawned]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable):
			(pair[0] as Signal).disconnect(pair[1] as Callable)


func _on_enemy_died(_e: Node2D, _pos: Vector2, ichor: int) -> void:
	kills += 1
	Trials.on_kill(ichor)


func _on_hero_died(_pos: Vector2) -> void:
	Trials.on_death()


func _on_respawned(_p: Vector2) -> void:
	cam.reset()


## Every enemy type this room plays is loaded here, with its sheet (EnemyArt builds every drawing's textures on first use: a wave's first
## spawn cost a frame spike in the landing room).
func _preload() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for w: Variant in waves:
		for row: Variant in ((w as Dictionary).get("spawn", []) as Array):
			var id: StringName = StringName(String((row as Array)[0]))
			if id == &"mote_swarm":
				id = &"mote_moth"
			if seen.has(id) or not ENEMY_SCENES.has(id):
				continue
			seen[id] = true
			_warm.append(load(ENEMY_SCENES[id]))
			_warm_art.append(EnemyArt.get_for(id, Color.WHITE))


# ------------------------------------------------------------------ art and solids
func _build_art() -> void:
	var id: String = String(rd.get("id", "yard"))
	ArenaStack.register_f2()
	var z: int = -20
	var suf: String = art_suffix()
	for layer: String in ["far", "mid"]:
		var path: String = ART_DIR % [id, layer + suf]
		if not ResourceLoader.exists(path):
			path = ART_DIR % [id, layer]
		if id == "yard" and layer == "far" and F2Tunables.get_b(SKY_ROW, SKY_DEFAULT) and ResourceLoader.exists(ART_DIR % [id, "far_r26sky"]):
			path = ART_DIR % [id, "far_r26sky"]
		if not ResourceLoader.exists(path):
			continue
		var bd: IntroBackdrop = IntroBackdrop.make(path, &"landing")
		bd.name = "Backdrop_" + layer
		bd.room_w = room_w
		bd.z_index = z
		add_child(bd)
		move_child(bd, 1)
		_backdrops.append(bd)
		z += 5
	var play: String = ART_DIR % [id, "play" + suf]
	if not ResourceLoader.exists(play):
		play = ART_DIR % [id, "play"]
	if ArenaStack.art_on() and ResourceLoader.exists(play):
		var ps: Sprite2D = Sprite2D.new()
		ps.name = "PlayArt"
		ps.centered = false
		ps.texture = load(play) as Texture2D
		ps.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ps.z_index = -10
		add_child(ps)
	else:
		var plain: _PlainArt = _PlainArt.new()
		plain.name = "PlainArt"
		plain.room = self
		plain.z_index = -10
		add_child(plain)


## The room's air (data "air": dust | embers | arcane; F2 WORLD > TRIALS: AIR MOTES): the ambient motes system, behind the tiles and every actor.
func _build_air() -> void:
	var kind: StringName = StringName(String(rd.get("air", "")))
	if kind == &"" or not Trials.air_on():
		return
	var motes: AmbientMotes = AmbientMotes.new()
	motes.name = "Weather"
	motes.kind = kind
	add_child(motes)


func _build_solids() -> void:
	var x0: float = -160.0  # the floor, in pieces round the gaps (data "gaps": [[x0, x1], ...])
	var depth: float = room_rect.size.y - float(floor_y) + 40.0
	for g: Variant in (rd.get("gaps", []) as Array):
		var ga: Array = g
		_block(Rect2(x0, floor_y, float(ga[0]) - x0, depth), false)
		x0 = float(ga[1])
	_block(Rect2(x0, floor_y, room_w + 160.0 - x0, depth), false)
	_block(Rect2(-32, 0, 32, room_rect.size.y), false)
	_block(Rect2(room_w, 0, 32, room_rect.size.y), false)
	for p: Variant in (rd.get("platforms", []) as Array):
		var a: Array = p
		var r: Rect2 = Rect2(float(a[0]), float(a[1]), float(a[2]), 8.0)
		platform_rects.append(r)
		_block(r, true)


func _block(r: Rect2, oneway: bool) -> void:
	block_rects.append(r)
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = Actor.L_ONEWAY if oneway else Actor.L_WORLD
	if oneway:
		body.add_to_group(&"oneway")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.one_way_collision = oneway
	cs.position = r.position + r.size * 0.5
	body.add_child(cs)
	add_child(body)


# ------------------------------------------------------------------ waves
## One enemy on the floor (or at y) at x. Returns it; null for an unknown id or a missing scene.
func spawn(id: StringName, x: float, y: float = -1.0) -> IchorEnemy:
	var path: String = ENEMY_SCENES.get(id, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(clampf(x, 40.0, room_w - 40.0), float(floor_y) if y < 0.0 else y)
	e.facing = -1 if x > hero.global_position.x else 1
	add_child(e)
	spawned.append(e)
	return e


## The Mote Swarm: SWARM_SIZE moths in the air round the hero, half on each side (the Enemy Hall's cloud).
func spawn_swarm(x: float) -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	var path: String = ENEMY_SCENES[&"mote_moth"]
	for i: int in SWARM_SIZE:
		var side: int = 1 if i % 2 == 0 else -1
		if x < hero.global_position.x:
			side = -side
		var m: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
		m.set(&"slot", i)
		m.set(&"side", side)
		m.position = Vector2(clampf(hero.global_position.x + float(side) * (70.0 + float(i / 2) * 16.0), 40.0, room_w - 40.0), float(floor_y) - 60.0 - float(i % 3) * 14.0)
		m.facing = -side
		add_child(m)
		spawned.append(m)
		out.append(m)
	return out


## Run 24 C: a wave may carry "ichor": a scale on what its enemies drop (rounded; a small one may drop none): the later rooms are longer (more waves) while
## the chain's level curve holds (lane B: level 9 at the Hall, under 10). The enemy data is never changed (TRIALS and the labs drop as before).
func spawn_wave(w: Dictionary) -> int:
	var n: int = 0
	var first: int = spawned.size()
	for row: Variant in (w.get("spawn", []) as Array):
		var r: Array = row
		var id: StringName = StringName(String(r[0]))
		var x: float = float(r[1])
		if id == &"mote_swarm":
			n += spawn_swarm(x).size()
		else:
			if spawn_seed != 0 and (r.size() < 3 or float(r[2]) < 0.0):
				if _jit == null:
					_jit = RandomNumberGenerator.new()
					_jit.seed = hash("r24c-%d-%d" % [spawn_seed, room_i])
				x += float(_jit.randi_range(-SEED_JITTER_PX, SEED_JITTER_PX))
			var e: IchorEnemy = spawn(id, x, float(r[2]) if r.size() > 2 else -1.0)
			if e != null:
				n += 1
				if r.size() > 3 and String(r[3]) == "elite":
					_make_elite(e)
	if w.has("ichor"):
		var k: float = float(w["ichor"])
		for i: int in range(first, spawned.size()):
			if is_instance_valid(spawned[i]):
				spawned[i].ichor_drop = maxi(0, roundi(float(spawned[i].ichor_drop) * k))
	return n


## The optional elite of a later run: twice the health, three times the Ichor, three steel pips over its head (never gold: gold means parry only).
func _make_elite(e: IchorEnemy) -> void:
	e.health.max_hp = e.health.max_hp * 2
	e.health.hp = e.health.max_hp
	e.ichor_drop = e.ichor_drop * 3
	e.set_meta(&"elite", true)
	var mark: _EliteMark = _EliteMark.new()
	mark.name = "EliteMark"
	mark.enemy = e
	mark.z_index = 5
	e.add_child(mark)


func alive() -> int:
	var n: int = 0
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and not e.dead:
			n += 1
	return n


## Run 25 (GG, 15 Nov: "a button on the cheats menu ... that will just automatically open the door that leads to the next level"): Esc > CHEATS
## > OPEN DOORS (F2 TEST, transient). On: no wave spawns, the door is open and the shrine lit (the chain still gives the shrine's weapon on Q
## and still saves the checkpoint); flipped on inside a room, the living enemies die where they stand and drop no Ichor (no levels from a skip).
func _open_doors() -> void:
	if exit_open or not CheatsPage.open_doors_on():
		return
	wave = waves.size()
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and not e.dead:
			e.ichor_drop = 0
			e.die()
	exit_open = true
	_refresh_hint()


func _physics_process(_delta: float) -> void:
	ticks += 1
	_open_doors()
	if alive() == 0:
		clear_f += 1
	else:
		clear_f = 0
	if wave < waves.size():
		var w: Dictionary = waves[wave]
		var gate_start: bool = String(w.get("gate", "clear")) == "start"
		var gap: int = 30 if wave == 0 else WAVE_GAP_F
		var br: Dictionary = rd.get("breather", {}) as Dictionary
		if breather_on() and not br.is_empty() and wave == int(br.get("after", -9)) + 1:
			gap = int(br.get("gap_f", WAVE_GAP_F))
			if alive() == 0 and mend == null and not _mended:
				_spawn_mend(br)
		var ready_wave: bool = (alive() == 0 and clear_f >= gap) or gate_start
		if ready_wave and hero.global_position.x >= float(w.get("at", 0)):
			spawn_wave(w)
			wave += 1
			clear_f = 0
	_keep_inside()
	_space_out()
	_unpin()
	for e: IchorEnemy in spawned:  # nothing is ever left alive below the room
		if is_instance_valid(e) and not e.dead and e.global_position.y > room_rect.end.y + 48.0:
			e.die()
	if not exit_open and wave >= waves.size() and alive() == 0:
		exit_open = true
	if ticks % 15 == 0:
		_refresh_hint()
	if exit_open and not left and hero.global_position.x >= float(rd.get("exit_x", room_w - 44.0)):
		left = true
		if Trials.active:
			Trials.room_done(get_tree())
		else:
			get_tree().change_scene_to_file.call_deferred(LAB_SCENE)


## Nobody is left in a wall (Run 22, the TRIALS walk: the hero was found at x = -3, 9 px inside the left wall, pinned there by a Duelist for 80 s; the
## probe tools/r22/c_wall_probe.gd saw him drift to x = -5 with three enemies on him): every body stays inside the room's two walls, the hero 8 px off
## them, an enemy 10 px.
const EDGE_HERO: float = 8.0
const EDGE_ENEMY: float = 10.0


func _keep_inside() -> void:
	var hx: float = hero.global_position.x
	if hx < EDGE_HERO or hx > room_w - EDGE_HERO:
		hero.global_position.x = clampf(hx, EDGE_HERO, room_w - EDGE_HERO)
		hero.velocity.x = maxf(hero.velocity.x, 0.0) if hx < EDGE_HERO else minf(hero.velocity.x, 0.0)
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and not e.dead and (e.global_position.x < EDGE_ENEMY or e.global_position.x > room_w - EDGE_ENEMY):
			e.global_position.x = clampf(e.global_position.x, EDGE_ENEMY, room_w - EDGE_ENEMY)


## Run 23 C (item 2, a fix: no switch; numbers in data/trials.json "flow"): the Run 22 walk was stuck 3 s at the Gallery's right wall with a Duelist
## and a Lancer standing ON the hero (enemies pass through each other and through him; he collides with them). Two rules, every tick, after everyone moved:
##   * spacing: two ground bodies (not the moths) closer than space_px on x drift apart space_step px a tick each (a pair mid-blow is left alone);
##   * unpin: a ground body overlapping the hero's body (not mid-blow: a charge may pass through) steps off him unpin_step px a tick, to its own side,
##     or to the open side when he is within wall_px of a wall. Nobody stands on him; nobody holds him against a wall.
func _flow(k: String, d: float) -> float:
	return float((Trials.data().get("flow", {}) as Dictionary).get(k, d))


static func _ground_body(o: Object) -> bool:
	if not is_instance_valid(o):
		return false  # (a freed body is still in `spawned` for a tick)
	var e: IchorEnemy = o as IchorEnemy
	return e != null and not e.dead and e.enemy_id != &"mote_moth" and e.state != &"spawn"


static func _body_rect(a: CharacterBody2D) -> Rect2:
	for c: Node in a.get_children():
		var cs: CollisionShape2D = c as CollisionShape2D
		if cs != null and cs.shape is RectangleShape2D:
			var sz: Vector2 = (cs.shape as RectangleShape2D).size
			return Rect2(a.global_position + cs.position - sz * 0.5, sz)
	return Rect2(a.global_position - Vector2(8, 40), Vector2(16, 40))


func _space_out() -> void:
	var gap: float = _flow("space_px", 14.0)
	var step: float = _flow("space_step", 1.0)
	var es: Array[IchorEnemy] = []
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and _ground_body(e):  # (a freed body may sit in `spawned` a tick: checked before the typed call)
			es.append(e)
	for i: int in es.size():
		for j: int in range(i + 1, es.size()):
			var a: IchorEnemy = es[i]
			var b: IchorEnemy = es[j]
			if a.state == &"attack" or b.state == &"attack":
				continue
			var dx: float = a.global_position.x - b.global_position.x
			if absf(dx) >= gap or absf(a.global_position.y - b.global_position.y) >= 24.0:
				continue
			var s: float = signf(dx) if absf(dx) > 0.5 else (1.0 if a.get_instance_id() > b.get_instance_id() else -1.0)
			a.move_and_collide(Vector2(s * step, 0.0))
			b.move_and_collide(Vector2(-s * step, 0.0))


func _unpin() -> void:
	if not is_instance_valid(hero):
		return
	var step: float = _flow("unpin_step", 3.0)
	var wall: float = _flow("wall_px", 32.0)
	var hb: Rect2 = _body_rect(hero)
	var hx: float = hero.global_position.x
	var open_side: float = 0.0
	if hx < wall:
		open_side = 1.0
	elif hx > room_w - wall:
		open_side = -1.0
	for e: IchorEnemy in spawned:
		if not is_instance_valid(e) or not _ground_body(e) or e.state == &"attack":
			continue
		if not _body_rect(e).grow(-0.5).intersects(hb):
			continue
		var s: float = open_side
		if s == 0.0:
			var dx: float = e.global_position.x - hx
			s = signf(dx) if absf(dx) > 0.5 else (1.0 if hx < room_w * 0.5 else -1.0)
		e.move_and_collide(Vector2(s * step, 0.0))
		unpins += 1


func _refresh_hint() -> void:
	if hint == null:
		return
	var title: String = String(rd.get("title", ""))
	if wave == 0 and not exit_open:
		hint.text = title  # Run 24 C (the lead's TRIALS walk: "WAVE 0 / 5" read odd): the room's name until its first wave comes
		return
	hint.text = Trials.hint_text(title, mini(wave, waves.size()), waves.size(), exit_open)  # Run 24 (lane B's seam): the chain shows the name only


# ------------------------------------------------------------------ small drawn parts
## The room without its pictures (F2 ARENA ART off, or a layer missing): flat stone blocks, a wooden plank for a one-way.
class _PlainArt extends Node2D:
	var room: TrialsRoom = null

	func _draw() -> void:
		if room == null:
			return
		var stone: Color = Color("292636")
		var lit: Color = Color("5f5465")
		for fl: Rect2 in room.block_rects:
			if int(fl.position.y) != room.floor_y:
				continue
			draw_rect(fl, stone)
			draw_rect(Rect2(fl.position, Vector2(fl.size.x, 1)), lit)
		for r: Rect2 in room.platform_rects:
			var wood: Color = Color("6b4230")
			draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), wood)
			draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color("9c6a42"))


## Run 24 C: a hook ring hanging on a chain from the ceiling (data "hooks"): the Leviathan Line latches it (GrappleRing's contract: group grapple_ring +
## anchor_radius), the hero hangs at its centre. Steel and cool moonlight only (GrappleRing's studs are Ichor gold: gold means parry only).
class _HookRing extends Node2D:
	var anchor_radius: float = 8.0
	const R: int = 6
	## the grapple's sea-green, dark to light (lane A's grapple colour)
	const SEA: Array[Color] = [Color("193340"), Color("3b666a"), Color("6a8e83"), Color("aab394")]  # BigMoment.RAMPS["grapple"]
	var style: int = 0  ## 0 Run 24; 1 a sea-green ring on a solid chain with a "grab" chevron under it; 2 a sea-green ring on a short iron bracket
	## (no chain) with a glint running round it; 3 the steel ring with a sea-green rim and shackle (its J glyph cut: it read as a letter)
	var t: int = 0

	func _ready() -> void:
		add_to_group(&"grapple_ring")
		global_position = global_position.round()

	func _process(_d: float) -> void:
		if style != 0:
			t += 1
			if t % 4 == 0:
				queue_redraw()

	func _ring(c_lit: Color, c_mid: Color, c_dark: Color, inner: Color) -> void:
		for p: Vector2i in GrappleRing._circle(R):
			var lit: float = -0.6 * float(p.x) - 0.8 * float(p.y)
			draw_rect(Rect2(Vector2(p), Vector2.ONE), c_lit if lit > 2.0 else (c_mid if lit > -2.5 else c_dark))
		for p2: Vector2i in GrappleRing._circle(R - 1):
			if p2.y > 1:
				draw_rect(Rect2(Vector2(p2), Vector2.ONE), inner)

	func _draw() -> void:
		if style == 1:
			draw_rect(Rect2(0, -position.y, 1, position.y - R - 2), Color("2e2742"))  # a solid dark chain line (no dotted links)
			draw_rect(Rect2(-1, -R - 2, 3, 2), Color("383345"))
			_ring(SEA[3], SEA[2], SEA[1], SEA[0])
			var bob: float = 1.0 if posmod(t, 60) >= 30 else 0.0
			for i: int in 3:  # a solid chevron pointing up at the ring: "grab here"
				draw_rect(Rect2(-2 + i, R + 4 + i + bob, 1, 1), SEA[2])
				draw_rect(Rect2(2 - i, R + 4 + i + bob, 1, 1), SEA[2])
			draw_rect(Rect2(0, R + 6 + bob, 1, 1), SEA[3])
			return
		if style == 2:
			draw_rect(Rect2(-1, -R - 12, 3, 10), Color("383345"))  # a short iron bracket from the beam above, lit left edge
			draw_rect(Rect2(-1, -R - 12, 1, 10), Color("5f5465"))
			draw_rect(Rect2(-3, -R - 13, 7, 2), Color("4b4357"))
			_ring(SEA[3], SEA[2], SEA[1], SEA[0])
			var pts: Array[Vector2i] = GrappleRing._circle(R)
			pts.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return atan2(float(a.y), float(a.x)) < atan2(float(b.y), float(b.x)))
			var k: int = (t >> 2) % pts.size()
			draw_rect(Rect2(Vector2(pts[k]), Vector2.ONE), Color("f8f2e0"))  # one glint running round the ring
			return
		if style == 3:
			for yy: int in range(int(-position.y), -R - 1):
				draw_rect(Rect2(0, yy, 1, 1), Color("4a4166"))
			_ring(Color("b5b4d0"), Color("766c98"), Color("4a4166"), Color("394572"))
			for p3: Vector2i in GrappleRing._circle(R + 2):  # a sea-green rim round the ring
				draw_rect(Rect2(Vector2(p3), Vector2.ONE), SEA[1] if p3.y > 0 else SEA[2])
			draw_rect(Rect2(-1, -R - 2, 3, 2), SEA[2])  # (GG 15 Nov: the J glyph read as a letter: gone; the rim and a sea-green shackle say "hook")
			return
		for yy: int in range(int(-position.y), -R - 1):  # the chain, up to the top of the room: a link every 3 px
			draw_rect(Rect2(0, yy, 1, 1), Color("4a4166") if (yy % 3) == 0 else Color("766c98"))
		for p: Vector2i in GrappleRing._circle(R):
			var lit: float = -0.6 * float(p.x) - 0.8 * float(p.y)  # light from the top left
			draw_rect(Rect2(Vector2(p), Vector2.ONE), Color("b5b4d0") if lit > 2.0 else (Color("766c98") if lit > -2.5 else Color("4a4166")))
		for p2: Vector2i in GrappleRing._circle(R - 1):
			if p2.y > 1:
				draw_rect(Rect2(Vector2(p2), Vector2.ONE), Color("394572"))  # the inner shade of the ring's lower half
		draw_rect(Rect2(-1, -R - 2, 3, 2), Color("767f9e"))  # the shackle


## Three steel pips in a row over an elite's head (an unlit diamond each, whole pixels).
class _EliteMark extends Node2D:
	var enemy: IchorEnemy = null

	func _draw() -> void:
		if enemy == null or enemy.dead:
			return
		var top: float = -(float(enemy.data.get("body", [16, 40])[1]) + 12.0)
		var c: Color = Color("b5b4d0")
		for i: int in 3:
			var x: float = float(i * 7 - 7)
			draw_rect(Rect2(x - 1.0, top, 3, 1), c)
			draw_rect(Rect2(x - 2.0, top + 1.0, 5, 1), c)
			draw_rect(Rect2(x - 1.0, top + 2.0, 3, 1), c)

	func _process(_d: float) -> void:
		queue_redraw()


## The way on: dark while shut; when the room is clear a seam of warm light opens down the middle of the door (a lit slit, a bright core, a
## spill on the floor), the way the shrine's flame lights.
class _ExitGlow extends Node2D:
	## Run 24 C (leftover: the rooms' doors richer than a seam, one look for all): when the room is clear the doors swing open over OPEN_F ticks
	## (the gap grows a whole pixel at a time to its full width), a round head, the light behind in steps of cool moonlight (never gold), white on
	## the threshold (a bright vertical core read as a blade in the first still), a few motes of light drifting up in the doorway, and the spill on the floor widening as it opens.
	## Data "door": "hall" (the Processional, the Hall's gate): taller, wider, brighter.
	const OPEN_F: int = 24
	var open_f: int = 0  ## ticks since the way on opened (tests)

	func width_now(hall: bool) -> int:
		var full: int = 9 if hall else 5
		return clampi(1 + (open_f * full) / OPEN_F, 1, full)

	func _draw() -> void:
		var room: TrialsRoom = get_parent() as TrialsRoom
		if room == null or not room.exit_open:
			return
		var flick: int = (Engine.get_physics_frames() / 14) % 2
		var hall: bool = String(room.rd.get("door", "")) == "hall"
		var hw: int = width_now(hall)
		var h: int = (118 if hall else 96) + flick * 2
		var steps: Array[Color] = [Color("0b0912"), Color("394572"), Color("767f9e"), Color("b5b4d0")]
		for k: int in steps.size():  # rim to core: each step one pixel narrower, a round head (a doorway, never a pointed blade of light)
			var w: int = hw + 2 - k
			if w <= 0:
				continue
			for yy: int in range(-h - 2 + k, 0):
				var top: int = yy - (-h - 2 + k)
				var cut: int = 0
				if top < w:
					cut = w - int(sqrt(float(w * w - (w - top) * (w - top))))
				if w - cut > 0:
					draw_rect(Rect2(-w + cut, yy, (w - cut) * 2, 1), steps[k])
		for sd: int in [-1, 1]:  # the two leaves swung back against the frame: dark wood, a lit inner edge (B, picked by eye of 3 beside the seam)
			var x0: float = float(sd * (hw + 3)) - (3.0 if sd < 0 else 0.0)
			draw_rect(Rect2(x0, -h + 6, 3, h - 8), Color("1e1a2e"))
			draw_rect(Rect2(x0 + (2.0 if sd < 0 else 0.0), -h + 6, 1, h - 8), Color("767f9e"))
		draw_rect(Rect2(-hw, -2, hw * 2, 2), Color("f8f2e0"))  # the light on the threshold
		if hw >= 3:
			for m: int in 4:  # motes of light drifting up in the doorway
				var t: int = (Engine.get_physics_frames() / 3 + m * 23) % (h - 16)
				var mx: int = ((m * 7 + t / 9) % (hw * 2 - 2)) - hw + 1
				draw_rect(Rect2(mx, -8 - t, 1, 1), Color("f8f2e0") if m % 2 == 0 else Color("b5b4d0"))
		var reach: int = (34 if hall else 22) + hw
		for i: int in (20 if hall else 14):  # the spill on the floor in front of the door, dithered, widest at the gap
			var sw: int = reach - i * 2
			if sw > 0:
				for xx: int in range(-sw, sw):
					if (xx + i) % 2 == 0:
						draw_rect(Rect2(xx, -1 - i / 4, 1, 1), Color("394572") if i > 5 else Color("4a577f"))

	func _physics_process(_d: float) -> void:
		var room: TrialsRoom = get_parent() as TrialsRoom
		if room != null and room.exit_open:
			open_f += 1
		if (open_f > 0 and open_f <= OPEN_F) or Engine.get_physics_frames() % 6 == 0:
			queue_redraw()


## The shrine before the door (rooms with `shrine_x`): an altar with a bowl of flame. Dark until the room is clear; then Q opens the Grimoire.
class _Shrine extends Node2D:
	const REACH_PX: float = 26.0
	var room: TrialsRoom = null
	var near: bool = false
	var opened: int = 0  ## how many times the Grimoire was opened here (tests)

	func lit() -> bool:
		return room != null and room.exit_open

	var _screen: SkillTreeScreen = null

	func _physics_process(_d: float) -> void:
		if room == null or room.hero == null:
			return
		if _screen != null and not _screen.is_open and Trials.stage == &"shrine":
			Trials.stage = &"room"  # the Grimoire was closed: back to the room (the way on was never shut by the shrine)
		var close: bool = lit() and absf(room.hero.global_position.x - global_position.x) <= REACH_PX and absf(room.hero.global_position.y - global_position.y) <= 8.0
		if close != near:
			near = close
			queue_redraw()
		if lit() and (Engine.get_physics_frames() % 6 == 0 or (near and BigMoment.playing())):  # Run 25 A: the prompt goes the tick a moment starts
			queue_redraw()
		if near and room.hero.input.enabled and room.hero.input.pressed(&"interact"):
			if not Trials.on_shrine_used(room):  # Run 24 (lane B's seam): in the chain the first press gives the room's step instead
				open_grimoire()

	## Q at the shrine (and the test seam): the Grimoire, to spend Ichor. Lane B's `Grimoire.open_for(hero)` takes over when it lands.
	func open_grimoire() -> SkillTreeScreen:
		opened += 1
		var screen: SkillTreeScreen = SkillTreeScreen.open_for(room.hero)  # lane B: the hero's own Grimoire (the HUD's), opened
		_screen = screen
		if Trials.active:
			Trials.stage = &"shrine"
		return screen

	func _draw() -> void:
		if not lit():
			return
		var f: int = (Engine.get_physics_frames() / 6) % 3
		var cols: Array[Color] = [Color("767f9e"), Color("b5b4d0"), Color("f8f2e0")]  # a cool spirit flame: moonlight, steel, white (never gold: gold means parry)
		draw_rect(Rect2(-3, -30, 6, 3), cols[0])
		draw_rect(Rect2(-2, -33 - f % 2, 4, 4), cols[1])
		draw_rect(Rect2(-1, -35 - f, 2, 3), cols[2])
		if near and not BigMoment.playing():  # Run 25 A (GG's screenshot): no prompt under a pickup moment's plate
			UiStyle.prompt(self, Vector2(0.0, -46.0), "Q", "GRIMOIRE")
