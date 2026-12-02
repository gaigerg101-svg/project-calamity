extends Node2D
## Run 37 lane E: RIMEFANG'S SHAFT (docs/goal37/MAP.md "B", docs/goal37/SNOW_FIGHT_RULES.md). Inside the mountain: a hall below (x 24-936, y 560-860: the floor fight) and an open column
## above it (x 340-620, y 40-560: two ice faces to wall-jump between, ledges, chains to grapple). 960 x 900 px, one camera that follows the hero up and down and frames her (PixelCamera boss focus,
## frame_boss_y). The numbers are one file, data/bosses/rimefang_arena.json (lane A paints the layers over it: art/arenas/snow/boss/; until they exist a code-drawn stand-in shows the shapes).
## A death restarts the fight at the door (the scene reloads); a finished fight leaves her where the choice left her. The door back, the road after the fight and the story slots are lane W's
## (this script only says `fight_ended` and calls `on_done` when W's route sets one).

const RESTART_F: int = 110
const ART_DIR: String = "res://art/arenas/snow/boss/"
const BG: Color = Color("262a44")
const ROCK: Color = Color("323658")
const ROCK_EDGE: Color = Color("4e5486")
const ICE: Color = Color("5a80b0")
const ICE_HI: Color = Color("8ab4d8")
const ICE_LIT: Color = Color("9cc4de")
const PLANK: Color = Color("5a5480")
const PLANK_HI: Color = Color("8f87b0")
const BRAZIER: Color = Color("8a4410")
const FLAME: Color = Color("e08a14")
const FLAME_HOT: Color = Color("ffb430")
const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"
## The approach (Run 30 boss rule 4, no cutscene over 4 s: this is 3.8 s): he is held, the camera follows her TRACKS along the hall floor to where she stands, she HOWLS (a 1 px shake, embers),
## the camera comes home, the fight starts. A death reloads the room and the fight starts at once (R35 FORGIVING).
const APPROACH_F: int = 230
const HOWL_AT: int = 110

signal fight_ended(result: StringName)

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

var boss: Rimefang
var bar: BossBar
var menu: PlaytestMenu
var ui: CanvasLayer
var rect: Rect2 = Rect2(0, 0, 960, 900)
var door: RoomDoor
var stage: Node2D = null
var art_layers: Array[Sprite2D] = []
var rings: Array[SnowChainRing] = []
var from_route: bool = false
var on_done: Callable = Callable()  ## W's route sets it: called a beat after the choice
var _dead_f: int = -1
var _over_f: int = -1
var _result: StringName = &""
var _t: int = 0
var approach_f: int = -1
var approach_log: Array[String] = []


func _ready() -> void:
	Rimefang.register_f2()
	var ar: Dictionary = Rimefang.arena()
	var rr: Array = ar.get("rect", [0, 0, 960, 900]) as Array
	rect = Rect2(float(rr[0]), float(rr[1]), float(rr[2]), float(rr[3]))
	_solids(ar)
	_chains(ar)
	_backdrop(ar)
	_build_rig()
	var st: Array = ar.get("start", [80, 860]) as Array
	hero.position = Vector2(float(st[0]), float(st[1]))
	_door(ar)
	_story_slot()
	_tracks(ar)
	_boss()
	boss.fight_over.connect(func(r: StringName) -> void:
		_over_f = 0
		_result = r
		fight_ended.emit(r))
	if Entrance46.old_arena(self, boss, cam):  # Run 46 R (one hook): F2 SNOW BOSS > R46 ENTRANCE (OLD FIGHT) ON = the new entrance before Run 45's fight (default OFF: as before)
		pass
	elif Rimefang.result_memory == &"" and not Bridge.playing and not R35Move.skip_approach():
		R35Move.approach_played()
		approach_f = 0
		boss.intro_f = APPROACH_F
		boss.howl_at = HOWL_AT
	SnowLook.build(self, cam, "boss")  # lane A's look: the key light, the braziers' lights, the snowfall (their F2 rows)
	var life: SnowLife = get_tree().get_first_node_in_group(&"snow_life") as SnowLife  # lane E's ambient life: the moths circle the four braziers
	if life != null:
		for b: Variant in (ar.get("braziers", []) as Array):
			life.add_source(Vector2(float((b as Array)[0]), float((b as Array)[1]) - SnowLife.BRAZIER_UP_PX), 3)
	cam.set_boss_focus(boss, 0.4)
	cam.frame_boss_y = true
	cam.room_rect = rect
	cam.limit_left = int(rect.position.x)
	cam.limit_top = int(rect.position.y)
	cam.limit_right = int(rect.end.x)
	cam.limit_bottom = int(rect.end.y)
	hero.kill_y = rect.end.y + 64.0
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	Events.hero_died.connect(func(_p: Vector2) -> void: _dead_f = 0)
	ui = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	bar = BossBar.new()
	bar.boss = boss
	bar.title = String(Rimefang.data().get("name", "RIMEFANG"))
	ui.add_child(bar)
	RelicSet.apply_live_defaults(hero)
	menu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	if Rimefang.result_memory != &"":
		boss.set_done(Rimefang.result_memory)
	if Bridge.playing:
		apply_tape(Bridge.tape)


