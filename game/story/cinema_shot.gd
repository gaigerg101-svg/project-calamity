class_name CinemaShot
extends CanvasLayer
## Run 19 lane B: a DRAWN cutscene over the world (the ride down, the Bottom, the choice, both endings). Whole-pixel art on a stage
## node, a virtual camera that EASES (rounded to whole pixels), an instant integer 2x smash at most (GG, 11 Nov), letterbox bars, no
## fades. The scene is a list of SHOTS (tick lengths); between two shots the cut waits for the music's next beat (Music.ticks_to_next_beat,
## at most one beat; 0 with MUSIC SYNC off), so every cut lands on a beat. It starts the moment it is made (never waits for the music).
## Skippable once seen (attack / jump / Esc): skip() jumps to the last state. `finished` fires once.

signal finished

const LAYER: int = 51  ## over the world (and the beat overlay's under layer 39) and the room's UI (50: t2a sheet, the boss bar showed over the drop), under its bars and cards (55)
const BARS: int = 40
const BAR: Color = Color("0b0912")
const W: int = 640
const H: int = 360
const MAX_BEAT_WAIT: int = 30  ## a cut never waits longer than this for the beat (144 BPM: a beat is 25 ticks)

static var seen: Dictionary = {}  ## id -> true once a shot list played to its end (skippable after the first view)
static var made: int = 0  ## tests

var id: StringName = &""
var shots: PackedInt32Array = PackedInt32Array()  ## the shots' lengths in ticks
var shot: int = 0  ## the shot on screen
var st: int = 0  ## ticks into it
var t: int = 0  ## ticks since the start (beat waits included)
var waiting: int = 0  ## ticks left before the next cut (the beat wait)
var cut_ticks: Array[int] = []  ## tests: the tick each cut happened on
var cam: Vector2 = Vector2(320.0, 180.0)  ## the view's centre on the stage
var smash: int = 1  ## 1 or 2 (an instant integer 2x: never in between)
var bars: bool = true
var done: bool = false
var free_on_finish: bool = true  ## Run 20 C: a shot followed by another drawn shot keeps its last frame up and frees itself
var skippable: bool = false
var stage: Node2D = null  ## the world of the shot (moves with the camera)
var frame: Node2D = null  ## every layer of the picture (the 2x smash scales this, the whole frame)
var bars_c: Control = null  ## the letterbox bars, outside the frame
var back: Control = null  ## screen-space layer under the stage (skies)
var front: Control = null  ## screen-space layer over the stage (streaks, fog, bars, cards)
var _skip_armed: bool = false
var _skip_held: int = 0  ## Run 33 S: ticks the skip key has been held (SkipHold)
## Run 19 B (the lead: the ride's first draw cost 84 + 127 ms): a shot can be PREPARED ahead (built, its textures loaded, drawn once behind
## the world for WARM_F frames, then hidden) and RELEASED at the cut: no frame over 33 ms at a cut.
const WARM_F: int = 3
var held: bool = false
var _held_t: int = 0


## Start a prepared shot now (it starts at its first tick, on top).
func release() -> void:
	if not held:
		return
	held = false
	layer = LAYER
	visible = true
	t = 0
	shot = 0
	st = 0
	waiting = 0
	cut_ticks.clear()
	_shot_start(0)
	_apply_cam()


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	made += 1


func _ready() -> void:
	if held:
		layer = -100  # behind the world while it warms
	# Run 19 B (the B1 critic, hard fail: "2x sprites over a 1x sky"): every layer of the shot lives under FRAME, and the 2x smash scales
	# the frame (the WHOLE picture, one pixel size everywhere), never the stage alone; the letterbox bars stay outside it
	frame = Node2D.new()
	frame.name = "Frame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(frame)
	back = _layer_control("Back")
	stage = Node2D.new()
	stage.name = "Stage"
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(stage)
	front = _layer_control("Front")
	bars_c = Control.new()
	bars_c.name = "Bars"
	bars_c.size = Vector2(W, H)
	bars_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bars_c)
	back.draw.connect(_draw_back)
	front.draw.connect(_draw_front_layer)
	bars_c.draw.connect(_draw_bars)
	skippable = bool(seen.get(id, false))
	_build()
	_shot_start(0)
	_apply_cam()


