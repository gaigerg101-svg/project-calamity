class_name IchorVein
extends Node2D
## A vein of Ichor in a wall of the pitch-black room: a branching gold crack, one pixel wide, drawn in code from a seed, with a
## bright knot where it starts, an emissive colour (above 1.0, so the 2D glow lifts only these pixels) and a banded light that
## pulses in 3 flat steps. It is one of the only lights in that room. Zero-mixel: whole pixels, no rotation, palette golds.

const TAB: String = "LIGHT"
const CORE: Color = Color(2.6, 1.05, 0.12)  ## Run 13: deep amber above 1.0 (Ichor is amber; gold means parry only)
const EDGE: Color = Color(1.45, 0.48, 0.05)  ## ichor_2 e08a14 above 1.0
const DIM: Color = Color("8a4410")        ## ichor_1

@export var seed_value: int = 1
@export var length: int = 38
@export var direction: Vector2i = Vector2i(0, 1)  ## the main direction: (0,1) down, (1,0) right, (1,1) diagonal

var cells: Array[Vector2i] = []  ## the main crack, root first
var branches: Array[Array] = []  ## each: Array[Vector2i]
var light: BandedLight = null
var _t: int = 0


static func register_f2() -> void:
	F2Tunables.add_number(TAB, &"light_vein_power", "VEIN POWER", "strength of the Ichor veins' light", 0.0, 1.5, 0.05, 0.8)
	F2Tunables.add_number(TAB, &"light_vein_radius", "VEIN RADIUS", "radius of the Ichor veins' light (pixels)", 20.0, 120.0, 4.0, 30.0)


func _ready() -> void:
	register_f2()
	add_to_group(&"ichor_veins")
	_grow()
	light = BandedLight.make(int(F2Tunables.get_f(&"light_vein_radius", 30.0)), 2, Color("e08a14"), F2Tunables.get_f(&"light_vein_power", 0.8))
	light.soft = true
	light.name = "Light"
	add_child(light)
	_hug(int(F2Tunables.get_f(&"light_vein_radius", 30.0)))
	queue_redraw()


## Run 16 C s4 (own grade of the dark room: "each glow is a DISC round a thin vein; it should hug the vein"; GG: glows that hug their source).
## The vein's light is a picture made from the vein itself: every texel's level comes from its distance to the nearest lit cell of the crack
## or its branches, in 3 flat steps (full close to the gold, then 0.55, then 0.25) whose borders the ordered dither breaks by a pixel. So the
## light on the wall is a band that follows the crack, about 0.4 x VEIN RADIUS wide on each side (12 px at the default), never a round pool.
const HUG_PAD: int = 8
var _hug_rr: int = -1
var hug_reach: int = 0  ## tests


func _hug(rr: int) -> void:
	_hug_rr = rr
	var reach: int = maxi(6, int(float(rr) * 0.4))
	hug_reach = reach
	var all: Array[Vector2i] = []
	all.append_array(cells)
	for b: Array in branches:
		for c: Vector2i in b:
			all.append(c)
	var lo: Vector2i = all[0]
	var hi: Vector2i = all[0]
	for c: Vector2i in all:
		lo = lo.min(c)
		hi = hi.max(c)
	var m: int = reach + HUG_PAD
	var w: int = hi.x - lo.x + 1 + m * 2
	var h: int = hi.y - lo.y + 1 + m * 2
	w += w & 1  # even, so the picture's middle is on a whole pixel
	h += h & 1
	var d2: PackedInt32Array = PackedInt32Array()
	d2.resize(w * h)
	d2.fill(1 << 20)
	for c: Vector2i in all:
		var cx: int = c.x - lo.x + m
		var cy: int = c.y - lo.y + m
		for dy: int in range(-reach - 1, reach + 2):
			for dx: int in range(-reach - 1, reach + 2):
				var i: int = (cy + dy) * w + cx + dx
				var v: int = dx * dx + dy * dy
				if v < d2[i]:
					d2[i] = v
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var r1: float = float(reach) * 0.25
	var r2: float = float(reach) * 0.58
	for y: int in h:
		for x: int in w:
			var dd: int = d2[y * w + x]
			if dd >= 1 << 20:
				continue
			var d: float = sqrt(float(dd)) + (float(BandedLight.BAYER[(y & 3) * 4 + (x & 3)]) / 16.0 - 0.5) * 2.0  # the border between two steps: a pixel of dither
			var lv: float = 1.0 if d <= r1 else (0.55 if d <= r2 else (0.25 if d <= float(reach) else 0.0))
			if lv > 0.0:
				img.set_pixel(x, y, Color(lv, lv, lv, 1.0))
	light.texture = ImageTexture.create_from_image(img)
	light.position = Vector2(float(lo.x - m) + float(w) * 0.5, float(lo.y - m) + float(h) * 0.5)


func _hash(a: int, b: int) -> float:
	var x: int = (a * 374761393 + b * 668265263 + seed_value * 2147483647) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float((x ^ (x >> 16)) & 0xffff) / 65535.0


## The crack: a walk along `direction` with a lateral jog now and then, and a branch every 7-10 cells.
func _grow() -> void:
	cells.clear()
	branches.clear()
	var main: Vector2i = direction
	var side: Vector2i = Vector2i(main.y, main.x) if main.x == 0 or main.y == 0 else Vector2i(1, -1)
	var p: Vector2i = Vector2i.ZERO
	var next_branch: int = 5
	for i: int in length:
		cells.append(p)
		if i == next_branch:
			next_branch += 7 + int(_hash(i, 3) * 4.0)
			var dirb: int = 1 if _hash(i, 5) > 0.5 else -1
			var b: Array[Vector2i] = []
			var q: Vector2i = p
			var blen: int = 6 + int(_hash(i, 7) * 8.0)
			for k: int in blen:
				q += main if k % 2 == 0 else side * dirb
				b.append(q)
			branches.append(b)
		p += main
		var r: float = _hash(i, 1)
		if r < 0.28:
			p += side
		elif r > 0.72:
			p -= side


func _physics_process(_delta: float) -> void:
	_t += 1
	var rr: int = int(F2Tunables.get_f(&"light_vein_radius", 30.0))
	if rr != _hug_rr:
		_hug(rr)
	# 3 flat steps over a 3 s breath
	var phase: float = fmod(float(_t) / 180.0 + _hash(9, 9), 1.0)
	var step: int = int(floorf((0.5 + 0.5 * sin(phase * TAU)) * 2.99))
	light.base_energy = F2Tunables.get_f(&"light_vein_power", 0.8)
	light.energy = light.base_energy * (0.55 + 0.225 * float(step))


func _draw() -> void:
	for b: Array in branches:
		for c: Vector2i in b:
			draw_rect(Rect2(c.x, c.y, 1, 1), EDGE)
	for c: Vector2i in cells:
		draw_rect(Rect2(c.x, c.y, 1, 1), CORE)
	# the knot where it starts: a 3 x 3 patch with a hot centre
	draw_rect(Rect2(-1, -1, 3, 3), EDGE)
	draw_rect(Rect2(0, 0, 1, 1), CORE)
	# a dim echo one pixel off the main crack (the wall is cracked around the gold)
	for i: int in range(0, cells.size(), 3):
		draw_rect(Rect2(cells[i].x + 1, cells[i].y, 1, 1), DIM)
