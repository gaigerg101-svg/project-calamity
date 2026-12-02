extends Node2D
## Run 15 lane D: the showcase's landing room (between the opening fall and the finale): plain placeholder blocks (the enemy hall's greybox, no
## background), about 60 s: a short walk, one Ichor Thrall alone (learn the parry), a gap you can jump or walk on air over (Veilwalkers), then a
## mixed wave (a thrall, a bloat hound, a Tether Shade when it exists).
## The way out on the right opens when the last enemy of the room is down; walking through it is Showcase.next (outside the chain: the lab).
## A tape may set {"no_enemies": true} (captures of the room alone).

const FLOOR_Y: int = 320
const ROOM: Rect2 = Rect2(0, 0, 1280, 360)
const BG_COLOR: Color = Color(0.07, 0.07, 0.1)
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"
const EXIT_X: float = 1250.0
const ENEMY_SCENES: Dictionary[StringName, String] = {
	&"bloat_hound": "res://game/enemies/bloat_hound/bloat_hound.tscn",
	&"gullet_miner": "res://game/enemies/gullet_miner/gullet_miner.tscn",
	&"warded_pilgrim": "res://game/enemies/warded_pilgrim/warded_pilgrim.tscn",
	&"ichor_thrall": "res://game/enemies/ichor_thrall/ichor_thrall.tscn",
	&"hollow_acolyte": "res://game/enemies/hollow_acolyte/hollow_acolyte.tscn",
	&"gilt_duelist": "res://game/enemies/gilt_duelist/gilt_duelist.tscn",
	&"thrall_lancer": "res://game/enemies/thrall_lancer/thrall_lancer.tscn",
}
## Run 16 D: the second lesson. When the first Thrall (parry) is down, one Thrall Lancer walks in alone on the same floor: its lunge is red, it
## cannot be parried, so the answer is a jump or a dash. F2 WORLD > LANDING: THRALL LANCER; OFF = the room as it was (two waves).
const LANCER_ROW: StringName = &"r16d_lancer"
const LANCER_DEFAULT: bool = true
const LANCER_X: Vector2 = Vector2(96.0, 560.0)  ## it appears between these (never by the gap's edge), 150 px ahead of him
## [trigger x (the hero passes it), [[id, x], ...]]: wave 1 near the start, wave 2 past the gap. Ids whose scene does not exist yet are skipped.
const WAVES: Array[Array] = [
	[260.0, [[&"ichor_thrall", 470.0]]],  # one thrall alone: learn the parry
	[760.0, [[&"ichor_thrall", 960.0], [&"bloat_hound", 1060.0], [&"hollow_acolyte", 1150.0]]],  # then a mix (Run 21 B: the Tether Shade never
	# existed, spawn returned null; the Hollow Acolyte, an academy priest, stands behind the others and wards them: kill it first)
]

@onready var hero: Hero = $Hero
@onready var cam: PixelCamera = $Camera
var spawned: Array[IchorEnemy] = []
var wave: int = 0
var exit_open: bool = false
var ticks: int = 0
var left: bool = false
var hint: Label
var lancer_met: bool = false  ## the Lancer has been spawned (or the switch is off)
var lancer: IchorEnemy = null
## Run 21 B (the leftover: one more existing type, reviewed and placed): in the mixed wave the Thrall (already met alone in wave 1) is an
## academy fencer, the Gilt Duelist: its thrusts shine gold (parry them, the room's first lesson grown up) and it guards front blows.
## (Run 22 C1: the F2 switch is retired, GG 13 Nov; the Duelist always stands in the mixed wave.)


static func register_f2() -> void:
	F2Tunables.add_toggle("WORLD", LANCER_ROW, "LANDING: THRALL LANCER", "Run 16: the landing room's second lesson. ON: when the first Thrall is down a Thrall Lancer walks in (it coils low, then lunges; red: jump or dash, it cannot be parried). OFF: the room as it was", LANCER_DEFAULT)


const FAR_PNG: String = "res://art/arenas/landing/far_r21.png"
## Run 22 C (P0, the critic: "the landing room's fighting band is a plain dark wall"): the wainscot behind the fighters a lighter step (lit bevelled panels,
## a lit rail, a skirting: tools/r22/c_landing.py). F2 WORLD > LANDING: LIGHTER FIGHT BAND; OFF = Run 21's far plate.
const FAR_PNG_R22: String = "res://art/arenas/landing/far_r22.png"
const BAND_ROW: StringName = &"r22c_landing_band"


static func band_on() -> bool:
	return F2Tunables.get_b(BAND_ROW, true)


static func far_png() -> String:
	return FAR_PNG_R22 if band_on() and ResourceLoader.exists(FAR_PNG_R22) else FAR_PNG
