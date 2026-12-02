extends Node2D
## Combat lab (night 01 block C): a flat greybox floor, one-way platforms, straw dummies (one walks), a pogo
## lantern and a turret that fires GOLD (parry) and RED (dodge) shots. Nothing here is an enemy.
## Keys: 1-4 slot A = Ferrum / Sagitta / Arcanum / Umbra (only until F2's lab menu exists), T turret on/off,
## R reset the dummies, F1 tuning panel. A tape may start the hero anywhere: {"spawn": [x, y], "facing": -1}
## and may set {"turret": false} for a quiet room, {"turret_x": 700} to move the turret.

const TILE: int = 16
const FLOOR_Y: int = 320
const ROOM: Rect2 = Rect2(0, 0, 1600, 360)
const BG_COLOR: Color = Color(0.11, 0.12, 0.16)
const TYPES: Array[StringName] = [&"ferrum", &"sagitta", &"arcanum", &"umbra"]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
@onready var effects: Node2D = $Effects

const MENU_PATHS: Array[String] = ["res://game/ui/menus/playtest_menu.gd", "res://game/ui/lab_menu.gd"]
var straw_a: StrawDummy
var straw_b: StrawDummy
var walker: MovingDummy
var turret: TurretDummy
var lantern: PogoLantern
var hud: Label
var _follow_dist: float = 0.0  ## tape key follow: the first straw dummy keeps this many px in front of the hero (the DPS bot's fixed range)


func _ready() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = BG_COLOR
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)
	_build_room()
	_build_targets()
	_add_environment()
	hero.position = Vector2(80, FLOOR_Y)
	hero.kill_y = ROOM.end.y + 64.0
	if Bridge.playing:
		apply_tape(Bridge.tape)
	cam.room_rect = ROOM
	cam.limit_left = int(ROOM.position.x)
	cam.limit_top = int(ROOM.position.y)
	cam.limit_right = int(ROOM.end.x)
	cam.limit_bottom = int(ROOM.end.y)
	cam.reset()
	Events.hero_respawned.connect(func(_p: Vector2) -> void: cam.reset())
	Events.hero_jumped.connect(func(pos: Vector2, _kind: StringName) -> void:
		FxSpawner.spawn_in(get_tree(), &"dust_jump", pos, hero.facing))
	Events.hero_landed.connect(func(pos: Vector2, fall_speed: float) -> void:
		if fall_speed > 120.0:
			FxSpawner.spawn_in(get_tree(), &"dust_land", pos, hero.facing))
	Events.hero_pogo.connect(func(pos: Vector2) -> void:
		FxSpawner.spawn_in(get_tree(), AttackData.impact_for(hero.combat.slots[hero.combat.active_slot]), pos + Vector2(0, 8), hero.facing, 90.0))
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	if not Bridge.playing or not Bridge.tape.has("no_ui"):
		var panel: TuningPanel = TuningPanel.new()
		panel.hero = hero
		ui.add_child(panel)
		hud = Label.new()
		hud.add_theme_font_override(&"font", DamageNumber.pixel_font())
		hud.add_theme_font_size_override(&"font_size", 16)
		hud.add_theme_color_override(&"font_color", Color("f8f2e0"))
		hud.position = Vector2(6, 54)  # Night 02 A2: the hero's own HUD (health, mana, weapon) owns the top-left corner
		ui.add_child(hud)
	RelicSet.apply_live_defaults(hero)  # Day 02: the Leviathan Line (E) starts ON for live play
	# Day 01 C2: builder 2's playtest menu (Esc / F2 / pad Start, paused, 6 tabs: weapons incl. Umbra, accessories, options), the
	# same way the movement lab adds it; the Night 01 lab menu is the fallback
	var menu_path: String = MENU_PATHS[0] if ResourceLoader.exists(MENU_PATHS[0]) else MENU_PATHS[1]
	if ResourceLoader.exists(menu_path):
		var menu: Node = (load(menu_path) as GDScript).new() as Node
		menu.name = "PlaytestMenu"
		if "hero" in menu:
			menu.set("hero", hero)
		ui.add_child(menu)


## Everything a tape may set in this room (also called by tests/combat_balance_test.gd with a tape's dictionary):
## spawn / facing, turret / turret_x and the options below.
func apply_tape(t: Dictionary) -> void:
	if t.has("spawn"):
		var sp: Array = t["spawn"]
		hero.position = Vector2(float(sp[0]), float(sp[1]))
		hero.facing = int(t.get("facing", 1))
	if t.has("turret"):
		turret.enabled = bool(t["turret"])
	if t.has("turret_x"):
		turret.position.x = float(t["turret_x"])
	_apply_tape_options(t)


