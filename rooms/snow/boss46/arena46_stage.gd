class_name Arena46Stage
extends Node2D
## Run 46 lane R: the shaft's stand-in shapes, drawn from the same data as the collision until the painted bands and the kit pieces land (then this draws nothing
## the paintings cover). Dusk blue, never white; whole pixels; the slab's cracks grow through its warning and the bridge's middle shivers 1 px; a broken piece is gone.

const BG: Color = Color("1d2036")
const BACK: Color = Color("262a44")
const ROCK: Color = Color("323658")
const ROCK_EDGE: Color = Color("4e5486")
const ICE: Color = Color("2e4468")
const ICE_HI: Color = Color("5a80b0")
const CRACK_LIT: Color = Color("9cc4de")
const PLANK: Color = Color("5a5480")
const PLANK_HI: Color = Color("8f87b0")
const LINK_A: Color = Color("5a5478")
const LINK_HI: Color = Color("8f87b0")

var arena: Arena46 = null
var back: bool = false  ## true: the back fill only (z -30, under the painted wall); false: the play layer's shapes (z -6, over it)
var _t: int = 0


func _physics_process(_delta: float) -> void:
	_t += 1
	if arena != null and not arena.telegraph.is_empty():
		queue_redraw()


func _draw() -> void:
	if arena == null:
		return
	var d: Dictionary = arena.d
	if back:
		if arena.has_art("mid"):
			return  # the painted wall covers all; its one hole (the crown's sky) shows the far band
		draw_rect(arena.rect, BACK)  # under the painted back wall: shows only where no panel is yet
		if true:
			for y: int in range(0, int(arena.rect.size.y), 96):  # the back wall's courses: a quiet line every 96 px
				draw_rect(Rect2(32, y, 704, 1), BG)
		return
	# the pieces themselves are Kit46's baked sprites (arena.kit); this layer draws only what changes: the slab's cracks through its warning, the chains
	var fb: StaticBody2D = arena.bodies.get("floor") as StaticBody2D
	if fb != null and not fb.has_meta(&"broken") and arena.telegraph.has("floor"):
		_cracks(fb.get_meta(&"rect") as Rect2, float(arena.telegraph["floor"]) / float(((d.get("collapses", {}) as Dictionary).get("floor", {}) as Dictionary).get("telegraph_f", 90)))
	for c: Variant in (d.get("chains", []) as Array):
		var cd: Dictionary = c as Dictionary
		if cd.has("falls") and arena.broken.has(String(cd["falls"])):
			continue
		var cx: int = int(cd["x"])
		for y2: int in range(int(cd["top"]), int(cd["bottom"])):
			var link: bool = ((y2 - int(cd["top"])) / 3) % 2 == 0
			draw_rect(Rect2(cx - 1, y2, 2 if link else 1, 1), LINK_A)
			if link:
				draw_rect(Rect2(cx - 1, y2, 1, 1), LINK_HI)


## The slab's warning: crack lines from where the slam lands, more of them as the warning runs (k 0..1), lit cold.
func _cracks(r: Rect2, k: float) -> void:
	var n: int = clampi(roundi(k * 9.0), 1, 9)
	for i: int in n:
		var x: int = int(r.position.x) + 40 + i * 72
		var ln: int = 8 + roundi(k * 40.0)
		for j: int in ln:
			var px: int = x + j - ln / 2
			var py: int = int(r.position.y) + 2 + ((j * 7 + i * 3) % 5) * 4 / 5
			draw_rect(Rect2(px, py, 1, 1), CRACK_LIT)