const FLOOR_PNG: String = "res://art/arenas/landing/floor.png"
const PIT_PNG: String = "res://art/arenas/landing/pit.png"
const FLOOR_X0: int = -160  ## world x of the floor strip's first column (tools/r21/b_landing.py)


static func lancer_on() -> bool:
	return F2Tunables.get_b(LANCER_ROW, LANCER_DEFAULT)


var _backdrop: IntroBackdrop = null


func _ready() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.layer = -100
	var rect: ColorRect = ColorRect.new()
	rect.color = BG_COLOR
	rect.size = Vector2(640, 360)
	bg.add_child(rect)
	add_child(bg)
	move_child(bg, 0)
	var bd: IntroBackdrop = IntroBackdrop.make(far_png(), &"landing")  # Run 17 C: mock-up 14's tiers far off, dim (F2 ARENA ART)
	bd.room_w = ROOM.size.x
	bd.z_index = -20  # behind the blocks and everything that moves
	add_child(bd)
	move_child(bd, 1)
	_backdrop = bd
	EnemyFx.register_f2()
	register_f2()
	F2Tunables.add_toggle("WORLD", BAND_ROW, "LANDING: LIGHTER FIGHT BAND", "ON (Run 22 C): the landing room's wall behind the fighters is a lit wainscot (bevelled panels, a lit rail, a skirting) instead of near-black. OFF: Run 21", true)
	_build_room()
	hero.position = Vector2(60, FLOOR_Y)
	hero.facing = 1
	hero.kill_y = ROOM.end.y + 48.0
	GameState.door_arrival = &""
	cam.room_rect = ROOM
	cam.limit_left = int(ROOM.position.x)
	cam.limit_top = int(ROOM.position.y)
	cam.limit_right = int(ROOM.end.x)
	cam.limit_bottom = int(ROOM.end.y)
	cam.reset()
	if _backdrop != null:
		_backdrop.cam = cam
	var ui: CanvasLayer = CanvasLayer.new()
	ui.layer = 50
	ui.name = "UI"
	add_child(ui)
	hint = Label.new()
	hint.add_theme_font_override(&"font", DamageNumber.pixel_font())
	hint.add_theme_font_size_override(&"font_size", 16)
	hint.add_theme_color_override(&"font_color", Color("b5b4d0"))
	hint.position = Vector2(8, 4)
	ui.add_child(hint)
	var menu: PlaytestMenu = PlaytestMenu.new()
	menu.name = "PlaytestMenu"
	menu.hero = hero
	ui.add_child(menu)
	RelicSet.apply_live_defaults(hero)
	if Bridge.playing and Bridge.tape.has("no_enemies"):
		wave = WAVES.size()
	_refresh_hint()
	_preload()


## Run 21 B (frame time): every enemy the room may spawn is loaded here, with its sheet (EnemyArt builds every drawing's frame / flash /
## aura texture on first use: the opening's first Thrall cost a 76 ms frame); held so the caches keep them.
var _warm: Array[Resource] = []
var _warm_art: Array[EnemyArt] = []


func _preload() -> void:
	for id: StringName in ENEMY_SCENES:
		var path: String = ENEMY_SCENES[id]
		if ResourceLoader.exists(path):
			_warm.append(load(path))
			_warm_art.append(EnemyArt.get_for(id, Color.WHITE))


var block_rects: Array[Rect2] = []  ## Run 18 C: every block the room built (tests: none floats)


func _build_room() -> void:
	_block(Rect2(-160, FLOOR_Y, 760, ROOM.size.y - FLOOR_Y), false)  # Run 19 C (the B1 critic: "the floor ends in a black void on the left"): the floor's stone reaches past any camera
	_block(Rect2(712, FLOOR_Y, ROOM.size.x - 712, ROOM.size.y - FLOOR_Y), false)  # the gap: 112 px, a jump, a dash or a walk on air
	_block(Rect2(-32, 0, 32, ROOM.size.y), false)
	_block(Rect2(ROOM.size.x, 0, 32, FLOOR_Y - 64), false)  # the way out: a gap at floor height in the right wall
	# Run 20 lead (the brief: "the landing room: the dark hole in the floor"): the gap was a flat black box. Now a broken floor: ragged
	# flagstone lips, the cut faces of the floor going down into shadow in hard bands, two fallen slabs wedged in the shaft. Drawing only.
	F2Tunables.add_toggle("WORLD", &"r20_landing_pit", "LANDING: BROKEN PIT", "ON (Run 20): the landing room's gap is a broken floor going down into shadow. OFF: Run 19's dark gap", true)
	if ArenaStack.art_on() and ResourceLoader.exists(PIT_PNG):
		var ps: Sprite2D = Sprite2D.new()  # Run 21 B: the gap as real broken stone (tools/r21/b_landing.py)
		ps.name = "PitArt"
		ps.centered = false
		ps.texture = load(PIT_PNG) as Texture2D
		ps.position = Vector2(600.0, float(FLOOR_Y))
		add_child(ps)
		move_child(ps, hero.get_index())
	elif F2Tunables.get_b(&"r20_landing_pit", true):
		var pit: _PitArt = _PitArt.new()
		pit.name = "PitArt"
		pit.rect = Rect2(600, FLOOR_Y, 112, ROOM.size.y - FLOOR_Y)
		add_child(pit)
		move_child(pit, hero.get_index())
	# Run 18 C Step 0 (GG's 04_landing_room.png): the two floating planks with no supports and the grey crate block are gone.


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
	var art: _BlockArt = _BlockArt.new()
	art.rect = r
	art.oneway = oneway
	if not oneway and int(r.position.y) == FLOOR_Y and ResourceLoader.exists(FLOOR_PNG):
		art.floor_tex = load(FLOOR_PNG) as Texture2D
	add_child(art)
	move_child(art, hero.get_index())  # Run 15 b2 strip: the crate drew over him; every block draws behind the hero