## Tape keys (proofs, tests): spawn [x, y], boss_queue [move ids], boss_intro (ticks), boss_hp_pct, boss_phase 2.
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


func _boss() -> void:
	boss = RimefangR45.make()  # Run 45 B: the new body behind F2 r45b_rimefang_new (OFF: Rimefang.new() exactly)
	boss.name = "Rimefang"
	add_child(boss)


# ------------------------------------------------------------------ the shapes
func _solids(ar: Dictionary) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Solids"
	body.collision_layer = Actor.L_WORLD
	for r: Variant in (ar.get("solids", []) as Array):
		var a: Array = r as Array
		_shape(body, Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3])), false)
	add_child(body)
	for p: Variant in (ar.get("platforms", []) as Array):
		var a2: Array = p as Array
		var b: StaticBody2D = StaticBody2D.new()
		b.name = "Plank"
		b.collision_layer = Actor.L_ONEWAY
		b.add_to_group(&"oneway")
		_shape(b, Rect2(float(a2[0]), float(a2[1]), float(a2[2]), float(a2[3])), true)
		add_child(b)


func _shape(b: StaticBody2D, r: Rect2, oneway: bool) -> void:
	var cs: CollisionShape2D = CollisionShape2D.new()
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.one_way_collision = oneway
	cs.position = r.position + r.size * 0.5
	b.add_child(cs)


func _chains(ar: Dictionary) -> void:
	for c: Variant in (ar.get("chains", []) as Array):
		var d: Dictionary = c as Dictionary
		var rp: Array = d["ring"] as Array
		var ring: SnowChainRing = SnowChainRing.new()
		ring.name = "ChainRing"
		ring.top_y = float(d.get("top", 40))
		ring.position = Vector2(float(rp[0]), float(rp[1]))
		add_child(ring)
		rings.append(ring)


func _door(ar: Dictionary) -> void:
	if not ar.has("door"):
		return
	var dp: Array = ar["door"] as Array
	door = RoomDoor.new()
	door.name = "Door_back"
	door.door_id = &"back"
	door.target_scene = GameState.last_room if GameState.last_room != "" else "res://rooms/test/movement_lab.tscn"
	door.target_door = GameState.last_door if GameState.last_door != &"" else &"snow_boss"
	door.mood = Color("3a5a80")
	door.title = "back"
	door.position = Vector2(float(dp[0]), float(dp[1]))
	add_child(door)
	_door_show(false)  # the way in is behind him: no plate, no prompt during the fight (lead 04:10); it opens only after the choice, and only when W's route has no road of its own (on_done)


## Lane A's painted layers when they exist (arena_back, arena_mid, arena_play, arena_emit, arena_fg: 960 x 900, world-fixed), else a code-drawn stand-in of the shapes: dark rock, the two
## ice faces, the planks, the braziers. Nothing scaled, whole pixels.
func _backdrop(ar: Dictionary) -> void:
	var have: bool = ResourceLoader.exists(ART_DIR + "arena_back.png")
	if have:
		var z: Dictionary[String, int] = {"arena_back": -30, "arena_mid": -25, "arena_play": -6, "arena_emit": -24, "arena_fg": 40}
		for n: String in z.keys():
			if not ResourceLoader.exists(ART_DIR + n + ".png"):
				continue
			var s: Sprite2D = Sprite2D.new()
			s.name = "Art_" + n
			s.texture = load(ART_DIR + n + ".png") as Texture2D
			s.centered = false
			s.z_index = z[n]
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.position = rect.position
			add_child(s)
			art_layers.append(s)
		return
	stage = Node2D.new()
	stage.name = "StandIn"
	stage.z_index = -30
	stage.draw.connect(_draw_stage.bind(ar))
	add_child(stage)
	stage.queue_redraw()


