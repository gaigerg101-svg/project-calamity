class_name FinaleBackdrop
extends Node2D
## Run 14 lane A: the painted spaces behind the Ledge and the Fall (FINALE.md 15.2, the value plan), drawn in screen space on the room's sky layer, in whole
## pixels, 16 px past every screen edge (a shake never shows a void). Art: assets/finale/*.png, baked by tools/r14/make_finale_art.py.
##   LEDGE  storm sky with the far clouds baked in > far cloud layer > the break in the clouds > far spires > near cloud layer > mid towers (the tallest spire
##          stands in the break) > the dark academy wall right behind the fighters (knee to head height is this, sky only above). Furthest layer slowest.
##   FALL   sky with a cold horizon band low > far cloud > the academy, shrinking > mid cloud > far cliff > wisps > the near cliff (the darkest shape) > the
##          ground, rising below 10%, with one warm dawn band in the ending. Every layer steps on the debris field's own whole-pixel pattern.
## The room sets `mode`, `cam_pos`, `scrolled`, `ratio`. Lane B's beats may call open_break / lightning through the room.
## Run 15 Step 0 (GG, 11 Nov: "I said not to make backgrounds"): every painted scenery picture (SCENERY) is OFF by default behind F2 DESIRE > PAINTED
## SCENERY. Off, load_png returns null for them, `mode` reads &"off" (the room's plain FallSky bands, rain and streaks show instead) and the end of the
## fall draws only a plain dark ground rising and the dawn band. The files stay. Play surfaces (floor, deck, rock, door, rubble) are not scenery.

const DIR: String = "res://assets/finale/"
const EDGE: int = 16
const FIGHT_TOP: float = -72.0  ## the camera's top on the Ledge at fighting height
const LIGHTNING_F: int = 3

const ROW: StringName = &"r15b_painted_scenery"
const TAB: String = "DESIRE"
## Painted scenery (Run 14): the window, organ, statues, banners, towers, spires, clouds, storm skies, the academy, the cliffs, the painted landscape.
const SCENERY: Array[String] = ["chamber_wall", "chamber_props", "chamber_frame", "chamber_frame_broken", "chamber_floor", "banner_0", "banner_1", "breach_hole",
		"ledge_sky", "ledge_sky_lit", "ledge_towers_far", "ledge_towers_mid", "ledge_towers_near", "ledge_cloud_far", "ledge_cloud_near", "ledge_break_0",
		"ledge_break_1", "ledge_break_2", "ledge_statue", "fall_sky", "fall_cloud_far", "fall_cloud_mid", "fall_cloud_wisp", "fall_cliff_far", "fall_cliff_near",
		"fall_academy_0", "fall_academy_1", "fall_academy_2", "fall_academy_3", "fall_ground"]
const PLAIN_GROUND: Color = Color("0b0912")
const PLAIN_GROUND_EDGE: Color = Color("2e2742")
static var _registered: bool = false

var _mode: StringName = &"off"
var mode: StringName:  ## off, ledge, fall (reads &"off" while the painted scenery is off)
	get:
		return _mode if FinaleBackdrop.painted() else &"off"
	set(v):
		_mode = v
var cam_pos: Vector2 = Vector2.ZERO  ## the camera's top-left, world px
var scrolled: int = 0
var ratio: float = 1.0  ## the fall: her health share, 1 at the top
var ground_k: float = 0.0  ## 0..1, the ground's rise (eased here, a pixel at a time)
var ending: bool = false  ## the dawn band
var break_stage: int = -1  ## -1 closed, 0..2 open wider
var paused: bool = false
var t: int = 0
var ground_px: int = 0
var _lit: int = 0
var _tex: Dictionary[StringName, Texture2D] = {}


static func register_f2() -> void:
	if _registered:
		return
	_registered = true
	F2Tunables.add_toggle(TAB, ROW, "PAINTED SCENERY", "OFF (Run 15, GG: no backgrounds): plain dark rooms, floor, walls, one shaft of light, rain and weather. ON: Run 14's painted window, organ, statues, towers, spires, storm sky and fall cliffs (kept for reference only)", false)


static func painted() -> bool:
	return F2Tunables.get_b(ROW, false)