## Tape keys for the proofs and the DPS bot: slot_a / slot_b (a type name), straw_a_x / straw_b_x (move a dummy), dummy_hp (a
## huge pool so a 60 s bot never reaches the floor), walker (false = park it far away), mana (start pool), follow (px: the first
## dummy keeps that distance in front of the hero, so the bot measures one fixed range), options (playtest options, Day 01).
func _apply_tape_options(t: Dictionary) -> void:
	if t.has("slot_a"):
		hero.combat.set_slot(&"a", StringName(String(t["slot_a"])))
	if t.has("slot_b"):
		hero.combat.set_slot(&"b", StringName(String(t["slot_b"])))
	if t.has("straw_a_x"):
		straw_a.position.x = float(t["straw_a_x"])
	if t.has("straw_b_x"):
		straw_b.position.x = float(t["straw_b_x"])
	if t.has("dummy_hp"):
		for d: Node in get_tree().get_nodes_in_group(&"dummies"):
			var sd: StrawDummy = d as StrawDummy
			sd.health.max_hp = int(t["dummy_hp"])
			sd.health.hp = sd.health.max_hp
	if t.has("walker") and not bool(t["walker"]):
		walker.position.x = ROOM.end.x - 40.0
		walker.patrol_to_x = 0.0
	if t.has("mana"):
		hero.combat.mana = float(t["mana"])
	if t.has("options"):  # Day 01: playtest options for the run, e.g. {"bow_hold_to_charge": true} (HeroCombat.set_option)
		var o: Dictionary = t["options"]
		for k: Variant in o.keys():
			hero.combat.set_option(StringName(String(k)), bool(o[k]))
	if t.has("follow"):
		_follow_dist = float(t["follow"])


func _physics_process(_delta: float) -> void:
	if _follow_dist != 0.0:
		straw_a.position.x = hero.global_position.x + _follow_dist * float(hero.facing)
	if hud != null:
		var c: HeroCombat = hero.combat
		# Night 02 A5: the hero's own HUD already shows the weapon line (name, RMB special, cost): this label only says when the counter is open
		hud.text = "RIPOSTE" if c.riposte_open() else ""


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var has_menu: bool = ResourceLoader.exists(MENU_PATHS[0]) or ResourceLoader.exists(MENU_PATHS[1])
	if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_4 and not has_menu:
		hero.combat.set_slot(&"a", TYPES[k.physical_keycode - KEY_1])
	elif k.physical_keycode == KEY_T:
		turret.enabled = not turret.enabled
	elif k.physical_keycode == KEY_Y:  # Day 01 C2: Y, not R (R is the vial button: a tap drinks, a hold pours with the Open Vial)
		for d: Node in get_tree().get_nodes_in_group(&"dummies"):
			(d as StrawDummy).health.hp = (d as StrawDummy).health.max_hp
		hero.combat.refill_vials()


func _build_room() -> void:
	_block(Rect2(0, FLOOR_Y, ROOM.size.x, ROOM.size.y - FLOOR_Y), false)
	_block(Rect2(-32, 0, 32, ROOM.size.y), false)
	_block(Rect2(ROOM.size.x, 0, 32, ROOM.size.y), false)
	_block(Rect2(800, 256, 96, 8), true)
	_block(Rect2(944, 200, 96, 8), true)
	_block(Rect2(1090, 256, 96, 8), true)


## A solid (or one-way) stone block with greybox tile shading drawn from 1-px rects.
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
	var art: Node2D = _BlockArt.new()
	art.set("rect", r)
	art.set("oneway", oneway)
	add_child(art)


func _build_targets() -> void:
	straw_a = StrawDummy.new()
	straw_a.name = "StrawA"
	straw_a.position = Vector2(260, FLOOR_Y)
	add_child(straw_a)
	straw_b = StrawDummy.new()
	straw_b.name = "StrawB"
	straw_b.position = Vector2(400, FLOOR_Y)
	add_child(straw_b)
	walker = MovingDummy.new()
	walker.name = "Walker"
	walker.patrol_from_x = 540.0
	walker.patrol_to_x = 700.0
	walker.position = Vector2(540, FLOOR_Y)
	add_child(walker)
	lantern = PogoLantern.new()
	lantern.position = Vector2(480, FLOOR_Y - 90)
	add_child(lantern)
	turret = TurretDummy.new()
	turret.name = "Turret"
	turret.position = Vector2(1500, FLOOR_Y)
	add_child(turret)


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
