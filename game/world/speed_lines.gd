class_name SpeedLines
extends Node2D
## Dash speed lines (Day 02 step C): a few 1 px solid horizontal lines left in the world behind a dash, each living a handful of
## ticks and shrinking toward where it started. Visual only. Solid rects on whole pixels (draw_rect, no antialiasing, no scale, no
## rotation); colours are palette colours (steel, then lavender as a line gets old). Lives in the room's Effects layer, behind the hero
## (z -1), and is driven by DashTrail.tick() so a hit-stop freezes the lines with the hero.

const NEW_C: Color = Color("b5b4d0")  ## palette steel
const OLD_C: Color = Color("766c98")  ## palette lavender
const BODY_TOP: float = 44.0  ## lines are spread over the hero's body: 6 .. 44 px above his feet
const BODY_BOTTOM: float = 6.0

## Run 03 A1: the lines take the dash's weapon colour (DashTrail sets these before each burst); the defaults are the old steel and lavender.
var new_c: Color = NEW_C
var old_c: Color = OLD_C
var lines: Array[Dictionary] = []  ## live lines: {x, y, len, age, life, dir} (tests read it)
var spawned_total: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = "SpeedLines"
	z_index = -1
	_rng.seed = 11


## A burst of `count` lines behind a hero at `feet` moving toward `facing`: they start at his back and trail away from it.
func burst(feet: Vector2, facing: int, count: int, max_len: int, life: int) -> void:
	if count <= 0 or life <= 0 or max_len <= 0:
		return
	var span: float = BODY_TOP - BODY_BOTTOM
	for i: int in count:
		var slot: float = (float(i) + 0.5) / float(count)
		var y: float = feet.y - BODY_BOTTOM - slot * span + float(_rng.randi_range(-2, 2))
		var len_px: int = maxi(2, roundi(float(max_len) * _rng.randf_range(0.55, 1.0)))
		var back: int = _rng.randi_range(2, 6)  # how far behind his back the line starts
		lines.append({"x": roundf(feet.x) - float(facing * back), "y": roundf(y), "len": len_px, "age": 0, "life": life, "dir": -facing})
		spawned_total += 1
	queue_redraw()


## One tick: ages the lines, drops the dead ones.
func tick() -> void:
	var i: int = lines.size() - 1
	while i >= 0:
		lines[i]["age"] = int(lines[i]["age"]) + 1
		if int(lines[i]["age"]) >= int(lines[i]["life"]):
			lines.remove_at(i)
		i -= 1
	queue_redraw()


func clear() -> void:
	lines.clear()
	queue_redraw()


## The pixels one line covers right now: x0 (the end that stays) .. the far end, which walks back toward x0 as the line ages.
static func visible_len(len_px: int, age: int, life: int) -> int:
	return maxi(1, roundi(float(len_px) * (1.0 - float(age) / float(maxi(life, 1)))))


func _draw() -> void:
	for l: Dictionary in lines:
		var n: int = visible_len(int(l["len"]), int(l["age"]), int(l["life"]))
		var x0: float = float(l["x"])
		var dir: int = int(l["dir"])
		var x: float = x0 if dir > 0 else x0 - float(n) + 1.0
		var old: bool = int(l["age"]) * 2 >= int(l["life"])
		draw_rect(Rect2(x, float(l["y"]), float(n), 1.0), old_c if old else new_c)
