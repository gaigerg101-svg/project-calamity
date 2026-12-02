class_name SkyShaft
extends Node2D
## Run 13 lane D (K6: "the glow room looks weird and poor. No torches"): cold light falling through a crack in the ceiling. Two parts:
##   the BEAM   drawn: a column that widens as it falls, an ordered dither of two palette steels, densest under the crack, thinning to nothing at the
##              floor; a few motes drift down inside it. Whole pixels, alpha 255 (translucency by dither only).
##   the LIGHT  a PointLight2D whose picture is worked out in code at its real size: bright inside the column, a soft ordered-dither edge, a pool
##              where it meets the floor. 32 levels with a 4x4 Bayer step between them, so it reads as soft light, never a flat disc; a black margin
##              all round (Run 11's shared-atlas bleed). It lights the stone and whoever stands in it (his normals turn his top edges to it).
## Position the node at the crack (world px). `drop` = px to the floor.

const BEAM: Color = Color("4a4e5c")
const BEAM_HI: Color = Color("766c98")
const MOTE: Color = Color("b5b4d0")
const LIGHT_COLOR: Color = Color("b5c8ff")
const PAD: int = 8
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

@export var drop: int = 300
@export var top_half: int = 6
@export var bottom_half: int = 30
@export var lean: int = 18  ## px the column leans right by the floor
@export var energy: float = 0.9

var light: PointLight2D = null
var _t: int = 0
var _motes: Array[Vector2] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

static var _tex_cache: Dictionary = {}


func _ready() -> void:
	add_to_group(&"sky_shafts")
	z_index = -15
	_rng.seed = int(global_position.x)
	light = PointLight2D.new()
	light.name = "ShaftLight"
	light.texture = shaft_texture(drop, top_half, bottom_half, lean)
	light.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	light.color = LIGHT_COLOR
	light.energy = energy
	light.height = 60.0
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.position = Vector2(float(lean) * 0.5, float(drop) * 0.5).round()
	add_child(light)
	for i: int in 7:
		_motes.append(Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.0, 1.0)))
	queue_redraw()


func _physics_process(_delta: float) -> void:
	_t += 1
	for i: int in _motes.size():
		var m: Vector2 = _motes[i]
		m.y += 0.0015 + 0.0006 * float(i % 3)
		m.x += sin(float(_t) * 0.02 + float(i)) * 0.004
		if m.y > 1.0:
			m = Vector2(_rng.randf_range(-1.0, 1.0), 0.0)
		_motes[i] = m
	if _t % 2 == 0:
		queue_redraw()
	light.energy = energy * (0.94 + 0.06 * sin(float(_t) * 0.013))  # the clouds over the crack: a slow breath, never a flicker


func _half(k: float) -> float:
	return lerpf(float(top_half), float(bottom_half), k)


func _draw() -> void:
	for y: int in range(0, drop):
		var k: float = float(y) / float(drop)
		var cx: float = float(lean) * k
		var half: float = _half(k)
		var dens: float = (1.0 - k) * 0.55  # densest under the crack
		for x: int in range(int(cx - half), int(cx + half) + 1):
			var edge: float = 1.0 - absf(float(x) - cx) / maxf(half, 1.0)
			var v: float = dens * smoothstep(0.0, 0.5, edge)
			var b: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			if b < v * 0.5:
				draw_rect(Rect2(x, y, 1, 1), BEAM_HI if b < v * 0.2 else BEAM)
	for m: Vector2 in _motes:
		var y2: float = m.y * float(drop)
		var p: Vector2 = Vector2(float(lean) * m.y + m.x * _half(m.y) * 0.8, y2).round()
		draw_rect(Rect2(p, Vector2.ONE), MOTE)


## The light's picture: the column (bright, soft dithered sides) and a pool on the floor, centred in its box with PAD px of black all round.
static func shaft_texture(drop_px: int, top_h: int, bottom_h: int, lean_px: int) -> Texture2D:
	var key: String = "%d|%d|%d|%d" % [drop_px, top_h, bottom_h, lean_px]
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	# R52 begin
	if _async.has(key):  # Run 52 W (J-08): being built on a worker thread: take it (the rest of that build, never a second one)
		_land(key)
		return _tex_cache[key] as Texture2D
	var tex: ImageTexture = ImageTexture.create_from_image(shaft_image(drop_px, top_h, bottom_h, lean_px))
	_tex_cache[key] = tex
	return tex


