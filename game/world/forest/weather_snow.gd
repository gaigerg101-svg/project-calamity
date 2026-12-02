class_name WeatherSnow
extends Node2D
## Run 28 W: snow that starts light and thickens with the camera's x (the Forest-to-Snow join proof). Screen-space flakes on their own
## canvas layer in front of the world, whole pixels, alpha 0/255, dusk-blue (never white: the hero stays the brightest; luma <= ~146).
## `keys` = [[world x, flakes on screen], ...], linear between keys; `cam` the room's camera.

const FLAKE: Color = Color("8494ae")
const FLAKE_DIM: Color = Color("5e6c8a")
const MAX_FLAKES: int = 90

var keys: Array = []
var cam: Camera2D = null
var flakes: Array[Vector3] = []  ## x, y (screen px), speed
var t: int = 0
var _layer: CanvasLayer = null
var _draw_node: Node2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2828
	_layer = CanvasLayer.new()
	_layer.layer = 2
	add_child(_layer)
	_draw_node = Node2D.new()
	_draw_node.draw.connect(_draw_flakes)
	_layer.add_child(_draw_node)


func density(x: float) -> int:
	if keys.is_empty():
		return 0
	var a0: Array = keys[0] as Array
	if x <= float(a0[0]):
		return int(a0[1])
	for i: int in range(1, keys.size()):
		var a: Array = keys[i - 1] as Array
		var b: Array = keys[i] as Array
		if x < float(b[0]):
			return int(lerpf(float(a[1]), float(b[1]), (x - float(a[0])) / maxf(1.0, float(b[0]) - float(a[0]))))
	return int((keys[keys.size() - 1] as Array)[1])


func _physics_process(_d: float) -> void:
	t += 1
	var want: int = mini(MAX_FLAKES, density(cam.get_screen_center_position().x if cam != null else 0.0))
	while flakes.size() < want:
		flakes.append(Vector3(_rng.randf() * 680.0 - 20.0, -_rng.randf() * 40.0 if flakes.size() > want / 2 else _rng.randf() * 360.0, 0.4 + _rng.randf() * 0.6))
	while flakes.size() > want:
		flakes.pop_back()
	for i: int in flakes.size():
		var f: Vector3 = flakes[i]
		f.y += f.z
		f.x += -0.35 + 0.25 * sin(float(t + i * 17) / 40.0)
		if f.y > 362.0 or f.x < -24.0:
			f = Vector3(_rng.randf() * 700.0, -2.0, f.z)
		flakes[i] = f
	_draw_node.queue_redraw()


func _draw_flakes() -> void:
	for f: Vector3 in flakes:
		var s: float = 2.0 if f.z > 0.85 else 1.0
		_draw_node.draw_rect(Rect2(roundf(f.x), roundf(f.y), s, s), FLAKE if f.z > 0.6 else FLAKE_DIM)
