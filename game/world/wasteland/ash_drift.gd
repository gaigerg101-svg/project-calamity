class_name AshDrift
extends Node2D
## Run 31 W: the Wasteland's ambient movers (WORLD_PLAN §1: >= 3 a screen): ash flakes drifting left on the plain's wind, 1-2 px, flat
## dust tones (never bright, never alpha), whole pixels, drawn on the screen round the camera.
## One node for the whole place; it redraws every 2 ticks.

const FLAKES: int = 46
const TONES: Array[Color] = [Color("8d7578"), Color("a58983"), Color("75646f")]

var cam: Camera2D = null
var _t: int = 0
var _seed: Array[Vector3] = []  ## x phase, y phase, speed


func _ready() -> void:
	z_index = 20
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3117
	for i: int in FLAKES:
		_seed.append(Vector3(rng.randf() * 640.0, rng.randf() * 360.0, 0.25 + rng.randf() * 0.5))


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % 2 == 0:
		queue_redraw()


func _draw() -> void:
	if cam == null:
		return
	var c: Vector2 = cam.get_screen_center_position()
	var left: float = c.x - 320.0
	var top: float = c.y - 180.0
	for i: int in _seed.size():
		var s: Vector3 = _seed[i]
		var sx: float = fposmod(s.x - float(_t) * s.z - left * 0.15, 660.0) - 10.0
		var sy: float = fposmod(s.y + float(_t) * s.z * 0.18 + sin(float(_t) * 0.02 + float(i)) * 6.0, 380.0) - 10.0
		var w: float = 2.0 if i % 5 == 0 else 1.0
		draw_rect(Rect2(roundf(left + sx), roundf(top + sy), w, 1.0), TONES[i % 3])