## The picture's pixels (the loop that used to live in shaft_texture, unchanged): pure, so a worker thread may run it.
static func shaft_image(drop_px: int, top_h: int, bottom_h: int, lean_px: int) -> Image:
	# R52 end
	var pool_r: int = bottom_h + 26
	var w: int = absi(lean_px) + pool_r * 2 + PAD * 2
	var h: int = drop_px + 22 + PAD * 2
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var ox: float = float(w) * 0.5 - float(lean_px) * 0.5
	for y: int in range(PAD, h - PAD):
		var yy: float = float(y - PAD)
		var k: float = clampf(yy / float(drop_px), 0.0, 1.0)
		var cx: float = ox + float(lean_px) * k
		var half: float = lerpf(float(top_h), float(bottom_h), k) + 3.0
		for x: int in range(PAD, w - PAD):
			var d: float = absf(float(x) - cx) / half
			# Run 16 C s3: one strength all the way down (it rose from 0.75 to 1.0, which crossed a step near the floor: a brighter slab in the column's last third)
			# Session 4 (own grade: "the ceiling shafts read as grey slabs"): the light dies with distance from the crack (0.9 at the top to 0.45 at the
			# floor: two flat steps with a dithered border between them, never brighter towards the floor), and its flank is wide (the core is the
			# inner third), so the column has a soft stepped side instead of one flat slab with a thin edge.
			var col_v: float = (1.0 - smoothstep(0.3, 1.0, d)) * lerpf(0.9, 0.45, k) if yy <= float(drop_px) else 0.0
			var fy: float = (yy - float(drop_px)) / 10.0
			var pd: float = sqrt(pow((float(x) - cx) / float(pool_r), 2.0) + fy * fy)
			var pool_v: float = (1.0 - smoothstep(0.2, 1.0, pd)) * 0.55  # session 4: the pool is the column's last step, not a brighter disc at head height
			var v: float = clampf(maxf(col_v, pool_v), 0.0, 1.0)
			var lv: float = BandedLight.stepped(v, x, y, 3)  # Run 16 C: 3 flat steps with dithered borders (it was 32 levels: a smooth column with a soft round pool)
			img.set_pixel(x, y, Color(lv, lv, lv, 1.0))
	return img  # R52


# R52 begin
static var _async: Dictionary = {}  ## key -> {"task": int, "img": Array (one Image)}


## Run 52 W (docs/goal52/ROOM_AUDIT.md J-08): the picture's pixel loop on a worker thread (the Hall's 17 lean pictures cost 30-90 ms of the main thread each, one per 40 ticks under the Forest).
## `land_ready` / `land_one` put the finished ones in the cache (the texture upload is the only main-thread part). None headless: tests ask for `shaft_texture`.
static func warm_async(drop_px: int, top_h: int, bottom_h: int, lean_px: int) -> void:
	var key: String = "%d|%d|%d|%d" % [drop_px, top_h, bottom_h, lean_px]
	if _tex_cache.has(key) or _async.has(key):
		return
	var slot: Array = [null]
	var task: int = WorkerThreadPool.add_task(func() -> void: slot[0] = shaft_image(drop_px, top_h, bottom_h, lean_px), false, "sky shaft " + key)
	_async[key] = {"task": task, "img": slot}


static func _land(key: String) -> void:
	var e: Dictionary = _async[key] as Dictionary
	_async.erase(key)
	WorkerThreadPool.wait_for_task_completion(int(e["task"]))
	_tex_cache[key] = ImageTexture.create_from_image((e["img"] as Array)[0] as Image)


## Lands ONE finished build (the upload is the main thread's cost: a call a step). True while any is still building or waiting.
static func land_one() -> bool:
	for key: String in _async.keys():
		if WorkerThreadPool.is_task_completed(int((_async[key] as Dictionary)["task"])):
			_land(key)
			break
	return not _async.is_empty()
# R52 end