func _ready() -> void:
	FinaleBackdrop.register_f2()
	z_index = -40
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func tex(id: StringName) -> Texture2D:
	if not _tex.has(id):
		_tex[id] = FinaleBackdrop.load_png(String(id))
	return _tex[id]


## The imported texture, or (a fresh checkout before its first import) the PNG itself.
static var _cache: Dictionary[String, Texture2D] = {}  ## kept alive: a texture drawn from a local variable is freed before the frame is rendered


## Run 15: with the painted hall off the Chamber still needs a back wall (a wall, not a background: without it the sky layer shows through the whole
## room once the wall breaks). Plain dark ashlar at the painted wall's size, two values, whole pixels, generated once.
const PLAIN_WALL_SIZE: Vector2i = Vector2i(368, 240)
const PLAIN_WALL: Color = Color("15121f")
const PLAIN_JOINT: Color = Color("1d1929")
static var _plain_wall: Texture2D = null


static func plain_wall() -> Texture2D:
	if _plain_wall != null:
		return _plain_wall
	var sz: Vector2i = ChamberDressing.AREA  # Run 15: the room's own size (lane A widened it to 608 x 272; the painted wall was 368 x 240)
	var img: Image = Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	img.fill(PLAIN_WALL)
	for y: int in range(0, sz.y, 12):
		for x: int in sz.x:
			img.set_pixel(x, y, PLAIN_JOINT)
		var off: int = 0 if (y / 12) % 2 == 0 else 12
		for x: int in range(off, sz.x, 24):
			for yy: int in range(y, mini(y + 12, sz.y)):
				img.set_pixel(x, yy, PLAIN_JOINT)
	_plain_wall = ImageTexture.create_from_image(img)
	return _plain_wall


## Painted scenery comes back null while F2 PAINTED SCENERY is off; `any` = true loads it anyway (tests of the files).
static func load_png(id: String, any: bool = false) -> Texture2D:
	if not any and id in SCENERY and not FinaleBackdrop.painted():
		return FinaleBackdrop.plain_wall() if id == "chamber_wall" else null
	if _cache.has(id):
		return _cache[id]
	var path: String = DIR + id + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	else:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		t = ImageTexture.create_from_image(img) if img != null else null
	_cache[id] = t
	return t


## Lightning inside the clouds: the SKY layer alone is lit for a few ticks, so the towers turn to silhouettes. The screen never whitens.
func lightning() -> void:
	_lit = LIGHTNING_F


func open_break(stage: int) -> void:
	break_stage = clampi(stage, -1, 2)


func ground_target_px() -> int:
	return roundi(clampf(ground_k, 0.0, 1.0) * 176.0)


func _physics_process(_delta: float) -> void:
	if _mode == &"off":
		return
	if not paused:
		t += 1
		if _lit > 0:
			_lit -= 1
	if ending and not paused:
		dawn_t += 1
	var want: int = ground_target_px()
	if ground_px != want and (t % 2 == 0 or paused):
		ground_px += signi(want - ground_px)
	queue_redraw()


func _tile_x(id: StringName, x: int, y: int) -> void:
	var tx: Texture2D = tex(id)
	var w: int = tx.get_width()
	var x0: int = posmod(x + EDGE, w) - w - EDGE
	while x0 < 640 + EDGE:
		draw_texture(tx, Vector2(x0, y))
		x0 += w


func _tile_y(id: StringName, x: int, y: int) -> void:
	var tx: Texture2D = tex(id)
	var h: int = tx.get_height()
	var y0: int = posmod(y + EDGE, h) - h - EDGE
	while y0 < 360 + EDGE:
		draw_texture(tx, Vector2(x, y0))
		y0 += h


func _draw() -> void:
	if not FinaleBackdrop.painted():
		_draw_plain()
		return
	match mode:
		&"ledge":
			_draw_ledge()
		&"fall":
			_draw_fall()


