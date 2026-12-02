class_name Debris46
extends Node2D
## Run 46 lane R: what falls in the shaft, drawn (never a still slid by code for long: each piece is a small drawn block that tumbles by redrawing, not by rotating).
##   drop(rect, kind)  a broken piece falls as 4-8 blocks (the slab's ice, the bridge's planks, a length of chain), each its own speed, gone below the shaft;
##   chip(at)          a 1-2 px ice chip falls from a crack (the warnings).
## Whole pixels, gravity in px/tick^2, no rotation, no scale, no alpha. Colours = the play layer's (Kit46): the pieces are what the slab, the bridge and the
## roof were drawn in, never brighter (the stand-in's pale blues read as floating UI boxes in the walk's stills, 09:05).

const GRAVITY: float = 0.32
const MAX_FALL: float = 9.0
const ICE: Color = Kit46.ICE
const ICE_HI: Color = Kit46.ICE_HI
const ICE_LO: Color = Kit46.ICE_LO
const PLANK: Color = Kit46.WOOD
const PLANK_HI: Color = Kit46.WOOD_HI
const LINK_A: Color = Color("5a5478")
const LINK_HI: Color = Color("8f87b0")
const CHIP: Color = Kit46.ICE_MID
# R61B begin
const R61B_STONE: Color = Color("1b2238")  ## Kit49 STONE_MID: the den's wall stone (N21's broken pillars and doorways)
const R61B_STONE_HI: Color = Color("33405e")  ## Kit49 RIM_LIT
const R61B_STONE_LO: Color = Color("0e1225")  ## Kit49 STONE_LO
const R61B_MORTAR: Color = Color("060712")  ## Kit49 MORTAR
# R61B end
const CUT_L: Array[int] = [2, 1, 0, 1]  ## the corner cut of a falling chunk's top and bottom rows, turning with its tumble
const CUT_R: Array[int] = [0, 1, 2, 1]

var floor_y: float = 2000.0  ## pieces are gone past this
var pieces: Array[Dictionary] = []  ## {rect: Rect2, v: Vector2, kind: StringName, t: int}
var chips: Array[Dictionary] = []  ## {p: Vector2, v: float}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4646
	z_index = -4


## Every piece a `tag` dropped (the entrance's falling ice when its scene is skipped: F saw them fall into the fight's first seconds).
func clear_tag(tag: String) -> void:
	for i: int in range(pieces.size() - 1, -1, -1):
		if String(pieces[i].get("tag", "")) == tag:
			pieces.remove_at(i)
	queue_redraw()


## A broken rect falls as blocks: kind ice | plank | chain.
func drop(r: Rect2, kind: StringName, tag: String = "") -> void:
	if kind == &"chain":
		var y: float = r.position.y
		while y < r.end.y:
			var h: float = minf(36.0, r.end.y - y)
			pieces.append({"rect": Rect2(r.position.x - 1.0, y, 2.0, h), "v": Vector2(0.0, _rng.randf_range(0.0, 1.0)), "kind": kind, "t": 0, "tag": tag})
			y += h
		return
	if r.size.y > 12.0:  # a thick piece breaks in courses too: chunks at most 12 px tall (a 40 px block fell as a flat bar)
		var yy: float = r.position.y
		while yy < r.end.y - 0.5:
			var hh: float = minf(float(_rng.randi_range(8, 12)), r.end.y - yy)
			drop(Rect2(r.position.x, yy, r.size.x, hh), kind, tag)
			yy += hh
		return
	var n: int = clampi(int(r.size.x / 24.0), 2, 30)
	var w: float = r.size.x / float(n)
	for i: int in n:
		var pw: float = floorf(w + _rng.randf_range(-5.0, 5.0)) if i < n - 1 else r.end.x - (r.position.x + floorf(w) * float(i))
		var px: float = r.position.x + floorf(w) * float(i)
		pieces.append({"rect": Rect2(px, r.position.y, maxf(pw, 6.0), r.size.y), "v": Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-1.5, 0.5)), "kind": kind, "t": -_rng.randi_range(0, 10), "tag": tag})


func chip(at: Vector2) -> void:
	chips.append({"p": at.round(), "v": _rng.randf_range(0.5, 1.5)})


func _physics_process(_delta: float) -> void:
	if pieces.is_empty() and chips.is_empty():
		return
	for i: int in range(pieces.size() - 1, -1, -1):
		var p: Dictionary = pieces[i]
		p["t"] = int(p["t"]) + 1
		if int(p["t"]) <= 0:
			continue  # a piece lets go a few ticks after its neighbour: the break runs along
		var v: Vector2 = p["v"] as Vector2
		v.y = minf(v.y + GRAVITY, MAX_FALL)
		p["v"] = v
		var r: Rect2 = p["rect"] as Rect2
		r.position += v
		p["rect"] = r
		if r.position.y > floor_y:
			pieces.remove_at(i)
	for j: int in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[j]
		c["v"] = minf(float(c["v"]) + GRAVITY, MAX_FALL)
		c["p"] = (c["p"] as Vector2) + Vector2(0.0, float(c["v"]))
		if (c["p"] as Vector2).y > floor_y:
			chips.remove_at(j)
	queue_redraw()


