class_name RoomIris
extends CanvasLayer
## Run 10 lane E: the room change (fx_picks row 32: pixelfx transitions/iris, ported to a shader at 640x360). Going through a door, a
## lit iris closes on the hero, breathes once on him with a gold glint, snaps shut, the next room loads under the ink, and the iris
## pops open on him where he steps out. CanvasLayer 45: over the world and the HUD, under the F2 menu (50). It lives on the tree's
## root, so it survives the scene change. Timings follow pixelfx's iris (close in-out cubic, breathe, snap shut, open out-quart),
## about 0.6x as long so a door stays quick: 27 + 9 + 5 + 6 frames closed, then 6 + 21 opening (~1.2 s with the load).
## Row: F2 > LIGHT > ROOM IRIS (OFF = the room changes at once, Run 09).
## Run 11 lane D (brief: "shorten the room iris hold, 1.2 s now, to about 0.5 s"): QUICK IRIS (default ON) runs 10 + 3 + 3 + 2 frames
## closed, at least 2 under the ink, 9 opening: 29 frames, ~0.48 s plus the load. F2 > LIGHT > QUICK IRIS OFF = the Run 10 timings below.

const SHADER_PATH: String = "res://game/shaders/room_iris.gdshader"
const CLOSE_F: int = 27
const BREATHE_F: int = 9
const SHUT_F: int = 5
const BLACK_F: int = 6
const OPEN_F: int = 21
const QUICK: Dictionary[StringName, int] = {&"close": 10, &"breathe": 3, &"shut": 3, &"black": 2, &"open": 9}  ## Run 11 D
const QUICK_ID: StringName = &"r11d_quick_iris"
const RS: float = 24.0  ## the spotlight's radius while it breathes
const LAYER: int = 45

var rect: ColorRect = null
var mat: ShaderMaterial = null
var phase: StringName = &"close"
var f: int = 0
var center: Vector2 = Vector2(320, 180)
var r0: float = 400.0
var radius: float = 400.0
var _change: Callable
var _changed_from: Node = null
var _did_change: bool = false  ## the change was called (exactly once)
var _wait_f: int = 0


static func register_f2() -> void:
	pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)


## The frames of each phase (QUICK IRIS on: the short set).
static func frames(p: StringName) -> int:
	return QUICK[p]
	match p:
		&"close":
			return CLOSE_F
		&"breathe":
			return BREATHE_F
		&"shut":
			return SHUT_F
		&"black":
			return BLACK_F
	return OPEN_F


static func on() -> bool:
	register_f2()
	return true


## Closes on the hero, calls `change` (which starts the scene change) under the ink, then opens on the hero of the new scene.
## Returns the iris, or null when the row is off (then `change` is called at once).
static func run(tree: SceneTree, change: Callable) -> RoomIris:
	if not on() or tree == null:
		change.call()
		return null
	var old: RoomIris = tree.root.get_node_or_null(^"RoomIris") as RoomIris
	if old != null:
		return old  # one at a time
	var iris: RoomIris = RoomIris.new()
	iris.name = "RoomIris"
	iris._change = change
	tree.root.add_child(iris)
	return iris


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH) as Shader
	rect.material = mat
	add_child(rect)
	_aim()
	_freeze_hero(true)
	_apply()


## The hero's chest on screen, and the radius that uncovers the whole screen from there.
func _aim() -> void:
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	if h != null and h.is_inside_tree():
		center = (h.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)).round()
	r0 = 0.0
	for c: Vector2 in [Vector2(0, 0), Vector2(640, 0), Vector2(0, 360), Vector2(640, 360)]:
		r0 = maxf(r0, center.distance_to(c))
	r0 += 7.0


func _freeze_hero(stop: bool) -> void:
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h != null and h.input != null:
		h.input.enabled = not stop


func _process(_delta: float) -> void:
	f += 1
	match phase:
		&"close":
			radius = RS + (r0 - RS) * (1.0 - _in_out_cubic(float(f) / float(frames(&"close"))))
			if f >= frames(&"close"):
				_next(&"breathe")
		&"breathe":
			radius = RS + roundf(sin(float(f) * 0.37) * 0.8 * (1.0 - float(f) / float(frames(&"breathe"))))
			if f >= frames(&"breathe"):
				_next(&"shut")
		&"shut":
			var u: float = float(f) / float(frames(&"shut"))
			radius = RS * (1.0 - u * u * u)
			if f >= frames(&"shut"):
				_next(&"black")
		&"black":
			radius = 0.0
			if f >= frames(&"black") and not _did_change:
				_did_change = true
				_changed_from = get_tree().current_scene
				_change.call()
				_wait_f = 0
			elif _did_change:
				_wait_f += 1
				var cur: Node = get_tree().current_scene
				var arrived: bool = cur != null and cur != _changed_from and get_tree().get_first_node_in_group(&"hero") != null
				if (arrived and _wait_f >= frames(&"black")) or _wait_f > 240:
					_aim()
					_freeze_hero(false)
					_next(&"open")
		&"open":
			radius = r0 * _out_quart(float(f) / float(frames(&"open")))
			if f >= frames(&"open"):
				queue_free()
				return
	_apply()


func _next(p: StringName) -> void:
	phase = p
	f = 0


func _apply() -> void:
	mat.set_shader_parameter(&"center", center)
	mat.set_shader_parameter(&"radius", floorf(radius))
	mat.set_shader_parameter(&"glint", phase == &"breathe")


static func _in_out_cubic(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0


static func _out_quart(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 4.0)
