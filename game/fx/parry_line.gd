class_name ParryLine
extends Node2D
## Run 10 lane B (B5): the ground mark of a perfect parry. A 1 px gold line on the floor at his feet that runs out both ways and thins
## solid, thinning by ordered dither only in its last 3 ticks (candidate b); candidate c adds short spark ticks (at most SPARK_MAX_PX tall) rising at the two
## running ends. Solid palette pixels on whole pixels, behind him (z -1), nothing above 12 px (lead: never a wall over him).

const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const GOLD: Array[Color] = [Color("f8f2e0"), Color("fff08a"), Color("ffc934"), Color("e08a14")]
const START_PX: float = 8.0
const SPEED_PX_F: float = 7.0
const SPARK_MAX_PX: int = 8

var feet: Vector2
var life: int = 10
var sparks: bool = false
var age: int = 0


func setup(at: Vector2, life_f: int, with_sparks: bool) -> void:
	name = "ParryLine"
	z_index = -1
	feet = at.round()
	life = maxi(life_f, 1)
	sparks = with_sparks
	global_position = Vector2.ZERO
	queue_redraw()


func _physics_process(_delta: float) -> void:
	age += 1
	if age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var reach: int = roundi(START_PX + SPEED_PX_F * float(age))
	var y: int = roundi(feet.y) - 1
	var cx: int = roundi(feet.x)
	for side: int in [-1, 1]:
		for i: int in range(0, reach + 1):
			var x: int = cx + side * i
			var t: float = float(i) / float(maxi(reach, 1))  # 0 at his feet, 1 at the running end
			var th: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
			if age >= life - 3 and th < float(age - life + 4) / 4.0:
				continue  # solid (critic b2: the dotted line was nearly invisible); only the last 3 ticks thin out
			draw_rect(Rect2(float(x), float(y), 1.0, 1.0), GOLD[0] if t > 0.8 else GOLD[1])
		if sparks:
			var h: int = clampi(SPARK_MAX_PX - age, 1, SPARK_MAX_PX)
			var sx: int = cx + side * reach
			for k: int in h:
				if (k + age) % 3 == 2:
					continue
				draw_rect(Rect2(float(sx), float(y - 1 - k), 1.0, 1.0), GOLD[1] if k < h - 1 else GOLD[0])
