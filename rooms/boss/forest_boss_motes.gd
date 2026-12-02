extends Node2D
## Run 28 B: the Sapheart arena's falling spores (ambient motion): 22 dull flecks, 1 x 2 px, drifting down with a slow sway, wrapping round.

const N: int = 22
const COLS: Array[Color] = [Color("3b666a"), Color("507a76"), Color("2c545b")]

var pts: Array[Vector2] = []
var spd: Array[float] = []
var t: int = 0


func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2828
	for i: int in N:
		pts.append(Vector2(rng.randf_range(40.0, 600.0), rng.randf_range(20.0, 320.0)))
		spd.append(rng.randf_range(0.12, 0.3))


func _physics_process(_delta: float) -> void:
	t += 1
	for i: int in N:
		var p: Vector2 = pts[i]
		p.y += spd[i]
		if p.y > 322.0:
			p.y = 16.0
		pts[i] = p
	if t % 2 == 0:
		queue_redraw()


func _draw() -> void:
	for i: int in N:
		var sway: float = roundf(2.0 * sin(float(t) * 0.02 + float(i) * 1.3))
		draw_rect(Rect2(Vector2(roundf(pts[i].x) + sway, roundf(pts[i].y)), Vector2(1.0, 2.0)), COLS[i % COLS.size()])
