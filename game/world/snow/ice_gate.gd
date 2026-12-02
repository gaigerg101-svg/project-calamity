class_name IceGate
extends StaticBody2D
## Run 45 W (the lead 15:20: the Snow lock is back in scope; the table: "ice / frozen-root columns rise through snow-dust, not brown"): the Snow arena's gate. Two ice formations (PixelLab, art/arenas/snow/gate/: a crystal
## monolith with snow ledges and a frozen dead tree, snapped to the Snow's belltower ramp) grow out of the floor, the second 6 ticks after the first, in a low billow of snow dust and ice chips that fall with gravity
## (LockTrunk.LowDust with the ice palette), a heavy camera shake as they rise, a light one as they sink. The collider (a 48 px column, `HEIGHT` tall: the Snow's sky is open; a double jump and a dash together are about 200 px, and the Snow kit has no flight; a
## taller wall would show the art's repeat as a totem) is on at once when it closes and off at once when it opens. Same contract as RootGate: close(), open(), is_open, start_open (an entry gate starts open and is closed when the arena begins).
## The node's origin is the FLOOR under the gate.

const IMAGES_PATH: String = "res://art/arenas/snow/gate/gate.json"
const IDS: Array[StringName] = [&"iceT1", &"iceT2"]
const X_OFFS: Array[float] = [-8.0, 30.0]  ## the monolith (about 54 px wide) leads, the frozen tree stands on its right
const HEIGHTS: Array[float] = [1.0, 0.9]
const DELAY_F: Array[int] = [0, 6]
const SINK_DELAY_F: Array[int] = [6, 0]
const EASE_P: Array[float] = [2.0, 2.6]
const ORDER: Array[int] = [1, 0]
const RISE_F: int = 30
const END_F: int = 36
const SINK_F: int = 30
const SINK_END_F: int = 36
const HEIGHT: float = 330.0  ## the art is 256 px tall; its middle band repeats to this (a taller gate would show the repeat as a totem). The Snow kit has no flight: a double jump + dash is about 200 px
const WIDTH: float = 48.0

static var _images: Dictionary = {}

var start_open: bool = false
var is_open: bool = false
var _cs: CollisionShape2D = null
var _px: Array[float] = [0.0, 0.0]
var _tex: Dictionary = {}
var _grow_f: int = -1
var _sink_f: int = -1
var _canvas: Node2D = null


static func _image(id: StringName) -> Dictionary:
	if _images.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(IMAGES_PATH))
		if d is Dictionary:
			_images = (d as Dictionary).get("images", {}) as Dictionary
	return _images.get(String(id), {}) as Dictionary


func _ready() -> void:
	collision_layer = Actor.L_WORLD
	collision_mask = 0
	_cs = CollisionShape2D.new()
	var r: RectangleShape2D = RectangleShape2D.new()
	r.size = Vector2(WIDTH, HEIGHT)
	_cs.shape = r
	_cs.position = Vector2(0.0, -HEIGHT * 0.5)
	if not start_open:
		add_child(_cs)
	for id: StringName in IDS:
		var im: Dictionary = _image(id)
		if not im.is_empty():
			_tex[id] = load(String(im["file"])) as Texture2D
	_canvas = _Canvas.new()
	_canvas.name = "Spires"
	_canvas.set(&"gate", self)
	_canvas.z_index = -1
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_canvas)
	add_to_group(&"ice_gates")
	if start_open:
		is_open = true
	else:
		_px = [HEIGHT * HEIGHTS[0], HEIGHT * HEIGHTS[1]]
		_canvas.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _cs != null and _cs.get_parent() == null:
		_cs.free()


func px_of(i: int) -> float:
	return _px[i]


## An open gate closes: the collider is on now, the spires grow (dust, shake) over RISE_F + 6 ticks.
func close() -> void:
	if not is_open:
		return
	is_open = false
	if _cs.get_parent() == null:
		add_child.call_deferred(_cs)
	_cs.set_deferred(&"disabled", false)
	_sink_f = -1
	_grow_f = 0
	set_physics_process(true)


func open() -> void:
	if is_open:
		return
	is_open = true
	_cs.set_deferred(&"disabled", true)
	_grow_f = -1
	_sink_f = 0
	set_physics_process(true)
	_burst(true)


