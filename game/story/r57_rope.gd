class_name R57Rope
extends Node2D
## Run 57 S (R57 NO FALL): the bridge's own hand rope, drawn as whole pixels, solid (the yard's dummy rope's way: one 1x1 rect a step), in the
## deck's rail colours: from point to point (`points`, world px). `knots`: a knot (a 2x2 darker block) every this many px along it (0 = none).
## Used on the road's trail down (post top to post top) and at the Ichor Forest's left edge (the rope he came down, from over the frame's
## top to the bottom post).

const ROPE: Color = Color("846870")  ## the deck's rail rope (art/arenas/road/deck_r30.png)
const SHADE: Color = Color("5c4c4c")
const KNOT: Color = Color("3e3236")

var points: Array[Vector2] = []
var knots: int = 0


func _draw() -> void:
	var walked: int = 0
	for i: int in points.size() - 1:
		var a: Vector2 = points[i] - global_position
		var b: Vector2 = points[i + 1] - global_position
		var n: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		var steep: bool = absf(b.y - a.y) > absf(b.x - a.x)
		for k: int in n + 1:
			var p: Vector2 = a.lerp(b, float(k) / float(maxi(n, 1))).round()
			draw_rect(Rect2(p, Vector2.ONE), ROPE)
			draw_rect(Rect2(p + (Vector2(1.0, 0.0) if steep else Vector2(0.0, 1.0)), Vector2.ONE), SHADE)
			if knots > 0 and (walked + k) % knots == knots / 2:
				draw_rect(Rect2(p - Vector2(0.0, 1.0), Vector2(2.0, 2.0)), KNOT)
		walked += n