func spawn(id: StringName, x: float) -> IchorEnemy:
	var path: String = ENEMY_SCENES.get(id, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(x, float(FLOOR_Y))
	e.facing = -1 if x > hero.global_position.x else 1
	add_child(e)
	move_child(e, hero.get_index())
	spawned.append(e)
	return e


func alive() -> int:
	var n: int = 0
	for e: IchorEnemy in spawned:
		if is_instance_valid(e) and not e.dead:
			n += 1
	return n


func _physics_process(_delta: float) -> void:
	ticks += 1
	if wave < WAVES.size() and hero.global_position.x >= float(WAVES[wave][0]):
		for row: Variant in (WAVES[wave][1] as Array):
			var r: Array = row
			var id: StringName = r[0] as StringName
			if wave == 1 and id == &"ichor_thrall":
				id = &"gilt_duelist"
			spawn(id, float(r[1]))
		wave += 1
	if not lancer_met and wave == 1 and alive() == 0 and lancer_on() and hero.is_on_floor() and hero.global_position.x < 600.0:
		lancer_met = true  # the first Thrall is down: the second lesson walks in, alone, ahead of him on the first floor
		lancer = spawn(&"thrall_lancer", clampf(hero.global_position.x + 150.0, LANCER_X.x, LANCER_X.y))
	for e: IchorEnemy in spawned:  # nothing is ever left alive below the room (a body knocked into the gap would keep the way out shut)
		if is_instance_valid(e) and not e.dead and e.global_position.y > ROOM.end.y + 48.0:
			e.die()
	if not exit_open and wave >= WAVES.size() and alive() == 0:
		exit_open = true
	if ticks % 15 == 0:
		_refresh_hint()
	if exit_open and not left and hero.global_position.x >= EXIT_X:
		left = true
		if Showcase.active:
			Showcase.next(get_tree())
		else:
			get_tree().change_scene_to_file.call_deferred(LAB_SCENE)


func _refresh_hint() -> void:
	if hint == null:
		return
	hint.text = ("THE WAY ON IS OPEN  >" if exit_open else "") if alive() == 0 else ""


class _BlockArt extends Node2D:
	var rect: Rect2 = Rect2()
	var oneway: bool = false
	var floor_tex: Texture2D = null  ## Run 21 B: the drawn floor strip (world x FLOOR_X0 at its column 0)

	func _draw() -> void:
		if floor_tex != null and ArenaStack.art_on():
			var sx: int = int(rect.position.x) - FLOOR_X0
			var w: int = mini(int(rect.size.x), floor_tex.get_width() - sx)
			var h: int = mini(int(rect.size.y), floor_tex.get_height())
			draw_texture_rect_region(floor_tex, Rect2(rect.position, Vector2(w, h)), Rect2(sx, 0, w, h))
			return
		var stone: Color = Color(0.27, 0.29, 0.36)
		var hi: Color = Color(0.38, 0.41, 0.5)
		var lo: Color = Color(0.18, 0.19, 0.25)
		if oneway:
			var wood: Color = Color(0.52, 0.38, 0.24)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 4)), wood)
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), wood.lightened(0.3))
			draw_rect(Rect2(rect.position + Vector2(0, 4), Vector2(rect.size.x, 1)), wood.darkened(0.5))
			return
		if ArenaStack.art_on():
			_draw_ashlar()
			return
		draw_rect(rect, stone)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), hi)
		var y: float = rect.position.y + 16.0
		while y < rect.end.y:
			draw_rect(Rect2(rect.position.x, y, rect.size.x, 1), lo)
			y += 16.0

	## Run 17 C (the lead): the Cloister's ashlar, dim (F2 ARENA ART): courses of 16 px, upright joints every 32 px offset each course, a lit
	## top edge and a lit left face where a block starts, a shadowed right face; a few chipped and darker stones so it is not a grid.
	func _draw_ashlar() -> void:
		var body: Color = Color("292636")
		var body2: Color = Color("2e2742")
		var joint: Color = Color("13121c")
		var lit: Color = Color("5f5465")
		var lit2: Color = Color("4b4357")
		var side: Color = Color("1d1b29")
		var x0: int = int(rect.position.x)
		var y0: int = int(rect.position.y)
		var w: int = int(rect.size.x)
		var h: int = int(rect.size.y)
		draw_rect(rect, body)
		var cy: int = 0
		while cy < h:
			var row: int = cy / 16
			var off: int = 8 if row % 2 == 0 else 24
			var ch: int = mini(16, h - cy)
			var bx: int = -off
			while bx < w:
				var sx: int = maxi(bx, 0)
				var ex: int = mini(bx + 32, w)
				var seed: int = (x0 + bx) * 7 + (y0 + cy) * 13
				if posmod(seed, 5) == 0:
					draw_rect(Rect2(x0 + sx, y0 + cy, ex - sx, ch), body2)  # a darker stone now and then
				draw_rect(Rect2(x0 + sx, y0 + cy, 1, ch - 1), lit2 if sx > 0 else lit)
				if posmod(seed, 7) == 0 and ex - sx > 6:
					draw_rect(Rect2(x0 + ex - 4, y0 + cy, 3, 2), joint)  # a chipped corner
				bx += 32
				if bx < w:
					draw_rect(Rect2(x0 + bx - 1, y0 + cy, 1, ch - 1), joint)
			draw_rect(Rect2(x0, y0 + cy + ch - 1, w, 1), joint)
			cy += 16
		draw_rect(Rect2(x0, y0, w, 1), lit)
		draw_rect(Rect2(x0, y0 + 1, w, 1), lit2)
		draw_rect(Rect2(x0 + w - 1, y0, 1, h), side)