func _draw_stage(ar: Dictionary) -> void:
	stage.draw_rect(rect, _g(BG))
	for r: Variant in (ar.get("solids", []) as Array):
		var a: Array = r as Array
		var rc: Rect2 = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
		stage.draw_rect(rc, _g(ROCK))
		stage.draw_rect(Rect2(rc.position.x, rc.position.y, rc.size.x, 2), _g(ROCK_EDGE))
	for f: Variant in (ar.get("ice_faces", []) as Array):
		var d: Dictionary = f as Dictionary
		var x: int = int(d["x"])
		var left: bool = String(d["side"]) == "left"
		var y0: int = int(d["y0"])
		var y1: int = int(d["y1"])
		stage.draw_rect(Rect2(x - 6 if left else x, y0, 6, y1 - y0), _g(ICE))
		stage.draw_rect(Rect2(x - 2 if left else x, y0, 2, y1 - y0), _g(ICE_HI))
		for y: int in range(y0, y1, 24):
			stage.draw_rect(Rect2(x - 5 if left else x + 1, y + 6, 3, 1), _g(ICE_LIT))
	for p: Variant in (ar.get("platforms", []) as Array):
		var a2: Array = p as Array
		stage.draw_rect(Rect2(float(a2[0]), float(a2[1]), float(a2[2]), float(a2[3])), _g(PLANK))
		stage.draw_rect(Rect2(float(a2[0]), float(a2[1]), float(a2[2]), 2), _g(PLANK_HI))
	for b: Variant in (ar.get("braziers", []) as Array):
		var bp: Array = b as Array
		var bx: int = int(bp[0])
		var by: int = int(bp[1])
		stage.draw_rect(Rect2(bx - 6, by - 12, 12, 12), _g(BRAZIER))
		stage.draw_rect(Rect2(bx - 5, by - 18, 10, 6), _g(FLAME))
		stage.draw_rect(Rect2(bx - 2, by - 22, 4, 5), _g(FLAME_HOT))


## SL5 (the lead lists it for GG: before and after Rimefang): an invisible marker where the choice resolves (no text, no lines). Lane W's StorySlot replaces it at the merge.
func _story_slot() -> void:
	var m: Marker2D = Marker2D.new()
	m.name = "StorySlot_SL5"
	m.add_to_group(&"story_slot")
	m.set_meta(&"slot_id", &"SL5")
	m.position = Vector2(480.0, 860.0)
	add_child(m)


## The room's light: a LightRig with the ambient left on the pictures (the danger marks never dim), his 1 px rim in the shaft's cold blue. Lane A adds the arena's own sources
## (braziers, the Ichor in her cracks) through SnowLook; her cracks are a GlowSource already (game/bosses/forest/glow_source.gd).
func _build_rig() -> void:
	var rig: LightRig = LightRig.new()
	rig.name = "Lighting"
	rig.ambient = Color.WHITE
	rig.no_back_wall = true
	rig.hero_fill = 1.0
	rig.hero_rim = Color("8ab8d8")
	rig.rim_color = Color("8ab8d8")
	rig.hero_rim_strength = 1.0
	rig.key_dir = Vector2(-0.22, -1.0)
	add_child(rig)
	# (the braziers' lights, the Ichor in her cracks and the shaft's key light are lane A's, through SnowLook: a banded disc here read as an orb)


## The stand-in's colours, as drawn (the game shows them 1:1; only get_viewport().get_texture().get_image() is linear and needs ColliderDump.to_srgb8 before a still is saved).
func _g(c: Color) -> Color:
	return c  # (the stand-in once lifted its colours: the darkness was the screenshot's linear HDR, not the game: lane A, 03:30)


## Her tracks along the hall floor from the door to where she waits: paw prints pressed into the snow, a dark pit with a pale rim on its upper side (no coloured edge: a row of warm dots would read as a dotted line), 36 px apart, the prints of one side a little higher than the other. A prop of the room (lane A may paint over it; it stays inside the floor line).
func _tracks(ar: Dictionary) -> void:
	var tr: Node2D = Node2D.new()
	tr.name = "Tracks"
	tr.z_index = -5
	tr.draw.connect(func() -> void:
		var fy: int = int(ar.get("floor_y", 860))
		var ia: Array = ar.get("intro_at", [800, 860]) as Array
		var x: int = 150
		var i: int = 0
		while x < int(ia[0]) - 40:
			var yy: int = fy - 2 - (i % 2) * 2
			tr.draw_rect(Rect2(x, yy, 5, 2), _g(Color("2a3148")))  # the pad's pit
			tr.draw_rect(Rect2(x + 1, yy - 1, 3, 1), _g(Color("6a94b8")))  # the pale rim above it
			for k: int in 3:
				tr.draw_rect(Rect2(x + 6 + k * 2, yy - 1 + (1 if k == 1 else 0), 1, 1), _g(Color("2a3148")))  # the toes
			x += 36
			i += 1)
	add_child(tr)
	tr.queue_redraw()


