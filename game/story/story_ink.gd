class_name StoryInk
extends CanvasLayer
## Run 27 T: the story's authored fade: ink closing in from the four edges (the lead, 16 Nov: "prefer ink closing from the edges over a
## full-screen dither"). An iris of ink (an ellipse the screen's shape) closes from the edges to the middle, its rim an ordered dither
## (whole pixels, alpha 0 / 255), holds across the scene change, then opens back out to the edges on the next scene.
##   StoryInk.close(tree, ticks, done)   close over `ticks`; `done` is called once it is full (change the scene there)
##   StoryInk.open_now(tree, ticks)      a scene that starts in ink (the card) opens on its own clock
## It lives on the root (a scene change does not take it), opens itself OPEN_FROM ticks after the current scene changed, frees itself when open.

const LAYER: int = 53
const OPEN_FROM: int = 3
const MAX_F: int = 600

static var current: StoryInk = null
static var focus_close: Vector2 = Vector2(320.0, 180.0)  ## Run 28 O: where the iris closes TO (screen px): the town shot's lit window
static var focus_open: Vector2 = Vector2(320.0, 180.0)
static var hud_after_open: bool = false  ## Run 28 O (the Forest's landing): the next scene's hero HUD waits until the iris is fully open  ## ... and where it opens FROM on the next scene (the home's lamp); reset when clear
static var log: Array[String] = []  ## tests: "close 48", "full", "open 30", "clear"

var k: float = 0.0  ## 0 clear .. 1 full ink
var mode: StringName = &"idle"  ## close | hold | open
var ticks: int = 48
var open_ticks: int = 30
var hold_open: bool = false  ## true: stay full after the scene changes until open_now() (a scene that wants the ink a while)
var f: int = 0
var _scene_id: int = 0
var _open_f: int = 0
var _done: Callable = Callable()
var _face: Control = null


static func ensure(tree: SceneTree) -> StoryInk:
	if current != null and is_instance_valid(current) and not current.is_queued_for_deletion():
		return current
	var v: StoryInk = StoryInk.new()
	v.name = "StoryInk"
	tree.root.add_child(v)
	current = v
	return v


## Ink closes from the edges over `n` ticks; `done` runs once it is full.
static func close(tree: SceneTree, n: int, done: Callable = Callable(), open_n: int = 30) -> StoryInk:
	var v: StoryInk = ensure(tree)
	v._scene_id = tree.current_scene.get_instance_id() if tree.current_scene != null else 0
	# R52 begin
	if n == JoinInk.OLD_CLOSE_F and open_n == JoinInk.OLD_OPEN_F:  # a room join's ink (40 / 30): the short pair when the place being left has its R52 ROOMS row ON
		var jp: Vector2i = JoinInk.pair(tree.current_scene)
		n = jp.x
		open_n = jp.y
	# R52 end
	v.mode = &"close"
	v.ticks = maxi(n, 1)
	v.open_ticks = maxi(open_n, 1)
	v._done = done
	v.f = 0
	log.append("close %d" % n)
	return v


## A scene that begins in full ink: it opens out to the edges over `n` ticks.
static func open_now(tree: SceneTree, n: int) -> void:
	var v: StoryInk = ensure(tree)
	v.k = maxf(v.k, 1.0) if v.mode != &"idle" else 1.0
	v.mode = &"open"
	v.open_ticks = maxi(n, 1)
	v.hold_open = false
	v._open_f = OPEN_FROM
	log.append("open %d" % n)


