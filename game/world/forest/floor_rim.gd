class_name FloorRim
extends Node2D
## Run 35 M item 5 (the lead's leftover: "light the glowcap hollow until its floor reads, crimson stays the brightest"): the hollow's only light is the glowcap
## cluster (`source_x`), and the floor band he walks on was a faint teal line in the dark. The cap lights the moss on the floor's lip: a solid 2 px rim along
## the walk line from x0 to x1, brightest within `near_px` of the cap and fading to the far moss colour (the Forest's own moss ramp: glow_pool near / far),
## whole pixels, no dither, no halo; it stays dimmer than every danger crimson. Behind him (z -4).

@export var x0: float = 0.0
@export var x1: float = 640.0
@export var y: float = 320.0  ## the walk line: the rim's top row is this y
@export var source_x: float = 268.0  ## the glowcap cluster
@export var near_px: float = 150.0
@export var far_px: float = 420.0

const NEAR: Array[Color] = [Color("8fc4b0"), Color("4f8a7c")]  ## top row, second row (lit moss)
const MID: Array[Color] = [Color("5f9a88"), Color("356458")]
const FAR: Array[Color] = [Color("3f6a5e"), Color("27453f")]  ## the far moss (glow_pool far, one step lifted)


func _ready() -> void:
	z_index = -4


func _draw() -> void:
	var x: float = x0
	while x < x1:
		var seg: float = minf(8.0, x1 - x)
		var d: float = absf(x + seg * 0.5 - source_x)
		var pal: Array[Color] = NEAR if d <= near_px else (MID if d <= far_px else FAR)
		draw_rect(Rect2(x, y, seg, 1.0), pal[0])
		draw_rect(Rect2(x, y + 1.0, seg, 1.0), pal[1])
		x += seg
