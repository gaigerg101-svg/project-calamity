class_name FinaleRing
extends GrappleRing
## Run 13 lane A: a hook ring for the finale. The same anchor as GrappleRing, drawn ivory and wine: gold means parry only (colour law), and the lab's ring has gold studs.
## Run 15 A (critic B1: "1 px rings with a diamond floating in the sky read as debug"): a small forged ring, 7 x 7 solid pixels, two thick, lit from
## the top left, with a wine pin through it that pulses. The grab radius is unchanged; only the drawing is.

const IVORY: Color = Color("f8f2e0")
const WINE: Color = Color("9a1d3c")
const IRON_HI: Color = Color("d9cbb0")
const IRON: Color = Color("8f87a8")
const IRON_LO: Color = Color("4a4166")
const SHAPE: Array[String] = [
	"..###..",
	".#####.",
	"##...##",
	"##...##",
	"##...##",
	".#####.",
	"..###..",
]


func _draw() -> void:
	for y: int in SHAPE.size():
		var row: String = SHAPE[y]
		for x: int in row.length():
			if row[x] != "#":
				continue
			var px: int = x - 3
			var py: int = y - 3
			var lit: int = -px - py
			draw_rect(Rect2(Vector2(px, py), Vector2.ONE), IRON_HI if lit >= 3 else (IRON if lit >= -1 else IRON_LO))
	var pin: Color = IVORY if (_t / PULSE_F) % 2 == 0 else WINE
	draw_rect(Rect2(Vector2(-1, -1), Vector2(3, 3)), WINE)
	draw_rect(Rect2(Vector2(0, 0), Vector2.ONE), pin)