func _approach_tick() -> void:
	if approach_f < 0:
		return
	var t: int = approach_f
	approach_f += 1
	if t == 0:
		hero.input.set_lock(&"rimefang_approach", true)
		approach_log.append("hold")
	elif t == 20:
		approach_log.append("pan")
		cam.beat_pan(Vector2i(roundi(boss._pos.x - 140.0), roundi(boss._pos.y - 60.0)), 80)  # along the tracks to her
	elif t == HOWL_AT:
		approach_log.append("howl")
		cam.shake(1, 10)
	elif t == HOWL_AT + 70:
		approach_log.append("home")
		cam.beat_pan_home(40)
	elif t == APPROACH_F - 6:
		approach_log.append("go")
		cam.beat_end()
		hero.input.set_lock(&"rimefang_approach", false)
		approach_f = -1


func _door_show(on: bool) -> void:
	if door == null or not is_instance_valid(door):
		return
	door.visible = on
	door.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _physics_process(_delta: float) -> void:
	_t += 1
	_approach_tick()
	if _t == 30 and boss != null and boss.state == &"done" and not on_done.is_valid():
		_door_show(true)  # re-entered after the choice (she lies where it left her): the way back is open
	if _over_f >= 0:
		_over_f += 1
		if _over_f == 90 and not on_done.is_valid():
			_door_show(true)
		if _over_f == 150 and on_done.is_valid() and not Bridge.playing:
			on_done.call()
	if _dead_f >= 0:
		_dead_f += 1
		# R59F begin
		if _dead_f == RESTART_F - ChainVeil.R59_CLOSE_F and not Bridge.playing:  # Run 59 F (N12): the ink comes down over the 16 ticks before the reload (the reload's tick unchanged); FEEL > R59 FADES OFF: nothing
			ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
		# R59F end
		if _dead_f >= RESTART_F and not Bridge.playing:
			GameState.door_arrival = &""
			get_tree().reload_current_scene.call_deferred()


# ------------------------------------------------------------------ the walkthrough's hook (W's WalkSnow calls this every tick: tools/bots/walk_snow.gd)
var _walk_bot: Node = null
var _bt: int = 0
var _still_pos: Vector2 = Vector2.INF
var _still_f: int = 0


## The walk plays the fight like a person in a hurry (god mode and DAMAGE x10 are on in the walk): the SAME rough bot as the balance runs (tools/r37/e_bot.gd, by path: it dodges the
## crimson roll, parries the gold swipe and ball, goes up for the breath, walks to the cone's far side, and attacks in her pant), takes the KILL choice at her plea, and then walks to and fro
## (the walk fails on 3 s standing still) until the road goes on by itself (`on_done`, W's route, 150 ticks after the choice).
func bot_tick(_a: Variant = null, _b: Variant = null) -> void:  # W's WalkSnow calls bot_tick(walk_bot); (hero, delta) works too
	_bt += 1
	if boss == null or hero == null or not is_instance_valid(boss) or not is_instance_valid(hero):
		return
	if approach_f >= 0:
		return  # the approach holds him (3.8 s): the walk watches it, then the bot starts
	if boss.state in [&"kill", &"spare", &"done"]:
		if _walk_bot != null and is_instance_valid(_walk_bot):
			_walk_bot.call(&"release_all")
			_walk_bot.queue_free()
			_walk_bot = null
		var to_right: bool = (_bt / 50) % 2 == 0
		Input.action_release(&"move_left" if to_right else &"move_right")
		Input.action_press(&"move_right" if to_right else &"move_left")
		return
	if _walk_bot == null:
		_walk_bot = (load("res://tools/r37/e_bot.gd") as GDScript).new() as Node
		_walk_bot.name = "WalkBot"
		add_child(_walk_bot)
		_walk_bot.set(&"person", true)
		_walk_bot.call(&"setup", hero, boss, 37)
	# the walk fails a hero who stays within 6 px for 3 s: her intro and ignition (4 s) and her pant are stretches where the rough bot only stands and swings: a hop every ~1.4 s of standing is a person fidgeting
	var hp: Vector2 = hero.global_position
	if hp.distance_to(_still_pos) > 6.0:
		_still_pos = hp
		_still_f = 0
	else:
		_still_f += 1
		if _still_f >= 80:
			_walk_bot.call(&"_press", &"jump", 12)
			_walk_bot.call(&"_press", &"move_left" if hp.x > boss.global_position.x else &"move_right", 6)
			_still_f = 0


func _exit_tree() -> void:
	if hero != null and is_instance_valid(hero):
		hero.input.set_lock(&"rimefang_approach", false)
	Input.action_release(&"move_left")  # Run 45 lead: bot_tick's to-and-fro walk holds these on the global Input; leaving the arena lets go
	Input.action_release(&"move_right")