func _layer_control(n: String) -> Control:
	var c: Control = Control.new()
	c.name = n
	c.size = Vector2(W, H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # the tiled dither textures
	frame.add_child(c)
	return c


## The ticks the next cut waits for the beat (0 when the conductor is off or not playing).
static func beat_wait() -> int:
	var m: Node = Engine.get_main_loop().root.get_node_or_null(^"Music") if Engine.get_main_loop() is SceneTree else null
	if m == null or not m.has_method(&"ticks_to_next_beat"):
		return 0
	return clampi(int(m.call(&"ticks_to_next_beat")), 0, MAX_BEAT_WAIT)


static func music() -> Node:
	return Engine.get_main_loop().root.get_node_or_null(^"Music") if Engine.get_main_loop() is SceneTree else null


func _physics_process(_delta: float) -> void:
	if done:
		return
	if held:
		_held_t += 1
		if _held_t == WARM_F:
			visible = false  # drawn behind the world for a few frames (shaders and textures warm), then hidden until released
		return
	t += 1
	if skippable and _skip_pressed():
		skip()
		return
	if waiting > 0:
		waiting -= 1
		_shot_tick(shot, st)  # the shot keeps moving while the cut waits for its beat
		st += 1
		if waiting == 0:
			_next_shot()
	else:
		_shot_tick(shot, st)
		st += 1
		if st >= shots[shot]:
			waiting = beat_wait() if shot + 1 < shots.size() else 0
			if waiting == 0:
				_next_shot()
	_apply_cam()
	back.queue_redraw()
	front.queue_redraw()
	bars_c.queue_redraw()


func _next_shot() -> void:
	if shot + 1 >= shots.size():
		_finish()
		return
	_shot_start(shot + 1)


func _shot_start(n: int) -> void:
	shot = n
	st = 0
	cut_ticks.append(t)
	_on_shot(n)


func _skip_pressed() -> bool:
	var any: bool = SkipHold.keys_down()  # Run 33 S: Jump / Esc only (a click never skips), held 0.6 s
	if not any:
		_skip_armed = true  # a press held from before the shot never skips it
	_skip_held = SkipHold.advance(_skip_held, any and _skip_armed)
	return SkipHold.done(_skip_held)


## Jump to the end: the last shot's last state, then finished.
func skip() -> void:
	if done:
		return
	shot = shots.size() - 1
	st = maxi(0, shots[shot] - 1)
	_on_skip()
	_finish()


func _finish() -> void:
	if done:
		return
	done = true
	seen[id] = true
	_on_finish()
	finished.emit()
	if free_on_finish:
		queue_free.call_deferred()


func _apply_cam() -> void:
	var s: float = float(smash)
	frame.scale = Vector2(s, s)  # pixel-ok: the authored instant integer 2x smash of a drawn cutscene: the WHOLE frame (CLAUDE.md rule 2)
	frame.position = (Vector2(W * 0.5, H * 0.5) * (1.0 - s)).round()
	if smash != 1 and not frame.has_meta(&"pixel_ok"):
		frame.set_meta(&"pixel_ok", true)  # PixelGuard: the smash is authored
		for c: Node in frame.find_children("*", "", true, false):
			c.set_meta(&"pixel_ok", true)
	stage.position = (Vector2(W * 0.5, H * 0.5) - cam.round()).round()


## An eased value: 0..1 smoothstep of `a` in [0, len].
static func ease_k(a: float, length: float) -> float:
	var u: float = clampf(a / maxf(1.0, length), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _draw_front_layer() -> void:
	_draw_front()


func _draw_bars() -> void:
	if bars:
		bars_c.draw_rect(Rect2(0.0, 0.0, float(W), float(BARS)), BAR)
		bars_c.draw_rect(Rect2(0.0, float(H - BARS), float(W), float(BARS)), BAR)
	_draw_over()


## A sprite on the stage showing one cell of a strip. Its origin is `anchor` in the cell (feet, or the body's middle).
static func strip_sprite(tex: Texture2D, cell: Vector2i, anchor: Vector2i) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0.0, 0.0, float(cell.x), float(cell.y))
	s.offset = -Vector2(anchor)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.set_meta(&"cell", cell)
	s.set_meta(&"anchor", anchor)
	return s


## Show drawing `i` of the strip on `s` (cells in one row, or in rows of `cols`). flip: mirrored about its anchor column.
static func show_cell(s: Sprite2D, i: int, flip: bool = false, cols: int = 0) -> void:
	var cell: Vector2i = s.get_meta(&"cell") as Vector2i
	var an: Vector2i = s.get_meta(&"anchor") as Vector2i
	var c: int = cols if cols > 0 else maxi(1, s.texture.get_width() / cell.x)
	s.region_rect = Rect2(float((i % c) * cell.x), float((i / c) * cell.y), float(cell.x), float(cell.y))
	s.flip_h = flip
	s.offset = Vector2(-float(cell.x - an.x) if flip else -float(an.x), -float(an.y))


const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
static var _dither: Dictionary = {}


## A 4x4 tile of `c` where the ordered-dither threshold is under `level` (1..16; 16 = solid): tiled over a rect, a flat translucency made of
## whole opaque pixels (zero-mixel rule 3).
static func dither_tex(c: Color, level: int) -> Texture2D:
	var key: String = "%s_%d" % [c.to_html(false), level]
	if _dither.has(key):
		return _dither[key] as Texture2D
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for y: int in 4:
		for x: int in 4:
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0) if BAYER[y * 4 + x] < level else Color(0, 0, 0, 0))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_dither[key] = tex
	return tex