func _draw() -> void:
	for p: Dictionary in pieces:
		var r: Rect2 = Rect2((p["rect"] as Rect2).position.round(), (p["rect"] as Rect2).size)
		var k: StringName = p["kind"] as StringName
		if k == &"chain":
			for y: int in int(r.size.y):
				var link: bool = (y / 3) % 2 == 0
				draw_rect(Rect2(r.position.x, r.position.y + float(y), 2.0 if link else 1.0, 1.0), LINK_A)
				if link:
					draw_rect(Rect2(r.position.x, r.position.y + float(y), 1.0, 1.0), LINK_HI)
			continue
		var tumble: int = (int(p["t"]) / 6) % 4  # the tumble is drawn: the lit edge steps round the chunk, 6 ticks a side
		var base: Color = ICE if k == &"ice" else PLANK
		var hi: Color = ICE_HI if k == &"ice" else PLANK_HI
		var lo: Color = ICE_LO if k == &"ice" else Color("332c48")
		# R61B begin
		if k == &"stone":  # Run 61 B (N21): the den's own dark stone (Kit49's), never a light flat block
			base = R61B_STONE
			hi = R61B_STONE_HI
			lo = R61B_STONE_LO
		# R61B end
		var w: int = int(r.size.x)
		var h: int = int(r.size.y)
		var seed_v: int = int(p.get("seed", 0))
		if seed_v == 0:
			seed_v = 1 + (w * 31 + h * 7 + int(r.position.x)) % 97
			p["seed"] = seed_v
		for yy: int in h:
			# a chunk, not a box: its corners broken off (a different cut each, turning with the tumble) and its edge ragged
			var edge_row: bool = yy < 2 or yy > h - 3
			var cut_l: int = CUT_L[(tumble + yy / 3 + seed_v) % 4] if edge_row else (1 if (yy + seed_v) % 5 == 0 else 0)
			var cut_r: int = CUT_R[(tumble + yy / 3 + seed_v) % 4] if edge_row else (1 if (yy + seed_v * 3) % 4 == 0 else 0)
			var x0: float = r.position.x + float(cut_l)
			var ww: float = float(maxi(1, w - cut_l - cut_r))
			draw_rect(Rect2(x0, r.position.y + float(yy), ww, 1.0), base)
			var lit_row: bool = (tumble == 0 and yy < 2) or (tumble == 2 and yy > h - 3)
			if lit_row:
				draw_rect(Rect2(x0, r.position.y + float(yy), ww, 1.0), hi)
			elif tumble == 1:
				draw_rect(Rect2(x0 + ww - 2.0, r.position.y + float(yy), 2.0, 1.0), hi)
			elif tumble == 3:
				draw_rect(Rect2(x0, r.position.y + float(yy), 2.0, 1.0), hi)
			if yy == h - 1 and not lit_row:
				draw_rect(Rect2(x0 + 1.0, r.position.y + float(yy), maxf(ww - 2.0, 1.0), 1.0), lo)
		if k == &"ice" and w > 4 and h > 4:  # a streak inside the ice and a bubble: it reads as ice, not a flat block
			for s: int in mini(w, h) - 2:
				draw_rect(Rect2(r.position.x + 1.0 + float((s + seed_v) % maxi(w - 2, 1)), r.position.y + 1.0 + float(s), 1.0, 1.0), lo if s % 2 == 0 else hi)
		# R61B begin
		elif k == &"stone" and w > 3 and h > 3:  # a mortar line and a dither of grit: a broken block of the den's wall, not a flat one
			draw_rect(Rect2(r.position.x + 1.0, r.position.y + float(h / 2), float(maxi(1, w - 2)), 1.0), R61B_MORTAR)
			for gy: int in range(1, h - 1):
				for gx: int in range(1 + (gy + seed_v) % 2, w - 1, 2):
					if (gx * 7 + gy * 13 + seed_v) % 5 == 0:
						draw_rect(Rect2(r.position.x + float(gx), r.position.y + float(gy), 1.0, 1.0), lo)
		# R61B end
		elif k != &"ice" and h > 3:
			draw_rect(Rect2(r.position.x + 1.0, r.position.y + float(h / 2), float(maxi(1, w - 2)), 1.0), lo)  # a plank's grain
	for c: Dictionary in chips:
		draw_rect(Rect2((c["p"] as Vector2), Vector2(1.0, 2.0)), CHIP)