## Run 20 lead: the gap in the landing room's floor as a broken pit (whole pixels, the room's ashlar colours, no alpha blends).
class _PitArt extends Node2D:
	var rect: Rect2 = Rect2()

	func _draw() -> void:
		var x0: int = int(rect.position.x)
		var y0: int = int(rect.position.y)
		var w: int = int(rect.size.x)
		var h: int = int(rect.size.y)
		# the shaft: hard bands, darker with depth (the floor's own body colour at the top)
		var bands: Array[Color] = [Color("1d1b29"), Color("17151f"), Color("13121c"), Color("0e0d15"), Color("0b0912")]
		for i: int in bands.size():
			var by: int = y0 + i * 6
			draw_rect(Rect2(x0, by, w, (6 if i < bands.size() - 1 else h - i * 6)), bands[i])
		# the cut faces of the floor on each side, going down into shadow (lit on the left face by the room's light)
		var face_l: Array[Color] = [Color("4b4357"), Color("383345"), Color("292636"), Color("1d1b29")]
		var face_r: Array[Color] = [Color("292636"), Color("1d1b29"), Color("17151f"), Color("13121c")]
		for i: int in face_l.size():
			draw_rect(Rect2(x0, y0 + i * 8, 10 - 2 * i, 8), face_l[i])
			draw_rect(Rect2(x0 + w - 10 + 2 * i, y0 + i * 8, 10 - 2 * i, 8), face_r[i])
			draw_rect(Rect2(x0 + 10 - 2 * i, y0 + i * 8, 1, 8), Color("13121c"))  # the face's edge against the dark
			draw_rect(Rect2(x0 + w - 11 + 2 * i, y0 + i * 8, 1, 8), Color("0b0912"))
		# ragged flagstone lips: broken teeth reaching into the gap, lit on top
		var teeth: Array[Vector3i] = [Vector3i(0, 9, 3), Vector3i(9, 4, 2), Vector3i(w - 7, 7, 3), Vector3i(w - 12, 5, 2)]
		for t: Vector3i in teeth:
			draw_rect(Rect2(x0 + t.x, y0, t.y, t.z), Color("292636"))
			draw_rect(Rect2(x0 + t.x, y0, t.y, 1), Color("5f5465"))
			draw_rect(Rect2(x0 + t.x, y0 + t.z, t.y, 1), Color("13121c"))
		# two fallen slabs wedged in the shaft, tilted in whole-pixel steps
		_slab(x0 + 22, y0 + 17, 26, 1)
		_slab(x0 + 60, y0 + 25, 22, -1)

	func _slab(x: int, y: int, length: int, dir: int) -> void:
		for i: int in length:
			var yy: int = y + (i / 6) * dir
			draw_rect(Rect2(x + i, yy, 1, 4), Color("292636"))
			draw_rect(Rect2(x + i, yy, 1, 1), Color("4b4357"))
			draw_rect(Rect2(x + i, yy + 4, 1, 1), Color("0b0912"))