## A band edge (Run 19 B, the walkthrough's dotted-line check: dithered seams read as 1-px dotted rows): a SOLID wavy edge: the next colour
## rises into this band in whole-pixel columns 2 px wide, its height a slow wave (cloud-like), never a dither.
static func seam(c: CanvasItem, y: int, col: Color, phase: float = 0.0) -> void:
	for x: int in range(0, W, 2):
		var hgt: int = int(roundf(3.0 + 2.0 * sin(float(x) * 0.031 + phase + float(y) * 0.17) + 1.5 * sin(float(x) * 0.093 + float(y))))
		if hgt > 0:
			c.draw_rect(Rect2(float(x), float(y - hgt), 2.0, float(hgt)), col)


## Sky bands top to `horizon` (the last colour fills below it), shifted up by `lift`; each edge a stepped dither seam.
static func bands(c: CanvasItem, cols: Array[Color], lift: float, horizon: float) -> void:
	var n: int = cols.size()
	var y0: int = 0
	for i: int in n:
		var y1: int = int(roundf(lerpf(-lift, horizon, float(i + 1) / float(n))))
		if i == n - 1:
			y1 = H
		if y1 > y0:
			c.draw_rect(Rect2(0.0, float(y0), float(W), float(y1 - y0)), cols[i])
		if i + 1 < n and y1 < H and y1 > 0:
			seam(c, y1, cols[i + 1])
		y0 = maxi(y0, y1)


## The key bound to an input action, short ("LMB", "RMB", "E", "SPACE").
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return String(action).to_upper()
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventMouseButton:
			var b: int = (e as InputEventMouseButton).button_index
			return "LMB" if b == MOUSE_BUTTON_LEFT else ("RMB" if b == MOUSE_BUTTON_RIGHT else "MOUSE %d" % b)
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code).to_upper()
	return String(action).to_upper()


# ------------------------------------------------------------------ for the shot scripts
func _build() -> void:
	pass


func _on_shot(_n: int) -> void:
	pass


func _shot_tick(_n: int, _st: int) -> void:
	pass


func _on_skip() -> void:
	pass


func _on_finish() -> void:
	pass


func _draw_back() -> void:
	pass


func _draw_front() -> void:
	pass


## Drawn over the bars, never scaled by the smash (prompts, cards).
func _draw_over() -> void:
	pass