## True while any ink is on screen.
## The title's name card draws one pixel through the iris (fully clear) so its shader is compiled before the first fade.
static func warm(host: CanvasItem) -> void:
	if _iris == null:
		_iris = Shader.new()
		_iris.code = IRIS_SHADER
	var r: ColorRect = ColorRect.new()
	r.name = "InkWarm"
	r.size = Vector2(1.0, 1.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _iris
	m.set_shader_parameter(&"r", 2.0)
	r.material = m
	host.add_child(r)


static func up() -> bool:
	return current != null and is_instance_valid(current) and current.k > 0.0


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_face = Control.new()
	_face.size = Vector2(640.0, 360.0)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_face.draw.connect(_draw_face)
	add_child(_face)


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(_d: float) -> void:
	f += 1
	var tree: SceneTree = get_tree()
	var cs: Node = tree.current_scene
	match mode:
		&"close":
			k = minf(1.0, k + 1.0 / float(ticks))
			if k >= 0.96:  # the scene changes as the last pin of light closes (its load is under the ink: fewer black frames)
				k = 1.0
				mode = &"hold"
				log.append("full")
				var d: Callable = _done
				_done = Callable()
				if d.is_valid():
					d.call()
		&"hold":
			if cs != null and cs.get_instance_id() != _scene_id and not hold_open:
				_open_f += 1
				if _open_f > OPEN_FROM:
					mode = &"open"
					log.append("open %d" % open_ticks)
		&"open":
			k = maxf(0.0, k - 1.0 / float(open_ticks))
			if hud_after_open:
				_hud_visible(tree, k <= 0.0)
			if k <= 0.0:
				hud_after_open = false
				log.append("clear")
				focus_close = Vector2(320.0, 180.0)
				focus_open = Vector2(320.0, 180.0)
				queue_free()
				return
	if f >= MAX_F and mode == &"hold":
		mode = &"open"  # never stuck in ink
	_face.queue_redraw()


func _hud_visible(tree: SceneTree, on: bool) -> void:
	var h: Node = tree.get_first_node_in_group(&"hero")
	var hud: CanvasLayer = h.get_node_or_null(^"HeroHud") as CanvasLayer if h != null else null
	if hud != null and hud.visible != on:
		hud.visible = on


## Run 27 T (own read of the stills -> home strip: a shrinking rectangle reads as the picture boxing in): the ink is an IRIS, an ellipse
## the shape of the screen closing to its middle, its rim a 4 x 4 ordered dither (each pixel ink or not, never a mix), eased (smoothstep).
const IRIS_SHADER: String = """
shader_type canvas_item;
uniform float r = 1.2;
uniform vec2 c = vec2(320.0, 180.0);
uniform bool solid = false;  // Run 28 O (the joins critic: a checker fringe on the iris): a solid, gently ragged edge
uniform float band = 0.07;
const int B[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
void fragment() {
	vec2 p = (floor(FRAGCOORD.xy) + 0.5 - c) / vec2(320.0, 180.0);
	float d = length(p) / 1.41421;
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	float th = (float(B[q.y * 4 + q.x]) + 0.5) / 16.0;
	if (solid) {
		float ang = atan(p.y, p.x);
		float amp = min(1.0, r * 6.0);  // a small opening is a clean round (the critic: "a lumpy blob"); the rag grows with it
		float rr = r + amp * (0.012 * sin(ang * 9.0) + 0.008 * sin(ang * 23.0 + 1.3));
		if (d < rr) { discard; }
	} else {
		float a = clamp((d - (r - band)) / band, 0.0, 1.0);
		if (a <= th) { discard; }
	}
}
"""
static var _iris: Shader = null
var _rect: ColorRect = null


## The iris radius for k: 1.2 (clear, past the corners) .. -0.1 (full ink).
func iris_r() -> float:
	var e: float = k * k * (3.0 - 2.0 * k)
	var c: Vector2 = focus()
	var far: float = 0.0  # the clear radius reaches past the corner farthest from the focus (1.2 for the middle: Run 27's)
	for q: Vector2 in [Vector2(0, 0), Vector2(640, 0), Vector2(0, 360), Vector2(640, 360)]:
		far = maxf(far, ((q - c) / Vector2(320.0, 180.0)).length() / 1.41421)
	return lerpf(maxf(1.2, far + 0.2), -0.1, e)


func focus() -> Vector2:
	return focus_open if mode == &"open" else focus_close


func _draw_face() -> void:
	if _rect == null:
		if _iris == null:
			_iris = Shader.new()
			_iris.code = IRIS_SHADER
		_rect = ColorRect.new()
		_rect.size = Vector2(640.0, 360.0)
		_rect.color = UiStyle.INK  # the rect's own colour (the shader keeps COLOR: a colour written in the shader skips the linear conversion)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = _iris
		_rect.material = m
		_face.add_child(_rect)
	_rect.visible = k > 0.0
	(_rect.material as ShaderMaterial).set_shader_parameter(&"r", iris_r())
	(_rect.material as ShaderMaterial).set_shader_parameter(&"c", focus())
	(_rect.material as ShaderMaterial).set_shader_parameter(&"solid", Story.route28())
