class_name WarpStreak
extends Node2D
## Run 10 lane B (B3): the path of the warp. A few 1 px lines across his body height from where he vanished to his back where he
## came out, solid palette pixels on whole pixels (draw_rect 1x1, no alpha blending), thinned by a Bayer 4x4 ordered dither that eats
## the far end first and then everything over `life` ticks. Behind the hero (z -1), in the Effects layer.

const ROWS: Array[float] = [-38.0, -31.0, -24.0, -17.0, -10.0]  ## px above the feet
const ROW_SHADE: Array[int] = [2, 1, 0, 1, 2]  ## index into the ramp (0 = light): the chest rows are the lightest
const BACK_GAP: float = 5.0  ## the streak stops this far behind his back
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var from: Vector2
var to: Vector2
var dir: int = 1
var life: int = 10
var age: int = 0
var ramp: Array[Color] = []
var _trim: Array[int] = []


func setup(a: Vector2, b: Vector2, d: int, life_f: int, colours: Array[Color]) -> void:
	name = "WarpStreak"
	z_index = -1
	from = a.round()
	to = b.round()
	dir = d
	life = maxi(life_f, 1)
	ramp = colours
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(absf(from.x) * 7.0 + absf(to.x))
	for _i: int in ROWS.size():
		_trim.append(rng.randi_range(0, 18))
	global_position = Vector2.ZERO
	queue_redraw()


func _physics_process(_delta: float) -> void:
	age += 1
	if age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var x0: int = roundi(from.x)
	var x1: int = roundi(to.x - float(dir) * BACK_GAP)
	var n: int = absi(x1 - x0)
	if n <= 0:
		return
	var fade: float = float(age) / float(life)
	for r: int in ROWS.size():
		var c: Color = ramp[mini(ROW_SHADE[r], ramp.size() - 1)]
		var start: int = _trim[r]
		for i: int in range(start, n + 1):
			var t: float = float(i) / float(n)  # 0 at the vanish, 1 at his back
			var x: int = x0 + dir * i
			var y: int = roundi(lerpf(from.y, to.y, t) + ROWS[r])
			var th: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			if th < fade + (1.0 - t) * 0.55:  # the far end thins first, everything goes over the life
				continue
			draw_rect(Rect2(float(x), float(y), 1.0, 1.0), c)
