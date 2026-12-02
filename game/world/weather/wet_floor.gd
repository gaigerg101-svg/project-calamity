class_name WetFloor
extends CanvasLayer
## The wet floor of the rain room: a full-screen ColorRect with game/shaders/wet_floor.gdshader on a canvas layer above the world and
## below the near rain. It mirrors what stands right above the floor line into the stone under it, inside the puddles. The room says
## where the floor is (world y) and where the puddles are (world x ranges); every tick this pushes the screen row of the floor (the
## camera moves it), the camera's x (the puddles stay put in the world), the lamps that stand above the floor (group `wet_lamps`,
## their streaks), and the F2 numbers. Whole pixels: the shader reads the screen texture with texelFetch, no scaling, no rotation.

const SHADER_PATH: String = "res://game/shaders/wet_floor.gdshader"
const MAX_PUDDLES: int = 6
const MAX_LAMPS: int = 4

var floor_world_y: float = 336.0
var depth_px: float = 16.0
var polish: bool = false  ## Run 19 C: a polished floor (the Hall): the mirror fades in whole rows, no ripple, no still-water gaps
var lit_cap: float = 4.0  ## the most a reflected light adds (FinaleLight lowers it in the chamber)  ## rows under the floor that mirror (Run 13: the chamber's polished floor shows more)
var puddles: Array[Vector2] = []  ## world x ranges
var x_range: Vector2 = Vector2(-1000000.0, 1000000.0)  ## Run 16 C: the floor mirrors only between these world x (default: everywhere, as before)
var rect: ColorRect = null
var material: ShaderMaterial = null


## Run 11 E-2: any room can mark floor as wet. Adds (or extends) the room's WetFloor: `floor_y` the world y of the floor's top,
## `ranges` world x ranges of the puddles (at most MAX_PUDDLES in all). Returns the WetFloor.
static func mark(room: Node, floor_y: float, ranges: Array[Vector2]) -> WetFloor:
	var w: WetFloor = room.get_node_or_null(^"WetFloor") as WetFloor
	if w == null:
		w = WetFloor.new()
		w.name = "WetFloor"
		w.floor_world_y = floor_y
		room.add_child(w)
	for r: Vector2 in ranges:
		if w.puddles.size() < MAX_PUDDLES:
			w.puddles.append(r)
	return w


func _ready() -> void:
	layer = 5
	# Run 16 C (lane A's lunge strip, ticks 50-55: "a 1 px line along the floor whenever the camera shakes"): this node pushed the floor's screen
	# row BEFORE the camera moved (the camera runs at priority 100), so on every tick the view moved or shook the mirror sat one tick behind the
	# floor: a line of the wrong rows right on the floor line. It now runs after the camera and reads this tick's view.
	process_physics_priority = 120
	material = ShaderMaterial.new()
	material.shader = load(SHADER_PATH) as Shader
	rect = ColorRect.new()
	rect.name = "Mirror"
	rect.size = Vector2(640.0, 360.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = material
	add_child(rect)
	_push()


func _physics_process(_delta: float) -> void:
	_push()


## ... and once more right before the frame is drawn: whatever moved the view after this node's tick (a beat's pan, a shake added late in the
## tick), the mirror is drawn on the floor line of the frame that is shown.
func _process(_delta: float) -> void:
	_push()


func _push() -> void:
	if material == null:
		return
	var origin: Vector2 = get_viewport().get_canvas_transform().origin  # = minus the camera's top-left
	var on: bool = true
	rect.visible = on
	material.set_shader_parameter(&"floor_y", floor_world_y + origin.y)
	material.set_shader_parameter(&"cam_x", -origin.x)
	material.set_shader_parameter(&"x_range", x_range)
	material.set_shader_parameter(&"strength", F2Tunables.get_f(&"weather_reflect", 0.7))
	material.set_shader_parameter(&"damp", F2Tunables.get_f(&"weather_damp", 0.22))
	material.set_shader_parameter(&"ripple", F2Tunables.get_f(&"weather_ripple_px", 2.0))
	var r13: bool = true
	material.set_shader_parameter(&"blend", 0.6 if r13 else 0.0)
	material.set_shader_parameter(&"hdr_k", 0.7 if r13 else 0.0)
	material.set_shader_parameter(&"depth", depth_px)
	material.set_shader_parameter(&"lit_cap", lit_cap)
	if r13:  # critic b3 ("reflections barely visible"): a clearer mirror, cool lamp streaks (the lights here are shafts now, not candles)
		material.set_shader_parameter(&"strength", maxf(F2Tunables.get_f(&"weather_reflect", 0.7), 0.95))
		material.set_shader_parameter(&"cap", 0.8)
		material.set_shader_parameter(&"damp", maxf(F2Tunables.get_f(&"weather_damp", 0.22), 0.5))  # the wet stone between the puddles mirrors him too
		material.set_shader_parameter(&"reflect_color", Vector3(0.72, 0.82, 1.0))
		material.set_shader_parameter(&"lamp_color", Vector3(0.71, 0.78, 1.0))
		material.set_shader_parameter(&"depth", maxf(depth_px, 22.0))
	var full: bool = r13
	material.set_shader_parameter(&"squash", 2.0 if full else 1.0)
	material.set_shader_parameter(&"gaps", 0.24 if full else 0.0)
	material.set_shader_parameter(&"fade_k", 0.45 if full else 0.85)  # critic b1: "a faint 10 px smear": the mirror holds to the bottom of the strip
	var pol: bool = polish
	material.set_shader_parameter(&"polish", 1.0 if pol else 0.0)
	if pol:
		material.set_shader_parameter(&"ripple", 0.0)
	var pv: PackedVector2Array = PackedVector2Array()
	for i: int in MAX_PUDDLES:
		pv.append(puddles[i] if i < puddles.size() else Vector2.ZERO)
	material.set_shader_parameter(&"puddles", pv)
	var lv: PackedVector4Array = PackedVector4Array()
	var n: int = 0
	for l: Node in get_tree().get_nodes_in_group(&"wet_lamps"):
		if n >= MAX_LAMPS:
			break
		var node: Node2D = l as Node2D
		if node != null and node.is_visible_in_tree():
			lv.append(Vector4(node.global_position.x + origin.x, 0.8, 0.0, 0.0))
			n += 1
	while lv.size() < MAX_LAMPS:
		lv.append(Vector4.ZERO)
	material.set_shader_parameter(&"lamps", lv)
