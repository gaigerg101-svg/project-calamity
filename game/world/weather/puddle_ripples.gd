class_name PuddleRipples
extends Node2D
## The puddles of the rain room and the rings drops make on them. Drawn in code, whole pixels, palette colours only:
##   * each puddle is a flat strip on the floor (a lit lip, two rows of dark water that hold the sky, broken ends)
##   * a drop in a puddle: a bright point, then rings seen edge-on, two short dashes sliding apart, twice (the recipe of pixelfx
##     weather/rain `rings`, which draws exactly this for the puddles of its wet floor), over about 30 frames
## The room puts it under the hero (so he stands in front of the water) and gives it the floor's world y and the puddles' x ranges.

const LIFE_F: int = 30
const LIP: Color = Color("b5b4d0")      ## steel
const WATER_A: Color = Color("4a4166")  ## cloth_mid
const WATER_B: Color = Color("2e2742")  ## dusk
const RING_A: Color = Color("f8f2e0")   ## white
const RING_B: Color = Color("b5b4d0")   ## steel

var floor_y: float = 336.0
var puddles: Array[Vector2] = []  ## x ranges, world
var rings: Array[Dictionary] = []  ## {x, p (puddle index), age}
var made: int = 0

var ring_layer: CanvasLayer = null  ## the rings are drawn on a canvas layer ABOVE the wet floor's mirror (which would cover them)
var _drawer: Node2D = null
var _acc: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 41
	ring_layer = CanvasLayer.new()
	ring_layer.name = "Rings"
	ring_layer.layer = 6
	ring_layer.follow_viewport_enabled = true  # world coordinates, moved with the camera
	add_child(ring_layer)
	_drawer = Node2D.new()
	_drawer.name = "Drawer"
	_drawer.draw.connect(_draw_rings)
	ring_layer.add_child(_drawer)


func _physics_process(_delta: float) -> void:
	var rate: float = F2Tunables.get_f(&"weather_ripple_rate", 10.0)
	_acc += rate / 60.0
	while _acc >= 1.0:
		_acc -= 1.0
		spawn_ring()
	var keep: Array[Dictionary] = []
	for r: Dictionary in rings:
		r["age"] = int(r["age"]) + 1
		if int(r["age"]) < LIFE_F:
			keep.append(r)
	rings = keep
	queue_redraw()
	_drawer.queue_redraw()


## A ring at a random place on a random puddle (or at x of puddle p).
func spawn_ring(p: int = -1, at_x: float = NAN) -> void:
	if puddles.is_empty():
		return
	var i: int = p if p >= 0 else _rng.randi() % puddles.size()
	var pd: Vector2 = puddles[i]
	var x: float = at_x if not is_nan(at_x) else _rng.randf_range(pd.x + 5.0, pd.y - 5.0)
	rings.append({"x": roundf(x), "p": i, "age": 0})
	made += 1


func _draw() -> void:
	var fy: int = roundi(floor_y)
	for pd: Vector2 in puddles:
		var x0: int = roundi(pd.x)
		var x1: int = roundi(pd.y)
		if x1 - x0 < 8:
			continue
		draw_rect(Rect2(x0 + 2, fy, x1 - x0 - 4, 1), WATER_A)  # the water's top row; the ends step in
		draw_rect(Rect2(x0 + 1, fy + 1, x1 - x0 - 2, 1), WATER_B)
		draw_rect(Rect2(x0, fy + 2, x1 - x0, 1), WATER_B)
		draw_rect(Rect2(x0 + 4, fy, x1 - x0 - 8, 1), LIP)  # a lit lip: the sky held in the water
		for gx: int in range(x0 + 7, x1 - 6, 11):          # a few lighter dashes in the water
			draw_rect(Rect2(gx, fy + 1, 3, 1), WATER_A)


func _draw_rings() -> void:
	var fy: int = roundi(floor_y)
	for r: Dictionary in rings:
		var a: int = int(r["age"])
		var x: int = int(r["x"])
		var pd: Vector2 = puddles[int(r["p"])]
		if a < 3:
			_drawer.draw_rect(Rect2(x, fy, 1, 1), RING_A)
		for k: int in 2:
			var u: float = float(a - k * 5) / 15.0
			if u <= 0.0 or u >= 1.0:
				continue
			var w: int = roundi(1.0 + 7.0 * sqrt(u))
			var c: Color = RING_A if (u < 0.4 and k == 0) else RING_B
			for s: int in [-1, 1]:
				for d: int in (2 if u < 0.6 else 1):
					var px: int = x + s * (w - d)
					if float(px) > pd.x + 1.0 and float(px) < pd.y - 1.0:
						_drawer.draw_rect(Rect2(px, fy, 1, 1), c)
