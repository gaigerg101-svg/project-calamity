class_name ShotMover
extends Node2D
## Run 28 O: ambient motion in an opening shot (the look rules: "ambient motion in every shot"): a few whole-pixel movers drawn in the
## palette, no glow shapes. kind: "birds" (2-px V wings, flapping every 8 ticks, drifting across), "smoke" (pixels rising and leaning from
## `origin`, fading by thinning, never by alpha), "drips" (1x2 drops falling from `origin`'s row), "leaves" (1-2 px leaves tumbling down).
## area: where they live (local px). Deterministic (a seed), so a strip and a test see the same motion.

@export var kind: String = "birds"
@export var count: int = 4
@export var area: Rect2 = Rect2(0, 0, 640, 200)
@export var color: Color = Color("1a1526")
@export var color2: Color = Color("2e2742")
@export var speed: float = 0.4  ## px a tick
@export var seed_n: int = 28

var t: int = 0
var _items: Array[Vector3] = []  ## x, y, phase


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_n
	for i: int in count:
		_items.append(Vector3(area.position.x + rng.randf() * area.size.x, area.position.y + rng.randf() * area.size.y, rng.randf() * 100.0))


func _physics_process(_d: float) -> void:
	t += 1
	queue_redraw()


func _draw() -> void:
	for i: int in _items.size():
		var it: Vector3 = _items[i]
		var k: float = float(t) + it.z * 7.0
		match kind:
			"birds":
				var x: float = fposmod(it.x + k * speed, area.size.x + 40.0) + area.position.x - 20.0
				var y: float = it.y + roundf(sin(k * 0.03 + it.z) * 3.0)
				var up: bool = (int(k) / 8) % 2 == 0
				var p: Vector2 = Vector2(roundf(x), roundf(y))
				draw_rect(Rect2(p, Vector2(1, 1)), color)
				draw_rect(Rect2(p + Vector2(-2, -1 if up else 1), Vector2(2, 1)), color)
				draw_rect(Rect2(p + Vector2(1, -1 if up else 1), Vector2(2, 1)), color)
			"smoke":
				for j: int in 6:
					var life: float = fposmod(k * speed + float(j) * 9.0, 54.0)
					if (j + int(life)) % 3 == 0 and life > 30.0:
						continue  # thins as it rises (whole pixels gone, never alpha)
					var p2: Vector2 = Vector2(roundf(it.x + life * 0.35 + sin(life * 0.2 + it.z) * 1.5), roundf(it.y - life))
					draw_rect(Rect2(p2, Vector2(2, 1) if life < 20.0 else Vector2(1, 1)), color if life < 26.0 else color2)
			"drips":
				var fall: float = fposmod(k * speed * 2.0, area.size.y)
				draw_rect(Rect2(Vector2(roundf(it.x), roundf(area.position.y + fall)), Vector2(1, 2)), color)
			"embers":  # a hearth's sparks: single pixels rising a few px and gone (whole pixels, never alpha)
				var life: float = fposmod(k * speed + it.z * 3.0, 16.0)
				if life < 12.0:
					draw_rect(Rect2(Vector2(roundf(it.x + sin(life * 0.5 + it.z) * 1.5), roundf(it.y - life)), Vector2.ONE), color if life < 6.0 else color2)
			"leaves":
				var yy: float = fposmod(it.y + k * speed, area.size.y) + area.position.y
				var xx: float = it.x + roundf(sin(k * 0.05 + it.z) * 6.0)
				draw_rect(Rect2(Vector2(roundf(xx), roundf(yy)), Vector2(2 if (int(k) / 10) % 2 == 0 else 1, 1)), color)