func _burst(sinking: bool) -> void:
	if not is_inside_tree():
		return
	var feet: Array[Vector2] = []
	var delays: Array[int] = []
	for i: int in IDS.size():
		if sinking and i == 0:
			continue
		feet.append(Vector2(X_OFFS[i], 0.0))
		delays.append(SINK_DELAY_F[i] if sinking else DELAY_F[i])
	var low: LockTrunk.LowDust = LockTrunk.LowDust.new()
	low.name = "IceDust"
	low.position = global_position
	low.setup(feet, delays, 0.8 if sinking else 1.4, hash(Vector2i(global_position)), 1)
	get_parent().add_child(low)
	Juice.shake(&"light" if sinking else &"heavy")


func _physics_process(_d: float) -> void:
	if _grow_f >= 0:
		_grow_f += 1
		if _grow_f == 1:
			_burst(false)
		_set_age(_grow_f, true)
		if _grow_f >= END_F:
			_grow_f = -1
			set_physics_process(false)
	elif _sink_f >= 0:
		_sink_f += 1
		_set_age(_sink_f, false)
		if _sink_f >= SINK_END_F:
			_sink_f = -1
			set_physics_process(false)


func _set_age(age_f: int, rising: bool) -> void:
	for i: int in IDS.size():
		var th: float = HEIGHT * HEIGHTS[i]
		if rising:
			var k: float = clampf(float(age_f - DELAY_F[i]) / float(RISE_F), 0.0, 1.0)
			_px[i] = roundf(th * (1.0 - pow(1.0 - k, EASE_P[i])))
		else:
			var k2: float = clampf(float(age_f - SINK_DELAY_F[i]) / float(SINK_F), 0.0, 1.0)
			_px[i] = roundf(th * (1.0 - k2))
	_canvas.queue_redraw()


## The segments of one spire of height `h`, bottom-up: [{src: Rect2, h: px}]: the root flare, the middle band repeated, the top.
static func segments(im: Dictionary, h: float) -> Array[Dictionary]:
	var w: int = int((im["size"] as Array)[0])
	var sl: Dictionary = im.get("slices", {}) as Dictionary
	var top: Array = sl["top"] as Array
	var mid: Array = sl["mid"] as Array
	var bot: Array = sl["bot"] as Array
	var himg: int = int((im["size"] as Array)[1])
	var out: Array[Dictionary] = []
	var bot_h: int = himg - int(bot[0])
	var top_h: int = int(top[1])
	out.append({"src": Rect2(0.0, float(bot[0]), float(w), float(bot_h)), "h": bot_h})
	var left: float = h - float(bot_h) - float(top_h)
	var band: int = maxi(1, int(mid[1]) - int(mid[0]))
	while left > 0.5:
		var r: int = mini(band, int(ceilf(left)))
		out.append({"src": Rect2(0.0, float(mid[0]), float(w), float(r)), "h": r})
		left -= float(r)
	out.append({"src": Rect2(0.0, 0.0, float(w), float(top_h)), "h": top_h})
	return out


## The drawing node (the spires are drawn behind the hero, from the floor up to their own px).
class _Canvas extends Node2D:
	var gate: IceGate = null

	func _draw() -> void:
		if gate == null:
			return
		for i: int in IceGate.ORDER:
			var vis: float = gate.px_of(i)
			var id: StringName = IceGate.IDS[i]
			if vis <= 0.0 or not gate._tex.has(id):
				continue
			var im: Dictionary = IceGate._image(id)
			var fl: Array = im["flat"] as Array
			var cx: float = float(int(fl[0]) + int(fl[1])) * 0.5
			var y: float = 4.0  # the foot sits 4 px under the floor line, as the Forest's trunks do
			var shown: float = 0.0
			for s: Dictionary in IceGate.segments(im, IceGate.HEIGHT * IceGate.HEIGHTS[i]):
				var sh: float = float(s["h"])
				if shown >= vis:
					break
				var src: Rect2 = s["src"] as Rect2
				var take: float = minf(sh, vis - shown)
				var src_cut: Rect2 = Rect2(src.position.x, src.position.y + src.size.y - take, src.size.x, take)
				draw_texture_rect_region(gate._tex[id] as Texture2D, Rect2(Vector2(IceGate.X_OFFS[i] - cx, -(shown + take) + y), Vector2(src.size.x, take)), src_cut)
				shown += sh
