class_name SnowChainRing
extends GrappleRing
## Run 37 lane E: a hanging chain with a grapple ring at its end, for Rimefang's Shaft (docs/goal37/SNOW_FIGHT_RULES.md S4: a chain is a place to stand, never a hazard).
## The lab ring's studs pulse GOLD, and gold means parry only: here the studs are a cold steel and a dim Ichor amber (below danger), and a chain of links hangs from `top_y`
## to the ring. Whole pixels, no scale, no rotation. The hook latches exactly as GrappleRing's (group "grapple_ring").

const LINK_A: Color = Color("5a5478")
const LINK_B: Color = Color("2e2742")
const LINK_HI: Color = Color("8f87b0")
const STUD_A: Color = Color("8a4410")
const STUD_B: Color = Color("6a94b8")

@export var top_y: float = 40.0


func _draw() -> void:
	var n: int = int(global_position.y - top_y) - RADIUS
	for i: int in range(maxi(0, n)):
		var y: int = -RADIUS - 1 - i
		var link: bool = (i / 3) % 2 == 0
		draw_rect(Rect2(-1, y, 2 if link else 1, 1), LINK_A if link else LINK_B)
		if link:
			draw_rect(Rect2(-1, y, 1, 1), LINK_HI)
	for p: Vector2i in _px:
		var lit: float = -0.6 * float(p.x) - 0.8 * float(p.y)
		draw_rect(Rect2(Vector2(p), Vector2.ONE), STEEL_HI if lit > 2.0 else (STEEL_MID if lit > -2.5 else STEEL_LO))
	var stud: Color = STUD_A if (_t / PULSE_F) % 2 == 0 else STUD_B
	for p2: Vector2i in [Vector2i(0, -RADIUS), Vector2i(0, RADIUS), Vector2i(-RADIUS, 0), Vector2i(RADIUS, 0)]:
		draw_rect(Rect2(Vector2(p2), Vector2.ONE), stud)
	draw_rect(Rect2(Vector2(-1, -1), Vector2(2, 2)), STUD_B)
