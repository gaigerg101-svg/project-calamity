class_name DashBurl
extends Node2D
## Run 35 M item 1 (rules M1, M5; GG 19 Nov: "you should unlock the second dash"): the Deep's second-wind burl, the area reward that gives the SECOND DASH
## CHARGE (Kit key "dash2"). It stands at the far end of the canopy walk (rooms/forest/deep_encounters.json "finds"), on the path, so crossing the
## canopy with his one dash earns the second. Lead, 10:20: a world object, not a glyph: no chevron, no arrow, not gold (gold = parry). It is a cyan
## seed pod grown on a dark root knot, in the eye's own cyan (art/palette.json opal: the hero's eye, so it reads as his), faceted left dark / right light,
## one highlight column pulsing every 30 ticks; it IS the light: a 1 px cyan line on the branch under it pulses with it and its pixels are HDR (self_modulate
## > 1) so the room's glow takes them. Drawn in code, whole pixels, 1 px ink outline. Touched: Kit.unlock("dash2") (the HUD's second notch appears and
## flashes), a hit spark, gone. Owned already (the story run's checkpoint, or any run outside BEGIN): it is not made.

@export var find_id: String = ""

const INK: Color = Color("0b0912")
const ROOT: Color = Color("2a1f17")
const CYAN: Array[Color] = [Color("17404a"), Color("3f8a96"), Color("7fd6e0"), Color("e8eef2")]  ## dark, mid, light (the eye's cyan), highlight
const TOUCH_X: float = 22.0  ## he takes it from this far to either side (a walk past is enough)
## The pod, top to bottom: half-width per row (a 7 x 12 px lozenge).
const POD: Array[int] = [0, 1, 2, 3, 3, 3, 3, 2, 2, 1, 1, 0]

static var taken: Array[String] = []  ## tests

var _t: int = 0


func _ready() -> void:
	z_index = -5
	self_modulate = Color(1.3, 1.3, 1.35, 1.0)  # HDR: its pixels are the room's glow source
	if Kit.has(&"dash2"):
		queue_free()


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % 10 == 0:
		queue_redraw()
	var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if h == null:
		return
	var p: Vector2 = h.global_position
	if absf(p.x - global_position.x) < TOUCH_X and p.y > global_position.y - 44.0 and p.y < global_position.y + 12.0:
		taken.append(find_id)
		Kit.unlock(&"dash2", global_position)
		FxSpawner.spawn_in(get_tree(), &"hit_spark", global_position + Vector2(0.0, -10.0), 1)
		queue_free()


func _draw() -> void:
	var bright: bool = (_t / 30) % 2 == 0
	draw_rect(Rect2(-12, 0, 24, 1), CYAN[2] if bright else CYAN[1])  # the light the pod throws on the branch under it (its own source)
	draw_rect(Rect2(-8, -3, 16, 3), INK)  # the root knot it grows from
	draw_rect(Rect2(-7, -4, 14, 2), ROOT)
	draw_rect(Rect2(-3, -5, 2, 2), Color("3b221f"))  # a root curling up its foot
	var top: int = -17
	for r: int in POD.size():
		var hw: int = POD[r]
		draw_rect(Rect2(float(-hw - 1), float(top + r), float(hw * 2 + 3), 1.0), INK)  # the outline: one pixel round every row
	draw_rect(Rect2(-1.0, float(top - 1), 3.0, 1.0), INK)
	draw_rect(Rect2(-1.0, float(top + POD.size()), 3.0, 1.0), INK)
	for r: int in POD.size():
		var hw2: int = POD[r]
		for x: int in range(-hw2, hw2 + 1):
			var c: Color = CYAN[0] if x < 0 else (CYAN[2] if x > 0 else CYAN[1])
			draw_rect(Rect2(float(x), float(top + r), 1.0, 1.0), c)
	draw_rect(Rect2(1.0, float(top + 3), 1.0, 4.0), CYAN[3] if bright else CYAN[2])  # the highlight column, pulsing
	draw_rect(Rect2(0.0, float(top + 2), 1.0, 1.0), CYAN[3])