func _draw_ledge() -> void:
	var cx: float = cam_pos.x - 8.0
	var up: float = cam_pos.y - FIGHT_TOP  # > 0 on the walk (the camera sits lower): the layers ride up a little
	draw_texture(tex(&"ledge_sky_lit" if _lit > 0 else &"ledge_sky"), Vector2(-EDGE, -EDGE))
	_tile_x(&"ledge_cloud_far", -(t / 8), 6)
	var mid: Vector2i = Vector2i(-EDGE - int(cx * 0.2), -62 - int(up * 0.2))
	if break_stage >= 0:
		draw_texture(tex(StringName("ledge_break_%d" % break_stage)), Vector2(mid.x + 506, mid.y + 62))
	_tile_x(&"ledge_towers_far", -EDGE - int(cx * 0.08), -38 - int(up * 0.08))
	_tile_x(&"ledge_cloud_near", -(t / 3), -14)
	_tile_x(&"ledge_towers_mid", mid.x, mid.y)
	var near_y: int = 46 - int(up * 0.45)
	_tile_x(&"ledge_towers_near", -EDGE - int(cx * 0.45), near_y)
	draw_rect(Rect2(-EDGE, near_y + 300, 640 + EDGE * 2, 200), Color("131833"))


func _draw_fall() -> void:
	draw_texture(tex(&"fall_sky"), Vector2(-EDGE, -EDGE))
	_tile_y(&"fall_cloud_far", -EDGE, -(scrolled / 4))
	var a: int = clampi(int((1.0 - ratio) * 4.0), 0, 3)  # four native sizes: it shrinks as her health falls
	draw_texture(tex(StringName("fall_academy_%d" % a)), Vector2(96 - a * 8, -EDGE + 4 - a * 2))
	_tile_y(&"fall_cloud_mid", -EDGE, -(scrolled / 2))
	_tile_y(&"fall_cliff_far", -EDGE, -scrolled)
	_tile_y(&"fall_cloud_wisp", -EDGE, -(scrolled * 3 / 2))
	_tile_y(&"fall_cliff_near", -EDGE, -(scrolled * 2))
	if ground_px > 0:
		var gy: int = 360 + EDGE - ground_px
		if ending:
			draw_texture(tex(&"fall_dawn"), Vector2(-EDGE, gy - 14))
		draw_texture(tex(&"fall_ground"), Vector2(-EDGE, gy))


## Painted scenery off: only the end of the fall shows here: a plain dark ground rising low on the screen (a motion cue, no landscape) and, in the
## ending, a dawn band over it that grows in row by row (Run 15 T5, critic: "no dawn"). Flat palette colours, ordered dither, whole pixels.
const PLAIN_GROUND_MAX: int = 56
const DAWN_HI: Color = Color("ffc890")
const DAWN_LO: Color = Color("9a1d3c")
const DAWN_F: int = 90
var dawn_t: int = 0  ## ticks of dawn so far (tests)


func _draw_plain() -> void:
	if _mode != &"fall":
		return
	var g: int = mini(ground_px, PLAIN_GROUND_MAX)
	if g <= 0 and not ending:
		return
	var gy: int = 360 + EDGE - g
	if ending:
		# Run 15 (critic B3: "a crimson checker strip with a gold dotted line"): a wide warm dawn on the horizon: solid rows (gold at the horizon, crimson
		# above) and ONE ordered-dither step into the night sky above them, growing in over DAWN_F ticks. No dotted line anywhere.
		var k: float = clampf(float(dawn_t) / float(DAWN_F), 0.0, 1.0)
		var hi_rows: int = int(6.0 * k)
		var lo_rows: int = int(10.0 * k)
		if hi_rows > 0:
			draw_rect(Rect2(-EDGE, gy - hi_rows, 640 + EDGE * 2, hi_rows), DAWN_HI)
		if lo_rows > 0:
			draw_rect(Rect2(-EDGE, gy - hi_rows - lo_rows, 640 + EDGE * 2, lo_rows), DAWN_LO)
			var top: int = gy - hi_rows - lo_rows - 4
			for y: int in range(top, top + 4):  # the single dither step: a 2x2 checker of crimson over the sky
				for x: int in range(-EDGE + posmod(y, 2), 640 + EDGE, 2):
					draw_rect(Rect2(x, y, 1, 1), DAWN_LO)
	draw_rect(Rect2(-EDGE, gy, 640 + EDGE * 2, g + EDGE), PLAIN_GROUND)
	draw_rect(Rect2(-EDGE, gy, 640 + EDGE * 2, 1), PLAIN_GROUND_EDGE)
